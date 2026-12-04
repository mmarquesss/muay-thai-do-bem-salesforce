# Planner Fase 1 — Passo a passo manual

Roteiro para executar à mão o [plano de ação da Fase 1](plano-acao-fase1.md). Marque `[x]` em cada caixa conforme for concluindo.
Os caminhos de clique são do Lightning Experience. Os códigos (A1, B3, C2…) são os mesmos do plano.

**Regras de ouro**
- Sempre na Sandbox `devmtdb`. Nada de produção nesta fase.
- Antes de excluir qualquer coisa, exporte para CSV (passo 0.3).
- Uma mudança de cada vez: depois de cada uma, rode o teste do "Pronto quando".
- Anote o que fez na coluna *Notas* ou num comentário da issue correspondente no GitHub.

---

## Semana 0 — Decisões (30 min, antes de tocar na org)

- [ ] **0.1 Responder às 6 perguntas** da seção 8 do plano e anotar as respostas no fim deste arquivo:
  - [ ] Fonte da verdade: `devmtdb` ou `mtb`?
  - [ ] Na Sandbox: só dados fictícios? Já há algum dado real de jovem lá?
  - [ ] A meta 1.200 do card é o histórico de 12 anos ou um erro?
  - [ ] Existe outra cópia do repositório com os commits perdidos?
  - [ ] De qual produção é a `devmtdb`? Ela já tem as licenças Power of Us?
  - [ ] Quem é o dono de cada trilha (A, B, C, D)?
- [ ] **0.2 Instalar e atualizar as ferramentas** (Terminal):
  ```bash
  npm install -g @salesforce/cli@latest
  ```
  ```bash
  cd ~/Documents/muay-thai-do-bem-salesforce && npm install
  ```
- [ ] **0.3 Backup inicial da Sandbox.** Setup → busque **Data Export** → *Export Now* → marque *Include all data* → *Start Export*. Baixe o .zip quando chegar o e-mail e guarde **fora** da pasta do Git.

---

## Semana 1 — Ambiente e repositório (Trilha C)

### C1 · Procurar os commits perdidos
- [ ] Em cada outro computador ou pasta onde você já mexeu no projeto, abra o Terminal dentro dela e rode:
  ```bash
  git log --oneline --all | grep -E "f69cdc5|58991df|6f48657|ba76678|3a13537|6141957"
  ```
- [ ] **Se aparecer:** envie esse histórico numa branch separada:
  ```bash
  git push origin HEAD:recover/fase-0-1
  ```
- [ ] **Se não aparecer em lugar nenhum:** comente na issue #19 "Commits citados em #6, #8, #11–#13 perdidos; a fonte passa a ser o retrieve da devmtdb".

### C2 · Autenticar a `devmtdb`
- [ ] Rode o comando abaixo. O navegador abre; entre com o seu usuário da Sandbox.
  ```bash
  sf org login web -a devmtdb -r https://test.salesforce.com
  ```
- [ ] Confira que ela aparece como *Connected*:
  ```bash
  sf org list
  ```
- [ ] Anote a versão de API da Sandbox (linha *Api Version*):
  ```bash
  sf org display -o devmtdb
  ```
- [ ] Defina a `devmtdb` como org padrão do projeto:
  ```bash
  cd ~/Documents/muay-thai-do-bem-salesforce && sf config set target-org devmtdb
  ```

**Pronto quando:** `sf org list` mostra `devmtdb` como *Connected*.

### C2b · Comparar `mtb` × `devmtdb`
- [ ] Liste os objetos customizados de cada org:
  ```bash
  sf org list metadata -m CustomObject -o devmtdb > /tmp/obj-devmtdb.txt
  ```
  ```bash
  sf org list metadata -m CustomObject -o mtb > /tmp/obj-mtb.txt
  ```
- [ ] Compare os dois arquivos:
  ```bash
  diff /tmp/obj-mtb.txt /tmp/obj-devmtdb.txt
  ```
- [ ] Anote o que só existe na `mtb`. Recrie isso na `devmtdb` à mão ou por deploy, numa etapa à parte.

---

## Semana 1 — Correção NPSP: parcelas de doação (A1)

