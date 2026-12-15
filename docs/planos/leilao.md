# Leilão Beneficente — Página `/leilao` do Portal MTDB

- **Ambiente de execução:** Sandbox `devmtdb`
- **URL pública:** `https://institutoesportivoculturaleeducaci--devmtdb.sandbox.my.site.com/portal/leilao`
- **Branch de trabalho:** `feat/leilao-portal` (baseada em `feat/bolsa-aluno-portal` — PR 54)
- **Data do evento:** 08/12/2026 · **Última atualização do plano:** 07/12/2026

O público escaneia o QR Code projetado no telão, abre `/portal/leilao` no celular sem login, acompanha os 8 lotes em tempo real (atualização a cada 5s) e registra lances. A equipe abre, encerra e limpa os lances pelos botões da guia **Lotes do Leilão** na org; ao encerrar, a página destaca os vencedores para cobrança via Pix. Toda a estrutura de lances é temporária e será removida até **07/01/2027** (LGPD).

---

## 1. Estrutura da Página e Lotes

### 1.1 Seções da página (`/portal/leilao`)

| Ordem | Seção | Conteúdo |
| --- | --- | --- |
| 1 | **Topo & Hero** | Marca com retorno ao portal, selo de status (`Em breve` / `Lances abertos` / `Leilão encerrado`), chamada principal e banner com a bola e a camisa autografadas pelo Cafu (`MTDB_Leilao_Banner`) |
| 2 | **Como participar** | 01 Acesse o link · 02 Escolha seu lote · 03 Faça seu lance · 04 Arremate & impacte |
| 3 | **Lotes em destaque** | 8 cartões responsivos com descrição, lance mínimo ou maior lance atual, primeiro nome do líder, total de lances e modal de lance. Os lotes principais (`Principal__c`) têm botão verde e amarelo; todos os cartões reagem ao cursor |
| 4 | **QR Code** | Código para a plateia abrir a página no celular (`MTDB_Leilao_QRCode`) |
| 5 | **Inspiração & Vídeo** | Citação "Histórias que inspiram" (Mestre Armando JR) + bloco condicional "Vídeo em destaque" do Cafu (exibido automaticamente quando `Leilao_URL_Video__c` está preenchido) |
| 6 | **Integração Portal** | Botão "Leilão beneficente" no hero do `portalMtdb`, link no rodapé e navegação de retorno ao Instituto |

*(O QR Code da página aponta para a URL pública acima. Se o endereço do evento mudar, é preciso gerar outro e republicar o site.)*

### 1.2 Lotes cadastrados na `devmtdb`

| Ordem | Lote | Descrição atual | Lance mínimo | Status |
| --- | --- | --- | --- | --- |
| 1 | BOLA AUTOGRAFADA ★ | Autografada pelo nosso magnifico Cafu | R$ 5.000 | Revisar texto (acento em "magnífico") |
| 2 | CAMISETA AUTOGRAFADA ★ | Camiseta Autografada pelo nosso magnifica Cafu | R$ 5.000 | Revisar texto ("magnifica" → "magnífico") |
| 3 | Kimono autografado | Assinado pelo Mestre Armando JR | R$ 500 | Validar nome da peça (Item 2.2) |
| 4 | Aula particular | 1 hora exclusiva com Mestre Armando JR | R$ 300 | Pronto |
| 5 | Visita ao Instituto | Tour guiado, foto com a equipe e certificado | R$ 200 | Pronto |
| 6 | Padrinho por 1 ano | Foto no mural de honra + updates mensais | R$ 1.000 | Validar valor e foto/nome (Item 2.2) |
| 7 | Kit Muay Thai completo | Luvas, bandagem, protetor e camiseta | R$ 350 | Pronto |
| 8 | Naming rights de bolsa | Nome associado a um aluno por 1 ano | R$ 2.400 | Pronto |

★ Lote principal (`Principal__c = true`): botão de lance verde e amarelo. Conferido na org em 07/12/2026: 8 lotes ativos, 0 lances, `Leilao_Aberto__c = true` (aberto para testes).

---

## 2. Arquitetura, Concorrência e Modelo de Dados

