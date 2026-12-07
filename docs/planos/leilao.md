# Leilão beneficente — página do portal

**Plano de ação para a página `/leilao` do Portal MTDB, na sandbox `devmtdb`.**
**Evento:** 08/12/2026, durante a apresentação do projeto · **Plano escrito em:** 07/12/2026

O público escaneia o QR Code do slide, abre a página no celular, vê os 6 lotes com o maior lance de cada um e dá lances sem login. O apresentador encerra o leilão com um clique, a página mostra os vencedores e a equipe cobra por Pix. A estrutura é descartável: depois do acerto, os lances são apagados (seção 8).

---

## 1. O que a página mostra

As três telas enviadas viram três seções, nesta ordem:

| Seção | Conteúdo (dos slides) |
| --- | --- |
| **Como participar** | "Quatro passos. Um impacto real." 01 Acesse o link · 02 Faça seu lance · 03 Escolha seu lote · 04 Arremate & impacte |
| **Lotes em destaque** | 6 cartões com nome, descrição, lance mínimo, **maior lance atual**, número de lances e o botão "Dar lance" |
| **Vídeo em destaque** | Depoimento em vídeo (vertical) + citação "Histórias que inspiram" do Mestre Armando JR |

O QR Code do slide 1 não entra na página: ele fica só no slide e aponta para ela.

### Lotes

| Ordem | Lote | Descrição | Lance mínimo |
| --- | --- | --- | --- |
| 1 | Kimono autografado | Assinado pelo Mestre Armando JR | R$ 500 |
| 2 | Aula particular | 1 hora exclusiva com Mestre Armando JR | R$ 300 |
| 3 | Visita ao Instituto | Tour guiado, foto com a equipe e certificado | R$ 200 |
| 4 | Padrinho por 1 ano | Foto no mural de honra + updates mensais | R$ 1.000 |
| 5 | Kit Muay Thai completo | Luvas, bandagem, protetor e camiseta | R$ 350 |
| 6 | Naming rights de bolsa | Nome associado a um aluno por 1 ano | R$ 2.400 |

---

## 2. Como funciona

```
Slide (QR Code) ──▶ /leilao no celular ──▶ escolhe o lote ──▶ "Dar lance"
                                                                 │ nome, WhatsApp, e-mail, valor, aceite LGPD
                                                                 ▼
                              Apex confere: leilão aberto · valor ≥ maior lance + incremento
                                                                 │
                                   grava o lance ──▶ atualiza o lote ──▶ avisa quem foi superado
                                                                 │
                    todas as telas abertas atualizam sozinhas a cada 5 segundos
                                                                 │
Apresentador desmarca "Leilão aberto" ──▶ página mostra "Encerrado" e os vencedores
                                                                 │
Equipe cobra o Pix ──▶ registra a doação na campanha "Leilão beneficente 2026" ──▶ limpeza
```

**Dois lances ao mesmo tempo no mesmo lote:** o Apex trava o registro do lote (`FOR UPDATE`) antes de comparar os valores. O segundo lance espera o primeiro terminar e é recusado se não superar o novo valor, com a mensagem "Esse valor já foi superado. O maior lance agora é R$ …".

**"Você será notificado se ele for superado":** a página guarda no próprio celular um código dos lances que a pessoa deu e mostra um aviso "Seu lance foi superado" na atualização seguinte. O e-mail é um reforço: se falhar, não bloqueia o lance.

---

## 3. Modelo de dados

Dois objetos novos, sem ligação com o NPSP, para poderem ser apagados depois sem afetar nada.

### 3.1 `Leilao_Lote__c`

| Campo | Tipo | Uso |
| --- | --- | --- |
| `Name` | Text | Nome do lote |
| `Descricao__c` | Text(255) | Linha abaixo do nome |
| `Lance_Minimo__c` | Currency | Valor inicial |
| `Ordem__c` | Number(2,0) | Ordem dos cartões |
| `Ativo__c` | Checkbox | Esconde o lote sem apagar |
| `Maior_Lance__c` | Currency | Atualizado pelo Apex a cada lance |
| `Total_Lances__c` | Number | Atualizado pelo Apex |
| `Lider__c` | Text(40) | Primeiro nome de quem está à frente (decisão 9.3) |

