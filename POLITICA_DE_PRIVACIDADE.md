# Política de Privacidade — RUMO

**Última atualização:** 29 de novembro de 2026

Esta Política de Privacidade descreve como o aplicativo **RUMO** ("o aplicativo", "nós") coleta, usa, armazena e protege dados pessoais, em conformidade com a Lei Geral de Proteção de Dados Pessoais (LGPD — Lei nº 13.709/2018).

O RUMO é uma ferramenta para equipes de vendas externas (field sales), usada por pessoas que participam de uma organização no aplicativo, para prospecção comercial baseada em geolocalização.

> **Nota**: este projeto ainda não está vinculado a uma pessoa jurídica registrada. Até que isso ocorra, o responsável pelo tratamento dos dados (controlador, nos termos da LGPD) é a equipe responsável pelo desenvolvimento e operação do RUMO, através do contato indicado na seção 8. Assim que houver uma empresa formalmente constituída operando o aplicativo, esta política deve ser atualizada com a razão social e o CNPJ correspondentes.

---

## 1. Quais dados coletamos

### 1.1 Dados de cadastro
Ao criar uma conta, coletamos nome completo, e-mail, senha (gerenciada pelo Firebase Authentication, que a armazena de forma criptografada) e departamento. No login com Google, recebemos também o nome, o e-mail e a foto de perfil da conta Google usada.

Os membros de uma organização veem o nome, o e-mail, o departamento e o papel uns dos outros.

### 1.2 Localização usada no mapa
Com a sua permissão, o aplicativo lê a localização do aparelho para centralizar o mapa, buscar as empresas próximas e conferir, no cadastro de uma empresa, se você está perto do endereço dela. Para isso, a posição é enviada ao nosso servidor no momento da busca, sem formar histórico.

### 1.3 Rastreamento da equipe (opcional)
O rastreamento só acontece quando **as duas condições** são verdadeiras:

- um administrador **ligou o rastreamento** na organização; e
- **você autorizou**, na tela que o aplicativo mostra a cada membro dessa organização.

Enquanto o rastreamento estiver autorizado e o aplicativo estiver aberto, em primeiro plano, registramos a cada 5 minutos a sua posição e a data e hora, junto do seu nome, e-mail e foto de perfil. Guardamos a posição atual e o histórico de posições.

Os **administradores** de uma organização que você autorizou veem a sua posição atual e o seu trajeto, somente a partir do momento da autorização. Se você autorizar mais de uma organização, cada uma vê as posições registradas desde a autorização dada a ela.

Você pode **recusar** e continuar usando o aplicativo normalmente, e pode **retirar a autorização** a qualquer momento na aba Organização, em "Minha localização". Ao retirar, os administradores daquela organização deixam de ver a sua posição e o seu histórico, e a coleta para se não houver outra organização autorizada. Os registros já feitos ficam guardados até você pedir a eliminação (seção 8). Cada autorização, recusa ou retirada fica registrada com data, hora e versão do texto aceito.

O aplicativo **não coleta localização em segundo plano**: ao ser minimizado, ter a tela bloqueada ou ser fechado, a coleta é interrompida e só volta quando ele é aberto de novo. Por isso, ele pede apenas a permissão de localização "durante o uso do app", nunca a de "permitir o tempo todo".

### 1.4 Dados de uso e diagnóstico
Usamos o Firebase Analytics para registrar telas visitadas, eventos de navegação e informações técnicas do dispositivo (modelo, sistema operacional). Falhas no Android e no iOS são registradas pelo Firebase Crashlytics. Na versão Web, a mensagem do erro, a pilha técnica, o caminho da página e, se houver login, o identificador da sua conta são enviados ao nosso servidor e ficam nos registros (logs) por 30 dias.

### 1.5 Dados guardados no aparelho
O aplicativo guarda no próprio aparelho uma cópia da sua foto de perfil, apagada quando você sai da conta, e os dados de sessão necessários para manter o login.

### 1.6 Dados de empresas, sócios e contatos
O aplicativo consulta dados públicos de empresas (razão social, CNPJ, endereço, atividade, situação cadastral, regime tributário, vendas ao governo e perfil público no Google). Esses dados da Receita Federal podem incluir **dados pessoais de terceiros**, como o nome de sócios e o telefone ou e-mail informados no cadastro da empresa, e ficam guardados em cache no nosso servidor.

