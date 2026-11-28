import asyncio
import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from .errors import (
    CnpjNotFoundError,
    CompanyNotInPortfolioError,
    ConnectionNotFoundError,
    CrmCompanyNotFoundError,
    CrmNotAvailableError,
    CrmPermissionError,
    InvalidCrmTokenError,
    InvalidMappingError,
    NotGroupAdminError,
    NotGroupMemberError,
    SyncInProgressError,
    TokenCipherError,
    UnauthenticatedError,
    UpstreamIntegrationError,
)
from .config import settings
from .schemas import (
    ClientErrorReport,
    CompanyLookupRequest,
    ConectarCrmRequest,
    CredencialCrm,
    CrmRequest,
    PreviaCarteiraRequest,
)
from .services.access_service import AccessService
from .services.auth_service import AuthService
from .services.client_error_service import ClientErrorService
from .services.company_lookup_service import CompanyLookupService
from .services.carteira_connection_service import CarteiraConnectionService
from .services.carteira_sync_service import CarteiraSyncService
from .services.crm_service import CrmService
from .services.crm_sync_service import CrmSyncService
from .services.geocoding_service import GeocodingService
from .services.organization_crm import OrganizationCrm
from .services.enrichment.service import FONTES as ENRICHMENT_SOURCES
from .services.enrichment.service import EnrichmentService
from .services.postgrest_client import PostgrestClient
from .services.priority_service import PriorityService
from .services.tax_diagnosis.catalog import CatalogRepository
from .services.tax_diagnosis.service import TaxDiagnosisService
from .services.token_cipher import TokenCipher

logger = logging.getLogger("uvicorn.error.crm_sync")

auth_service = AuthService()
client_error_service = ClientErrorService()
company_lookup_service = CompanyLookupService()
crm_service = CrmService()
geocoding_service = GeocodingService()
postgrest_client = PostgrestClient()
access_service = AccessService(postgrest_client)
priority_service = PriorityService(postgrest_client)
enrichment_service = EnrichmentService(
    postgrest_client,
    access_service,
    google_api_key=settings.geocoding_api_key,
    google_enabled=settings.enrichment_google_places_enabled,
)
tax_diagnosis_service = TaxDiagnosisService(
    access_service, enrichment_service, CatalogRepository(postgrest_client)
)
crm_sync_service = CrmSyncService(
    crm_service, company_lookup_service, geocoding_service, postgrest_client
)


def _build_carteira_services() -> tuple[CarteiraSyncService, CarteiraConnectionService] | None:
    """Sync e casos de uso da conexão por organização. Sem chave de cifra não
    dá pra guardar nem ler token de CRM: devolve None e os endpoints /carteira
    respondem 503, em vez de derrubar o Backend inteiro."""
    try:
        cipher = TokenCipher()
    except TokenCipherError as exc:
        logger.warning("Conexão de CRM por organização indisponível: %s", exc)
        return None
    sync = CarteiraSyncService(
        postgrest_client,
        company_lookup_service,
        geocoding_service,
        cipher,
        priority=priority_service,
    )
    return sync, CarteiraConnectionService(
        postgrest_client, cipher, sync, priority=priority_service
    )


_carteira = _build_carteira_services()
carteira_sync_service = _carteira[0] if _carteira else None
carteira_connection_service = _carteira[1] if _carteira else None


def _build_organization_crm() -> OrganizationCrm:
    try:
        cipher: TokenCipher | None = TokenCipher()
    except TokenCipherError:
        cipher = None
    return OrganizationCrm(postgrest_client, cipher)


organization_crm = _build_organization_crm()


@asynccontextmanager
async def lifespan(app: FastAPI):
    sync_task: asyncio.Task | None = None
    if settings.crm_sync_enabled:
        if settings.crm_token and settings.geocoding_api_key:
            sync_task = asyncio.create_task(crm_sync_service.run_forever())
        else:
            logger.error(
                "CRM_SYNC_ENABLED=true, mas CRM_TOKEN e/ou GEOCODING_API_KEY "
                "estão vazios — sincronização com o CRM não iniciada."
            )

    carteira_task: asyncio.Task | None = None
    if settings.crm_connections_sync_enabled:
        if carteira_sync_service is not None and settings.geocoding_api_key:
            carteira_task = asyncio.create_task(carteira_sync_service.run_forever())
        else:
            logger.error(
                "CRM_CONNECTIONS_SYNC_ENABLED=true, mas CRM_TOKEN_ENCRYPTION_KEY "
                "e/ou GEOCODING_API_KEY estão vazios — sincronização das "
                "carteiras não iniciada."
            )
    try:
        yield
    finally:
        for task in (sync_task, carteira_task):
            if task is not None:
                task.cancel()
        await asyncio.gather(
            *(t for t in (sync_task, carteira_task) if t is not None),
            return_exceptions=True,
        )
        await company_lookup_service.aclose()
        await crm_service.aclose()
        await geocoding_service.aclose()
        await enrichment_service.aclose()
        await postgrest_client.aclose()