### 3.2 `Leilao_Lance__c` (filho do lote, Master-Detail)

| Campo | Tipo | Uso |
| --- | --- | --- |
| `Lote__c` | Master-Detail | Lote do lance |
| `Valor__c` | Currency | Valor ofertado |
| `Nome__c`, `WhatsApp__c`, `Email__c` | Text / Phone / Email | Para cobrar o vencedor |
| `Consentimento_LGPD__c`, `Data_Consentimento__c`, `Versao_Termo__c` | Checkbox / DateTime / Text | Prova do aceite, no padrão do formulário "Quero apoiar" |
| `Codigo__c` | Text(36) | Código devolvido ao celular para reconhecer "meus lances" |
| `Superado__c` | Checkbox | Marcado quando chega um lance maior |

### 3.3 `MTDB_Configuracao__c` (já existe)

| Campo novo | Tipo | Uso |
| --- | --- | --- |
| `Leilao_Aberto__c` | Checkbox | O interruptor do apresentador |
| `Leilao_Incremento__c` | Currency | Diferença mínima entre lances (decisão 9.2). Em branco, vale R$ 50 |
| `Leilao_URL_Video__c` | Text(255) | Endereço do vídeo. Em branco, a seção mostra só a citação |

**Por que no Custom Setting:** o Apex lê sem consulta e o valor muda em *Setup → Custom Settings → Manage*, na hora, sem publicar o site.

---

## 4. Plano de ação

### Hoje (07/12) — construir

> **Situação em 07/12:** os itens 4.1 a 4.6 e 4.8 a 4.10 estão implantados e publicados na `devmtdb`, testados com um lance real de visitante anônimo e com os dados de teste já apagados. Falta o vídeo (4.7). O leilão está **fechado**.
>
> Endereço: `https://institutoesportivoculturaleeducaci--devmtdb.sandbox.my.site.com/portal/leilao`

- [x] **4.1 Branch `feat/leilao-portal`** a partir de `feat/bolsa-aluno-portal` (o PR 54 ainda está aberto e a página usa os tokens e o Pix do portal).
- [x] **4.2 Criar os dois objetos e os campos** das seções 3.1 a 3.3. O acesso da equipe fica num Permission Set novo, **`MTDB_Leilao`**, para não mexer nos três que já existem; atribua a quem for acompanhar os lances. O usuário convidado do site **não** tem acesso de objeto.
- [x] **4.3 Cadastrar os 6 lotes** da seção 1. Deixar `Leilao_Aberto__c` desmarcado.
- [x] **4.4 Apex `PortalLeilaoController`** (`without sharing`, como o `PortalApoioController`):
    - `painel(codigos)`: lotes ativos, maior lance, total de lances, líder, se o leilão está aberto e quais dos lances daquele celular ainda lideram ou foram superados. **Sem cache**, porque é a consulta do "ao vivo".
    - `darLance(loteId, valor, nome, whatsapp, email, consentimento, armadilha)`: valida, trava o lote, grava o lance, marca o anterior como superado, atualiza o lote e devolve o `Codigo__c`.
    - Proteções reaproveitadas do `ApoiadorService`: campo-armadilha contra robô, validação de WhatsApp e e-mail, consentimento obrigatório. Antiflood de 10 segundos por WhatsApp.