Quando você cadastra uma empresa ou adiciona um contato, o nome, o telefone e o e-mail informados, assim como as notas escritas, são enviados ao **CRM da sua organização** (HubSpot). A organização também importa para o aplicativo as empresas do próprio CRM; a chave de acesso ao CRM é guardada cifrada.

---

## 2. Finalidade do tratamento

Os dados descritos acima são usados para:

- Autenticar e identificar o usuário;
- Exibir empresas e leads próximos e priorizar a carteira da organização;
- Permitir à gestão comercial acompanhar a distribuição da equipe em campo, quando autorizado;
- Sincronizar informações comerciais com o CRM da organização;
- Diagnosticar e corrigir falhas.

Não usamos os dados para publicidade, venda a terceiros ou qualquer finalidade além das descritas nesta política.

---

## 3. Base legal (LGPD)

- **Rastreamento da equipe:** consentimento do titular (art. 7º, I), revogável a qualquer momento (art. 8º, § 5º).
- **Cadastro e localização usada no mapa:** execução do serviço solicitado pelo titular (art. 7º, V).
- **Uso e diagnóstico:** legítimo interesse em manter e melhorar o aplicativo (art. 7º, IX).
- **Dados de sócios e contatos de empresas:** dados de acesso público, usados para a finalidade comercial que justifica a sua divulgação, e legítimo interesse (art. 7º, IX e § 3º).

A organização que liga o rastreamento é responsável por usá-lo de acordo com o vínculo que tem com cada pessoa. O rastreamento contínuo não é adequado a toda forma de contratação.

---

## 4. Com quem compartilhamos dados

| Terceiro | Dados compartilhados | Finalidade |
|---|---|---|
| Google / Firebase | Cadastro, e-mail (login social), uso e diagnóstico | Autenticação, Analytics e Crashlytics |
| Google Maps Platform | Área do mapa exibida e endereço de IP; nome e endereço das empresas consultadas | Mapa, geocodificação e perfil público da empresa |
| OpenStreetMap | Área do mapa exibida e endereço de IP, quando o Google Maps não está disponível | Mapa |
| Amazon Web Services (AWS) | Todos os dados guardados pelo RUMO e os registros do servidor | Hospedagem e logs, em servidores nos Estados Unidos |
| HubSpot | Empresas, contatos e notas inseridos pelos usuários | CRM da organização |
| BrasilAPI e Minha Receita | CNPJ consultado | Dados cadastrais da empresa |
| Compras.gov.br, IBGE e Comex Stat | CNPJ ou código do município consultado | Dados públicos sobre a empresa e a cidade |

Usar esses serviços pode envolver transferência internacional de dados. Nenhum terceiro está autorizado a usar os dados para finalidade diferente da contratada.

---

## 5. Armazenamento e segurança

Os dados são armazenados em banco de dados PostgreSQL operado pela equipe do RUMO em um servidor na AWS, com conexão cifrada (HTTPS), autenticação obrigatória e controle de acesso por usuário e por organização. As senhas são gerenciadas pelo Firebase Authentication, não pela nossa infraestrutura. Adotamos as medidas técnicas razoáveis disponíveis para proteger os dados contra acesso não autorizado, perda ou vazamento.

## 6. Retenção dos dados

Os dados de cadastro, o histórico de localização e o registro das autorizações são mantidos enquanto a conta estiver em uso ou até um pedido de eliminação. Após o encerramento do vínculo com a operação, os dados podem ser retidos por período adicional razoável para fins de auditoria comercial, sendo depois anonimizados ou eliminados mediante solicitação. Os registros (logs) do servidor são apagados após 30 dias.

## 7. Direitos do titular dos dados

Nos termos do art. 18 da LGPD, você tem direito a, mediante solicitação:

- Confirmar a existência de tratamento dos seus dados;
- Acessar os dados que temos sobre você;
- Corrigir dados incompletos, inexatos ou desatualizados;
- Solicitar a anonimização, bloqueio ou eliminação de dados desnecessários ou excessivos;
- Solicitar a portabilidade dos dados a outro fornecedor;
- Revogar o consentimento e solicitar a eliminação dos dados tratados com base nele;
- Obter informação sobre as entidades com as quais seus dados foram compartilhados.

## 8. Contato

Para exercer os direitos acima ou tirar dúvidas sobre esta política, entre em contato: **danielfercope@gmail.com**.

## 9. Alterações nesta política

Esta política pode ser atualizada periodicamente para refletir mudanças no aplicativo ou na legislação aplicável. A data da última atualização está sempre indicada no topo deste documento.