app = FastAPI(title="rumo-backend", lifespan=lifespan)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(
    request: Request, exc: RequestValidationError
) -> JSONResponse:
    # O 422 padrão devolve `input`, que num campo ausente é o corpo INTEIRO —
    # e o corpo de /carteira/* carrega o token de CRM da organização. Devolve
    # só onde e o quê, nunca o valor enviado.
    detail = [
        {"loc": list(e["loc"]), "msg": e["msg"], "type": e["type"]}
        for e in exc.errors()
    ]
    return JSONResponse(status_code=422, content={"detail": detail})


# Identidade de quem chama os endpoints do Backend: o token interno que o app
# obtém em /auth/exchange e já manda em toda chamada.
def current_uid(authorization: str = Header(...)) -> str:
    try:
        return auth_service.uid_from_internal_token(authorization)
    except UnauthenticatedError as exc:
        raise HTTPException(401, str(exc)) from exc


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.post("/auth/exchange")
def exchange_token(authorization: str = Header(...)) -> dict:
    try:
        return auth_service.exchange_token(authorization)
    except UnauthenticatedError as exc:
        raise HTTPException(401, str(exc)) from exc


@app.post("/client-errors", status_code=204)
def client_errors(
    report: ClientErrorReport,
    request: Request,
    authorization: str | None = Header(default=None),
) -> None:
    """Erro do app sem Crashlytics (Flutter Web) → uma linha no log do Backend
    (CloudWatch em produção). Login é opcional: o erro pode vir da tela de
    login. Token inválido não é erro, só deixa o relato anônimo."""
    uid: str | None = None
    if authorization:
        try:
            uid = auth_service.uid_from_internal_token(authorization)
        except UnauthenticatedError:
            uid = None
    # Atrás do Caddy o IP do cliente vem em X-Forwarded-For (o Caddy é a única
    # entrada; as portas do Backend não são publicadas em produção).
    forwarded = request.headers.get("x-forwarded-for", "")
    ip = forwarded.split(",")[0].strip() or (
        request.client.host if request.client else "?"
    )
    if not client_error_service.allow(f"uid:{uid}" if uid else f"ip:{ip}"):
        raise HTTPException(429, "Muitos relatos de erro; tente mais tarde.")
    client_error_service.record(report.model_dump(), uid)


@app.post("/company-lookup")
async def company_lookup(
    payload: CompanyLookupRequest, uid: str = Depends(current_uid)
) -> dict:
    try:
        # sem organização não há consulta: o recurso é pra cadastrar na carteira de uma
        await access_service.require_any_organization(uid)
        return await company_lookup_service.lookup_cnpj(payload.cnpj)
    except NotGroupMemberError as exc:
        raise HTTPException(403, str(exc)) from exc
    except CnpjNotFoundError as exc:
        raise HTTPException(404, str(exc)) from exc
    except UpstreamIntegrationError as exc:
        raise HTTPException(502, str(exc)) from exc


@app.post("/crm")
async def crm(payload: CrmRequest, uid: str = Depends(current_uid)) -> dict:
    try:
        # 1) membro da organização; 2) o CNPJ está na carteira DELA; 3) o CRM
        # é o que a organização conectou (ou a conta global, só pra dona dela).
        await access_service.require_member(uid, payload.group_id)
        await access_service.require_crm(payload.group_id)
        await access_service.require_cnpj_in_portfolio(payload.group_id, payload.cnpj)
        async with organization_crm.open(payload.group_id, payload.cnpj) as (
            service,
            company_id,
        ):
            return await service.handle(payload, company_id=company_id)
    except (NotGroupMemberError, CrmNotAvailableError, CrmPermissionError) as exc:
        raise HTTPException(403, str(exc)) from exc
    except TokenCipherError as exc:
        raise HTTPException(409, str(exc)) from exc
    except (CompanyNotInPortfolioError, CrmCompanyNotFoundError) as exc:
        raise HTTPException(404, str(exc)) from exc
    except UpstreamIntegrationError as exc:
        raise HTTPException(502, str(exc)) from exc


@app.get("/enriquecimento/{fonte}")
async def enriquecimento(
    fonte: str, group_id: str, cnpj: str, uid: str = Depends(current_uid)
) -> dict:
    """Dados públicos de uma empresa da carteira, por fonte (receita, compras,
    comex, municipio, google). Fonte fora do ar não é erro HTTP: volta com
    `status: indisponivel` (ou o último dado guardado, marcado desatualizado)."""
    if fonte not in ENRICHMENT_SOURCES:
        raise HTTPException(404, f"Fonte desconhecida: {fonte}")
    try:
        return await enrichment_service.get(uid, group_id, cnpj, fonte)
    except (NotGroupMemberError, CrmNotAvailableError) as exc:
        raise HTTPException(403, str(exc)) from exc
    except CompanyNotInPortfolioError as exc:
        raise HTTPException(404, str(exc)) from exc