- [x] **4.5 Apex `PortalLeilaoControllerTest`:** lance válido, abaixo do mínimo, abaixo do incremento, leilão fechado, sem consentimento, robô, e o segundo lance marcando o primeiro como superado.
- [x] **4.6 LWC `portalLeilao`** (`isExposed = true`, alvo `lightningCommunity__Page`): as três seções, o formulário de lance em janela sobre o cartão, atualização a cada 5 segundos (pausa com a aba oculta) e o estado "Encerrado" com os vencedores.
- [ ] **4.7 Vídeo:** comprimir o depoimento para MP4 de até 5 MB, subir como Static Resource `MTDB_Leilao_Video` e gravar o endereço dele em `Leilao_URL_Video__c`. Assim não é preciso liberar domínio externo no site.
- [x] **4.8 Página `/leilao` no site**, com o componente `portalLeilao` e acesso público. As duas páginas estão ligadas: o `portalMtdb` tem o botão "Leilão beneficente" na abertura e um link no rodapé, e a página do leilão volta ao portal pela marca e por "Conhecer o Instituto".
- [x] **4.9 Liberar a classe para o visitante:** Permission Set `MTDB_Leilao_Visitante` (só o acesso à classe `PortalLeilaoController`) atribuído ao usuário convidado do site.
- [x] **4.10 Publicar o site.** Mudanças no componente só aparecem depois de publicar de novo; abrir e fechar o leilão não precisa de publicação.

**Pronto quando:** em duas janelas anônimas, um lance dado numa aparece na outra em até 5 segundos, e um lance menor que o atual é recusado com mensagem clara.

### Amanhã (08/12), antes do evento — ensaiar

- [ ] **4.11 Gerar o QR Code definitivo** com o endereço publicado da página e trocar o do slide 1, que é só ilustrativo. Testar a leitura a partir do telão, da distância da plateia.
- [ ] **4.12 Ensaio com 3 celulares** (Wi-Fi do local e 4G): lances simultâneos no mesmo lote, aviso de superado, encerramento.
- [ ] **4.13 Zerar os lances de teste:** apagar os `Leilao_Lance__c` e limpar `Maior_Lance__c`, `Total_Lances__c` e `Lider__c` dos lotes.
- [ ] **4.14 Deixar aberta a tela do interruptor** (`MTDB_Configuracao__c` → Manage) no computador de quem vai encerrar.
- [ ] **4.15 Plano B combinado:** se a página falhar, os lances seguem por braço levantado, anotados por uma pessoa da equipe. O slide dos lotes continua valendo.

### Durante o evento

- [ ] **4.16** Marcar `Leilao_Aberto__c` ao mostrar o slide do QR Code.
- [ ] **4.17** Projetar a própria página `/leilao` para a plateia acompanhar os valores.
- [ ] **4.18** Desmarcar `Leilao_Aberto__c` para encerrar. A página passa a mostrar os vencedores.

### Depois do evento

- [ ] **4.19 Cobrar os vencedores** pelo WhatsApp com o Pix do Instituto.
- [ ] **4.20 Registrar cada arremate pago** como doação (Contact + Opportunity) na campanha **"Leilão beneficente 2026"**, que já existe na org.
- [ ] **4.21 Lotes com entrega:** Task para a equipe por lote (kimono, aula, visita, kit). "Padrinho por 1 ano" e "Naming rights" seguem o processo do Bolsa Aluno (vincular afilhado, updates mensais).
- [ ] **4.22 Limpeza** (seção 8).

---

## 5. Aparência

A página usa a mesma base de cores do portal principal, para as duas ficarem harmônicas (a primeira versão seguia o preto e dourado dos slides e foi trocada em 07/12).

- Abertura com o mesmo fundo azul da abertura do portal; topo branco e rodapé azul.
- Lotes em cartões brancos com borda superior azul, sobre o creme da seção de doações (`#fff7f0`), como os planos do Bolsa Aluno. O lote em que a pessoa lidera ganha a borda laranja do plano em destaque.
- Botões vermelhos; no portal, o botão "Leilão beneficente" é laranja com texto escuro.
- Títulos em Poppins, texto em Lato. 1 coluna no celular, 2 no tablet, 3 no desktop.
- A página será usada quase só no celular: botões com no mínimo 48 px de altura e o valor do maior lance em destaque.

---

## 6. Testes de aceite

