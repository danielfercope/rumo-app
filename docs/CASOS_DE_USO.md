# Casos de Uso e Fluxos de Uso — RUMO

Os requisitos citados (RFxx) estão em [`REQUISITOS_FUNCIONAIS.md`](REQUISITOS_FUNCIONAIS.md); as telas, em [`NAVEGACAO.md`](NAVEGACAO.md).

## Problema

Executivos de vendas externas decidem que empresa visitar olhando planilhas e o CRM, sem saber o que está perto, o que vale a viagem e o que dizer ao chegar. O RUMO junta a carteira do CRM da organização, a localização do executivo e dados públicos da empresa numa só tela, e diz **quem visitar, por que e como abordar**. O foco atual é a venda de **recuperação tributária**.

## Atores

| Ator | Quem é | O que pode fazer |
|---|---|---|
| **Usuário sem organização** | Acabou de criar a conta | Criar uma organização ou entrar numa com código de convite. Não vê mapa nem leads |
| **Administrador da organização** | Gestor comercial, dono da conta | Tudo do membro, mais: conectar o CRM, convidar e gerenciar membros, ligar o rastreamento, ver o Mapa da Equipe e o histórico de deslocamento |
| **Membro (executivo de vendas)** | Vendedor de campo | Usar o radar, os leads e os detalhes, e gravar notas e contatos no CRM |
| **Membro com permissão de cadastro** | Pré-vendas, Gestão, Administração Interna ou nível admin | Tudo do membro, mais cadastrar empresas novas na carteira |
| **CRM (HubSpot)** | Sistema externo | Fonte da carteira. Recebe notas, contatos e empresas cadastradas no app |
| **Fontes públicas** | BrasilAPI/Receita, Compras.gov.br, IBGE, Comex Stat, Google Places | Fornecem os dados dos detalhes e do diagnóstico tributário |

## User stories

| ID | User story | Requisitos |
|---|---|---|
| US01 | Como gestor, quero criar a organização da minha empresa e conectar nosso HubSpot, para que a equipe trabalhe com a nossa carteira sem digitar nada. | RF07, RF12, RF13 |
| US02 | Como gestor, quero convidar minha equipe com um código, para que só quem eu chamar veja os nossos clientes. | RF08, RF10, RF18 |
| US03 | Como gestor, quero que a carteira acompanhe o CRM sozinha, para que um negócio ganho no CRM apareça como cliente no app. | RF14, RF15 |
| US04 | Como executivo, quero ver no mapa os clientes e leads perto de mim, coloridos pela prioridade, para decidir a próxima visita. | RF19, RF20, RF21, RF22 |
| US05 | Como executivo, quero uma lista dos leads mais promissores com o motivo de cada nota, para planejar a semana. | RF27, RF28 |
| US06 | Como executivo, quero entender por que um lead tem essa prioridade e se ele vale a viagem em comparação com os mais próximos. | RF31 |
| US07 | Como executivo, quero saber onde a empresa provavelmente pagou imposto a mais, com evidências e perguntas, para chegar à visita com uma tese de recuperação tributária. | RF32, RF33 |
| US08 | Como executivo, quero ver e registrar notas e contatos do CRM sem sair do app de campo. | RF34, RF35 |
| US09 | Como executivo, quero traçar a rota até a empresa no meu app de mapas. | RF36 |
| US10 | Como pré-vendas, quero cadastrar uma empresa que encontrei na rua só com o CNPJ, para não digitar dados que já são públicos. | RF37, RF38, RF40 |
| US11 | Como executivo, quero buscar uma empresa da carteira pelo nome ou CNPJ, mesmo longe dela. | RF25, RF26 |
| US12 | Como gestor de uma equipe CLT, quero ver onde a equipe está e o trajeto do dia, para acompanhar a cobertura do território. | RF42–RF46 |
| US13 | Como usuário, quero saber que dados o app coleta, decidir se autorizo o rastreamento e poder voltar atrás. | RF06, RF43, RF49–RF51 |

---

## Fluxos de uso completos

A rubrica do Portfólio pede ao menos três fluxos completos que mostrem o valor do produto. Os três abaixo seguem a ordem real de uso: a organização entra no sistema, o executivo planeja e faz a visita, e o pré-vendas cadastra uma empresa nova em campo. O quarto, do gestor, é complementar.

### Fluxo 1 — Organização entra no sistema e conecta o CRM

**Ator:** administrador da organização. **Pré-condição:** conta criada e um token de app privado do HubSpot com escopos de empresas, contatos e notas.

1. O usuário cria a conta (e-mail e senha ou Google) e entra no app (RF01–RF03).
2. Sem organização, o app mostra só **Organização** e **Perfil**, e explica por que o mapa está bloqueado.
3. O usuário toca em **criar organização** e dá um nome a ela. Ele vira administrador (RF07).
4. O assistente **Conectar CRM** abre sozinho:
   1. **Acesso:** cola o token; o app valida no HubSpot e lista as propriedades de empresa.
   2. **Campos:** escolhe qual propriedade é o CNPJ e quais estágios valem como cliente, lead ou perdido.
   3. **Prévia:** vê quantas empresas serão importadas, por status, e confirma (RF12).