- [ ] **1. Achar a regra.** Setup → **Object Manager** → **Opportunity** → **Validation Rules**. Abra as regras e procure `CampaignId` na fórmula. Anote o nome da regra.
- [ ] **2. Ver se há outra checagem.** Setup → **Flows**: procure Flows de Opportunity que exijam campanha.
- [ ] **3. Editar a fórmula** (botão *Edit*). Se a fórmula for só `ISBLANK(CampaignId)`, troque por:
  ```
  AND(
    ISBLANK(CampaignId),
    ISBLANK(npe03__Recurring_Donation__c)
  )
  ```
  Se ela tiver outras condições, deixe-as como estão e acrescente `ISBLANK(npe03__Recurring_Donation__c)` dentro do `AND`.
- [ ] **4.** No campo *Description*, escreva: "Exige campanha em doações avulsas; parcelas de Doação Recorrente herdam a campanha da RD." → **Save**.
- [ ] **5. Testar.** Abra um doador de teste → **Doações recorrentes** → **Novo**:
  - Valor R$ 200, Mensal, Dia 5
  - Campanha "Apadrinhamento 2027" (crie a campanha antes, se não existir)
  - Salve.
- [ ] **6.** Abra a RD → lista *Oportunidades*: as parcelas futuras devem estar lá, todas com a campanha.
- [ ] **7.** Crie uma Opportunity avulsa **sem** campanha: deve bloquear, com a mensagem em português.
- [ ] **8.** App Launcher → **NPSP Settings** → **System Tools** → **Health Check** → *Run Health Check*.

**Pronto quando:** as parcelas são geradas, a doação avulsa sem campanha é bloqueada e o item de `CampaignId` passa no Health Check.

---

## Semana 2 — Painel *Início & Impacto* (A2, A3, A4)

### A2 · Card "Jovens atendidos"
- [ ] Abra o app **MTDB** → aba **Início & Impacto** → ⚙ → **Edit Page**. Clique no card e anote o componente (relatório? LWC?) e de onde vem a meta.
- [ ] Se for relatório: abra o relatório e anote os filtros (Record Type, Status, núcleo, período, "Meus" ou "Todos").
- [ ] Descubra por que dá 11. Rode o SOQL da seção 7 do plano no **Developer Console** → aba *Query Editor*.
- [ ] Aplique a decisão de 0.1:
  - [ ] Renomeie o card para "Jovens ativos" com meta 30.
  - [ ] Se o 1.200 for o histórico, crie outro card, "Jovens impactados (12 anos)".
- [ ] Clique em **Save** e depois em **Activate**, se a página pedir.

**Pronto quando:** o número do card bate com o SOQL e a meta é 30.

### A3 · Texto e tipo do alerta de evasão
- [ ] No mesmo Edit Page, troque o texto do alerta para: "Frequência **escolar** abaixo de 75% (último acompanhamento mensal)".
- [ ] Confirme o API name do campo: Object Manager → Contact → **Fields & Relationships** → busque "Frequência". Anote se é `Frequencia_Escolar__c` ou `Ultima_Frequencia_Escolar__c`.
- [ ] Deixe a fila "Sem treino há 30+ dias" para depois de existir chamada (presenças). Por enquanto, só anote a pendência.

### A4 · Badge "Família acionada" × "Último contato: Nunca"
- [ ] Descubra de onde vem o badge (campo, Task ou status) e de onde vem "Último contato".
- [ ] Teste: num jovem da fila, crie uma Task "Contatar a família", com resultado na descrição, e marque como **Concluída**.
- [ ] Recarregue o painel. "Último contato" deve mostrar a data de hoje.
- [ ] Se continuar "Nunca": anote que o componente não lê as Tasks. A correção do componente fica para a Fase 3 (Flow e LWC).

**Pronto quando:** nenhum jovem aparece com "Família acionada" e "Nunca" ao mesmo tempo.

---

## Semana 2 — Limpeza de dados (A5, B2)

### A5 · As 3 Households vazias
- [ ] **Developer Console** → *Query Editor*:
  ```sql
  SELECT Id, Name, CreatedDate FROM Account
  WHERE RecordType.DeveloperName = 'HH_Account'
  AND Id NOT IN (SELECT AccountId FROM Contact)
  ```
- [ ] Para cada uma das 3, abra a conta e confira se a lista relacionada está vazia em: Oportunidades, Doações recorrentes, Afiliações, Atividades, Arquivos.
  - [ ] Conta 1: ______________
  - [ ] Conta 2: ______________
  - [ ] Conta 3: ______________
- [ ] Faça o backup em CSV:
  ```bash
  sf data query -o devmtdb -r csv -q "SELECT Id, Name, CreatedDate, CreatedBy.Name FROM Account WHERE RecordType.DeveloperName = 'HH_Account' AND Id NOT IN (SELECT AccountId FROM Contact)" > ~/Desktop/backup-households-vazias.csv
  ```
