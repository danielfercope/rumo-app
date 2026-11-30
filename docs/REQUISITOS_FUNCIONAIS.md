# Requisitos Funcionais — RUMO

Requisitos do aplicativo, tirados das funcionalidades implementadas. Os fluxos de uso estão em [`CASOS_DE_USO.md`](CASOS_DE_USO.md), a navegação em [`NAVEGACAO.md`](NAVEGACAO.md) e a arquitetura no [`README.md`](../README.md).

> **Premissa do produto:** a base de clientes é **da organização**. Não existe conta nem base global. O usuário só usa o mapa, a busca e o cadastro quando está numa organização que **conectou o próprio CRM**. Sem isso, o app mostra apenas as abas Organização e Perfil.

## Autenticação e conta

| ID | Requisito |
|---|---|
| RF01 | O sistema deve permitir login com e-mail e senha. |
| RF02 | O sistema deve permitir login com a conta Google (OAuth2), no Web, no Android e no iOS. |
| RF03 | O sistema deve permitir criar uma conta com nome, e-mail, departamento e senha (com confirmação). |
| RF04 | O sistema deve mostrar as mensagens de erro de autenticação em português (senha errada, e-mail em uso, rede etc.). |
| RF05 | O sistema deve mostrar, na aba Perfil, os dados da conta e as organizações de que o usuário participa, e permitir sair da conta com confirmação. |
| RF06 | O sistema deve mostrar a Política de Privacidade antes do login (tela de login) e depois dele (aba Perfil). |

## Organização e CRM

| ID | Requisito |
|---|---|
| RF07 | O sistema deve permitir criar uma organização. Quem cria vira administrador dela. |
| RF08 | O sistema deve permitir entrar numa organização com um código de convite. Quem entra vira membro. |
| RF09 | O sistema deve permitir que o usuário participe de várias organizações e troque a organização ativa. |
| RF10 | O administrador deve poder ver, copiar e regenerar o código de convite. |
| RF11 | O administrador deve poder promover um membro a administrador e rebaixá-lo. O sistema não deve permitir que a organização fique sem administrador. |
| RF12 | O administrador deve poder conectar o CRM (HubSpot) da organização num assistente de 3 passos: **Acesso** (token, validado no CRM), **Campos** (qual propriedade é o CNPJ e quais estágios valem como cliente, lead ou perdido) e **Prévia** (quantas empresas serão importadas, por status). |
| RF13 | Ao conectar o CRM, o sistema deve importar a carteira da organização em segundo plano e mostrar o progresso da importação. |
| RF14 | O sistema deve manter a carteira atualizada com o CRM automaticamente (a cada 10 minutos), trazendo empresas novas e mudanças de estágio. |
| RF15 | O administrador deve poder pedir uma sincronização imediata e ver quando foi a última e se houve problema. |
| RF16 | O administrador deve poder desconectar o CRM, escolhendo manter ou apagar a carteira importada. |
| RF17 | Membro comum de uma organização sem CRM deve ver o aviso "Aguardando o CRM". |
| RF18 | O sistema deve isolar as organizações: um usuário só vê as empresas da carteira de uma organização da qual é membro. |

## Radar (mapa)

| ID | Requisito |
|---|---|
| RF19 | O sistema deve mostrar no mapa as empresas da carteira dentro de um raio configurável (padrão 5 km) em volta da localização atual do usuário. |
| RF20 | O sistema deve diferenciar no mapa clientes e leads, e colorir os leads pela faixa de prioridade (quente, morno ou frio), com legenda. |
| RF21 | O sistema deve permitir filtrar as empresas por tipo (todos, cliente ou lead), UF, cidade e CNAE, e ajustar o raio. Trocar a UF deve limpar a cidade. |
| RF22 | O sistema deve listar as empresas mais próximas com a distância até cada uma. |
| RF23 | Se o GPS estiver desligado, a permissão for negada ou a localização demorar mais de 15 s, o sistema deve usar uma posição padrão para o mapa não ficar travado. |
| RF24 | Se o Google Maps não estiver disponível (sem chave ou chave rejeitada), o sistema deve trocar sozinho para o OpenStreetMap. |

## Leads

| ID | Requisito |
|---|---|
| RF25 | O sistema deve permitir buscar empresas da carteira por nome ou CNPJ, sem depender do raio, combinando com os filtros do radar. |
| RF26 | O sistema deve permitir separar o resultado da busca em todos, ativos (leads) e ganhos (clientes). |
| RF27 | O sistema deve mostrar a visão **Prioridades**: os leads ordenados por prioridade, com nota de 0 a 100 e os motivos sempre visíveis. |
| RF28 | O sistema deve calcular a prioridade a partir da carteira da própria organização: por número de interações no CRM quando a organização tem menos de 10 clientes, e por semelhança com o perfil dos clientes a partir disso. |

## Detalhes da empresa