5. A carteira é importada em segundo plano e o app mostra o progresso (RF13). Cada empresa é enriquecida com a Receita e geocodificada.
6. Ao terminar, as abas **Radar** e **Leads** aparecem com a carteira da organização, e a prioridade dos leads é calculada.
7. O administrador copia o **código de convite** e envia para a equipe (RF10). Cada membro entra com o código (RF08) e já vê a mesma carteira.

**Alternativos:** token inválido ou sem escopo → o assistente mostra o erro no passo 1 e não grava nada. Membro comum numa organização sem CRM → vê "Aguardando o CRM" (RF17).

**Valor demonstrado:** a organização passa a usar o app com a própria carteira em minutos, sem planilha e sem digitar empresas, e ninguém de fora vê os dados dela (RF18).

### Fluxo 2 — Planejar e fazer uma visita

**Ator:** membro (executivo de vendas). **Pré-condição:** estar numa organização com CRM conectado.

1. O executivo abre o **Radar**. O app pega a localização e mostra os clientes e leads no raio, com os leads coloridos por prioridade (quente, morno, frio) e a lista dos mais próximos (RF19–RF22).
2. Ele filtra por tipo **lead** e por cidade ou CNAE (RF21).
   - Alternativa: na aba **Leads → Prioridades**, vê a lista ordenada com a nota e os motivos (RF27).
3. Toca no lead e abre os **detalhes** (RF29):
   1. Topo com o perfil do Google: foto, nota, telefone, site e se está aberto agora (RF30).
   2. **Por que esta prioridade:** nota, fatores a favor e contra e "vale a viagem?", comparando com os leads mais próximos (RF31).
   3. **Oportunidade tributária:** tese principal, confiança, período e evidências. Ao tocar, aparecem como abordar e as perguntas para a visita (RF32).
   4. Dados públicos: Receita, vendas ao governo e economia da cidade (RF33).
   5. Notas e contatos do CRM (RF34).
4. Toca em **Traçar Rota** e vai até a empresa pelo app de mapas (RF36).
5. Depois da conversa, registra uma **nota** nos detalhes. A nota vai para o HubSpot, criando a empresa lá se ela ainda não existir (RF34, RF35).
6. Quando o negócio é ganho no CRM, a próxima sincronização transforma o lead em cliente no app e recalcula as prioridades (RF14).

**Alternativos:** sem GPS → mapa na posição padrão (RF23). Sem Google Maps → OpenStreetMap (RF24). Fonte pública fora do ar → aquele bloco avisa "indisponível" e o resto da tela segue (RNF04). Sem dados da Receita → não há diagnóstico tributário, e o card avisa.

**Valor demonstrado:** o executivo sai com a próxima visita escolhida pelo dado (perto + prioridade), uma tese de recuperação tributária para abrir a conversa e o registro feito no CRM, tudo sem trocar de app.

### Fluxo 3 — Cadastrar uma empresa nova em campo

**Ator:** membro com permissão de cadastro. **Pré-condição:** organização com CRM conectado e o usuário perto da empresa.

1. No **Radar**, toca no botão **+**, que só aparece para quem tem permissão (RF39).
2. **Passo 1 — CNPJ:** digita o CNPJ e toca em **Validar e Buscar**. O app busca os dados na Receita (BrasilAPI), geocodifica o endereço e confere a distância (RF37, RF38).
3. **Passo 2 — Responsável:** confere nome, telefone e e-mail, já pré-preenchidos com o 1º sócio e o contato da Receita (RF37).
4. Toca em **Salvar e Enviar para CRM**. A empresa entra na carteira como **lead** e o responsável vira contato dela no HubSpot (RF40).
5. O app confirma ("Empresa cadastrada!") e o novo marcador aparece no mapa.

**Alternativos:**
- CNPJ inexistente → mensagem de erro no passo 1.
- Usuário a mais de 2 km → cadastro bloqueado, com aviso para se aproximar.
- CNPJ que já está na carteira → o app avisa já no passo 1 e não duplica. Nunca revela se a empresa existe em outra organização (RF41).

**Valor demonstrado:** a empresa entra no app e no CRM com dados oficiais em dois passos, e só se o vendedor estiver lá.

### Fluxo 4 (complementar) — Gestor acompanha a equipe

**Atores:** administrador e membros.

1. Em **Organização → Rastreamento de localização**, liga o rastreamento (RF42).
2. Cada membro (o administrador também) vê a explicação do que será coletado e escolhe **Autorizar rastreamento** ou **Não autorizar** (RF49). Pode mudar a escolha em **Organização → Minha localização** (RF50).
3. Com o app aberto, quem autorizou passa a registrar a posição a cada 5 minutos (RF43).
4. O administrador abre **Ver mapa da equipe** e vê quem autorizou, com foto ou iniciais (RF44, RF46).
5. Toca num membro e vê a linha do tempo do dia: onde esteve, por quanto tempo, quanto andou e o trajeto no mapa. Pode voltar até 31 dias (RF45).

**Valor demonstrado:** o gestor vê a cobertura do território sem pedir relatório, e a organização liga o rastreamento, mas cada pessoa sabe e autoriza o que é coletado.
