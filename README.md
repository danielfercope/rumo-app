# Rumo

[![CI](https://github.com/danielfercope/rumo-app/actions/workflows/ci.yml/badge.svg)](https://github.com/danielfercope/rumo-app/actions/workflows/ci.yml)
[![Quality Gate](https://sonarcloud.io/api/project_badges/measure?project=danielfercope_rumo-app&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=danielfercope_rumo-app)
[![Coverage](https://sonarcloud.io/api/project_badges/measure?project=danielfercope_rumo-app&metric=coverage)](https://sonarcloud.io/summary/new_code?id=danielfercope_rumo-app)

> **Prospecção inteligente baseada em geolocalização para equipes de vendas externas (Field Sales).**

O **Rumo** junta a carteira do CRM da organização, a localização do executivo e dados públicos das empresas numa só tela, e responde **quem visitar, por que e como abordar**. O executivo vê clientes e leads no mapa, coloridos pela prioridade calculada a partir da carteira da própria organização. Nos detalhes de cada empresa, ele encontra a provável **oportunidade de recuperação tributária** e registra notas e contatos direto no HubSpot.

| | |
|---|---|
| **Site** | <https://rumo-app.duckdns.org> |
| **APK Android** | <https://rumo-app.duckdns.org/download/rumo.apk> |
| **Documentação de produto** | [Requisitos funcionais](docs/REQUISITOS_FUNCIONAIS.md) · [Casos de uso e fluxos](docs/CASOS_DE_USO.md) · [Navegação](docs/NAVEGACAO.md) · [Wiki](https://github.com/danielfercope/rumo-app/wiki) |
| **Versão do app** | `1.1.1+3` (`pubspec.yaml`) |
| **Branches** | Mudanças entram por PR na `dev`; a `main` recebe a `dev` quando ela está estável. **Produção acompanha a `main`** |

> **Como avaliar:** uma conta nova só vê as abas **Organização** e **Perfil**. O mapa e os leads aparecem depois de entrar numa organização com CRM conectado. O código de convite da organização de demonstração **não é publicado**: peça ao responsável pelo projeto, pelo contato da [Política de Privacidade](POLITICA_DE_PRIVACIDADE.md#8-contato). Ver [Deploy e Instalação](https://github.com/danielfercope/rumo-app/wiki/Deploy) na Wiki.

## Sumário

1. [Funcionalidades](#funcionalidades)
2. [Arquitetura geral](#arquitetura-geral)
3. [Stack](#stack)
4. [Estrutura do repositório](#estrutura-do-repositório)
5. [Frontend (Flutter)](#frontend-flutter)
6. [Backend](#backend)
7. [Banco de dados](#banco-de-dados)
8. [Variáveis de ambiente e segredos](#variáveis-de-ambiente-e-segredos)
9. [Como executar](#como-executar)
10. [Testes e qualidade](#testes-e-qualidade)
11. [Deploy e produção](#deploy-e-produção)
12. [Comandos úteis](#comandos-úteis)
13. [Solução de problemas](#solução-de-problemas)

---

## Funcionalidades

**A base de clientes é da organização.** Não existe conta nem base global: cada organização conecta o próprio CRM, e só os membros dela veem a carteira. Sem organização com CRM conectado, o app mostra apenas as abas Organização e Perfil.

| Funcionalidade | O que faz |
|---|---|
| **Organização** | Criar uma organização (quem cria vira admin) ou entrar com código de convite. O admin gerencia membros e papéis, o convite, o rastreamento e a conexão com o CRM. Um usuário pode estar em várias organizações e trocar a ativa |
| **Conexão com o CRM** | Assistente de 3 passos (Acesso → Campos → Prévia): token do HubSpot, qual propriedade é o CNPJ, quais estágios valem como cliente/lead/perdido, e quantas empresas serão importadas. A carga inicial roda em segundo plano, com progresso na tela |
| **Sincronização** | A cada 10 minutos o backend traz do CRM o que mudou (empresas novas e mudanças de estágio), já enriquecido com a Receita e geocodificado |
| **Radar** | Mapa com clientes e leads da carteira num raio (padrão 5 km, de 1 a 500 km, com atalhos de 5, 10, 30, 100 e 500 km) em volta do usuário. Pinos coloridos pela prioridade (quente, morno, frio), com legenda. Filtros por tipo, UF, cidade, CNAE e raio. Lista das empresas mais próximas. Busca espacial no banco (PostGIS) |
| **Leads** | **Buscar:** nome ou CNPJ, sem depender do raio, com os mesmos filtros e a separação Todos/Ativos/Ganhos. **Prioridades:** leads ordenados, com nota de 0 a 100 e os motivos |
| **Prioridade dos leads** | Calculada a cada sincronização que muda a carteira, só com dados da própria organização: por interações no CRM (menos de 10 clientes) ou por semelhança com o perfil dos clientes |
| **Detalhes da empresa** | Perfil do Google (capa, nota, telefone, site, aberto agora), **por que esta prioridade** (fatores a favor e contra, "vale a viagem?"), **oportunidade tributária**, dados públicos (Receita, vendas ao governo, economia do município), notas e contatos do CRM (ler e gravar) e **Traçar Rota** |
| **Oportunidade tributária** | Onde a empresa provavelmente pagou imposto a mais: tese principal, confiança, período nos 5 anos recuperáveis, evidências, como abordar e perguntas para a visita. Regras determinísticas, sem IA ([detalhes](#diagnóstico-tributário)) |
| **Cadastro de empresa** | 2 passos (CNPJ → responsável). Consulta a Receita (BrasilAPI), geocodifica, **só aceita a até 2 km da empresa**, põe na carteira como lead e leva o responsável ao CRM como contato |
| **Equipe e rastreamento** | Com o rastreamento ligado pelo admin **e autorizado por cada membro**, o app grava a posição a cada 5 minutos enquanto está aberto. O admin vê o **Mapa da Equipe** e o **histórico do dia** de cada membro (até 31 dias) |
| **Fallback de mapa** | Sem Google Maps (sem chave ou chave rejeitada), o mapa troca sozinho para o OpenStreetMap |

Autenticação por **e-mail/senha** e por **Google**, com o Firebase Auth. A lista completa de requisitos está em [`docs/REQUISITOS_FUNCIONAIS.md`](docs/REQUISITOS_FUNCIONAIS.md).

---

## Arquitetura geral

```mermaid
flowchart LR
    subgraph Cliente
        APP[App Flutter<br/>Web · Android · iOS]
    end

    FB[(Firebase<br/>Auth · Crashlytics · Analytics)]

    subgraph EC2["AWS EC2 · Docker Compose"]
        CADDY[Caddy<br/>TLS · proxy · site e APK]
        PGRST[PostgREST]
        API[Backend FastAPI]
        DB[(PostgreSQL 16<br/>+ PostGIS)]
    end

    CW[(CloudWatch Logs)]
    HUB[HubSpot<br/>CRM de cada organização]
    PUB[Fontes públicas<br/>BrasilAPI · Minha Receita · Compras.gov<br/>IBGE · Comex Stat]
    GOO[Google<br/>Geocoding · Places]
    MAPS[Google Maps / OpenStreetMap]

    APP -- login --> FB
    APP -- "/ (site) · /download/rumo.apk" --> CADDY
    APP -- "/rest/* (tabelas e RPCs)" --> CADDY
    APP -- "/backend/* (token, CRM, carteira,<br/>enriquecimento, diagnóstico)" --> CADDY
    APP -- tiles --> MAPS
    CADDY --> PGRST --> DB
    CADDY --> API
    API -- valida idToken --> FB
    API -- "token interno (papel crm_sync)" --> PGRST
    API -- "token da organização" --> HUB
    API --> PUB
    API --> GOO
    EC2 -. logs dos containers .-> CW
```

**Segurança:** o app nunca acessa o banco com credencial própria. Ele troca o `idToken` do Firebase por um **JWT interno** (`POST /backend/auth/exchange`), e o PostgREST usa esse JWT para aplicar **Row Level Security** no Postgres (`SET ROLE`). O isolamento entre organizações vale em três camadas (banco, backend e app); ver [Isolamento entre organizações](#isolamento-entre-organizações).

---

## Stack

| Camada | Tecnologia |
|---|---|
| UI | Flutter (Dart) + Cupertino Widgets |
| Arquitetura do app | MVVM, feature-first |
| Estado | Riverpod 2 (`Notifier`, `FutureProvider`, `StreamProvider`) |
| Autenticação | Firebase Auth (e-mail/senha e Google) + Crashlytics e Analytics |
| Mapa | Google Maps Flutter, com fallback para OpenStreetMap (`flutter_map`) |
| API de dados | PostgREST sobre PostgreSQL 16 + PostGIS 3.4 |
| Serviço auxiliar | Python 3.12 + FastAPI, `httpx`, `pyjwt`, `firebase-admin`, `cryptography`, `numpy` |
| Proxy | Caddy 2 (TLS automático via Let's Encrypt em produção) |
| CRM | HubSpot (API v3/v4), conectado por organização |
| Dados públicos | BrasilAPI / Minha Receita, Compras.gov.br (PNCP, SICAF), IBGE (SIDRA), Comex Stat, Google Places |
| Geocodificação | Google Geocoding API |
| Infra | AWS: EC2 `t3.micro`, EBS, S3, Secrets Manager, SSM, CloudWatch, CloudFormation |
| Qualidade | GitHub Actions + SonarCloud |

Os serviços de integração têm **nomes que não citam o fornecedor** (`CrmService`, `CrmConnector`, `CompanyLookupService`, `GeocodingService`): trocar de provedor só exige uma nova implementação, sem mudar o contrato com o app.

---

## Estrutura do repositório

```
rumo-app/
├── lib/                  # App Flutter (ver "Frontend")
├── test/                 # Testes do app (espelham lib/)
├── web/                  # index.html, manifest, env.js (chave do Maps no Web; não versionado)
├── android/ · ios/       # Projetos nativos
├── assets/               # Ícones e imagens
├── backend/
│   ├── app/              # FastAPI: main, config, schemas, services/, scripts/
│   └── tests/            # pytest + respx
├── db/
│   ├── schema/           # 001…021 *.sql — schema, RLS, funções, organizações, carteira, prioridade…
│   ├── tests/            # isolation_test.sql (isolamento entre organizações)
│   ├── ops/              # operações manuais: criar organização, associar base antiga
│   └── seed/             # seed_companies.py (empresas fictícias)
├── docs/                 # Requisitos, casos de uso e navegação (fonte da Wiki)
├── infra/
│   ├── aws/              # backend-stack.yaml, artifacts-stack.yaml (CloudFormation)
│   ├── scripts/          # run_app, deploy_frontend, enable_carteira_sync, isolate_organizations…
│   ├── Caddyfile.local · Caddyfile.production
│   └── .env.example      # variáveis do backend
├── docker-compose.yml           # só o Flutter Web (nginx), uso local
├── docker-compose.backend.yml   # db + postgrest + backend + caddy
├── docker-compose.prod.yml      # override de produção (portas, volumes, logs no CloudWatch)
├── Dockerfile · nginx.conf      # Flutter Web em nginx (local)
├── Makefile                     # atalhos (run, db-up, migrate, test-db, deploy…)
├── POLITICA_DE_PRIVACIDADE.md
└── .github/workflows/        # ci.yml (testes e análise) · deploy.yml (publicação manual)
```

---

## Frontend (Flutter)

### Estrutura de `lib/`

```
lib/
├── main.dart              # Firebase, roteamento por login e abas
├── firebase_options.dart  # gerado pelo `flutterfire configure`
├── core/
│   ├── app_config.dart    # variáveis de ambiente (--dart-define-from-file)
│   ├── format/            # formatação brasileira (datas, durações, distâncias, moeda)
│   └── services/          # ApiClient, analytics, ClientErrorReporter (Web), cache de fotos
└── features/
    ├── auth/              # login, cadastro, perfil, política de privacidade, erros do Firebase em pt-BR
    ├── groups/            # organizações: entrada (OrganizationGate), criar/entrar, gestão,
    │                      # Mapa da Equipe e histórico do membro
    ├── carteira/          # conexão com o CRM (assistente, status, progresso) e prioridade dos leads
    ├── map/               # Radar: mapa, filtros, pinos por prioridade, detalhes da empresa,
    │                      # explicação da prioridade, repository, rastreamento, fallback OSM
    ├── leads/             # busca e visão Prioridades
    ├── enrichment/        # dados públicos nos detalhes (Receita, governo, município, Google)
    ├── diagnosis/         # oportunidade tributária
    └── company/           # cadastro de empresa e ações no CRM (notas, contatos)
```

### MVVM com Riverpod

- **Model:** classes de dados (`Company`, `UserProfile`, `Group`, `GroupMember`, `CrmConnection`, `PriorityResult`, `TaxDiagnosis`…).
- **View:** páginas e modais em Cupertino (`*_page.dart`, `*_modal.dart`, `presentation/`).
- **ViewModel:** `Notifier`s e providers do Riverpod (`mapFiltersProvider`, `radarViewModelProvider`, `activeGroupProvider`, `priorityProvider`…). A View só observa providers e dispara ações.
- **Dados:** `services/` e `data/`. No Radar há **repository pattern**: `RadarPage → companiesProvider → ICompanyRepository → CompanyService → ApiClient`, o que permite testar com um repositório falso.

| Tipo de provider | Quando usar |
|---|---|
| `StreamProvider` | Streams contínuos (ex.: estado de autenticação) |
| `FutureProvider` | Assíncrono pontual (ex.: empresas, perfil, organizações, prioridade) |
| `NotifierProvider` | Estado mutável com ações (ex.: filtros, estado de UI) |
| `StateProvider` | Estado simples de UI (ex.: texto da busca) |
| `Provider` | Serviços e repositórios sem estado |
| `.family` | Providers parametrizados (ex.: notas do CRM, enriquecimento e diagnóstico por CNPJ) |

### Diagrama de providers (principais)

```mermaid
graph TD
    AUTH[authStateProvider<br/>StreamProvider]
    PROFILE[profileProvider]
    GROUPS[myGroupsProvider]
    ACTIVE[activeGroupProvider]
    HASCRM[activeGroupHasCrmProvider]
    CANREG[canRegisterCompanyProvider]

    LOC[locationProvider]
    FILTERS[mapFiltersProvider<br/>NotifierProvider]
    REPO[companyRepositoryProvider]
    COMPANIES[companiesProvider]
    TIERS[leadTiersProvider<br/>faixa por empresa]
    RADAR_VM[radarViewModelProvider]

    SEARCH_Q[leadsSearchQueryProvider]
    LEADS[leadsResultsProvider]
    PRIO[priorityProvider]
    CONN[crmConnectionProvider]

    ENRICH[enrichmentProvider.family]
    DIAG[taxDiagnosisProvider.family]
    TRACKING[trackingServiceProvider]

    AUTH --> PROFILE --> GROUPS --> ACTIVE
    ACTIVE --> HASCRM
    ACTIVE --> CANREG
    PROFILE --> CANREG
    ACTIVE --> CONN

    LOC --> COMPANIES
    FILTERS --> COMPANIES
    REPO --> COMPANIES
    ACTIVE --> COMPANIES
    COMPANIES --> RADAR_VM
    ACTIVE --> TIERS

    FILTERS --> LEADS
    SEARCH_Q --> LEADS
    ACTIVE --> LEADS
    ACTIVE --> PRIO

    ACTIVE --> ENRICH
    ACTIVE --> DIAG
    GROUPS --> SHOULD[shouldTrackProvider]
    CONSENT[myTrackingConsentsProvider] --> SHOULD
    SHOULD --> TRACKING
```

### Navegação

```mermaid
flowchart TD
    BOOT[main.dart] --> AUTH{Logado?}
    AUTH -->|não| LOGIN[LoginPage]
    AUTH -->|sim| GATE[OrganizationGate]
    LOGIN --> REGISTER[RegisterPage]
    LOGIN --> PRIVACY[Política de Privacidade]

    GATE --> HASCRM{Organização ativa<br/>com CRM?}
    HASCRM -->|não| LIM[Abas: Organização · Perfil]
    HASCRM -->|sim| FULL[Abas: Radar · Leads · Perfil · Organização]

    FULL --> RADAR[Radar] -->|marcador| DETAILS[Detalhes da empresa]
    RADAR -->|filtros| FILTERS[Filtros]
    RADAR -->|botão +| ADD[Cadastro de empresa]
    FULL --> LEADS[Leads: Buscar · Prioridades] --> DETAILS
    DETAILS --> ROUTE[Rota no app de mapas]
    DETAILS --> CRM[Nota / contato no CRM]

    LIM --> ORG[Organização]
    FULL --> ORG
    ORG -->|sem organização| ONB[Criar ou entrar com código]
    ONB -->|criou| WIZ[Conectar CRM]
    ORG -->|admin| WIZ
    ORG -->|admin, rastreamento ligado| TEAM[Mapa da Equipe] --> HIST[Histórico do dia]
    ORG -->|rastreamento ligado| CONSENT[Autorização do rastreamento]
```

O mapa completo de telas, com o que cada aba mostra e a ordem das seções dos detalhes, está em [`docs/NAVEGACAO.md`](docs/NAVEGACAO.md).

### Fluxo de dados do Radar

```
GPS (geolocator, com fallback)
 └─→ locationProvider
      └─→ companiesProvider ←── mapFiltersProvider (raio, tipo, UF, cidade, CNAE) + organização ativa
           └─→ CompanyRepository (ICompanyRepository)
                └─→ CompanyService
                     └─→ ApiClient.rpc('search_companies', group_id) ─→ Caddy ─→ PostgREST ─→ PostGIS
                          └─→ List<Company>
                               └─→ RadarPage (pinos por faixa de prioridade + lista das mais próximas)
```

- Sem organização ativa, as buscas nem chamam o servidor.
- Se o GPS está desligado, a permissão é negada ou o pedido demora mais de 15 s, o app usa uma **posição padrão** (Jaraguá do Sul/SC).
- A cor dos pinos vem de `leadTiersProvider`, que lê a prioridade da carteira inteira em modo compacto (`GET /carteira/prioridade?compacto=true`). Cliente usa o símbolo da marca; lead sem nota é "frio".
- Trocar a UF limpa a cidade.

### Autenticação no app

1. `LoginPage` autentica no **Firebase** (e-mail/senha ou Google).
   - **Web:** `signInWithPopup` (o `google_sign_in` no Web não devolve `idToken`).
   - **Android/iOS:** `google_sign_in` + `signInWithCredential`.
2. `ensure_profile` (RPC) cria o perfil do usuário no banco se ele não existir.
3. `ApiClient` troca o `idToken` pelo JWT interno (`/backend/auth/exchange`), **guarda até expirar** e limpa no logout.
4. Todas as chamadas seguintes (`/rest/*`, `/backend/*`) levam esse JWT.

### Organização e CRM no app

- `OrganizationGate` espera a lista de organizações. Depois de **criar** uma, abre o assistente de conexão do CRM.
- `MainNavigation` só monta Radar e Leads quando `activeGroupHasCrmProvider` é verdadeiro.
- Na aba **Organização**, o admin vê no topo a integração com o CRM (conectar, sincronizar agora, desconectar mantendo ou apagando a carteira). Membro comum vê "Aguardando o CRM".
- Enquanto a carga inicial roda, `crmConnectionProvider` e `priorityProvider` se reconsultam a cada 5 s para mostrar o progresso.

### Permissões de cadastro

Só cadastra quem é membro da organização ativa, com a organização **com CRM conectado**, **e** é admin dela ou tem `UserProfile.canAddCompany`. `canAddCompany` é `true` quando:
- `departamento` ∈ {Pré-vendas, Gestão, Administração Interna}, **ou**
- `nivelAcesso == 'admin'`.

O banco confere tudo de novo em `register_company`; no app, `canRegisterCompanyProvider` só esconde o botão.

### Cadastro de empresa (2 passos)

1. **CNPJ:** consulta o backend (`/backend/company-lookup`, BrasilAPI), confere se o CNPJ já está na carteira (`portfolio_has_cnpj`), geocodifica o endereço e **bloqueia se o usuário está a mais de 2 km**.
2. **Responsável:** nome, telefone e e-mail (obrigatórios), pré-preenchidos com o 1º sócio e o contato da Receita.

Ao salvar, `register_company` cria a empresa no catálogo (sem sobrescrever uma que já exista) e a põe na carteira como `lead`/`manual`; o responsável vira contato no CRM da organização (`/crm` `addContact`, que cria a empresa no CRM se preciso). A resposta nunca revela se a empresa já existia em outra organização.

### Equipe e rastreamento

- O **admin** liga o rastreamento da organização, mas **nada é coletado sem o aceite de cada membro** (LGPD). O `TrackingGate`, que envolve o app logado, abre a `TrackingConsentPage` para quem ainda não decidiu; a aba Organização tem a seção **Minha localização**, onde se vê a situação, autoriza ou retira a autorização. Cada decisão vira uma linha em `tracking_consentimentos` com data e versão do texto (`kTrackingTermsVersion`: suba o número se mudar o que é coletado ou quem vê).
- Com aceite, `TrackingService` grava a posição a cada **5 minutos** enquanto o app está aberto (`tracking_equipe` = posição atual com a foto da conta Google, `tracking_history` = histórico) e para ao sair da conta. Falhas de GPS ou rede são silenciosas.
- O **banco** repete a regra (`021`): sem aceite recusa a gravação; o admin só lê o que foi coletado depois do aceite dado à organização dele; a hora do ponto é carimbada pelo servidor.
- Só o **admin de uma organização com rastreamento ligado** vê a posição dos membros, no **Mapa da Equipe** (foto ou iniciais), com a lista dos membros embaixo do mapa. Tocar num membro (no mapa ou na lista) abre o **histórico do dia** (`list_group_tracking_history`, até 31 dias): linha do tempo dos lugares, por quanto tempo e quanto andou, e o trajeto no mapa. A regra vale no banco.
- Não há localização em segundo plano: nem `ACCESS_BACKGROUND_LOCATION` no Android, nem `NSLocationAlways*` no iOS.

### Fallback de mapa

`useGoogleMapsProvider` decide entre Google Maps e OpenStreetMap (`OsmMap`, em `flutter_map`) no Radar e no Mapa da Equipe:

- **Android/iOS:** OSM quando `GOOGLE_API_KEY` está vazia. O plugin nativo não avisa quando a chave é rejeitada, então só a ausência é detectada.
- **Web:** OSM quando `web/env.js` não tem chave, quando o script do Google não carrega, ou quando o Google chama `gm_authFailure` (chave inválida, cota, domínio não autorizado). O `web/index.html` marca `window.__gmapsFailed` e dispara `gmaps-auth-failure`; a troca acontece mesmo com o mapa já na tela.

No Web o Google Maps é um elemento HTML que recebe roda e toques mesmo com um widget por cima: os modais do Radar põem um `PointerInterceptor` na tela toda. No OSM não há camada híbrida e os tiles vêm de `tile.openstreetmap.org` (política de uso justo; com tráfego alto, troque o servidor em `OsmMap`). Nos testes, `FixedMapBackend` fixa o backend do mapa.

---

## Backend

### Serviços (`docker-compose.backend.yml`)

| Serviço | Função |
|---|---|
| `db` | PostgreSQL 16 + PostGIS. O schema é aplicado a partir de `db/schema/*.sql` só na **primeira** subida (banco vazio) |
| `postgrest` | Expõe o schema como API REST: tabelas em `/rest/<tabela>`, funções em `/rest/rpc/<função>` |
| `backend` | FastAPI: troca de token, CRM, carteira, prioridade, enriquecimento, diagnóstico e os jobs de sincronização |
| `caddy` | Proxy único. Local: `http://localhost:8080`. Produção: HTTPS, e também serve o site e o APK |

### Autenticação e autorização

1. O app envia o `idToken` do Firebase para `POST /backend/auth/exchange`.
2. O backend valida o token com o Firebase Admin SDK e emite um **JWT interno** (HS256, `sub` = UID do Firebase, `role` = `web_user`, expira em 1 h por padrão).
3. O PostgREST valida esse JWT com o mesmo segredo (`INTERNAL_JWT_SECRET`) e faz `SET ROLE`. O Postgres aplica a RLS usando `auth_uid()` (o claim `sub`).
4. Nas rotas do backend, `AccessService` confere se o usuário é membro da organização, se ela tem CRM (`require_crm`, senão 403) e, quando há CNPJ, se ele está na carteira dela.

### Endpoints do FastAPI (`/backend/*` pelo Caddy)

| Método e rota | Quem | Função |
|---|---|---|
| `GET /health` | público | Verificação de saúde |
| `POST /auth/exchange` | público | Troca o `idToken` pelo JWT interno (401 se inválido) |
| `POST /client-errors` | login opcional | Erros do Flutter Web, gravados como uma linha JSON no log (`client_error {...}`). Até 20 por minuto por usuário/IP (429 depois) |
| `POST /company-lookup` | membro de organização com CRM | Dados cadastrais por CNPJ via BrasilAPI (404 se não existe, 502 se o provedor falha) |
| `POST /crm` | membro, CNPJ na carteira | `getNotesWithOwners`, `getContacts`, `addContact`, `addNote` no CRM da organização. As duas de escrita criam a empresa no CRM se ela não estiver lá. Token sem escopo vira 403 com explicação |
| `GET /enriquecimento/{fonte}?group_id=&cnpj=` | membro, CNPJ na carteira | Dados públicos de uma fonte (`receita`, `compras`, `comex`, `municipio`, `google`). Ver [Enriquecimento](#enriquecimento-dos-detalhes) |
| `GET /diagnostico/tributario?group_id=&cnpj=` | membro, CNPJ na carteira | Oportunidade de recuperação tributária. Ver [Diagnóstico](#diagnóstico-tributário) |
| `GET /carteira/prioridade?group_id=&limit=` | membro | Leads por prioridade, já calculados. `compacto=true` devolve só id/posição/nota (até 5.000) |
| `GET /carteira/prioridade/empresa?group_id=&company_id=` | membro | Explica a prioridade de um lead: todos os fatores e as características sem dado |
| `POST /carteira/conexao/validar` | admin | Confere o token no CRM e lista as propriedades de empresa. Não grava nada |
| `POST /carteira/conexao/previa` | admin | Conta quantas empresas seriam importadas, por status (até 5.000). Não grava nada |
| `PUT /carteira/conexao` | admin | Grava a conexão (token cifrado) e dispara a carga inicial (202). Reconectar relê tudo |
| `POST /carteira/conexao/sincronizar?group_id=` | admin | "Sincronizar agora" (202; 409 se já houver uma em andamento) |
| `DELETE /carteira/conexao?group_id=&apagar_carteira=` | admin | Desconecta; com `apagar_carteira=true` remove também as empresas vindas do CRM e a prioridade |

Sem `CRM_TOKEN_ENCRYPTION_KEY`, as rotas de conexão respondem 503. O handler de 422 omite o campo `input` do erro, que traria o token no corpo.

### Conexão e sincronização por organização

Cada organização conecta o próprio CRM (`carteira_connection_service.py`). O token é cifrado com Fernet (`CRM_TOKEN_ENCRYPTION_KEY`) e guardado em `crm_conexoes`, junto com o mapeamento (qual propriedade é o CNPJ e que estágios significam cliente ou perdido; o resto é lead).

A cada `CRM_SYNC_INTERVAL_SECONDS` (600), `carteira_sync_service.py` percorre as conexões `ativa`, em sequência:

- Lê do CRM só o que **mudou** desde a marca d'água (`crm_conexoes.ultima_modificacao_crm`, por data de modificação, com janela de sobreposição). Pega empresa nova e mudança de estágio. A marca é gravada por página, então uma carga interrompida retoma dali.
- Só lê dados de **empresa**. Notas e contatos são lidos e gravados sob demanda, pela rota `/crm`, com o mesmo token.
- `companies` é um catálogo global de dados públicos: CNPJ já trazido por outra organização não é consultado de novo na BrasilAPI nem no Google. O status vai para `carteira_empresas`.
- Falhas por empresa vão para `carteira_pendencias` (backoff, no máximo 5 tentativas).
- Sem novidade, só atualiza `ultima_sincronizacao`. A carga inicial grava o progresso a cada 5 empresas em `sincronizacoes`.
- `CrmConnector` (`crm_connector.py`) é a interface por CRM (`validate`, `list_properties`, `fetch_changes`); `HubSpotConnector` é a primeira implementação.
- Liga com `CRM_CONNECTIONS_SYNC_ENABLED=true` (exige `CRM_TOKEN_ENCRYPTION_KEY` e `GEOCODING_API_KEY`). **Perder ou trocar a chave de cifra obriga todas as organizações a reconectar.**

O acesso ao banco é pelo PostgREST (`PostgrestClient`), com token interno do papel `crm_sync` (privilégio mínimo). O backend não tem driver de Postgres.

> **Sync legado de conta única** (`crm_sync_service.py`, `CRM_SYNC_ENABLED`): importava empresas de um único HubSpot, sem organização. Continua no código, mas **fica desligado** desde o isolamento entre organizações.

### Prioridade dos leads

`priority_service.py` calcula a prioridade **ao fim de cada sincronização que mudou a carteira** (ou quando ainda não há resultado) e grava em `prioridade_modelos` (estratégia e modelo) e `carteira_prioridade` (um lead por linha, ordenado, com nota e motivos). As rotas só leem essas tabelas.

| Estratégia | Quando | Como |
|---|---|---|
| **Interação** | menos de 10 clientes (`MIN_CLIENTS`) | Mais interações no CRM primeiro; empate pelo registro mais antigo (`crm_criado_em`, `num_interacoes`) |
| **Perfil** | 10 clientes ou mais | Lookalike por razão de chances (naive Bayes), comparando os clientes com a carteira da própria organização |

- **Isolamento:** a prioridade de uma organização nunca usa dado de outra; o perfil compara com a carteira dela (clientes, leads e perdidos), nunca com o catálogo global. Modelo gravado com versão antiga é descartado e recalculado no ciclo seguinte.
- A regressão logística (`logistic_score.py`, numpy + L-BFGS próprio) existe e é avaliável (`model_comparison.py`), mas **ainda não está no seletor**: o limiar de troca deve sair da curva de aprendizado com a carteira real.

### Enriquecimento dos detalhes

`backend/app/services/enrichment/`, rota `GET /enriquecimento/{fonte}`. Uma fonte por chamada, para o app carregar cada bloco no seu tempo. Fonte fora do ar não é erro HTTP: volta `status: indisponivel`, ou o último dado guardado com `desatualizado: true`. O cache fica em `enriquecimento_cache`.

| Fonte | De onde | O que traz | Cache |
|---|---|---|---|
| `receita` | BrasilAPI, com Minha Receita de reserva | Situação, abertura, porte, capital, Simples/MEI, histórico de regime, CNAEs, sócios | 7 dias |
| `compras` | Compras.gov.br (SICAF e PNCP) | Itens ganhos em licitações nos últimos 12 meses e nos 12 anteriores; as 5 maiores com órgão, objeto e modalidade | 1 dia |
| `comex` | Comex Stat (MDIC) | Exportação e importação do **município** no último ano fechado (não há dado por CNPJ em API pública) | 30 dias |
| `municipio` | IBGE (SIDRA) | População, PIB e PIB per capita | 30 dias |
| `google` | Google Places (API New) | Foto de capa, nota, avaliações, telefone, site, horários e "aberto agora" (horário de Brasília) | só o `place_id` (12 meses) |

**Google Places é pago por consulta** e é chamado a cada abertura dos detalhes. Pelos termos do Google Maps, só o `place_id` fica guardado; nota, horários e foto são buscados a cada pedido. "Não encontrado" fica guardado 7 dias. `ENRICHMENT_GOOGLE_PLACES_ENABLED=false` desliga a fonte.

### Diagnóstico tributário

`backend/app/services/tax_diagnosis/` aponta, para cada empresa da carteira, **onde ela provavelmente pagou imposto a mais**. É uma hipótese para o comercial levar à visita, não um parecer. Lê as fontes `receita` e `compras` do enriquecimento (do cache) e o **catálogo de teses do banco**, e não grava nada.

| Arquivo | Papel |
|---|---|
| `signals.py` | Funções puras: dos dados da Receita (regime por ano, Simples/MEI, CNAEs, porte, situação) e das compras públicas aos sinais. Janela de **5 anos** (prescrição, CTN art. 168) |
| `catalog.py` | Lê o catálogo de teses do banco (`CatalogRepository`, em memória por 5 minutos; se o banco cair, segue com a última cópia). Só teses com `ativa = true` |
| `rules.py` | Só as **condições**, uma por tese (ligadas pelo `id`). Cada regra vira um achado com confiança e pontuação (confiança + anos na janela + reforço por mudança de regime). O de maior pontuação é a tese principal |
| `service.py` | Confere o acesso uma vez e lê receita e compras com `EnrichmentService.fetch_cached` |

**O conteúdo das teses fica no banco** (`020_teses_tributarias.sql`): `teses_tributarias` (textos, base legal, `em_discussao`, `ativa`), `teses_tributarias_perguntas` (perguntas da visita, em ordem) e `teses_tributarias_cnaes` (CNAEs que disparam a tese, com `parcial`). Mudar a redação, desligar uma tese ou incluir um CNAE é um `UPDATE`/`INSERT`, sem deploy, e vale em até 5 minutos. Uma tese **nova** precisa também da condição em `rules.py`. A resposta traz em `versao` o maior `atualizado_em` das três tabelas.

| Tese | Quando aparece | Confiança |
|---|---|---|
| PIS/COFINS monofásico pago de novo no Simples | Simples + CNAE de revenda de monofásico (farmácia, cosméticos, autopeças, pneus, bebidas, combustíveis); supermercado conta como parcial | Alta (CNAE principal) / média |
| ICMS-ST pago de novo no DAS | Simples + comércio de mercadoria típica de ST (material de construção, autopeças, bebidas, eletro…) | Média |
| ICMS na base do PIS/COFINS (STF Tema 69) | Lucro Presumido/Real na janela + comércio ou indústria | Média |
| Créditos de PIS/COFINS sobre insumos (STJ REsp 1.221.170) | Lucro Real + indústria, transporte ou agro | Média |
| Retenções em vendas ao governo não compensadas | Fora do Simples + vendas a órgãos públicos nos últimos 24 meses | Média (≥ R$ 500 mil) / baixa |
| ISS na base do PIS/COFINS (STF Tema 118) | Presumido/Real + serviço. Em discussão: só é a principal se não houver outra | Baixa |
| INSS patronal sobre verbas indenizatórias | Fora do Simples + porte "Demais" | Baixa |

Bloqueios: empresa não **ativa** ou **MEI** não recebe tese. Imune ou isenta de IRPJ perde as teses de PIS/COFINS e IRPJ. Sem dado da Receita, não há diagnóstico. Se faltar só compras públicas, a tese de retenções não é avaliada e o card avisa. Sem PGFN e sem LLM nesta versão.

### Estrutura do código (`backend/app/`)

```
main.py                      # rotas, handlers de erro e lifespan (liga os jobs de sincronização)
config.py                    # Settings (pydantic-settings, lê o ambiente)
schemas.py · errors.py       # modelos de entrada e exceções de domínio
firebase_auth.py             # valida o idToken (Admin SDK)
internal_token.py            # emite o JWT interno
services/
  auth_service.py · access_service.py           # troca de token · quem pode o quê
  company_lookup_service.py · geocoding_service.py
  crm_service.py · organization_crm.py · hubspot_http.py   # notas e contatos no CRM da organização
  crm_connector.py · token_cipher.py            # interface por CRM · cifra do token
  carteira_connection_service.py · carteira_sync_service.py
  priority_service.py · priority_score.py · cold_start_priority.py
  logistic_score.py · model_comparison.py       # regressão logística (avaliação, fora do seletor)
  enrichment/                                   # receita, compras, regional (comex, município), google_places
  tax_diagnosis/                                # signals, catalog, rules, service
  client_error_service.py                       # erros do Flutter Web
  postgrest_client.py                           # acesso ao banco via PostgREST (papel crm_sync)
  crm_sync_service.py                           # sync legado de conta única (desligado)
scripts/crm_backfill.py
```

---

## Banco de dados

PostgreSQL + PostGIS, exposto pelo PostgREST. O schema fica em `db/schema/*.sql`, em arquivos numerados e idempotentes.

| Arquivo | Conteúdo |
|---|---|
| `001_init.sql` · `002_geo.sql` | Empresas, perfis e rastreamento; coluna `geom` (gerada) com índice GiST |
| `003_roles_rls.sql` | Papéis, `auth_uid()`, `can_add_company()` e policies |
| `004_functions.sql` · `005_profile_functions.sql` | `search_companies`, `get_filter_options`, `ensure_profile` |
| `006_rename_crm_sync_column.sql` | `hubspot_contact_id` → `crm_object_id` |
| `007_groups.sql` | Organizações (`groups`), membros, convite e rastreamento por organização |
| `008_crm_sync.sql` | Papel `crm_sync`, marca d'água e fila do sync legado |
| `009_carteira.sql` … `011_carteira_pendencias.sql` | Carteira por organização, conexão com o CRM, log de sincronizações, busca pela carteira, fila de pendências |
| `012_crm_sync_group_members.sql` · `013_carteira_interacao.sql` | `crm_sync` lê membros; dados de interação do CRM na carteira |
| `014_carteira_prioridade.sql` | Resultado da prioridade |
| `015_isolamento_organizacao.sql` | Empresas visíveis só pela carteira; `register_company`, `portfolio_has_cnpj` |
| `016_tracking_history.sql` | Histórico de deslocamento para o admin; foto no rastreamento |
| `017_progresso_sincronizacao.sql` | Progresso da carga inicial |
| `018_enriquecimento_cache.sql` | Cache das fontes públicas |
| `019_organizacao_exige_crm.sql` | Busca e cadastro exigem organização com CRM (`group_has_crm`) |
| `020_teses_tributarias.sql` | Catálogo do diagnóstico tributário |
| `021_consentimento_rastreamento.sql` | Aceite do membro para o rastreamento; gravação e leitura só com aceite |

> **Atenção:** o Postgres só aplica esses arquivos sozinho em **banco vazio**. Num banco existente (produção), um arquivo novo precisa ser aplicado à mão. Migração com tabela ou coluna nova deve terminar com `NOTIFY pgrst, 'reload schema';`, senão o PostgREST só enxerga a mudança depois de reiniciar.

### Isolamento entre organizações

A carteira é da organização. Quem não é membro de nenhuma organização com CRM não vê nada. A regra vale em três camadas, e a que vale de fato é a do servidor:

1. **Banco:** `companies`, `company_financial_profile`, `company_contacts` e `company_crm_sync` só são legíveis se `company_in_my_orgs(company_id)`. `web_user` não escreve nelas: a escrita é só pelas RPCs e pelo papel `crm_sync`. `search_companies` e `register_company` recusam organização sem CRM.
2. **Backend:** `AccessService` exige membro, organização com CRM e CNPJ na carteira. Notas e contatos vêm do CRM que a organização conectou (`OrganizationCrm`, pelo `crm_object_id` da carteira, sem buscar por CNPJ).
3. **App:** sem organização com CRM, Radar e Leads não aparecem e as buscas não chamam o servidor.

**Testes:** `make test-db` roda `db/tests/isolation_test.sql` num Postgres descartável, com vários usuários e organizações. **Mexeu em RLS, numa RPC de busca ou nas rotas do backend? Rode `make test-db`.**

### Modelo de dados

```mermaid
erDiagram
    companies ||--o| company_financial_profile : "1:1"
    companies ||--o{ company_contacts : "1:N"
    companies ||--o| company_crm_sync : "1:1"
    groups ||--o{ group_members : "membros"
    profiles ||--o{ group_members : "participa"
    groups ||--o{ carteira_empresas : "carteira"
    companies ||--o{ carteira_empresas : "em carteiras"
    groups ||--o| crm_conexoes : "CRM"
    groups ||--o{ sincronizacoes : "log"
    groups ||--o| prioridade_modelos : "modelo"
    groups ||--o{ carteira_prioridade : "ranking"
    companies ||--o{ carteira_prioridade : "nota"
    profiles ||--o| tracking_equipe : "posição atual"
    profiles ||--o{ tracking_history : "histórico"
    teses_tributarias ||--o{ teses_tributarias_perguntas : "perguntas"
    teses_tributarias ||--o{ teses_tributarias_cnaes : "CNAEs"

    companies {
        uuid id PK
        text cnpj UK
        text razao_social
        text nome_fantasia
        text cnae_principal
        float latitude
        float longitude
        geography geom "gerada, GiST"
    }
    carteira_empresas {
        uuid group_id PK
        uuid company_id PK
        text status "cliente, lead, perdido"
        text origem "crm, manual"
        text crm_object_id
    }
    crm_conexoes {
        uuid id PK
        uuid group_id UK
        text provedor "hubspot"
        text token_cifrado
        jsonb mapeamento
        text situacao
        timestamptz ultima_modificacao_crm
    }
    carteira_prioridade {
        uuid group_id PK
        uuid company_id PK
        int posicao
        int nota "0 a 100"
        jsonb motivos
    }
    groups {
        uuid id PK
        text name
        text invite_hash UK
        bool tracking_enabled
    }
    group_members {
        uuid group_id PK
        text user_id PK
        text role "admin ou member"
    }
    profiles {
        text id PK "UID do Firebase"
        text nome
        text departamento
        text nivel_acesso
    }
```

### Tabelas

| Tabela | Uso |
|---|---|
| `companies` | Catálogo global de dados públicos (CNPJ único, endereço, CNAE, porte, situação, geolocalização com `geom` e índice GiST). **O acesso é sempre pela carteira de uma organização** |
| `company_financial_profile` · `company_contacts` · `company_crm_sync` | Crédito e score (1:1), contatos secundários (1:N) e vínculo com o CRM; mesma regra de visibilidade |
| `profiles` | Perfil do usuário: `id` = UID do Firebase, `nome`, `departamento`, `nivel_acesso` (`user`, `admin`, `guest`) |
| `groups` · `group_members` | Organizações e membros (`admin`/`member`). `invite_hash` não é legível pelo cliente; escrita só por RPC |
| `carteira_empresas` | Empresa na carteira de uma organização, com `status` e `origem`. **É o que dá visibilidade**: empresa sem linha aqui é invisível para todos |
| `crm_conexoes` | Conexão com o CRM: token cifrado (coluna nunca legível pelo `web_user`) e mapeamento. Leia sempre com `select` explícito: o GRANT por coluna faz o PostgREST negar `select=*` |
| `sincronizacoes` | Log de cada carga e sincronização, com progresso da carga inicial |
| `carteira_pendencias` | Fila de retentativas da sincronização por conexão |
| `prioridade_modelos` · `carteira_prioridade` | Modelo e ranking de prioridade por organização (só `crm_sync`) |
| `enriquecimento_cache` | Cache das fontes públicas: `(fonte, chave)` → `dados`. Chave = CNPJ ou código IBGE do município (só `crm_sync`) |
| `teses_tributarias` (+ `_perguntas`, `_cnaes`) | Catálogo do diagnóstico tributário (só `crm_sync`) |
| `tracking_equipe` · `tracking_history` | Posição atual (com `foto_url`) e histórico de cada usuário |
| `tracking_consentimentos` | Decisões de cada membro sobre o rastreamento, por organização (só acrescenta; vale a mais recente) |
| `crm_sync_state` · `crm_sync_pending` | Controle do sync legado (desligado) |

### Papéis e segurança (RLS)

| Papel | Quem usa | Observação |
|---|---|---|
| `authenticator` | Conexão do PostgREST | Só troca de papel |
| `web_anon` | Requisição sem token | Sem acesso a dados |
| `web_user` | Usuário autenticado (JWT interno) | Sujeito às policies abaixo |
| `crm_sync` | Backend (jobs e rotas) | Privilégio mínimo, mas enxerga todas as organizações para sincronizar |

| Tabela | Leitura (`web_user`) | Escrita (`web_user`) |
|---|---|---|
| `profiles` | Só a própria linha | Só a própria linha |
| `companies` e satélites | Empresas da carteira das suas organizações | Nenhuma direta (só `register_company`) |
| `carteira_empresas`, `crm_conexoes` (sem o token), `sincronizacoes` | Organizações de que é membro | Nenhuma |
| `groups`, `group_members` | Só organizações de que é membro | Nenhuma direta (RPCs `SECURITY DEFINER`) |
| `tracking_equipe`, `tracking_history` | A própria linha, ou — para admin — membros de uma organização em comum **com rastreamento ligado**, só o que veio **depois do aceite** | Só a própria linha, e só com aceite |
| `tracking_consentimentos` | Só as próprias decisões | Nenhuma direta (só `set_tracking_consent`) |
| Prioridade, cache, teses, controle do sync | Nenhuma | Nenhuma |

### Funções (RPCs)

| Função | O que faz |
|---|---|
| `search_companies(lat, lon, radius_km, query, segment, state, city, cnae, is_client, limit, group_id)` | **Uma busca** que unifica raio (`ST_DWithin`), texto (razão social, fantasia ou CNPJ) e filtros, só na carteira da organização `group_id` (obrigatório; exige ser membro e a organização ter CRM). `cliente` e `status_carteira` vêm da carteira. O parâmetro `product` existe, mas o app não usa mais |
| `get_filter_options()` | UFs, cidades por UF, CNAEs e segmentos das empresas que o usuário pode ver |
| `register_company(group_id, data)` | Cadastro manual: cria a empresa no catálogo (sem sobrescrever) e a põe na carteira como `lead`/`manual`. Devolve `{company_id, already_in_portfolio}` |
| `portfolio_has_cnpj(group_id, cnpj)` | O CNPJ está na carteira **dessa** organização? |
| `ensure_profile(nome, departamento)` | Cria ou devolve o perfil do usuário |
| `create_group` · `join_group_by_hash` | Cria a organização (vira admin) · entra pelo código (vira membro) |
| `get_group_invite` · `regenerate_group_invite` | Só admin: lê / gera um novo código |
| `set_member_role` | Muda o papel; impede deixar a organização sem admin |
| `set_group_tracking` | Liga ou desliga o rastreamento |
| `set_tracking_consent` | Registra o aceite, a recusa ou a retirada do próprio usuário numa organização |
| `list_group_members` | Membros com nome e e-mail |
| `list_group_tracking` · `list_group_tracking_history` | Posições da equipe · trajeto de um membro (só admin, com rastreamento ligado, máx. 31 dias) |
| `auth_uid`, `can_add_company`, `is_group_member`, `is_group_admin`, `can_view_tracking`, `company_in_my_orgs`, `group_has_crm` | Auxiliares das policies |

### Dados de teste e operações

- `make data [COUNT=40]` popula o banco local com empresas fictícias num raio de 10 km de Jaraguá do Sul/SC (`db/seed/seed_companies.py`).
- `db/ops/create_organization.sql` cria uma organização e a entrega a um admin já cadastrado.
- `db/ops/assign_legacy_companies.sql` associa a uma organização a base antiga sem dono (importada antes das organizações), que fica invisível até isso.

---

## Variáveis de ambiente e segredos

Nenhum destes arquivos é versionado (o repositório é público).

### App Flutter — `.env` (raiz)

Injetado no build por `--dart-define-from-file=.env` e lido por `AppConfig` (`lib/core/app_config.dart`).

| Variável | Uso |
|---|---|
| `API_BASE_URL` | URL base do backend (Caddy). **Deixe fora do `.env` para rodar local**: `make run` passa o IP atual da máquina; sem ela, o Web usa `http://<host da página>:8080` e o resto `http://localhost:8080`. Defina só para apontar para outro backend |
| `SERVER_WEB_CLIENT_ID` | OAuth Google (client Web / servidor) |
| `CLIENT_ID` | OAuth Google (client iOS) |
| `GOOGLE_API_KEY` | Google Maps + Geocoding. Vazia ⇒ fallback para OSM |

### Chaves nativas e do Web (fora do `.env`, porque o código nativo não lê `--dart-define`)

| Arquivo | Variável | Uso |
|---|---|---|
| `web/env.js` (de `web/env.js.example`) | `window.GOOGLE_MAPS_API_KEY` | Maps no Web. Vazia ⇒ OSM |
| `android/secrets.properties` (de `…/secrets.properties.example`) | `GOOGLE_MAPS_API_KEY` | Manifesto Android. Sem ela, o mapa do APK fica em branco |
| `ios/Flutter/Secrets.xcconfig` (de `…/Secrets.xcconfig.example`) | `GOOGLE_MAPS_API_KEY` | `Info.plist` do iOS |
| `android/key.properties` + keystore | `storePassword`, `keyPassword`, `keyAlias`, `storeFile` | Assinatura do APK de release |

### Backend — `infra/.env` (de `infra/.env.example`)

| Variável | Uso |
|---|---|
| `POSTGRES_PASSWORD`, `AUTHENTICATOR_PASSWORD` | Senhas do banco (sem padrão: o compose falha se faltarem) |
| `INTERNAL_JWT_SECRET` | Segredo do JWT interno, **mínimo 32 bytes** (`openssl rand -hex 32`). Compartilhado com o PostgREST |
| `FIREBASE_PROJECT_ID` + `infra/firebase-service-account.json` | Projeto Firebase e service account (arquivo) |
| `CRM_CONNECTIONS_SYNC_ENABLED` | Liga a sincronização por organização (padrão `false`) |
| `CRM_TOKEN_ENCRYPTION_KEY` | Chave Fernet que cifra os tokens de CRM. **Gere uma vez e faça backup**: perdê-la obriga todas as organizações a reconectar |
| `GEOCODING_API_KEY` | Chave de **servidor** do Google (Geocoding e Places), restrita por IP e API, não por referrer |
| `CRM_SYNC_INTERVAL_SECONDS` | Intervalo dos jobs (padrão `600`) |
| `ENRICHMENT_GOOGLE_PLACES_ENABLED` | Liga a fonte `google` do enriquecimento (padrão `true`) |
| `CRM_SYNC_ENABLED`, `CRM_TOKEN`, `CRM_CNPJ_PROPERTY_NAME` | Só do sync legado de conta única. Deixe `CRM_SYNC_ENABLED=false` |

Opções avançadas, com padrão em `config.py`: `CRM_SYNC_OVERLAP_MINUTES` (30), `CRM_SYNC_BATCH_SIZE` (100), `POSTGREST_URL`, `INTERNAL_JWT_TTL_SECONDS` (3600) e `FIREBASE_SERVICE_ACCOUNT_PATH`.

---

## Como executar

### Pré-requisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) **3.41.3** (a mesma versão do CI)
- [Docker](https://www.docker.com/) + Docker Compose (backend local)
- Projeto Firebase (Auth, Crashlytics, Analytics) e chaves do Google Maps/Geocoding
- Para usar o app de verdade: um token de app privado do **HubSpot** com escopos de empresas, contatos e notas (a organização conecta pelo app)
- **iOS:** Mac com Xcode, de preferência com um **iPhone físico** (o simulador não reproduz bem o GPS e as permissões)
- **Android:** Android Studio (SDK) e um emulador ou dispositivo com depuração USB

### 1. Backend local

```bash
cp infra/.env.example infra/.env   # preencha os segredos antes de tudo
make db-up                          # db + postgrest + backend + caddy em http://localhost:8080
make data                           # opcional: empresas fictícias
```

O schema é aplicado na primeira subida. Para recomeçar do zero: `make db-reset`.

### 2. Configurar o app

Crie o `.env` da raiz (ver [Variáveis de ambiente](#variáveis-de-ambiente-e-segredos)) e as chaves nativas da plataforma que for usar.

### 3. Rodar

```bash
make run DEVICE=chrome   # Web
make run DEVICE=<id>     # Android / iOS (`flutter devices` lista os ids)
make run                 # o Flutter pergunta o dispositivo
```

O `make run` (`infra/scripts/run_app.sh`) abre o Docker se estiver parado, sobe o backend e passa `API_BASE_URL` com o **IP atual da máquina**, então funciona em celular físico e emulador mesmo depois de trocar de rede. Argumentos extras do Flutter vão em `FLUTTER_ARGS="..."`.

Sem o `make`: `flutter run -d chrome --dart-define-from-file=.env` funciona no Web; no celular, acrescente `--dart-define=API_BASE_URL=http://<IP da máquina>:8080`.

Depois de entrar, crie uma organização na aba **Organização** e conecte o CRM; só então Radar e Leads aparecem.

**iOS** — passo extra, porque o código nativo não lê `--dart-define`:
1. Copie `ios/Flutter/Secrets.xcconfig.example` para `ios/Flutter/Secrets.xcconfig`.
2. Preencha `GOOGLE_MAPS_API_KEY` com o mesmo valor do `GOOGLE_API_KEY`.
3. `cd ios && pod install` antes do primeiro build.

### Apontando para o backend da AWS

Use `--dart-define=API_BASE_URL=https://rumo-app.duckdns.org` depois do `--dart-define-from-file`. Como o backend de produção não libera CORS para `localhost`, no Web rode um Chrome sem web security:

```bash
flutter run -d chrome --web-browser-flag "--disable-web-security" \
  --dart-define-from-file=.env --dart-define=API_BASE_URL=https://rumo-app.duckdns.org
```

### Gerar o APK

```bash
flutter build apk --debug   --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env   # exige android/key.properties + keystore
```

Saída em `build/app/outputs/flutter-apk/`.

### Flutter Web em Docker (local)

```bash
docker-compose up --build     # compila o Flutter Web com o .env e serve com nginx
```

Em produção o site é servido pelo Caddy, não por esse nginx.

---

## Testes e qualidade

| Onde | Como rodar | O que cobre |
|---|---|---|
| App (`test/`) | `flutter test` (`--coverage` gera `coverage/lcov.info`) | Modelos, providers, serviços e widgets, espelhando `lib/`. Doubles em `test/helpers/` (`FakeCompanyRepository`, `FakeGoogleMapsPlatform`, `FixedMapBackend`) |
| Backend (`backend/tests/`) | `cd backend && pip install -r requirements-dev.txt && pytest` | Rotas, serviços, sincronização, prioridade, enriquecimento e diagnóstico, com `respx` mockando o HTTP externo |
| Banco (`db/tests/`) | `make test-db` | Isolamento entre organizações num Postgres descartável |
| Estilo e análise | `dart format --output=none --set-exit-if-changed .` · `flutter analyze` | O CI exige os dois |

Para ver a cobertura do backend como o CI mede: `python -m pytest backend/tests -c backend/pytest.ini --cov=backend/app --cov-config=backend/.coveragerc` (na raiz).

### CI (`.github/workflows/ci.yml`)

A cada push em `main`/`dev` e em todo PR:

| Job | O que faz |
|---|---|
| App | Formatação, `flutter analyze` e `flutter test --coverage` (Flutter 3.41.3 fixo) |
| Backend | `pytest` com cobertura (falha abaixo de **75%**) e build da imagem Docker (Python 3.12) |
| Banco | `make test-db`: aplica `db/schema/` num Postgres descartável e testa o isolamento entre organizações |
| SonarCloud | Analisa `lib/` e `backend/app` com as coberturas dos jobs acima, no projeto `danielfercope_rumo-app` |

O resultado do quality gate do SonarCloud aparece no PR, mas o job não espera por ele.

---

## Deploy e produção

### Infraestrutura (AWS, região **us-east-1**)

- **Backend:** 1 EC2 `t3.micro` (com swap de 1 GB) + volume EBS de dados + IP elástico + Security Group só com 80/443, criada por `infra/aws/backend-stack.yaml` (stack `rumo-app-backend`). Acesso administrativo **só por SSM**, sem SSH.
- **Segredos:** Secrets Manager — `rumo-app/backend-env` (vira o `infra/.env` da instância) e `rumo-app/firebase-service-account`.
- **TLS:** automático (Let's Encrypt) para `rumo-app.duckdns.org` (parâmetro `DomainName`).
- **Artefatos do frontend:** bucket S3 privado, criado pela stack **separada** `infra/aws/artifacts-stack.yaml` (stack `rumo-app-artifacts`), que não mexe na instância.

```bash
# Segredos (uma vez, antes do primeiro deploy)
aws secretsmanager create-secret --region us-east-1 --name rumo-app/backend-env --secret-string file://infra/.env.json
aws secretsmanager create-secret --region us-east-1 --name rumo-app/firebase-service-account --secret-string file://infra/firebase-service-account.json

# Infra do backend (EC2 + EIP + volume + Security Group + grupo de logs)
aws cloudformation deploy --region us-east-1 --template-file infra/aws/backend-stack.yaml \
  --stack-name rumo-app-backend --capabilities CAPABILITY_NAMED_IAM \
  --parameter-overrides VpcId=<vpc-id> SubnetId=<subnet-id> AvailabilityZone=<az>

# Bucket de artefatos (uma vez)
aws cloudformation deploy --region us-east-1 --template-file infra/aws/artifacts-stack.yaml \
  --stack-name rumo-app-artifacts --capabilities CAPABILITY_NAMED_IAM
```

> O seu AWS CLI pode ter outra região como padrão. O `Makefile` já usa `AWS_REGION` (padrão `us-east-1`); em comandos `aws` manuais, passe `--region us-east-1`.

### Publicar uma versão

**Ordem:** merge na `main` (PR `dev` → `main`) → migrações novas, se houver → deploy, pela pipeline ou pelos comandos `make`. Se a versão do app mudou, suba `version` no `pubspec.yaml` antes do merge.

#### Deploy pela pipeline (`.github/workflows/deploy.yml`)

Disparo manual em **Actions → Deploy → Run workflow**, na `main`, escolhendo `tudo`, `backend`, `web` ou `apk`. O workflow roda o CI inteiro e só então publica: primeiro o backend (esperando o comando na EC2 e conferindo `/backend/health`), depois site e APK, montados no runner. Infraestrutura e migrações de banco **não** passam por ele.

> **Versão com migração nova:** não use `tudo`, que publica o site e o APK sem esperar a migração. Rode `backend` (leva o arquivo para a EC2), [aplique a migração](#migrações-em-produção) e só então rode `web` e `apk`.

Configuração (uma vez):

1. Criar a role que o GitHub assume por OIDC, sem chave de acesso guardada (stack separada, não mexe na instância):

   ```bash
   aws cloudformation deploy --region us-east-1 --template-file infra/aws/github-deploy-stack.yaml \
     --stack-name rumo-app-github-deploy --capabilities CAPABILITY_NAMED_IAM \
     --parameter-overrides InstanceId=<instance-id> ArtifactsBucketName=<bucket>
   # Se a conta já tiver o provedor OIDC do GitHub, acrescente CreateOidcProvider=false
   aws cloudformation describe-stacks --region us-east-1 --stack-name rumo-app-github-deploy \
     --query 'Stacks[0].Outputs' --output table   # DeployRoleArn
   ```

2. No GitHub, em **Settings → Environments**, criar `production` e, em *Deployment branches*, permitir só a `main`.
3. Nesse environment, cadastrar:

| Tipo | Nome | Valor |
|---|---|---|
| Variable | `AWS_DEPLOY_ROLE_ARN` | Saída `DeployRoleArn` da stack |
| Variable | `INSTANCE_ID` | ID da EC2 do backend |
| Variable | `ARTIFACTS_BUCKET` | Bucket da stack `rumo-app-artifacts` |
| Secret | `GOOGLE_API_KEY` | A mesma do `.env` |
| Secret | `SERVER_WEB_CLIENT_ID` | A mesma do `.env` |
| Secret | `MAPS_WEB_API_KEY` | Chave do `web/env.js` (opcional; sem ela usa `GOOGLE_API_KEY`) |
| Secret | `ANDROID_KEYSTORE_BASE64` | `base64 -i <keystore>` do **mesmo** keystore dos APKs já publicados |
| Secret | `ANDROID_KEYSTORE_PASSWORD` · `ANDROID_KEY_PASSWORD` · `ANDROID_KEY_ALIAS` | Os valores de `android/key.properties` |

A role executa comandos como root na EC2 (via SSM): quem pode alterar a `main` ou o environment `production` controla o servidor. Para exigir aprovação antes de publicar, ative *Required reviewers* no environment.

#### Deploy manual (alternativa)

```bash
make deploy     INSTANCE_ID=<id>                              # backend: atualiza a EC2 via SSM e confere /backend/health
make deploy-web INSTANCE_ID=<id> ARTIFACTS_BUCKET=<bucket>    # build web local -> S3 -> EC2
make deploy-apk INSTANCE_ID=<id> ARTIFACTS_BUCKET=<bucket>    # APK assinado -> S3 -> /download/rumo.apk
```

- A EC2 **acompanha a `main`**: o `make deploy` faz `git fetch` + `git checkout -B main` lá (`BRANCH=<outra>` troca). Mudanças de infra ou compose só chegam à produção depois de mergeadas na `main`.
- O parâmetro `RepoBranch` da stack só vale no boot de uma instância nova; mexer no UserData recria a EC2. Use o `make deploy`.
- O compose de produção (`docker-compose.backend.yml` + `docker-compose.prod.yml`) publica só 80/443; banco, PostgREST e backend ficam sem porta exposta.
- O build do frontend é feito **fora da EC2** (na pipeline ou na sua máquina), porque a `t3.micro` não aguenta compilar Flutter. Pré-requisitos do build local (fora do git): `.env`, `web/env.js`, `android/key.properties` + keystore e `android/secrets.properties`. Script: `infra/scripts/deploy_frontend.sh`.

> **Não atualize a stack `rumo-app-backend` para isso.** O AMI vem de um parâmetro do SSM (`LatestAmiId`) que é resolvido de novo a cada update, e o `UserData` da `main` já difere do da instância: um update hoje **recria a EC2**. Antes de qualquer update nela, gere um change set (`--no-execute-changeset`) e confira se `BackendInstance` aparece com `Replacement: True`.

### Frontend e APK

O Caddy (`infra/Caddyfile.production`) serve, no **mesmo domínio** da API:

| Caminho | Conteúdo |
|---|---|
| `/` | Flutter Web (SPA: rota desconhecida cai no `index.html`) |
| `/download/rumo.apk` | APK Android assinado (link público) |
| `/rest/*`, `/backend/*` | PostgREST e backend |

Como site e API têm a mesma origem, **não há CORS em produção**. Os arquivos ficam no volume EBS (`/mnt/rumo-data/web` e `/mnt/rumo-data/downloads`, somente leitura no Caddy) e chegam do bucket S3.

### Migrações em produção

Arquivos novos em `db/schema/` **não são aplicados sozinhos** num banco existente. Aplique à mão, via SSM, **antes** de publicar o app que depende deles. Os scripts abaixo fazem isso em etapas (`INSTANCE_ID=<id>`; `DRY_RUN=1` só mostra os comandos):

| Script | Etapas | Migrações |
|---|---|---|
| `infra/scripts/enable_carteira_sync.sh` | `migrate` → `make deploy` → `config` (garante `CRM_TOKEN_ENCRYPTION_KEY` e `GEOCODING_API_KEY` no Secrets Manager; a chave de cifra é gerada **uma vez**, nunca sobrescrita) → `enable` → `status` | `008`–`014` |
| `infra/scripts/isolate_organizations.sh` | `make deploy` → `migrate` → `create-org` (opcional) → `legacy <uuid>` (`COUNT_ONLY=1` só conta) → `config` (desliga o sync legado) → `verify` (só leitura: usuário sem organização vê 0 empresas) | `015`, `019` |

`016`, `017`, `018`, `020` e `021` não têm script: são aplicadas à mão (`psql` na EC2, via SSM). Depois que o backend já está na versão que traz o arquivo:

```bash
aws ssm send-command --region us-east-1 --instance-ids <id> --document-name AWS-RunShellScript \
  --parameters 'commands=["cd /opt/rumo-app && docker compose -f docker-compose.backend.yml -f docker-compose.prod.yml --env-file infra/.env exec -T db psql -U postgres -d rumo -v ON_ERROR_STOP=1 -1 < db/schema/<arquivo>.sql"]' \
  --query Command.CommandId --output text
aws ssm get-command-invocation --region us-east-1 --instance-id <id> --command-id <command-id> \
  --query '[Status,StandardErrorContent]' --output text    # esperado: Success
```

O `-1` roda o arquivo numa única transação: se algo falhar, nada é aplicado. A `021` (aplicada em produção em 29/11/2026) precisa entrar **antes** do app que pede o aceite, senão ele não rastreia ninguém; com ela, versões antigas do app param de gravar a posição.

Atenção: **o app antigo deixa de funcionar** quando a `015` entra (a busca passa a exigir organização), então publique o app novo logo em seguida. Sem o passo `legacy`, a base antiga fica invisível para todos (nada é apagado).

### Logs e erros

| Origem | Para onde vai | Como ver |
|---|---|---|
| App Android/iOS | Firebase **Crashlytics** (erros não tratados) | Console do Firebase → Crashlytics |
| App Web | `POST /backend/client-errors` → log do backend (o Crashlytics não existe no Web; o mesmo erro seguido é ignorado, máx. 10 por sessão) | CloudWatch, stream `backend`, filtro `client_error` |
| Backend, PostgREST, Caddy, Postgres (produção) | **CloudWatch Logs**, grupo `/rumo-app/backend`, um stream por serviço, retenção de 30 dias (`LogRetentionDays`) | Console do CloudWatch ou `aws logs tail` |
| Containers locais | `docker compose logs` | `docker compose -f docker-compose.backend.yml logs -f backend` |

```bash
aws logs tail /rumo-app/backend --region us-east-1 --follow                          # tudo
aws logs tail /rumo-app/backend --region us-east-1 --log-stream-names backend --since 1h
aws logs tail /rumo-app/backend --region us-east-1 --filter-pattern client_error --since 1d
```

O envio é feito pelo driver `awslogs` do Docker (`docker-compose.prod.yml`), com as credenciais da role da EC2 — sem agente nem SDK. Na EC2, `docker compose logs` continua funcionando. Traceback do Python fica no mesmo evento da linha `ERROR:`.

**Ativação (uma vez):** atualize a stack **antes** do primeiro `make deploy` com o compose novo — ela cria o grupo de logs e dá à role da EC2 permissão de escrita, **sem recriar a instância**. Sem o grupo, os containers não sobem; por isso o `make deploy` confere se ele existe e para antes.

### Configuração manual fora do código

- Firebase → Authentication → *Authorized domains* precisa incluir `rumo-app.duckdns.org`, senão o login com Google no site falha.
- Login com Google no APK: cadastre o **SHA-1** do keystore no app Android do Firebase e baixe o `google-services.json` de novo.
- A chave do Maps precisa aceitar o domínio (Web) e o pacote + SHA-1 (Android). A `GEOCODING_API_KEY` precisa das APIs Geocoding e Places ativas.

---

## Comandos úteis

```bash
# App
make run DEVICE=chrome                                 # Web (sobe o backend e acha o IP sozinho)
make run DEVICE=<id>                                   # Android/iOS
flutter analyze && flutter test
dart format --output=none --set-exit-if-changed .
flutter build web --release --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env

# Backend e banco locais
make db-up        # sobe db + postgrest + backend + caddy
make db-down      # derruba os containers, mantém os dados
make db-reset     # apaga os dados e reaplica o schema do zero
make migrate      # reaplica db/schema/*.sql (idempotente)
make psql         # shell psql no container do banco
make test-db      # testa o isolamento entre organizações
make token UID=x  # gera um JWT de teste
make data         # empresas fictícias (COUNT=40)
cd backend && pytest

# Produção (AWS CLI + INSTANCE_ID; os de frontend também ARTIFACTS_BUCKET)
make deploy       # backend na EC2 (acompanha a main)
make deploy-web   # Flutter Web
make deploy-apk   # APK
```

---

## Solução de problemas

| Sintoma | Causa provável e o que fazer |
|---|---|
| Só aparecem as abas Organização e Perfil | Esperado: o usuário não está numa organização com CRM conectado. Entre com um código de convite, ou crie uma organização e conecte o CRM |
| "Aguardando o CRM" na aba Organização | A organização existe, mas o admin ainda não conectou o CRM |
| Mapa vazio logo depois de conectar o CRM | A carga inicial ainda está rodando (veja o progresso na aba Organização) ou as empresas do CRM não têm a propriedade de CNPJ preenchida |
| Notas/contatos do CRM dão erro de permissão | O token conectado não tem os escopos de contatos e notas. Reconecte com um token que tenha |
| Mensagem "Erro ao buscar empresas" | O app não alcança o backend: `API_BASE_URL` errada ou backend parado (`make db-up`). Confira com `curl <API_BASE_URL>/rest/` |
| Rotas de conexão do CRM respondem 503 | Falta `CRM_TOKEN_ENCRYPTION_KEY` no `infra/.env` |
| Tela em branco ao abrir a URL do `flutter run -d chrome` em outra aba | Em debug o app só inicia na janela que o Flutter abriu. Use essa janela ou `-d web-server --web-port 5050` |
| No Web contra a AWS: login passa, mas os dados não carregam | CORS: o backend de produção não libera `localhost`. Use um Chrome com `--disable-web-security` |
| Mapa em branco no APK | Falta `android/secrets.properties` ou a chave não aceita o app (pacote + SHA-1) |
| Mapa mostra OpenStreetMap em vez do Google | Fallback esperado: chave ausente, inválida ou domínio não autorizado |
| Login com Google falha no site | O domínio não está em Firebase → Authentication → *Authorized domains* |
| Login com Google falha no APK (`ApiException: 10`) | SHA-1 não cadastrado no Firebase ou `google-services.json` desatualizado |
| PostgREST não vê tabela ou coluna nova | A migração não terminou com `NOTIFY pgrst, 'reload schema';`. Rode o `NOTIFY` ou reinicie o `postgrest` |
| `select=*` em `crm_conexoes` dá permissão negada | Esperado (GRANT por coluna). Liste as colunas no `select` |
| `make deploy` falha ou não acha a instância | Região errada: a stack roda em `us-east-1` |
| Containers não sobem em produção depois do `make deploy` | Falta o grupo de logs no CloudWatch: atualize a stack `rumo-app-backend` |
| `GEOCODING_API_KEY` com `REQUEST_DENIED` | A chave tem restrição de site/app. A de servidor deve ser restrita por IP e API, não por referrer |
| Gradle falha com erros de lock ou escrita | Disco cheio: libere espaço (`flutter clean`, cache do Gradle/Xcode) |