- [ ] Se as listas estiverem vazias: abra cada conta → ▼ → **Delete**. Ela vai para a Lixeira e fica recuperável por 15 dias.
- [ ] Rode o Health Check de novo.

### B2 · Sanear os 37 contatos
- [ ] Veja quantos contatos há por Record Type:
  ```sql
  SELECT RecordType.Name, COUNT(Id) FROM Contact GROUP BY RecordType.Name
  ```
- [ ] Liste os jovens com dados faltando (troque `JOVEM` pelo DeveloperName do Record Type, que fica em Object Manager → Contact → Record Types):
  ```sql
  SELECT Id, Name, Birthdate, Nucleo__c, Nivel_Escolar__c, Data_Ingresso__c, Etapa_Trilha__c
  FROM Contact WHERE RecordType.DeveloperName = 'JOVEM'
  ```
- [ ] Para cada jovem de teste, corrija:
  - [ ] Nível Escolar preenchido e compatível com a idade (Fundamental II ≈ 11–14 anos; Médio ≈ 15–17 anos)
  - [ ] Data de ingresso posterior ao nascimento e sem nenhuma certificação CBMT anterior a ela
  - [ ] Graduação compatível com o tempo de programa
  - [ ] Núcleo preenchido
- [ ] Contatos avulsos sem papel: dê a eles Record Type e Household, ou exclua (depois do backup 0.3).

---

## Semana 3 — NPSP: gênero e relacionamentos (A6)

- [ ] Decida o campo de gênero: `Gender Identity` (padrão) ou um campo novo `Genero__c`.
  - Se for criar: Object Manager → Contact → Fields → **New** → Picklist → valores Feminino / Masculino / Outro / Prefiro não informar → *Description* preenchida.
- [ ] App Launcher → **NPSP Settings** → **Relationships** → **Relationships** → *Edit*:
  - [ ] *Reciprocal Method* = **List Setting**
  - [ ] *Gender Field* = o campo escolhido → **Save**
- [ ] **NPSP Settings** → **Relationships** → **Reciprocal Relationships** → cadastre:
  | Nome | Feminino | Masculino | Neutro |
  | --- | --- | --- | --- |
  | Mãe | Filha | Filho | Filho(a) |
  | Pai | Filha | Filho | Filho(a) |
  | Responsável legal | Dependente | Dependente | Dependente |
  | Avó / Avô | Neta | Neto | Neto(a) |
  | Mentor(a) | Mentorada | Mentorado | Mentorado(a) |
- [ ] Testar: numa responsável, crie um Relationship "Mãe" com um jovem do gênero masculino. No jovem, deve aparecer automaticamente "Filho".
- [ ] Rode o Health Check: a recomendação de gênero deve sumir.

---

## Semana 3 — List views de Contatos (A7)

Faça para cada list view: aba **Contatos** → ⚙ → **New** → nome → *Who sees this list view?* = **All users** ou grupo → **Save** → **Filtros**: *All contacts* + os filtros da tabela → **Save**.

- [ ] Jovens ativos — Butantã (Record Type = Jovem, Status = Ativo, Núcleo = Butantã)
- [ ] Jovens ativos — Taboão
- [ ] Jovens em risco (Status = Em risco)
- [ ] Responsáveis
- [ ] Doadores
- [ ] Instrutores / Professores
- [ ] Em cada list view: **Select Fields to Display** → Nome, Núcleo, Status, Frequência escolar, Última presença.
- [ ] Fixe a principal: abra a list view → ícone de alfinete (*Pin*).

---

## Semanas 4–5 — Segurança (B6)

> Faça nesta ordem. Mudar a OWD dispara um recálculo de compartilhamento que pode levar alguns minutos.

- [ ] **Papéis.** Setup → **Roles** → monte a árvore:
  ```
  Diretoria
  ├── Coordenação Butantã
  ├── Coordenação Taboão
  └── Captação
  ```
- [ ] **Usuários de teste** (Setup → Users → New), um para cada papel. Use os e-mails que você já tem.
- [ ] **OWD.** Setup → **Sharing Settings** → *Edit*:
  - Account e Contact = **Private**
  - `Nucleo__c` = **Public Read Only**
  - `Despesa__c` = **Private**
  - → **Save**