| # | Cenário | Resultado esperado |
| --- | --- | --- |
| 1 | Abre `/leilao` no celular (390 px) | Três seções, 6 lotes empilhados, sem rolagem horizontal |
| 2 | Lance de R$ 500 no Kimono, sem lances anteriores | Aceito; cartão mostra "Maior lance: R$ 500 · 1 lance" |
| 3 | Lance de R$ 400 no Kimono | Recusado: abaixo do mínimo |
| 4 | Lance igual ao atual, ou menor que atual + incremento | Recusado, informando o valor mínimo aceito |
| 5 | Dois celulares enviam o mesmo valor juntos | Só um é aceito; o outro recebe "já foi superado" |
| 6 | Segundo celular supera o primeiro | O primeiro vê "Seu lance foi superado" em até 5 segundos |
| 7 | Envio sem marcar o consentimento | Recusado |
| 8 | Leilão fechado | Botões desabilitados; "Encerrado" e vencedores na tela |
| 9 | Lance com `Leilao_Aberto__c` desmarcado, chamando o Apex direto | Recusado no servidor |

---

## 7. Riscos

| Risco | Como reduzir |
| --- | --- |
| Prazo de um dia | Escopo fechado nas seções 1 a 4; nada de login, pagamento on-line ou painel separado |
| Evento rodando numa **sandbox** | Não atualizar a sandbox até a limpeza; o endereço é longo, por isso o acesso é só por QR Code |
| Wi-Fi do local | Ensaio no local (4.12) e plano B (4.15) |
| Lance falso ou de brincadeira | WhatsApp obrigatório; a equipe confirma o vencedor antes de anunciar; o segundo colocado fica registrado |
| E-mail de "superado" cair no spam | O aviso principal é o da própria página |
| Vídeo maior que 5 MB | Comprimir (4.7); se não couber, hospedar como vídeo não listado e liberar o domínio no site |

---

## 8. Limpeza e LGPD

Os lances têm nome, WhatsApp e e-mail, coletados só para este leilão.

- O texto de aceite do formulário diz isso: uso apenas para o leilão e contato com o vencedor, e exclusão em até 30 dias.
- **Até 07/01/2027:** exportar os lances para CSV (guardado fora do Git), conferir que os arremates pagos viraram doações no CRM e apagar todos os `Leilao_Lance__c`.
- **Em seguida:** tirar do `portalMtdb` o botão e o link do leilão (`urlLeilao` e `.acao--leilao`), tirar a página do site e apagar os objetos `Leilao_Lote__c` e `Leilao_Lance__c`, o LWC, as duas classes, os Permission Sets `MTDB_Leilao` e `MTDB_Leilao_Visitante`, a aba e os três campos `Leilao_*` do Custom Setting.
- Os vencedores continuam no CRM como doadores, pela doação registrada, e não pelos dados do lance.

---

## 9. Decisões

| # | Tema | Opções | Recomendação |
| --- | --- | --- | --- |
| 9.1 | Encerramento | Manual pelo apresentador · horário fixo | **Decidido: manual.** Acompanha o ritmo da apresentação |
| 9.2 | Incremento mínimo | R$ 10 · R$ 50 · R$ 100 | **Decidido: R$ 50.** Os lotes vão de R$ 200 a R$ 2.400 |
| 9.3 | Mostrar quem lidera | Primeiro nome · só o valor | **Decidido: primeiro nome**, avisado no aceite. Anima a disputa no telão |
| 9.4 | Aparência | Preto e dourado dos slides · cores do portal | **Decidido: cores do portal** (seção 5) |
| 9.5 | Arquivo do vídeo | — | **Em aberto.** Falta o arquivo do depoimento (item 4.7) |

### Pontos dos slides para conferir antes de apresentar

- **Slide do vídeo:** o subtítulo anuncia o depoimento do Cafu, mas a citação abaixo é assinada pelo Mestre Armando JR. Vale deixar claro na tela de quem é cada coisa.
- **"Padrinho por 1 ano" por R$ 1.000:** o plano Padrinho do Bolsa Aluno custa R$ 200 por mês, ou R$ 2.400 por ano, o mesmo valor do lote "Naming rights". O lance mínimo de R$ 1.000 fica abaixo do plano que já está no portal.
- **"Foto no mural de honra":** o mural previsto no Bolsa Aluno mostra só o nome. Confirmar se haverá foto.
- **"Kimono autografado":** confirmar o nome da peça, já que o Muay Thai usa calção.