### 2.1 Fluxo operacional
1. **Entrada:** QR Code do slide -> `/portal/leilao` -> modal "Dar lance" (valor, nome, WhatsApp, e-mail opcional, aceite LGPD + honeypot anti-robô).
2. **Trava de concorrência:** `PortalLeilaoController.darLance` aplica `FOR UPDATE` no registro `Leilao_Lote__c`, valida `Leilao_Aberto__c == true`, confere lance mínimo/incremento (R$ 50) e antiflood de 10s por WhatsApp.
3. **Notificação de lance superado:** Cada lance retorna um UUID (`Codigo__c`) salvo no `localStorage` do navegador (`mtdb-leilao-lances`). O polling de 5s (`PortalLeilaoController.painel`, sem cache) sinaliza na tela se o visitante lidera ou foi superado. E-mail entra apenas como reforço não bloqueante.
4. **Encerramento:** O botão **Fechar lances** desmarca `Leilao_Aberto__c`, o que fecha novos lances imediatamente no servidor e muda a interface para o modo vencedores.

### 2.2 Objetos e Configurações

- **`Leilao_Lote__c`:** `Name`, `Descricao__c` (Text 255), `Lance_Minimo__c` (Currency), `Ordem__c` (Number 2,0), `Ativo__c` (Checkbox), `Maior_Lance__c` (Currency), `Total_Lances__c` (Number 5,0), `Lider__c` (Text 40 — primeiro nome), `Principal__c` (Checkbox — lote principal, botão verde e amarelo), `Encerrado__c` (Checkbox — lote arrematado, não aceita mais lances).
- **`Leilao_Lance__c` (Master-Detail -> `Leilao_Lote__c`):** `Valor__c`, `Nome__c`, `WhatsApp__c`, `Email__c`, `Consentimento_LGPD__c`, `Data_Consentimento__c`, `Versao_Termo__c`, `Codigo__c` (Text 36), `Superado__c` (Checkbox).
- **`MTDB_Configuracao__c` (Custom Setting):**
  - `Leilao_Aberto__c` (Checkbox): interruptor ao vivo sem republicar o site.
  - `Leilao_Incremento__c` (Currency): incremento mínimo (R$ 50).
  - `Leilao_URL_Video__c` (Text 255): URL do Static Resource `MTDB_Leilao_Video` (se vazio, oculta o player e o anúncio do vídeo do Cafu, exibindo apenas a citação do Mestre Armando JR).
- **Permissões:** `MTDB_Leilao` (equipe interna, atribuído aos 10 administradores ativos da org) e `MTDB_Leilao_Visitante` (Guest User — acesso exclusivo à classe `PortalLeilaoController`, sem CRUD de objeto).

### 2.3 Operação pela org (app MTDB)

| Onde | O que faz | Por trás |
| --- | --- | --- |
| Guia **Lotes do Leilão** → exibição **Todos os lotes** | Lista os lotes com maior lance, líder e total | List view `Todos_os_Lotes` |
| Botão **Abrir lances** | Abre o leilão (pede confirmação) | Flow `MTDB_Leilao_Abrir_Fechar` (`acao=abrir`) |
| Botão **Fechar lances** | Encerra o leilão e mostra os vencedores na página | Flow `MTDB_Leilao_Abrir_Fechar` (`acao=fechar`) |
| Botão **Encerrar lote** | Encerra só os lotes marcados na lista (ou o lote aberto): a página para de aceitar lances neles e mostra o maior lance como arrematado; os outros lotes seguem abertos | Flow `MTDB_Leilao_Encerrar_Lote` (`acao=encerrar`), grava `Encerrado__c` |
| Botão **Reabrir lote** | Desfaz o encerramento dos lotes marcados; os lances são mantidos | Flow `MTDB_Leilao_Encerrar_Lote` (`acao=reabrir`) |
| Botão **Limpar lances** | Apaga todos os lances, zera os lotes e reabre os encerrados (exige digitar LIMPAR) | Flow `MTDB_Leilao_Limpar_Lances` → `LeilaoAdmin.limparLances` |
| Guia **Lances do Leilão** → **Todos os lances** | Quem deu lance: nome, WhatsApp, e-mail, valor e lote | List view `Todos_os_Lances` |
| Registro do lote | Lista relacionada de lances, do maior para o menor | Layout `Layout de Lote do Leilão` |

Alternativas se os botões falharem: *Setup → Custom Settings → MTDB Configuração → Manage* (campo `Leilao_Aberto__c`) e `sf apex run -o devmtdb --file scripts/apex/zerar-leilao.apex`.

---

## 3. Decisões Consolidadas