| ID | Requisito |
|---|---|
| RF29 | O sistema deve mostrar os detalhes de uma empresa ao tocar no marcador do mapa ou num resultado da aba Leads. |
| RF30 | O sistema deve mostrar no topo dos detalhes o perfil público da empresa no Google, quando existir: foto de capa, nota, telefone, site e se está aberta agora. |
| RF31 | O sistema deve explicar a prioridade do lead: a nota, os fatores a favor e contra (com a porcentagem entre os clientes e na carteira) e a comparação com os leads mais próximos ("vale a viagem?"). |
| RF32 | O sistema deve mostrar a **oportunidade tributária** da empresa: a tese principal de recuperação tributária, a confiança, o período dentro dos 5 anos recuperáveis e as evidências, além de como abordar e perguntas para a visita. |
| RF33 | O sistema deve mostrar dados públicos da empresa, cada bloco carregando no seu tempo: Receita Federal (situação, porte, regime, CNAEs, sócios), vendas ao governo (licitações) e economia do município (população, PIB, comércio exterior). |
| RF34 | O sistema deve mostrar as notas e os contatos da empresa no CRM da organização, e permitir adicionar nota e contato, que são gravados no CRM. |
| RF35 | Se a empresa ainda não existir no CRM, o sistema deve criá-la no CRM na primeira nota ou contato gravado. |
| RF36 | O sistema deve permitir traçar rota até a empresa num app de mapas externo (Google Maps, Apple Maps ou navegador). |

## Cadastro de empresa

| ID | Requisito |
|---|---|
| RF37 | O sistema deve permitir cadastrar uma empresa na carteira em 2 passos: **CNPJ** (dados buscados na Receita via BrasilAPI) e **responsável** (nome, telefone e e-mail, pré-preenchidos com o 1º sócio e o contato da Receita). |
| RF38 | O sistema só deve aceitar o cadastro se o usuário estiver a até 2 km do endereço da empresa. |
| RF39 | O sistema deve restringir o cadastro a administradores da organização ou a usuários dos departamentos Pré-vendas, Gestão ou Administração Interna (ou com nível de acesso administrador). |
| RF40 | Ao salvar, o sistema deve incluir a empresa na carteira da organização como lead e levar o responsável ao CRM como contato da empresa. |
| RF41 | O sistema não deve revelar se o CNPJ cadastrado já existia na carteira de outra organização. |

## Equipe e rastreamento

| ID | Requisito |
|---|---|
| RF42 | O administrador deve poder ligar e desligar o rastreamento de localização da organização. |
| RF43 | Com o rastreamento ligado **e autorizado pelo membro**, o sistema deve registrar a posição dele a cada 5 minutos enquanto o app está aberto (posição atual e histórico). Não há coleta em segundo plano. |
| RF44 | O administrador deve ver a posição atual dos membros no **Mapa da Equipe**, com foto ou iniciais. |
| RF45 | O administrador deve poder abrir o trajeto de um membro num dia (até 31 dias atrás), numa linha do tempo com os lugares onde ele esteve, por quanto tempo e quanto andou entre eles, e o trajeto no mapa. |
| RF46 | Só o administrador de uma organização com rastreamento ligado deve ver a posição dos membros, e só de quem autorizou, a partir da autorização. A regra vale no banco, não só na tela. |
| RF49 | Quando a organização liga o rastreamento, o sistema deve explicar a cada membro o que será coletado e quem vê, e pedir a autorização antes de coletar qualquer posição. Recusar não impede o uso do app. |
| RF50 | O membro deve ver, na aba Organização, se está sendo rastreado, e poder autorizar ou retirar a autorização a qualquer momento. |
| RF51 | O sistema deve registrar cada autorização, recusa e retirada com data, hora e versão do texto, e pedir nova autorização se o texto mudar. |

## Monitoramento

| ID | Requisito |
|---|---|
| RF47 | O sistema deve registrar a navegação entre abas no Firebase Analytics. |
| RF48 | O sistema deve registrar falhas: no Android e no iOS pelo Firebase Crashlytics, e no Web enviando o erro ao backend, que grava no log (CloudWatch em produção). |

---

## Requisitos não funcionais

| ID | Requisito |
|---|---|
| RNF01 | O app deve rodar no Android, no iOS e no navegador (Flutter Web), com o mesmo código. |
| RNF02 | O app nunca deve falar direto com o banco: troca o token do Firebase por um JWT interno, e o banco aplica Row Level Security por usuário. |
| RNF03 | O token do CRM de cada organização deve ser guardado cifrado e nunca ser legível pelo app. |
| RNF04 | Toda ação demorada deve mostrar carregamento, e toda falha deve mostrar uma mensagem ao usuário. Fonte de dados pública fora do ar não deve derrubar a tela. |
| RNF05 | O app deve pedir só a localização em primeiro plano e informar na Política de Privacidade o que é coletado. |
| RNF06 | O código deve passar pela formatação, pela análise estática, pelos testes e pelo SonarCloud a cada push e pull request. |
