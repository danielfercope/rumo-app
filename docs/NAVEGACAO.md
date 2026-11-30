# Estrutura de Navegação — RUMO

O app usa uma barra de abas (`CupertinoTabScaffold`). As abas mudam conforme o usuário: **Radar** e **Leads** só existem para quem está numa organização com CRM conectado.

## Mapa de telas

```mermaid
flowchart TD
    BOOT[main.dart] --> AUTH{Logado?}
    AUTH -->|não| LOGIN[LoginPage]
    AUTH -->|sim| GATE[OrganizationGate<br/>carrega as organizações]

    LOGIN -->|e-mail e senha| GATE
    LOGIN -->|Google| GATE
    LOGIN --> REGISTER[RegisterPage<br/>criar conta]
    LOGIN --> PRIVACY[PrivacyPolicyPage]

    GATE --> HASCRM{Organização ativa<br/>com CRM conectado?}
    HASCRM -->|não| TABS_LIM[Abas: Organização · Perfil]
    HASCRM -->|sim| TABS[Abas: Radar · Leads · Perfil · Organização]

    TABS --> RADAR[Radar]
    TABS --> LEADS[Leads]
    TABS --> PERFIL[Perfil]
    TABS --> ORG[Organização]
    TABS_LIM --> ORG
    TABS_LIM --> PERFIL

    RADAR -->|toque no marcador| DETAILS[Detalhes da empresa]
    RADAR -->|filtros| FILTERS[Filtros avançados]
    RADAR -->|botão +, com permissão| ADD[Cadastro de empresa<br/>CNPJ → Responsável]

    LEADS -->|Buscar| SEARCH[Busca por nome/CNPJ<br/>Todos · Ativos · Ganhos]
    LEADS -->|Prioridades| PRIO[Leads por prioridade<br/>nota e motivos]
    SEARCH --> DETAILS
    PRIO --> DETAILS

    DETAILS --> ROUTE[App de mapas externo<br/>Traçar Rota]
    DETAILS --> NOTE[Nova nota no CRM]
    DETAILS --> CONTACT[Novo contato no CRM]

    PERFIL --> PRIVACY
    PERFIL --> LOGOUT[Sair da conta]

    ORG -->|sem organização| ONB[Criar organização<br/>ou entrar com código]
    ONB -->|criou| WIZARD
    ORG -->|com organização| MGMT[Gestão da organização]
    MGMT -->|admin| WIZARD[Conectar CRM<br/>Acesso → Campos → Prévia]
    MGMT -->|admin| INVITE[Convite: ver, copiar, regenerar]
    MGMT -->|admin| MEMBERS[Membros: promover/rebaixar]
    MGMT -->|admin, rastreamento ligado| TEAMMAP[Mapa da Equipe]
    MGMT -->|rastreamento ligado| CONSENT[Autorização do rastreamento]
    ORG -.->|rastreamento ligado, sem decisão<br/>abre sozinha| CONSENT
    CONSENT --> PRIVACY
    TEAMMAP -->|toque no membro| HISTORY[Histórico do dia<br/>linha do tempo + trajeto]
    MGMT --> SWITCH[Trocar de organização]
    MGMT --> OTHER[Outras organizações:<br/>entrar com código · criar nova]
```

## Abas

| Aba | Quem vê | Conteúdo |
|---|---|---|
| **Radar** | Membro de organização com CRM | Mapa com clientes e leads no raio (pinos por prioridade e legenda), filtros, lista das mais próximas e o botão **+** de cadastro (com permissão) |
| **Leads** | Membro de organização com CRM | Segmento **Buscar** (texto + filtros + Todos/Ativos/Ganhos) e segmento **Prioridades** (lista ordenada, com nota e motivos) |
| **Perfil** | Todos | Dados da conta, organizações de que participa, Política de Privacidade e **Sair da conta** |
| **Organização** | Todos | Sem organização: explica o bloqueio, cria uma ou entra com código. Com organização: membros, **Minha localização** (se é rastreado e a autorização), convite, rastreamento, Mapa da Equipe, integração com o CRM, trocar de organização e outras organizações. Membro comum vê "Aguardando o CRM" enquanto o admin não conecta |

## Detalhes da empresa (modal)

Aberto pelo marcador do Radar ou por um resultado de Leads. De cima para baixo:

1. Cabeçalho: capa do Google, nome, CNPJ e nota no Google.
2. Ações: **Traçar Rota** e outras, mais o link do site.
3. Telefone, endereço e horário (do Google, do cadastro ou da Receita).
4. **Oportunidade tributária**: toque para ver como abordar, as perguntas e as outras teses.
5. **Por que esta prioridade**: nota, fatores e comparação com os leads mais próximos.
6. Contatos do CRM, com **adicionar contato**.
7. Histórico de atividades (notas do CRM), com **adicionar nota**.
8. Dados públicos: Receita Federal, vendas ao governo e economia da cidade.
9. Dados de crédito (só para leads) e informações cadastrais.

## Modais e telas empilhadas

| Tela | Origem | Observação |
|---|---|---|
| Filtros avançados | Radar | Tipo, UF, cidade, CNAE e raio. "Limpar Todos" volta ao padrão |
| Cadastro de empresa | Radar (botão +) | 2 passos; bloqueia a mais de 2 km |
| Conectar CRM | Organização (admin) ou logo após criar uma organização | 3 passos; a importação continua em segundo plano |
| Autorização do rastreamento | Sozinha, quando falta a decisão do membro; ou Organização → Minha localização | Autorizar, não autorizar, retirar ou deixar para depois. Sem autorização nada é coletado |
| Mapa da Equipe | Organização (admin, rastreamento ligado) | Google Maps ou OpenStreetMap |
| Histórico do membro | Mapa da Equipe | Um dia por vez, até 31 dias atrás |
| Política de Privacidade | Login, Perfil ou Autorização do rastreamento | Mesmo texto do [`POLITICA_DE_PRIVACIDADE.md`](../POLITICA_DE_PRIVACIDADE.md) |