@app.get("/diagnostico/tributario")
async def diagnostico_tributario(
    group_id: str, cnpj: str, uid: str = Depends(current_uid)
) -> dict:
    """Provável oportunidade de recuperação tributária de uma empresa da
    carteira: tese principal, outras possibilidades e as evidências, a partir
    dos dados públicos (Receita e compras públicas). Hipótese, não parecer."""
    try:
        return await tax_diagnosis_service.get(uid, group_id, cnpj)
    except (NotGroupMemberError, CrmNotAvailableError) as exc:
        raise HTTPException(403, str(exc)) from exc
    except CompanyNotInPortfolioError as exc:
        raise HTTPException(404, str(exc)) from exc


# ─── Conexão da organização com o CRM (carteira) ────────────────────────
# Identidade = o token interno que o app já usa (current_uid); só admin da organização.


def _connection_service() -> CarteiraConnectionService:
    if carteira_connection_service is None:
        raise HTTPException(
            503, "Conexão com o CRM indisponível: chave de cifra não configurada."
        )
    return carteira_connection_service


async def _carteira_call(coro):
    try:
        return await coro
    except NotGroupAdminError as exc:
        raise HTTPException(403, str(exc)) from exc
    except ConnectionNotFoundError as exc:
        raise HTTPException(404, str(exc)) from exc
    except SyncInProgressError as exc:
        raise HTTPException(409, str(exc)) from exc
    except (InvalidCrmTokenError, InvalidMappingError) as exc:
        raise HTTPException(400, str(exc)) from exc
    except UpstreamIntegrationError as exc:
        raise HTTPException(502, str(exc)) from exc


@app.get("/carteira/prioridade")
async def prioridade(
    group_id: str,
    limit: int = 50,
    compacto: bool = False,
    uid: str = Depends(current_uid),
) -> dict:
    """Leads da organização em ordem de prioridade (qualquer membro lê).

    `compacto=true` devolve só id, posição e nota (sem nome nem motivos), com
    limite bem maior: é o que o mapa usa pra colorir a carteira inteira."""
    try:
        return await priority_service.ranking(uid, group_id, limit, compacto)
    except NotGroupMemberError as exc:
        raise HTTPException(403, str(exc)) from exc


@app.get("/carteira/prioridade/empresa")
async def prioridade_empresa(
    group_id: str, company_id: str, uid: str = Depends(current_uid)
) -> dict:
    """Por que um lead tem a nota que tem: fatores a favor e contra (qualquer
    membro lê). `disponivel: false` se a empresa não está na lista de leads."""
    try:
        return await priority_service.explain(uid, group_id, company_id)
    except NotGroupMemberError as exc:
        raise HTTPException(403, str(exc)) from exc


@app.post("/carteira/conexao/validar")
async def validar_conexao(
    payload: CredencialCrm, uid: str = Depends(current_uid)
) -> dict:
    props = await _carteira_call(
        _connection_service().validate(
            uid, payload.group_id, payload.provedor, payload.token
        )
    )
    return {
        "propriedades": [
            {
                "name": p.name,
                "label": p.label,
                "type": p.type,
                "options": [{"value": v, "label": l} for v, l in p.options],
            }
            for p in props
        ]
    }


@app.post("/carteira/conexao/previa")
async def previa_conexao(
    payload: PreviaCarteiraRequest, uid: str = Depends(current_uid)
) -> dict:
    return await _carteira_call(
        _connection_service().preview(
            uid,
            payload.group_id,
            payload.provedor,
            payload.token,
            payload.mapeamento.model_dump(),
        )
    )


@app.put("/carteira/conexao", status_code=202)
async def conectar_crm(
    payload: ConectarCrmRequest, uid: str = Depends(current_uid)
) -> dict:
    return await _carteira_call(
        _connection_service().connect(
            uid,
            payload.group_id,
            payload.provedor,
            payload.token,
            payload.mapeamento.model_dump(),
        )
    )


@app.post("/carteira/conexao/sincronizar", status_code=202)
async def sincronizar_agora(group_id: str, uid: str = Depends(current_uid)) -> dict:
    return await _carteira_call(_connection_service().sync_now(uid, group_id))


@app.delete("/carteira/conexao", status_code=204)
async def desconectar_crm(
    group_id: str, apagar_carteira: bool = False, uid: str = Depends(current_uid)
) -> None:
    await _carteira_call(
        _connection_service().disconnect(uid, group_id, apagar_carteira)
    )