| # | Tema | Status | Definição |
| --- | --- | --- | --- |
| 1 | Encerramento | **Decidido** | Manual pela equipe, pelo botão **Fechar lances** (grava `Leilao_Aberto__c`) |
| 2 | Incremento mínimo | **Decidido** | R$ 50 entre lances |
| 3 | Exibição do líder | **Decidido** | Exibe o primeiro nome no cartão (informado no termo LGPD) |
| 4 | Identidade visual | **Decidido** | Paleta do portal principal (azul, fundo creme `#fff7f0`, destaque laranja, botões vermelhos >= 48px, Poppins/Lato) |
| 5 | Bloco Cafu x Mestre Armando | **Resolvido** | Separados visualmente no `portalLeilao`; anúncio do Cafu só aparece quando há `Leilao_URL_Video__c` |
| 6 | Vídeo do depoimento | **Pendente** | Aguardando arquivo MP4 <= 5 MB para Static Resource `MTDB_Leilao_Video` |
| 7 | Textos dos lotes | **Pendente** | Confirmar Lote 3 (Kimono vs. peça Muay Thai), Lote 6 (R$ 1.000 vs. R$ 2.400 e foto vs. nome no mural) e corrigir a grafia dos Lotes 1 e 2 |
| 8 | Lotes principais | **Decidido** | Bola e Camiseta autografadas pelo Cafu vêm primeiro, com botão verde e amarelo |
| 9 | QR Code | **Decidido** | Fica na própria página, depois dos lotes, além do slide |

---

## 4. Roteiro de Execução por Fases

### Fase 1 — Construção Base (07/12) [CONCLUÍDA]
- [x] **1.1** Branch `feat/leilao-portal` criada e sincronizada no GitHub (`origin/feat/leilao-portal`).
- [x] **1.2** Objetos `Leilao_Lote__c` e `Leilao_Lance__c`, campos `Leilao_*` em `MTDB_Configuracao__c` e Permission Set `MTDB_Leilao`.
- [x] **1.3** Cadastro inicial dos 6 lotes na `devmtdb` com `Leilao_Aberto__c = false`.
- [x] **1.4** Classe `PortalLeilaoController` (`painel` e `darLance` com `FOR UPDATE`, honeypot, antiflood 10s e validações).
- [x] **1.5** Testes `PortalLeilaoControllerTest` (11/11 passando na org; 25/25 na suíte do portal).
- [x] **1.6** LWC `portalLeilao` com polling de 5s e identidade visual harmonizada com o portal principal.
- [x] **1.7** Página `/leilao` integrada ao `portalMtdb` (botão "Leilão beneficente" no hero e link no rodapé).
- [x] **1.8** Permission Set `MTDB_Leilao_Visitante` atribuído ao Guest User e site Experience Cloud publicado.

---

### Fase 2 — Fechamento Técnico, Conteúdo e Publicação (07/12 — EM ANDAMENTO)
- [x] **2.1 Separar vídeo do Cafu e citação do Mestre Armando no `portalLeilao`:** exibir título/subtítulo e player do Cafu somente quando `Leilao_URL_Video__c` estiver preenchido, mantendo "Histórias que inspiram" (Mestre Armando JR) independente. Deploy feito na `devmtdb` em 07/12; só entra no ar depois da republicação (2.4).
- [ ] **2.2 Validar e ajustar textos dos lotes na `devmtdb`** (atualização direta de registro em `Leilao_Lote__c`, sem republicar site):
  - Lotes 1 e 2: corrigir a grafia das descrições ("magnífico Cafu").
  - Lote 3: confirmar *"Kimono autografado"* vs. peça de Muay Thai (ex.: calção/luvas).
  - Lote 6: confirmar lance mínimo de R$ 1.000 (frente aos R$ 2.400/ano do plano Padrinho no portal) e *"Foto no mural de honra"* vs. *"Nome no mural de honra"*.