- [ ] **Sharing Rules.** Na mesma tela → *Contact Sharing Rules* → **New**:
  - "Jovens Butantã → Coordenação Butantã" (critério Núcleo = Butantã, Read/Write)
  - Faça o mesmo para Taboão.
- [ ] **Permission Sets.** Setup → Permission Sets → crie `MTB_Programa`, `MTB_Captacao` e `MTB_Gestao`.
  - Em `MTB_Captacao`: **Field Permissions** do Contact **sem** acesso a Nível Escolar, Frequência, Curso Superior, campos de saúde, consentimento e gênero; **Object Settings** de `Acompanhamento_Escolar__c` **sem** acesso.
- [ ] **Permission Set Groups.** Agrupe os Permission Sets por persona e atribua aos usuários.
- [ ] **Teste com *Login As*.** Ative em Setup → *Login Access Policies* → "Administrators Can Log in as Any User". Depois, Setup → Users → **Login** ao lado do usuário:
  | Usuário | Deve conseguir | Não deve conseguir | OK? |
  | --- | --- | --- | --- |
  | Coord. Taboão | Ver e editar jovens de Taboão | Ver jovens de Butantã | [ ] |
  | Coord. Butantã | Ver e editar jovens de Butantã | Ver jovens de Taboão | [ ] |
  | Captação | Ver doadores e RDs | Ver frequência e nível escolar (nem em relatório) | [ ] |
  | Diretoria | Ver os 30 jovens | — | [ ] |
- [ ] Copie esta tabela, já preenchida, para `docs/seguranca.md`.

---

## Semanas 5–6 — 30 jovens fictícios (B3)

- [ ] **Monte a planilha** (Google Sheets ou Excel) com **uma linha por família**:
  | Coluna | Exemplo |
  | --- | --- |
  | Contact1 First/Last Name (responsável) | Ana / Souza Teste |
  | Contact1 Email / Phone | ana.teste@example.com |
  | Contact2 First/Last Name (jovem) | Lucas / Souza Teste |
  | Contact2 Birthdate | 2011-03-10 |
  | Contact2 Núcleo | Taboão |
  | Contact2 Nível Escolar | Fundamental II |
  | Contact2 Data Ingresso | 2025-02-01 |
  | Contact2 Etapa Trilha | Iniciante |
- [ ] 15 linhas de Butantã e 15 de Taboão. Inclua estes casos de borda:
  - [ ] 2 jovens que vão receber acompanhamento com frequência < 75%
  - [ ] 1 egresso com `Data_Saida__c`
  - [ ] 1 jovem com 18 anos ou mais, nível Superior e Curso Superior preenchido
  - [ ] 2 irmãos na mesma família (repita o Contact1)
- [ ] Use sobrenomes com "Teste" e e-mails `@example.com`. Assim, nenhum dado parece real.
- [ ] Salve como CSV UTF-8.
- [ ] **Carga piloto com 3 linhas:** App Launcher → **NPSP Data Imports** → *Import* → escolha o CSV → mapeie os campos customizados (Advanced Mapping, se os campos não aparecerem) → **Begin Data Import Process** → *Dry Run* → corrija os erros → **Start Import**.
- [ ] Confira as 3 famílias (Household + 2 contatos). Depois, carregue as outras 27.
- [ ] Crie os Relationships Responsável ↔ Jovem: à mão, ou por Data Import com Relationship mapeado.
- [ ] Lance 1 `Acompanhamento_Escolar__c` por jovem (os 2 casos de borda com 70%).
- [ ] Guarde o CSV em `data/jovens-ficticios.csv` no repositório.

**Pronto quando:** o card "Jovens ativos" mostra 30, há 15 jovens por núcleo e nenhum Household duplicado.

---

## Semanas 7–8 — Homologar matrícula e alertas (B4, B5)

### B4 · Fluxo *Matrícula de jovem*
Logado como **Coordenador(a) de Taboão** (*Login As*):

| # | Faça | Esperado | OK? | Notas |
| --- | --- | --- | --- | --- |
| 1 | Matrícula completa com aceite LGPD | Household, Jovem (núcleo, ingresso, Jornada = Ingresso, Trilha = Iniciante), Responsável, Relationship, 1º Acompanhamento, consentimento `v1.0-2026-11` gravado | [ ] | |
| 2 | Não marcar o aceite LGPD | Não avança ou não ativa | [ ] | |
| 3 | Data de saída anterior ao ingresso, na última tela | Mensagem de erro e **nenhum** registro criado (procure o nome em Contatos) | [ ] | |
| 4 | Responsável que já existe | Usa o existente, sem duplicar | [ ] | |
| 5 | Irmão de jovem já matriculado | Mesmo Household | [ ] | |
| 6 | Sem núcleo | Bloqueia | [ ] | |
| 7 | Tentar escolher Butantã | Não consegue | [ ] | |

