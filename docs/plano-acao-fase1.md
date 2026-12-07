# Plano de Ação — Fase 1 (Fundação, 0–3 meses)

**Projeto:** Instituto Esportivo Muay Thai do Bem · app Salesforce `MTDB` · Sandbox `devmtdb`
**Data da análise:** 27/11/2026 · **Base:** commit `19783ad` (`main`) + validação prática na Sandbox
**Status:** proposta para aprovação. Nenhuma alteração de metadado ou dado foi feita na org.

> Itens marcados com ⚠️ **exigem confirmação explícita** antes de executar (destrutivos, envolvem dados reais de menores ou mudam comportamento em produção).

---

## 1. Resumo executivo

1. **O repositório não tem nada do que já foi construído.** O `main` tem um único commit (`19783ad`), sem `force-app/`. As issues fechadas #6, #8, #11, #12 e #13 citam commits (`ba76678`, `3a13537`, `6141957`, `f69cdc5`, `58991df`, `6f48657`) que **não existem no GitHub**. Ou ficaram numa cópia local que não foi enviada, ou se perderam. Hoje, o código da solução está só nas orgs.
2. **Há duas orgs com conteúdo diferente.** A org `mtb` (Developer Edition, autenticada no CLI) tem o NPSP e os 7 objetos customizados, mas nenhum app customizado, e os 21 contatos dela não têm Record Type. A Sandbox `devmtdb` (onde estão o app `MTDB`, o painel *Início & Impacto* e o fluxo *Matrícula de jovem*) **não está autenticada no CLI**. É preciso escolher qual org é a fonte da verdade antes de qualquer retrieve.
3. **Cadastrar os 30 jovens reais esbarra em três bloqueios:** o RNF01 (só dados fictícios), o modelo de segurança ainda aberto (issue #16, US33/US34) e o estatuto/LGPD (etapa 2 da Fase 1). Proposta: carregar 30 jovens **fictícios** na `devmtdb` agora, e carregar os reais só em produção, depois do estatuto, do aceite LGPD de cada responsável e do sharing por núcleo.
4. **Correções técnicas rápidas e de baixo risco:** a regra `CampaignId` em Opportunity, o texto do alerta de evasão, a meta "1.200" do card, as list views de Contatos e o campo de gênero do NPSP.

---

## 2. Fontes lidas

| Arquivo | O que tem | Observação |
| --- | --- | --- |
| `README.md` | Texto padrão do template SFDX | Não fala do projeto, nem do aviso de dados fictícios (RNF01), nem de como montar o ambiente |
| `docs/requisitos.md` | 35 histórias, 8 RNFs, decisões em aberto | Fases técnicas 0–7, que não são as fases do plano de estruturação |
| `sfdx-project.json` | `force-app` default, API `67.0`, `sfdcLoginUrl` = `login.salesforce.com` | Login de sandbox é em `test.salesforce.com`; a org `mtb` já está na API 68.0 |
| `config/project-scratch-def.json` | Developer, `orgName` "marlonmarques company", sem NPSP, sem idioma/país | Não reproduz a org do projeto (RNF07) |
| `package.json` | Lint/Jest/Prettier/Husky padrão, nome `salesforce-app` | Ok para LWC (Fase 5); nome genérico |
| `scripts/apex/hello.apex`, `scripts/soql/account.soql` | Exemplos do template | Nenhum script do projeto (`setup.sh`, cargas, queries de verificação) |
| `.vscode/*` | Extensões e Replay Debugger padrão | Ok |
| `.forceignore` / `.gitignore` | Padrão | `.forceignore` ignora `package.xml`: usar `manifest/` só com `-x` |
| Issues do GitHub (#1–#53) | Fase 0 e 1.1–1.5 fechadas, 1.6–1.11 abertas | Os commits citados nos fechamentos não estão no repositório |

---

## 3. Cruzamento: repositório × Sandbox × plano de estruturação

### 3.1 Alinhado

| Tema | Evidência |
| --- | --- |
| Modelo de conta Household (NPSP) | Health Check ok; US10 e US21 contam com Household |
| Record Type de jovem + campos escolares/profissionais/trilha CBMT | US22, US25, US27; issue #12 (12 campos no Contact) |
| KPIs sociais e metas | US05–US11 têm as mesmas metas do plano (> 80%, 100%, > 30%, > 40%, 5 instrutores, +60 famílias, < R$ 350) |
| Meta de captação | US18 (R$ 236 mil/ano). O painel mostra R$ 19.600/mês. A conta exata é R$ 19.667, então a meta mensal fica R$ 800/ano abaixo |
| Alerta de frequência escolar < 75% | US26 |
| Doação recorrente com geração de parcelas | US14, que é exatamente o que a falha de `CampaignId` bloqueia |
| Matrícula guiada em etapas | US21 (`MTB_Matricula_Jovem`) |
| 2 núcleos (Butantã, Taboão) | US02, US13, US17, US33 |

### 3.2 Divergente

| # | Divergência | Repositório / requisitos | Sandbox / contexto | Ação |
| --- | --- | --- | --- | --- |
| D1 | Numeração de fases | Fases técnicas 0–7. A "Fase 1" é a construção do modelo de dados | "Fase 1 — Fundação" é a de negócio (0–3 meses): processos, estatuto, NPSP, 30 jovens, treinamento | Tabela de equivalência na seção 4 |
| D2 | Quantidade de jovens | US33: 30 jovens (15 + 15). RNF01: só fictícios | Card "Jovens atendidos" mostra 11 com **meta 1.200**; há cerca de 12 jovens de teste | A2 |
| D3 | Campo de frequência escolar | US25/US26: `Frequencia_Escolar__c`. Issue #12: `Ultima_Frequencia_Escolar__c` | Painel cita `Contact.Frequencia_Escolar__c` | Confirmar o API name real na `devmtdb` e unificar a documentação |
| D4 | Tipo de evasão | US23 = **treino** (sem presença há 30 dias). US26 = **escola** (< 75%) | O alerta fala de "frequência abaixo de 75% **nos núcleos**", mas usa o campo escolar | A3 |
| D5 | Nome do Record Type | "Jovem" (US15, US35). RNF08: label com acento | `Beneficiario (Jovem)` sem acento | Mudar o label para "Beneficiário (Jovem)" (o DeveloperName fica igual). Antes, conferir filtros e Flows que usam o label |
| D6 | Prefixo | `MTB_` (Permission Sets, Flows, mdt) | App `MTDB` | Registrar no ADR qual prefixo vale (sugestão: manter `MTB_` nas APIs e `MTDB` só como nome do app) |
| D7 | Ambiente | RNF02: limite de 5 MB da Developer org; README fala em scratch orgs | O trabalho está numa Sandbox | Atualizar o RNF02 com o limite da Sandbox e registrar a topologia de orgs |
| D8 | Histórico Git | Issues fechadas citam 6 commits | O GitHub tem só `19783ad` | C1 |
| D9 | Matrícula | US21 não fala de LGPD | O fluxo tem a etapa *Consentimento LGPD*, termo `v1.0-2026-11`, e bloqueia a ativação sem aceite | Incluir na US21 (ou criar US36) e documentar em `docs/lgpd.md` |
| D10 | Licenças | Personas usam licença *Salesforce Platform* e *Experience Cloud* | Power of Us concede licenças Enterprise | Fazer o inventário de licenças (D2 da trilha D) |

### 3.3 Ainda não documentado no repositório

- Painel *Início & Impacto*: fonte de cada card, filtros e metas (a meta "1.200" não aparece em lugar nenhum).
- Badges da fila de evasão ("Família acionada", "Último contato") e de onde vem cada um.
- Consentimento LGPD: onde ficam guardados versão do termo, data, quem aceitou e como se revoga.
- Configurações do NPSP: Household, Relationships (reciprocidade, campo de gênero), parcelas de Recurring Donations, regra de `CampaignId`.
- List views de Contatos e o aviso sobre a *Intelligence View*.
- Etapa 1 (mapeamento de processos) e etapa 2 (estatuto, CNPJ, governança, encarregado LGPD) do plano.
- Documentos que as issues dão como concluídos, mas que faltam: ERD (#6), `docs/decisoes/001-npsp-vs-nonprofit-cloud.md` (#8), e ainda `docs/seguranca.md`, `docs/automacoes.md`, `scripts/setup.sh`.
- Topologia de orgs: `mtb` (DE), `devmtdb` (Sandbox), produção Power of Us (existe? a Sandbox pressupõe uma produção).

---

## 4. Equivalência de fases

| Etapa da Fase 1 de negócio | Fases e issues técnicas do repositório | Trilha deste plano |
| --- | --- | --- |
| 1. Mapeamento de processos atuais | Não coberto (Fase 0 #5 cobriu requisitos, não o processo atual) | D1 |
| 2. Formalização do estatuto | Não coberto. É pré-requisito de produção e de licença Power of Us | D2 |
| 3. Configuração inicial do NPSP | 1.1–1.8 (#9–#16) e parte da Fase 2 (#20, recorrentes) | A1–A7, C1–C5 |
| 4. Cadastro dos 30 jovens | 1.9–1.10 (#17, #18) e Fase 3 (#29, matrícula e alertas) | B1–B6 |
| 5. Treinamento básico | 7.2 (#49, manuais por persona) | D3–D5 |

---

## 5. Plano de ação

Prioridades: **P0** = bloqueia outras trilhas ou é risco LGPD; **P1** = necessário para fechar a Fase 1; **P2** = melhoria.

### Trilha A — Correções técnicas na Org/NPSP

#### A1 · P0 · Liberar as parcelas de Doação Recorrente (regra de `CampaignId`)
- **Objetivo:** fazer o NPSP voltar a gerar parcelas automaticamente sem perder a exigência de campanha nas doações avulsas.
- **Pré-requisitos:** acesso de Admin à `devmtdb`; saber o nome da Validation Rule ou o ponto onde `CampaignId` é obrigatório (layout não bloqueia o NPSP, então deve ser uma regra).
- **Passos:**
  1. Setup → Object Manager → Opportunity → Validation Rules: achar a regra que testa `ISBLANK(CampaignId)`. Conferir também se há Flow ou Apex fazendo a mesma checagem.
  2. Abrir uma exceção para as parcelas: `AND(ISBLANK(CampaignId), ISBLANK(npe03__Recurring_Donation__c))`. Se houver Data Import do NPSP, ver se é preciso outra exceção.
  3. Fazer a campanha seguir para a parcela: preencher a campanha na Recurring Donation (`npe03__Recurring_Donation_Campaign__c`), que o NPSP copia para as parcelas.
  4. Descrever a mudança no campo *Description* da regra (RNF08) e incluir a regra no retrieve (C3).
- **Critério de aceite:** uma RD mensal de R$ 200 (nível Padrinho) com campanha "Apadrinhamento 2027" gera as parcelas futuras, todas com a campanha. Uma Opportunity avulsa sem campanha continua bloqueada, com a mensagem em português. O item `CampaignId` do NPSP Health Check passa.
- **Risco/dependência:** baixo. Se a regra tiver sido criada para um relatório de captação, combinar a exceção com quem cuida da captação.

#### A2 · P1 · Definir o card "Jovens atendidos" (11 / meta 1.200)
- **Objetivo:** cada número do painel ter definição, fonte e meta documentadas.
- **Pré-requisitos:** acesso ao relatório-fonte do card (ou ao LWC/fórmula).
- **Passos:**
  1. Abrir o componente e anotar o relatório, os filtros (Record Type, `Status_Programa__c`, núcleo, período) e a origem da meta (fixa no componente, em Custom Metadata ou no relatório).
  2. Explicar por que dá 11 se há cerca de 12 jovens de teste (um inativo? sem núcleo? de outro proprietário?).
  3. Decidir com a diretoria. Proposta: **"Jovens ativos"** com meta 30 (Fase 1) e, se for o caso, outro card **"Jovens impactados (histórico de 12 anos)"** com meta 1.200.
  4. Levar a meta para `MTB_Parametro__mdt` (RNF03) e registrar a definição em `docs/kpis.md`.
- **Critério de aceite:** o card mostra a mesma contagem que um SOQL de conferência (seção 7) e a meta bate com o plano de estruturação.
- **Risco/dependência:** precisa de uma decisão de negócio sobre o 1.200.

#### A3 · P1 · Separar evasão escolar de evasão de treino na fila de alertas
- **Objetivo:** não misturar falta na escola com falta no treino.
- **Pré-requisitos:** A2 (entender o componente); confirmar o API name do campo (D3).
- **Passos:**
  1. Corrigir o texto do alerta atual: "Frequência **escolar** abaixo de 75% (último acompanhamento mensal)".
  2. Criar um segundo grupo ou filtro: "Sem treino há 30+ dias" (`Ultima_Presenca__c` / `Frequencia_Treino_30d__c`, US23).
  3. Ler o limiar (75% / 30 dias) de `MTB_Parametro__mdt`, sem valor fixo no componente.
- **Critério de aceite:** um jovem com frequência escolar de 70% e presença no treino há 5 dias aparece só como escolar. Um jovem com 90% na escola e sem presença há 31 dias aparece só como treino.
- **Risco/dependência:** a regra de treino depende de `Presenca__c` alimentada (chamada). Sem chamada, todo jovem vira "sem treino", então só ativar depois de B5.

#### A4 · P1 · Corrigir o badge "Família acionada" com "Último contato: Nunca"
- **Objetivo:** só mostrar "Família acionada" quando houver um contato registrado.
- **Passos:**
  1. Descobrir de onde vem o badge (campo, Task aberta ou status) e de onde vem "Último contato" (`LastActivityDate`? Task concluída?).
  2. Regra proposta: **"Família acionada"** = existe Task "Contatar a família" **concluída** nos últimos N dias, com o resultado registrado. **"Último contato"** = data dessa Task. Com Task aberta, o badge é **"Contato pendente"**.
  3. Garantir que o Flow da US26 cria a Task para o coordenador do núcleo do jovem, sem duplicar (US23).
- **Critério de aceite:** nenhum jovem fica ao mesmo tempo com "Família acionada" e "Último contato: Nunca". Concluir a Task atualiza os dois na hora.
- **Risco/dependência:** a data de *Último contato* precisa de um registro de atividade, o que envolve treinamento (D3).

#### A5 · P1 · ⚠️ Limpar as 3 Contas de família vazias
- **Objetivo:** fechar o item de dados do NPSP Health Check e não inflar o KPI de famílias (US10).
- **Pré-requisitos:** backup; confirmação sua com a lista das 3 contas na mão.
- **Passos:**
  1. Listar as contas (SOQL na seção 7) e conferir se têm algo filho: Opportunities, Recurring Donations, Affiliations, Relationships, alocações GAU, Tasks ou arquivos.
  2. Exportar as 3 com os filhos para CSV (`sf data export tree` ou Data Loader) e guardar o arquivo fora do Git.
  3. **Com confirmação:** excluir (vão para a Lixeira, recuperáveis por 15 dias).
  4. Investigar a causa (carga de teste, contato apagado ou movido) para não acontecer de novo.
- **Critério de aceite:** Health Check sem a falha de "Contas de família vazias"; contagem de Households = famílias com pelo menos 1 contato.
- **Risco/dependência:** perder um vínculo de doação. Por isso, conferir os filhos antes.

#### A6 · P2 · Campo de gênero e reciprocidade de Relationships (NPSP)
- **Objetivo:** o NPSP criar o recíproco certo (Mãe → Filho/Filha, Responsável legal → Dependente).
- **Passos:**
  1. Escolher o campo: `Contact.GenderIdentity` (padrão) ou um `Genero__c` com picklist em português. Documentar a escolha como ADR curto.
  2. NPSP Settings → Relationships → *Gender Field*: apontar para o campo escolhido.
  3. Relationship Lookups em português: Mãe/Pai ↔ Filho/Filha; Avó/Avô ↔ Neto/Neta; Responsável legal ↔ Dependente; Mentor(a) ↔ Mentorado(a) (US27).
- **Critério de aceite:** criar "Mãe" de uma responsável para um jovem do gênero masculino gera o recíproco "Filho" automaticamente.
- **Risco/dependência:** gênero é dado pessoal de menor. Deixar fora da visibilidade da Captação (US34).

#### A7 · P2 · List views de Contatos
- **Objetivo:** tirar a confusão da *Intelligence View* e dos 37 registros misturados.
- **Passos:** criar e compartilhar por grupo as list views "Jovens ativos — Butantã", "Jovens ativos — Taboão", "Jovens em risco", "Responsáveis", "Doadores", "Instrutores/Professores", com filtro *Todos os contatos* (não "Meus") e por Record Type. Ensinar a fixar a list view padrão (D3).
- **Critério de aceite:** um coordenador abre Contatos e vê na primeira tela a lista de jovens do próprio núcleo.
- **Risco/dependência:** a visibilidade real depende do sharing (B6). A list view não é controle de acesso.

### Trilha B — Validação e carga dos 30 jovens + matrícula e evasão

#### B1 · P0 · ⚠️ Decidir o que é "cadastrar os 30 jovens"
- **Objetivo:** não colocar dado real de menor numa Sandbox sem base legal nem controle de acesso.
- **Proposta:**
  - **Agora, na `devmtdb`:** 30 jovens **fictícios** (15 Butantã + 15 Taboão) com responsáveis em Household, como nas US33/US05/US11, para homologar painel, matrícula, alertas e segurança.
  - **Depois, em produção (Power of Us):** os 30 jovens **reais**, só depois de: estatuto/CNPJ (D2) + termo LGPD assinado por cada responsável + sharing por núcleo (B6) + treinamento (D3).
- **Critério de aceite:** decisão registrada em ADR (`docs/decisoes/003-dados-reais-x-ficticios.md`) e RNF01 atualizado com a exceção da produção.
- **Risco/dependência:** se houver dado real hoje na `devmtdb`, ele precisa ser anonimizado ou apagado (⚠️ com confirmação).

#### B2 · P1 · Sanear os 37 contatos de teste
- **Objetivo:** base de teste coerente, para que os KPIs testados façam sentido.
- **Passos:**
  1. Classificar os 37 por Record Type (SOQL, seção 7): jovens, responsáveis, doadores, instrutor, professor, avulsos.
  2. Corrigir nos jovens de teste: idade × nível escolar (ex.: 12 anos no Ensino Médio), `Data_Ingresso__c` × idade × graduações CBMT (certificação antes do ingresso, idade incompatível com a etapa) e `Nivel_Escolar__c` em branco.
  3. Avulsos sem papel: atribuir Record Type e Household, ou ⚠️ excluir com confirmação.
  4. Avaliar uma validation rule nova: `Nivel_Escolar__c` obrigatório para Jovem ativo (vai junto com a US35).
- **Critério de aceite:** a query de consistência (seção 7) não retorna nada.
- **Risco/dependência:** baixo.

#### B3 · P1 · Gerar e carregar os 30 jovens fictícios (#17, #18)
- **Objetivo:** massa de dados reproduzível e versionada.
- **Passos:**
  1. Script de geração (Mockaroo ou Python) em `data/`: Household, responsável, jovem (núcleo, datas, nível escolar, etapa da trilha), Relationship, 3 meses de `Acompanhamento_Escolar__c` e presenças. Incluir casos de borda: 2 jovens < 75% na escola, 2 sem treino há 31+ dias, 1 egresso, 1 maior de 18 com Superior.
  2. Carga pelo NPSP Data Importer (Contact1 = responsável, Contact2 = jovem, mesmo Household) e depois `sf data import tree` para os objetos customizados.
  3. Testar primeiro com 3 registros, depois carregar os 30.
- **Critério de aceite:** 30 jovens ativos (15/15), 30 Households sem duplicata, card "Jovens ativos" = 30, KPIs de custo e retenção calculam com os exemplos da US05 e da US11.
- **Risco/dependência:** depende de A1 (se houver RDs) e A5. Ver a regra de duplicidade do NPSP na carga.

#### B4 · P1 · Homologar o fluxo *Matrícula de jovem* (US21 + LGPD)
- **Objetivo:** garantir que o fluxo cria tudo de uma vez, ou não cria nada.
- **Casos de teste:**
  | # | Cenário | Esperado |
  | --- | --- | --- |
  | 1 | Caminho feliz | Household, Jovem (núcleo, `Data_Ingresso__c`, Jornada = Ingresso, Trilha = Iniciante), Responsável, Relationship, 1º Acompanhamento e registro de consentimento |
  | 2 | Sem aceite LGPD | Não ativa. O jovem fica como pré-matrícula, ou nada é gravado (definir qual) |
  | 3 | Erro forçado na última etapa (ex.: validation rule) | Nada gravado pela metade (fault path, RNF04) e mensagem clara |
  | 4 | Responsável já existe | Usa o contato existente, sem duplicar |
  | 5 | Irmão de jovem já matriculado | Entra no mesmo Household |
  | 6 | Jovem sem núcleo / datas incoerentes | Bloqueia pelas validation rules da US35 |
  | 7 | Coordenador de Taboão matricula | Só pode escolher Taboão (depois de B6) |
- **Documentar em `docs/lgpd.md`:** campos do consentimento (versão `v1.0-2026-11`, data/hora, quem aceitou, canal, quem registrou), onde fica o PDF do termo assinado, como funciona a revogação e o que acontece com os dados depois dela.
- **Critério de aceite:** os 7 casos passam e ficam registrados em `docs/testes/matricula.md`.
- **Risco/dependência:** o caso 3 costuma falhar em Screen Flow quando os Create Records ficam em telas diferentes. Se falhar, juntar as gravações numa etapa só no fim do fluxo.

#### B5 · P1 · Homologar as regras de evasão (US23 e US26)
- **Objetivo:** cada jovem em risco gerar **uma** Task para o coordenador certo.
- **Passos:** rodar os cenários de aceite da US23 (31 dias, 10 dias, já em risco) e da US26 (70%, 80%, limiar alterado para 80% e 78%) com os dados de B3. Conferir quem recebe a Task, o e-mail e o `Status_Programa__c`.
- **Critério de aceite:** todos os cenários da US23/US26 passam; nenhuma Task duplicada depois de 2 execuções seguidas.
- **Risco/dependência:** a US23 precisa de chamada (`Presenca__c`). Até a US24 existir (Fase 5), definir quem lança a presença.

#### B6 · P0 · Segurança antes de dado real (US33, US34, issue #16)
- **Objetivo:** cada coordenador vê só o próprio núcleo e a Captação não vê dados escolares nem de saúde.
- **Passos:** OWD Private para Contact/Account, hierarquia Diretoria → Coordenação Butantã / Taboão e Diretoria → Captação, Sharing Rules por `Nucleo__c`, Permission Set Groups `MTB_Programa` / `MTB_Captacao` / `MTB_Gestao` e FLS nos campos escolares, de saúde e de consentimento. Testar com *Login As*.
- **Critério de aceite:** roteiro "posso / não posso" em `docs/seguranca.md` executado sem falha para as 3 personas.
- **Risco/dependência:** mudar a OWD recalcula o compartilhamento. Fazer primeiro na `devmtdb`.

### Trilha C — Sincronização e versionamento do SFDX

#### C1 · P0 · Recuperar o histórico perdido
- **Objetivo:** entender se os 6 commits citados nas issues ainda existem.
- **Passos:** procurar outra cópia local do repo (outra máquina, pasta "Documents - MacBook Air de Marlon", stash, reflog) e rodar `git cat-file -t f69cdc5` nela. Se achar, fazer push numa branch `recover/fase-0-1`. Se não achar, registrar na issue #19 que a fonte passa a ser o retrieve da org.
- **Critério de aceite:** commits recuperados no GitHub, ou registro de que se perderam.

#### C2 · P0 · Escolher a org fonte da verdade e autenticar a `devmtdb`
- **Passos:**
  1. Decidir (ADR 002, issue #19): **`devmtdb` é a fonte** (tem o app `MTDB`, o painel e o fluxo) e `mtb` fica como laboratório ou é desativada.
  2. Autenticar:
     ```bash
     sf org login web -a devmtdb -r https://test.salesforce.com
     ```
  3. Comparar as duas orgs: objetos, campos e Record Types de `mtb` × `devmtdb`. Levar para a `devmtdb` o que só existe na `mtb`.
- **Critério de aceite:** `sf org list` mostra `devmtdb` conectada e há uma tabela de diferenças entre as orgs na ADR.

#### C3 · P1 · Retrieve inicial versionado (#19)
- **Passos:**
  1. Branch `feature/fase-1-retrieve`.
  2. Criar `manifest/package.xml` só com metadado **não gerenciado**: CustomObject (7 objetos + campos customizados em Contact, Account e Opportunity), RecordType, ValidationRule, Layout, FlexiPage (*Início & Impacto*, páginas do jovem), CustomApplication `MTDB`, Flow (*Matrícula de jovem*, alertas), CustomMetadata `MTB_Parametro__mdt`, PermissionSet/Group, ListView, LWC/Apex se houver, pastas de Report/Dashboard.
  3. Rodar:
     ```bash
     sf project retrieve start -x manifest/package.xml -o devmtdb
     ```
  4. Revisar o diff e garantir que nada do namespace `npsp`/`npe*` entrou.
  5. Abrir um PR para `main`, com o checklist RNF08 (Description preenchida).
- **Critério de aceite:** `force-app/` no `main`, e um deploy de validação numa org limpa com NPSP passa:
  ```bash
  sf project deploy validate -x manifest/package.xml -o <org-limpa>
  ```
- **Risco/dependência:** metadado com referência a usuário ou ID fixo (dashboards com *running user*, filas). Tratar no PR.

#### C4 · P1 · Atualizar configuração do projeto
- `sfdx-project.json`: alinhar `sourceApiVersion` com a org (conferir a versão da `devmtdb`; a `mtb` está na 68.0) e mudar `sfdcLoginUrl` para `https://test.salesforce.com` enquanto a Sandbox for o alvo principal.
- `config/project-scratch-def.json`: `orgName` "Muay Thai do Bem", `language` pt_BR, `country` BR, `features` necessárias. Lembrar que o NPSP entra por instalação de pacote no `scripts/setup.sh` (RNF07).
- `package.json`: `name` `muay-thai-do-bem-salesforce`.
- **Critério de aceite:** PR revisado; `sf project deploy validate` continua passando.

#### C5 · P1 · Documentação que falta
- `README.md` do projeto: objetivo, aviso RNF01, topologia de orgs, como montar o ambiente.
- Recriar o que as issues dão como pronto: ERD (#6), `docs/decisoes/001-npsp-vs-nonprofit-cloud.md` (#8).
- Novos: `docs/decisoes/002-fonte-da-verdade-e-nucleo.md`, `003-dados-reais-x-ficticios.md`, `docs/seguranca.md`, `docs/automacoes.md`, `docs/lgpd.md`, `docs/kpis.md`.
- Em `docs/requisitos.md`: corrigir o nome do campo de frequência (D3), incluir LGPD na US21 (D9), atualizar o RNF02 (D7) e incluir como histórias novas: painel *Início & Impacto*, fila de evasão com badges, health check mensal do NPSP.

#### C6 · P2 · CI mínima antecipada (RNF06, #43)
- GitHub Action que roda `prettier:verify` e um deploy de validação a cada PR, sem esperar a Fase 5.
- **Dependência:** precisa de C3 e de um segredo de autenticação (JWT ou SFDX URL) que **você** cadastra no GitHub.

### Trilha D — Processos, governança, treinamento e handoff

#### D1 · P0 · Mapear os processos atuais (etapa 1)
- **Objetivo:** o sistema refletir como os núcleos trabalham de verdade.
- **Passos:** 1 oficina por núcleo (Butantã, Taboão) com coordenador e instrutor. Mapear o como é e o como deve ficar: matrícula, chamada, acompanhamento escolar (quem traz o boletim e quando), contato com a família, saída e egresso, despesas, doação e agradecimento. Resultado em `docs/processos/`.
- **Critério de aceite:** cada processo tem responsável, frequência e o registro correspondente no Salesforce.

#### D2 · P0 · Estatuto, governança, LGPD e licenças (etapa 2)
- **Objetivo:** liberar a produção e as licenças Power of Us.
- **Itens:** estatuto atualizado e registrado; CNPJ ativo; diretoria e conselhos formalizados (vira o dado da US01); encarregado de dados (LGPD) nomeado; política de privacidade e termo de consentimento `v1.0-2026-11` revisados por jurídico; pedido de elegibilidade Power of Us; inventário de licenças × personas (D10).
- **Critério de aceite:** produção liberada, com o número de licenças suficiente para as personas.
- **Risco/dependência:** processo externo e sem prazo garantido. É o caminho crítico da carga real (B1).

#### D3 · P1 · Treinamento básico (etapa 5)
- **Público e conteúdo:**
  | Persona | Conteúdo | Exercício prático (na `devmtdb`, com dados fictícios) |
  | --- | --- | --- |
  | Coordenador(a) | Navegação no app `MTDB`, list views (e por que não usar a *Intelligence View*), matrícula, acompanhamento escolar, fila de evasão, registrar contato com a família | Matricular 1 jovem, lançar 1 acompanhamento < 75%, concluir a Task de contato |
  | Captação | Doador, RD por nível, campanha, alocação GAU | Criar uma RD Padrinho e conferir as parcelas |
  | Diretoria | Painel *Início & Impacto*, leitura dos KPIs, assinatura do painel | Explicar cada card e a sua meta |
- **Materiais:** manual curto por persona (issue #49) e vídeos tutoriais de tela (já existe um do *Início & Impacto*).
- **Critério de aceite:** cada pessoa conclui o exercício sem ajuda. Satisfação ≥ 4/5.

#### D4 · P1 · Handoff e rotina de administração
- Runbook do Admin: NPSP Health Check mensal, exportação semanal de dados (Data Export), revisão de usuários e licenças, como mudar limiares em `MTB_Parametro__mdt` e a quem pedir ajuda.
- **Critério de aceite:** runbook em `docs/runbook-admin.md` e um responsável nomeado na ONG.

---

## 6. Sequência sugerida (12 semanas)

| Semanas | Em paralelo |
| --- | --- |
| 1–2 | **C1, C2** · **A1** · **B1** (decisão) · **D1** (oficinas) · **D2** (início, corre o trimestre todo) |
| 3–4 | **C3** (retrieve + PR) · **A2, A3, A4** · **A5** ⚠️ · **B2** |
| 5–6 | **B6** (segurança) · **B3** (30 fictícios) · **C4, C5** |
| 7–8 | **B4, B5** (homologação) · **A6, A7** · **C6** |
| 9–10 | **D3** (treinamento na `devmtdb`) · ajustes |
| 11–12 | **D4** (handoff) · se D2 estiver concluída: deploy em produção e carga real dos 30 jovens ⚠️ |

---

## 7. Consultas de verificação (somente leitura)

```sql
-- Contatos por Record Type (saneamento B2)
SELECT RecordType.Name, COUNT(Id) FROM Contact GROUP BY RecordType.Name

-- Households vazias (A5)
SELECT Id, Name, CreatedDate FROM Account
WHERE RecordType.DeveloperName = 'HH_Account'
AND Id NOT IN (SELECT AccountId FROM Contact)

-- Jovens com dado incompleto (B2) — ajustar o DeveloperName do Record Type
SELECT Id, Name, Birthdate, Nucleo__c, Nivel_Escolar__c, Data_Ingresso__c, Etapa_Trilha__c
FROM Contact
WHERE RecordType.DeveloperName = '<DeveloperName do Beneficiario (Jovem)>'
AND (Nivel_Escolar__c = null OR Birthdate = null OR Data_Ingresso__c = null OR Nucleo__c = null)

-- Jovens ativos por núcleo (conferência do card, A2)
SELECT Nucleo__r.Name, COUNT(Id) FROM Contact
WHERE RecordType.DeveloperName = '<...>' AND Status_Programa__c = 'Ativo'
GROUP BY Nucleo__r.Name

-- Opportunities sem campanha que vieram de RD (A1)
SELECT Id, Name, npe03__Recurring_Donation__c FROM Opportunity
WHERE CampaignId = null AND npe03__Recurring_Donation__c != null
```

---

## 8. O que preciso que você confirme antes de executar

1. **Fonte da verdade:** `devmtdb` como org principal e `mtb` como laboratório (C2)?
2. **Dados reais:** carregar só fictícios na Sandbox e os reais em produção depois do estatuto e do LGPD (B1)? Já existe dado real de jovem na `devmtdb`?
3. **Exclusões:** posso excluir as 3 Households vazias depois do backup (A5)? E os contatos avulsos sem papel (B2)?
4. **Meta 1.200:** é o histórico de 12 anos ou um erro (A2)?
5. **Commits perdidos:** existe outra cópia local do repositório, em outra máquina (C1)?
6. **Produção:** a `devmtdb` é Sandbox de qual org de produção? Ela já tem as licenças Power of Us?