- [ ] **2.3 Revisar `MTDB_Configuracao__c` na `devmtdb`:** gravar `Leilao_Incremento__c = 50` (em 07/12 o campo estava vazio) e confirmar se `Chave_Pix__c` deve usar o Pix real durante o evento no lugar do CNPJ de homologação (`00.000.000/0001-91`).
- [x] **2.4 Republicar o site Experience Cloud (`Portal_MTDB1`)** para refletir o ajuste 2.1 do `portalLeilao`. Republicado em 07/12 e conferido no ar (seção "Histórias que inspiram" independente, bloco do Cafu oculto sem vídeo). **Atenção:** `Leilao_Aberto__c = true` desde 07/12 para testes de lance — limpar e fechar pelos botões **Limpar lances** e **Fechar lances** antes do evento.
- [x] **2.4b Operação pela org (07/12, deployado na `devmtdb`, falta teste pela tela):** guia **Lances do Leilão** (liberada no permission set `MTDB_Leilao`), exibições de lista **Todos os lotes** e **Todos os lances**, lista relacionada de lances no layout do lote e botões **Abrir lances** / **Fechar lances** na lista de Lotes do Leilão (flow de tela `MTDB_Leilao_Abrir_Fechar`, que grava `MTDB_Configuracao__c.Leilao_Aberto__c`). Zerar lances continua pelo script `scripts/apex/zerar-leilao.apex`.
- [x] **2.4c Ajustes de 07/12 na página `/leilao` (deployados e republicados na `devmtdb`):** banner com a foto da bola e camisa do Cafu (`MTDB_Leilao_Banner`), efeito de destaque nos cartões de lote, campo `Leilao_Lote__c.Principal__c` (botão verde e amarelo; marcado em Bola e Camiseta autografadas, que passaram a ser os lotes 1 e 2) e seção **QR Code** depois dos lotes (`MTDB_Leilao_QRCode`, aponta para `https://institutoesportivoculturaleeducaci--devmtdb.sandbox.my.site.com/portal/leilao`; se o endereço do evento mudar, gerar outro). Leitura do QR validada por software; falta testar com celular.
- [x] **2.4d Botão "Limpar lances" na lista de Lotes do Leilão (07/12, deployado na `devmtdb`):** flow de tela `MTDB_Leilao_Limpar_Lances` (mostra quantos lances existem, exige digitar LIMPAR) chamando a classe `LeilaoAdmin.limparLances` (com `LeilaoAdminTest`). Substitui o script `scripts/apex/zerar-leilao.apex` no dia a dia; o script continua como alternativa. Testado só pelos testes Apex; falta um clique real pela tela.
- [x] **2.4f Encerrar lote por lote (07/12, deployado e republicado na `devmtdb`):** campo `Leilao_Lote__c.Encerrado__c`, botões **Encerrar lote** e **Reabrir lote** na lista (marcando os lotes) e no registro do lote, flow `MTDB_Leilao_Encerrar_Lote`. `PortalLeilaoController.darLance` recusa lance em lote encerrado (conferido com o lote travado) e a página mostra o selo "Lote encerrado" e "Arrematado por". **Abrir lances** não reabre lote encerrado; **Limpar lances** reabre todos. 14 testes Apex passando; página conferida no ar com um lote de teste. Falta o clique real nos botões pela tela.
- [ ] **2.5 Subir vídeo do depoimento (assim que o arquivo chegar):** comprimir MP4 para até 5 MB, criar Static Resource `MTDB_Leilao_Video`, fazer deploy e preencher `/portal/sfsites/c/resource/MTDB_Leilao_Video` em `Leilao_URL_Video__c`.
- [x] **2.4e Ajustes de 07/12 no portal principal (deployados e republicados na `devmtdb`):** banner novo (`MTDB_Portal_Banner`) no mesmo estilo do leilão, carrossel de fotos na seção Histórias (`portalFotos`, 42 fotos em `MTDB_Fotos_Historias`), frase de espera da linha do tempo removida (`portalTimeline`), cartões dos planos em ordem crescente de valor (`PortalApoioController`) e com o mesmo efeito de destaque dos lotes (`portalPlanos`).
- [x] **2.6 Commit & Push (07/12):** tudo versionado em `feat/leilao-portal`, menos as fotos do portal (ver seção 6).

---