- [ ] Para cada jovem criado no teste 1, anote **onde** ficaram versão do termo, data e quem aceitou. Isso vai para `docs/lgpd.md`.
- [ ] Se o teste 3 deixar registros pela metade, anote. A correção é juntar todas as gravações numa etapa só, no fim do Flow (Setup → Flows → *Matrícula de jovem* → nova versão).

### B5 · Alertas de evasão
| # | Faça | Esperado | OK? |
| --- | --- | --- | --- |
| 1 | Acompanhamento com 70% para um jovem de Taboão | Task para a Coord. Taboão + e-mail + Status "Em risco" | [ ] |
| 2 | Acompanhamento com 80% | Nada acontece | [ ] |
| 3 | Repetir o caso 1 no mesmo jovem | Não cria uma 2ª Task | [ ] |
| 4 | Mudar o limiar em Setup → Custom Metadata Types → `MTB_Parametro__mdt` para 80% e lançar 78% | Gera o alerta | [ ] |

- [ ] Volte o limiar para 75% no fim.

---

## Semana 8 — Versionar no Git (C3, C4, C5)

- [ ] Crie a branch:
  ```bash
  cd ~/Documents/muay-thai-do-bem-salesforce && git checkout -b feature/fase-1-retrieve
  ```
- [ ] Crie o arquivo `manifest/package.xml` com o conteúdo abaixo. Troque `<!-- ... -->` pelos nomes reais.
  ```xml
  <?xml version="1.0" encoding="UTF-8"?>
  <Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <types><members>Nucleo__c</members><members>Aula__c</members><members>Presenca__c</members>
      <members>Certificacao_CBMT__c</members><members>Acompanhamento_Escolar__c</members>
      <members>Declaracao_Conflito__c</members><members>Despesa__c</members>
      <members>MTB_Parametro__mdt</members><name>CustomObject</name></types>
    <types><members>Contact.*</members><members>Account.*</members><members>Opportunity.*</members><name>CustomField</name></types>
    <types><members>Contact.*</members><members>Account.*</members><members>Opportunity.*</members><name>RecordType</name></types>
    <types><members>Contact.*</members><members>Opportunity.*</members><name>ValidationRule</name></types>
    <types><members>*</members><name>Flow</name></types>
    <types><members>*</members><name>FlexiPage</name></types>
    <types><members>*</members><name>CustomApplication</name></types>
    <types><members>*</members><name>CustomTab</name></types>
    <types><members>*</members><name>PermissionSet</name></types>
    <types><members>*</members><name>PermissionSetGroup</name></types>
    <types><members>*</members><name>CustomMetadata</name></types>
    <types><members>*</members><name>LightningComponentBundle</name></types>
    <types><members>*</members><name>ApexClass</name></types>
    <version>67.0</version>
  </Package>
  ```
  Troque `67.0` pela versão anotada em C2. Se o wildcard `Contact.*` não funcionar para CustomField, liste os campos pelo nome (ex.: `Contact.Nucleo__c`).
- [ ] Faça o retrieve:
  ```bash
  sf project retrieve start -x manifest/package.xml -o devmtdb
  ```
- [ ] Apague tudo o que tiver prefixo `npsp__`, `npe01__`, `npe03__`, `npe4__`, `npe5__` ou `npo02__` dentro de `force-app/`. Isso é do pacote NPSP e não entra no repositório.
- [ ] Confira o que veio:
  ```bash
  git status
  ```
- [ ] Ajuste os arquivos de configuração:
  - [ ] `sfdx-project.json`: `sourceApiVersion` = versão da Sandbox; `sfdcLoginUrl` = `https://test.salesforce.com`
  - [ ] `config/project-scratch-def.json`: `orgName` = "Muay Thai do Bem"; acrescente `"language": "pt_BR"` e `"country": "BR"`
  - [ ] `package.json`: `"name": "muay-thai-do-bem-salesforce"`
- [ ] Faça o commit e o push, e abra o PR:
  ```bash
  git add -A && git commit -m "feat(fase-1): retrieve inicial da devmtdb + plano de ação"
  ```
  ```bash
  git push -u origin feature/fase-1-retrieve
  ```
  ```bash
  gh pr create --fill --base main
  ```