### Fase 3 — Pré-Evento e Ensaio Geral (08/12 — Antes da Apresentação)
- [ ] **3.1 QR Code:** testar com celular a leitura do QR Code da página (seção depois dos lotes) no telão, à distância da plateia. Se também for usado no slide 1, copiar o mesmo código (`MTDB_Leilao_QRCode.svg`).
- [ ] **3.2 Ensaio com 3 celulares (Wi-Fi do local + 4G):** clicar em **Abrir lances**, testar lances simultâneos no mesmo lote, recusa abaixo do incremento, aviso de "Seu lance foi superado" em até 5s e encerramento (**Fechar lances**). É também o primeiro teste real dos três botões pela tela.
- [ ] **3.3 Zerar dados do ensaio:** botão **Limpar lances** (digitar LIMPAR). Alternativa: `sf apex run -o devmtdb --file scripts/apex/zerar-leilao.apex`.
- [ ] **3.4 Posição de comando:** deixar aberta a guia **Lotes do Leilão** (exibição **Todos os lotes**) no computador de operação, com o leilão fechado e `0` lances em `/portal/leilao`.
- [ ] **3.5 Alinhar Plano B com a equipe:** em caso de falha de rede local, conduzir lances por braço levantado com apoio do slide dos lotes e 1 pessoa responsável por anotar lote, valor, nome e WhatsApp.

---

### Fase 4 — Operação Ao Vivo (08/12 — Durante o Evento)
- [ ] **4.1 Abrir lances:** clicar em **Abrir lances** ao exibir o QR Code.
- [ ] **4.2 Telão ao vivo:** projetar `/portal/leilao` para acompanhamento dos lances pela plateia.
- [ ] **4.3 Encerrar lote a lote:** quando sair o lance final de um lote, marcar o lote na lista e clicar em **Encerrar lote**.
- [ ] **4.4 Encerrar leilão:** ao final, clicar em **Fechar lances**; anunciar os vencedores na tela.

---

### Fase 5 — Pós-Evento, CRM e Limpeza LGPD (09/12/2026 até 07/01/2027)
- [ ] **5.1 Cobrança:** contatar vencedores via WhatsApp com o Pix oficial do Instituto (acionar 2o colocado registrado em `Leilao_Lance__c` se houver desistência).
- [ ] **5.2 Registro no CRM (NPSP):** registrar `Contact` + `Opportunity` pagos na campanha ativa **`Leilão beneficente 2026`** (`7018800001YZxZGAA1`).
- [ ] **5.3 Entregas:** criar `Task` por lote (Lotes 1, 2, 3, 4, 5 e 7) e incluir vencedores dos Lotes 6 e 8 no fluxo do Bolsa Aluno.
- [ ] **5.4 Limpeza LGPD (até 07/01/2027):** exportar CSV temporário fora do Git, apagar `Leilao_Lance__c` e `Leilao_Lote__c`, remover entradas de `portalMtdb`, página `/leilao`, LWC `portalLeilao`, classes `PortalLeilaoController*` e `LeilaoAdmin*`, flows `MTDB_Leilao_*` (incluindo `MTDB_Leilao_Encerrar_Lote`), Permission Sets `MTDB_Leilao*`, guias, recursos estáticos `MTDB_Leilao_*` e campos `Leilao_*` de `MTDB_Configuracao__c`.

---

## 5. Testes de Aceite e Riscos

### Cenários de aceite validados
1. Mobile (390 px) em 1 coluna sem scroll horizontal e botões >= 48 px.
2. Primeiro lance >= mínimo aceito; abaixo do mínimo ou abaixo de `atual + R$ 50` recusado.
3. Concorrência (`FOR UPDATE`): lances simultâneos de mesmo valor aceitam apenas o primeiro.
4. Alerta "Seu lance foi superado" exibido em até 5s no navegador superado.
5. Bloqueio sem aceite LGPD e bloqueio server-side quando `Leilao_Aberto__c = false`.

### Mitigação de riscos
- **Sandbox `devmtdb`:** não executar refresh até concluir a Fase 5; entrada do público apenas via QR Code.
- **Vídeo > 5 MB:** comprimir via `ffmpeg`; se indisponível a tempo, manter `Leilao_URL_Video__c` vazio (a página exibe apenas "Histórias que inspiram" do Mestre Armando JR sem quebra visual).

---

## 6. Fotos fora do repositório

O repositório no GitHub é **público**. Por isso dois recursos estáticos estão na org `devmtdb`, mas **não foram enviados ao GitHub**: `MTDB_Portal_Banner` (colagem do banner do portal) e `MTDB_Fotos_Historias` (42 fotos do carrossel). Ambos mostram rostos de alunos, a maioria crianças.

- Os arquivos continuam na pasta local `force-app/main/default/staticresources/`, sem versionamento.
- Efeito: quem clonar o repositório não consegue fazer deploy de `portalMtdb` e `portalFotos` sem esses dois recursos.
- Decisão pendente: publicar as fotos no GitHub (com autorização de uso de imagem), tornar o repositório privado ou manter como está.