- [ ] Feche a issue #19 com o link do PR.
- [ ] Escreva os documentos que faltam. Pode ser um por vez, 1 página cada:
  - [ ] `docs/decisoes/002-fonte-da-verdade.md` (a decisão de 0.1)
  - [ ] `docs/decisoes/003-dados-reais-x-ficticios.md`
  - [ ] `docs/seguranca.md` (a tabela da semana 4–5)
  - [ ] `docs/lgpd.md` (o que você anotou no B4)
  - [ ] `docs/kpis.md` (definição de cada card do painel)
  - [ ] `README.md` do projeto (o que é, aviso de dados fictícios, como montar o ambiente)

---

## Semanas 1–12 em paralelo — Processos e governança (D1, D2)

### D1 · Oficinas de processo (1 por núcleo, ~2 h)
- [ ] Butantã — data: ____/____  ·  Taboão — data: ____/____
- [ ] Para cada processo, preencha: *Quem faz? Quando? Onde anota hoje? Onde vai anotar no Salesforce?*
  - [ ] Matrícula
  - [ ] Chamada do treino
  - [ ] Boletim e frequência escolar (quem traz e quando)
  - [ ] Contato com a família (quem liga e o que registra)
  - [ ] Saída do jovem e egresso
  - [ ] Despesa do núcleo
  - [ ] Doação e agradecimento
- [ ] Salve em `docs/processos/butanta.md` e `docs/processos/taboao.md`.

### D2 · Governança (fora do Salesforce)
- [ ] Estatuto revisado e registrado em cartório
- [ ] CNPJ ativo e com a atividade correta
- [ ] Diretoria e conselhos com ata de eleição (vira o cadastro da US01)
- [ ] Encarregado de dados (LGPD) nomeado
- [ ] Termo de consentimento `v1.0-2026-11` e política de privacidade revisados por um advogado
- [ ] Pedido de elegibilidade ao Power of Us enviado: data ____/____
- [ ] Licenças recebidas: ____ · Pessoas que vão usar: ____

---

## Semanas 9–10 — Treinamento (D3)

- [ ] Agende 3 sessões de 1h30 na `devmtdb`, com os dados fictícios:
  | Sessão | Público | Roteiro | Exercício | Data | Feito |
  | --- | --- | --- | --- | --- | --- |
  | 1 | Coordenadores | App MTDB → list views fixadas (não usar a *Intelligence View*) → matrícula → acompanhamento → fila de evasão → concluir Task de contato | Matricular 1 jovem, lançar 70%, concluir a Task | | [ ] |
  | 2 | Captação | Doador → RD por nível → campanha → parcelas | Criar uma RD Padrinho e mostrar as parcelas | | [ ] |
  | 3 | Diretoria | Painel *Início & Impacto*: o que é cada card e a sua meta | Explicar 3 cards em voz alta | | [ ] |
- [ ] Mande para cada pessoa o manual de 1 página da persona dela e o vídeo tutorial do painel.
- [ ] Peça nota de 1 a 5 no fim. Meta: ≥ 4.

---

## Semanas 11–12 — Handoff (D4) e ida para produção

- [ ] Escreva `docs/runbook-admin.md` com a rotina:
  - [ ] Todo mês: NPSP Health Check
  - [ ] Toda semana: Data Export
  - [ ] Todo trimestre: revisar usuários e licenças
  - [ ] Como mudar um limiar em `MTB_Parametro__mdt`
- [ ] Nomeie o administrador responsável na ONG: ______________
- [ ] **Só se o D2 estiver todo marcado:**
  - [ ] Deploy na produção:
    ```bash
    sf project deploy start -x manifest/package.xml -o <alias-producao>
    ```
  - [ ] Repita a segurança (semanas 4–5) e o teste de *Login As*
  - [ ] Termo LGPD assinado por cada responsável (papel ou digital), arquivado
  - [ ] Carregue os 30 jovens **reais** pela tela *Matrícula de jovem*, um a um, para gravar o consentimento de cada um
  - [ ] Rode o Health Check na produção

---

## Respostas da Semana 0

| Pergunta | Resposta | Data |
| --- | --- | --- |
| Fonte da verdade | | |
| Dados reais na Sandbox? | | |
| Meta 1.200 | | |
| Commits perdidos | | |
| Produção / Power of Us | | |
| Donos das trilhas | | |
