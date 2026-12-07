# Bolsa Aluno — Planos de doação no Portal MTDB

**Estrutura e plano de ação para implantação manual na sandbox `devmtdb`.**

O doador escolhe um dos 4 planos mensais no portal, a equipe confirma o primeiro Pix e ativa o plano no CRM, e cada plano entrega seus benefícios de forma automática ou por tarefa para a equipe. Os planos ficam cadastrados em Custom Metadata, então valores, textos e o selo "Mais popular" mudam sem alterar código.

---

## 1. Os planos

| Plano (API) | Rótulo no portal | Valor mínimo | Equivale a | Benefícios (cumulativos) |
| --- | --- | --- | --- | --- |
| `Apoiador` | Apoiador | R$ 50/mês | 25% de uma bolsa | Certificado digital de apoiador · Newsletter mensal · Nome no mural digital |
| `Parceiro` | Parceiro | R$ 100/mês | 50% de uma bolsa | Tudo do Apoiador · Relatório trimestral · Badge nas redes sociais |
| `Padrinho` | Padrinho / Madrinha | R$ 200/mês | 1 bolsa completa | Tudo do Parceiro · Conheça seu(sua) afilhado(a) · Updates mensais personalizados |
| `Patrono` ★ | Patrono | R$ 500/mês | 1 bolsa + material | Tudo do Padrinho/Madrinha · Visita ao Instituto · Placa de reconhecimento |

★ Plano em destaque, com o selo **"Mais popular"** (decisão 9.1).

**Valor de referência da bolsa:** R$ 200/mês (parâmetro em `MTDB_Configuracao__c`, ver 3.3).

---

## 2. Como o fluxo funciona

```
Portal (visitante)                 CRM (equipe de captação)                     Portal (doador logado)
──────────────────                 ────────────────────────                     ──────────────────────
1. Vê os 4 planos  ──escolhe──▶ 2. Formulário "Quero apoiar" já vem
                                   com "Doação mensal" + plano marcado
                                3. Lead com Plano_Interesse__c ──▶ fila de captação
                                4. Equipe fala pelo WhatsApp e envia o Pix
                                5. Pix conferido no extrato
                                6. Converte o Lead e roda "Ativar plano Bolsa Aluno"
                                   ──▶ Recurring Donation (valor + plano)
                                7. Flow de boas-vindas: certificado, campanha,
                                   newsletter, tarefas do plano
                                8. Benefícios recorrentes (relatório trimestral,
                                   updates mensais) rodam pelos Flows agendados   9. "Meu plano" na Minha área
                                                                                     (fase 3)
```

**Por que a ativação é manual (passo 6):** o Pix hoje tem conferência manual no extrato ("Sem baixa automática nesta fase"). Se o Recurring Donation fosse criado no envio do formulário, o CRM contaria como receita recorrente pessoas que nunca pagaram. Ativar o plano só depois do primeiro Pix mantém o Painel de Captação fiel.

---

## 3. Modelo de dados

### 3.1 Custom Metadata `MTDB_Plano_Doacao__mdt` (novo)

Segue o mesmo padrão de `Meta_Painel__mdt`, que já existe na org.

| Campo | Tipo | Exemplo (Padrinho) | Uso |
| --- | --- | --- | --- |
| `Label` / `DeveloperName` | padrão | Padrinho / `Padrinho` | Chave do plano; igual ao valor da picklist `Faixa_Nivel__c` |
| `Rotulo_Portal__c` | Text(60) | Padrinho / Madrinha | Título do cartão |
| `Valor_Minimo__c` | Currency(8,2) | 200 | Preço exibido e piso do plano |
| `Equivalencia__c` | Text(60) | 1 bolsa completa/mês | Linha abaixo do preço |
| `Beneficios__c` | Long Text(2000) | uma linha por benefício | Lista de "+" no cartão |
| `Ordem__c` | Number(2,0) | 3 | Ordem dos cartões |
| `Destaque__c` | Checkbox | false (só o Patrono é true) | Cartão em destaque |
| `Selo_Destaque__c` | Text(30) | Mais popular | Texto do selo (só se `Destaque__c`) |
| `Ativo__c` | Checkbox | true | Esconde o plano sem apagar |
| `GAU_Destino__c` | Text(80) | Bolsa Aluno | Nome do GAU para a alocação padrão |

**Por que Custom Metadata e não objeto customizado:**
- os registros são metadata, então vão para o Git e são implantados junto com o resto;
- o visitante anônimo lê pelo Apex sem precisar de permissão de objeto;
- o valor pode ser usado em Validation Rules e Flows (`$CustomMetadata`).

Contrapartida: só quem tem acesso ao Setup edita os planos. Para uma ONG com 4 planos estáveis, isso é aceitável.

### 3.2 Recurring Donation (`npe03__Recurring_Donation__c`): o plano ativo

O NPSP está em modo **Enhanced Recurring Donations**, com os campos `npsp__Status__c` e `npsp__RecurringType__c`. Use os campos que já existem:

| Campo | Ação | Motivo |
| --- | --- | --- |
| `Faixa_Nivel__c` (Apoiador/Parceiro/Padrinho/Patrono) | **Passa a ser o plano oficial.** Torna-se somente leitura no layout e é preenchido pelo Flow da seção 4.4 | Hoje está vazio nos 9 registros |
| `Nivel_Apadrinhamento__c` (50/100/200/500) | **Descontinuar.** Remover do layout; apagar depois da migração | Duplica o plano e já está inconsistente (R$ 280 marcado como "50", R$ 10.000 como "50") |
| `npe03__Amount__c` | Mantém | O valor real doado; pode ser maior que o mínimo do plano |
| `Jovem_Apadrinhado__c` (→ Contact) | Mantém | Usado pelos planos Padrinho e Patrono |
| `Exibir_no_Mural__c` | **Novo** · Checkbox | Consentimento para o benefício "Nome no mural digital" (LGPD) |
| `Nome_no_Mural__c` | **Novo** · Text(60) | Como o doador quer aparecer ("Família Souza", "Anônimo") |
| `Plano_Ativado_Em__c` | **Novo** · Date | Data da ativação; base para a placa e para o relatório de permanência |

Também renomeie só o **rótulo** do valor `Padrinho` de `Faixa_Nivel__c` para "Padrinho / Madrinha". O API name continua `Padrinho`.

### 3.3 `MTDB_Configuracao__c` (já existe; hoje não há nenhum registro)

| Campo | Ação |
| --- | --- |
| `Valor_Bolsa_Mensal__c` | **Novo** · Currency · valor da bolsa (200) |
| `Chave_Pix__c`, `URL_QR_Code__c`, `Email_Contato__c`… | Já existem. **Criar o registro padrão (org default)**, senão o bloco Pix do portal continua vazio |

### 3.4 Lead (interesse vindo do portal)

| Campo | Tipo | Valores |
| --- | --- | --- |
| `Plano_Interesse__c` | **Novo** · Picklist | Apoiador, Parceiro, Padrinho, Patrono |

### 3.5 GAU (alocação da receita)

Já existem: Uso Geral, Kits e equipamento, Transporte dos jovens, Custeio dos núcleos, Fundo livre.

- **Criar o GAU "Bolsa Aluno".**
- Apoiador, Parceiro e Padrinho → 100% "Bolsa Aluno".
- Patrono → **decisão em aberto** (seção 9). Proposta: R$ 200 para "Bolsa Aluno" e o restante para "Kits e equipamento".

---

## 4. Plano de ação (implantação manual)

Ordem pensada para que cada etapa possa ser testada antes da próxima. Faça tudo na sandbox `devmtdb` e, ao fim de cada fase, baixe a metadata para o repositório (seção 7).

### Fase 1 — Dados e configuração (sem mudar o portal)

- [ ] **1.1 Criar o registro padrão de `MTDB_Configuracao__c`** (*Setup → Custom Settings → MTDB Configuração → Manage → New* no nível da org), com chave Pix, QR Code e e-mail de contato.
    - *Por quê:* o portal já lê esse registro. Sem ele, o bloco Pix mostra "Chave ainda não configurada", e nenhum plano converte.
- [ ] **1.2 Adicionar `Valor_Bolsa_Mensal__c`** em `MTDB_Configuracao__c` e preencher com 200.
    - *Por quê:* o KPI "bolsas cobertas" e o texto de equivalência dependem desse valor. Se a bolsa ficar mais cara, muda-se em um só lugar.
- [ ] **1.3 Criar o Custom Metadata Type `MTDB_Plano_Doacao__mdt`** com os campos da seção 3.1 e os 4 registros da tabela da seção 1. Em `Beneficios__c`, coloque um benefício por linha; a primeira linha dos planos 2 a 4 é "Tudo do …".
    - *Por quê:* é a fonte única dos planos para o portal, as Validation Rules e os Flows.
- [ ] **1.4 Ajustar o Recurring Donation:** criar `Exibir_no_Mural__c`, `Nome_no_Mural__c` e `Plano_Ativado_Em__c`; mudar o rótulo "Padrinho" para "Padrinho / Madrinha"; tirar `Nivel_Apadrinhamento__c` do layout e deixar `Faixa_Nivel__c` somente leitura.
- [ ] **1.5 Criar `Lead.Plano_Interesse__c`** e incluí-lo no layout de Lead da fila de captação.
- [ ] **1.6 Criar o GAU "Bolsa Aluno".**
- [ ] **1.7 Dar acesso aos campos novos** (Field-Level Security) nos Permission Sets `MTDB_Captacao`, `MTDB_Diretoria` e `MTDB_Admin_Interno`. **Não** dê acesso a objetos nos Permission Sets do portal: o portal lê tudo pelo Apex, como hoje.

**Pronto quando:** consultar `SELECT DeveloperName, Valor_Minimo__c FROM MTDB_Plano_Doacao__mdt ORDER BY Ordem__c` devolve os 4 planos, e o bloco Pix do portal mostra a chave.

### Fase 2 — Automação no CRM

- [ ] **2.1 Flow before-save `MTDB_RD_Define_Plano`** (Recurring Donation, criar e atualizar, quando `npe03__Amount__c` mudar):
    1. *Get Records* em `MTDB_Plano_Doacao__mdt` com `Ativo__c = true`, ordenado por `Valor_Minimo__c` **decrescente**.
    2. *Loop*: o primeiro plano com `Valor_Minimo__c <= Amount` define o plano → `Faixa_Nivel__c = DeveloperName`.
    3. Se nenhum plano couber (doação abaixo de R$ 50), `Faixa_Nivel__c` fica vazio. É uma doação recorrente fora do Bolsa Aluno.
    - *Por quê:* o plano passa a ser derivado do valor e nunca é digitado. Isso elimina a inconsistência que existe hoje. Um doador de R$ 280 cai em Padrinho automaticamente.
- [ ] **2.2 Screen Flow `MTDB_Ativar_Plano_Bolsa`** (botão no Contact, usado pela captação depois de conferir o primeiro Pix):
    - **Tela 1:** escolher o plano (radio a partir de `MTDB_Plano_Doacao__mdt`), valor (preenchido com o mínimo, editável para mais), dia do mês, data de início e consentimento do mural (checkbox + nome de exibição).
    - **Criar o Recurring Donation:** `npe03__Contact__c`, `npe03__Amount__c`, `npe03__Installment_Period__c = Monthly`, `npsp__RecurringType__c = Open`, `npsp__Day_of_Month__c`, `npsp__StartDate__c`, `Canal_Pagamento__c = Pix`, `Origem_Captacao__c = Site`, `Plano_Ativado_Em__c = hoje` e `npe03__Recurring_Donation_Campaign__c` = campanha "Bolsa Aluno 2027".
    - **Criar a alocação padrão** (`npsp__Allocation__c` com `npsp__Recurring_Donation__c`, `npsp__General_Accounting_Unit__c` e `npsp__Percent__c = 100`) no GAU do plano (`GAU_Destino__c`).
    - **Fault path** com mensagem clara na tela.
    - *Por quê:* garante que todo plano nasce com os mesmos campos, e a equipe não precisa saber quais campos do NPSP preencher.
- [ ] **2.3 Flow after-save `MTDB_Plano_Boas_Vindas`** (Recurring Donation criado com `Faixa_Nivel__c` preenchido):
    - e-mail de boas-vindas com o **certificado digital** (Lightning Email Template; ver 6.1);
    - adiciona o Contact à campanha "Newsletter Apoiadores";
    - **Padrinho e Patrono:** Task para a coordenação "Vincular afilhado(a)" (prazo de 15 dias);
    - **Patrono:** Tasks para a captação "Agendar visita ao Instituto" e "Produzir placa de reconhecimento".
    - *Por quê:* cada benefício que exige uma pessoa vira uma tarefa com dono e prazo, em vez de depender de memória.
- [ ] **2.4 Revisar o Flow ativo `Apadrinhamento_Relatorio_Trimestral`:** o filtro deve ser `Faixa_Nivel__c IN (Parceiro, Padrinho, Patrono)` e `npsp__Status__c = Active`. Apague os Flows obsoletos `Relatorio_Trimestral_Apadrinhamento` e `Apoio_Confirmado_Vincula_Padrinho` depois de conferir que não são usados.
- [ ] **2.5 Flow agendado mensal `MTDB_Update_Mensal_Afilhado`:** para Padrinho e Patrono com `Jovem_Apadrinhado__c` preenchido, envia um e-mail com o primeiro nome do jovem, o nível CBMT atual e a situação escolar resumida.
    - Nunca enviar sobrenome, endereço, notas nem dados de saúde.
    - Só incluir foto se `Contact.Autorizacao_Imagem__c = true` no jovem.
- [ ] **2.6 Validation Rule em Recurring Donation:** `Jovem_Apadrinhado__c` só pode ser preenchido quando `Faixa_Nivel__c` for `Padrinho` ou `Patrono`.

**Pronto quando:** rodar o Screen Flow para um Contact de teste com R$ 200 cria um Recurring Donation com Faixa "Padrinho", a alocação em "Bolsa Aluno", o e-mail de boas-vindas e a Task "Vincular afilhado(a)".

### Fase 3 — Portal público: seção de planos

- [ ] **3.1 Apex: método `planos()` em `PortalApoioController`** (lista de DTOs lida de `MTDB_Plano_Doacao__mdt`; ver 5.1).
- [ ] **3.2 Apex: passar o plano no formulário.** Em `PortalApoioController.registrarManifestacao`, acrescente o parâmetro `String plano`. Em `ApoiadorService.Inscricao`, acrescente `public String plano;`. Ao criar o Lead, preencha `Plano_Interesse__c = dados.plano`, validando que o valor existe entre os planos ativos.
    - *Por quê:* a equipe recebe o Lead sabendo qual plano a pessoa escolheu e não precisa perguntar de novo pelo WhatsApp.
- [ ] **3.3 Novo LWC `portalPlanos`** com os 4 arquivos das seções 5.3 a 5.5 (HTML, JS, meta e CSS), copiados como estão. O botão de cada cartão dispara o evento `planoescolhido`.
    - *Por quê:* esse código reproduz a tela aprovada (seção 5.2), incluindo o alinhamento à grade do portal, as quebras 1/2/4 colunas e os preços na mesma linha.
- [ ] **3.4 Ajustar `portalMtdb`** conforme a seção 5.6:
    - trocar o subtítulo da seção de doações;
    - inserir `<c-portal-planos>` **entre o topo da seção de doações e o bloco Pix**;
    - ouvir `planoescolhido`: marcar "Doação mensal", guardar o plano, mostrar "Plano escolhido: … · trocar" no formulário e rolar até `quero-apoiar`;
    - enviar `plano` no `registrar`.
- [ ] **3.5 Conferir com o mockup:** abra o portal em 1440 px, 768 px e 390 px (DevTools → modo dispositivo) e compare com as imagens da seção 5.2. A tela deve sair igual: mesmo texto, mesma ordem, mesmas cores e o selo "Mais popular" no Patrono.
- [ ] **3.6 Atualizar as classes de teste** `PortalApoioControllerTest` e `ApoiadorServiceTest`: plano válido, plano inexistente (rejeitado) e plano vazio (continua funcionando).
- [ ] **3.7 Publicar o site** (*Experience Builder → Publish*).

**Pronto quando:** a seção de doações está igual ao mockup aprovado no celular e no desktop; clicar em "Quero ser Padrinho" leva ao formulário com "Doação mensal" marcada e "Plano escolhido: Padrinho / Madrinha"; e o envio cria um Lead com `Plano_Interesse__c = Padrinho`.

### Fase 4 — Mural de apoiadores e "Meu plano" na Minha área

> O diagnóstico da Minha área e o plano para liberá-la estão em `docs/planos/minha-area.md` (07/12/2026).

- [ ] **4.1 Mural digital (portal público):** método `mural()` em `PortalApoioController`. Ele devolve **somente** `Nome_no_Mural__c` dos Recurring Donations ativos com `Exibir_no_Mural__c = true`, sem valor, sem e-mail e sem plano. Os nomes aparecem numa faixa simples abaixo dos planos.
- [ ] **4.2 "Meu plano" na Minha área (`portalAreaApoiador`):** plano atual, valor, data de ativação, lista de benefícios (do CMDT), afilhado (só o primeiro nome, se houver) e o botão "Quero mudar de plano". O botão cria uma Task para a captação, sem alterar o plano direto.
- [ ] **4.3 Badge para redes sociais:** Static Resource com a imagem do badge (Parceiro em diante), com botão de download em "Meu plano".
- [ ] **4.4 Pré-requisito:** a Minha área só funciona com usuário de portal ligado a um Contact, e **hoje não existe nenhum**. Antes da Fase 4, defina como o doador recebe acesso (decisão em aberto 9.4).

**Pronto quando:** um usuário de portal de teste vê "Meu plano: Padrinho/Madrinha" com os benefícios, e o mural público mostra só os nomes autorizados.

### Fase 5 — Indicadores

- [ ] **5.1 No Painel de Captação** (`PainelCaptacaoController` + `painelCaptacao`), acrescentar:
    - doadores ativos por plano;
    - receita recorrente do Bolsa Aluno;
    - **bolsas cobertas** = soma de `npe03__Amount__c` ativos ÷ `Valor_Bolsa_Mensal__c`.
- [ ] **5.2 Relatório** "Bolsa Aluno — doadores por plano" (Recurring Donations agrupados por `Faixa_Nivel__c`).
- [ ] **5.3 Migrar os 9 Recurring Donations existentes:** basta um update em lote sem mudar o valor. O Flow 2.1 recalcula `Faixa_Nivel__c`. Depois, apague `Nivel_Apadrinhamento__c`.

---

## 5. Referência de implementação

### 5.1 Apex — `PortalApoioController.planos()`

```apex
public class Plano {
  @AuraEnabled public String codigo;
  @AuraEnabled public String rotulo;
  @AuraEnabled public Decimal valor;
  @AuraEnabled public String equivalencia;
  @AuraEnabled public List<String> beneficios;
  @AuraEnabled public Boolean destaque;
  @AuraEnabled public String selo;
}

@AuraEnabled(cacheable=true)
public static List<Plano> planos() {
  List<Plano> saida = new List<Plano>();
  for (MTDB_Plano_Doacao__mdt p : [
    SELECT DeveloperName, Rotulo_Portal__c, Valor_Minimo__c, Equivalencia__c,
           Beneficios__c, Destaque__c, Selo_Destaque__c, Ordem__c
    FROM MTDB_Plano_Doacao__mdt
    WHERE Ativo__c = true
    ORDER BY Valor_Minimo__c, Ordem__c
  ]) {
    Plano item = new Plano();
    item.codigo = p.DeveloperName;
    item.rotulo = p.Rotulo_Portal__c;
    item.valor = p.Valor_Minimo__c;
    item.equivalencia = p.Equivalencia__c;
    item.beneficios = String.isBlank(p.Beneficios__c)
      ? new List<String>()
      : p.Beneficios__c.split('\\r?\\n');
    item.destaque = p.Destaque__c;
    item.selo = p.Destaque__c ? p.Selo_Destaque__c : null;
    saida.add(item);
  }
  return saida;
}
```

### 5.2 Tela aprovada (mockup de referência)

O código das seções 5.3 a 5.6 reproduz exatamente as telas aprovadas:

| Versão | Arquivo |
| --- | --- |
| Desktop (1440 px) | [mockup/bolsa-aluno-desktop.png](mockup/bolsa-aluno-desktop.png) |
| Celular (390 px) | [mockup/bolsa-aluno-celular.png](mockup/bolsa-aluno-celular.png) |
| HTML de referência (abre no navegador) | [mockup/bolsa-aluno.html](mockup/bolsa-aluno.html) |

Onde os planos entram na seção de doações do `portalMtdb`:

```
<section class="faixa faixa--doacao">            ← já existe (fundo creme #fff7f0)
  .doacoes__topo  "Doações / Faça parte desta história" (subtítulo novo, 5.6)
  <c-portal-planos>                              ← NOVO
      linha divisória
      "Bolsa Aluno / Apoie hoje. Transforme todo mês." + texto
      4 cartões (1 coluna no celular · 2 no tablet · 4 a partir de 1024 px)
      "Prefere uma doação única? Use o Pix abaixo…"
  <c-mtdb-pix-copiar>                            ← já existe, sem mudança
  formulário "Quero apoiar"                      ← já existe (ajustes em 5.6)
</section>
```

**Por que o `portalPlanos` repete classes do portal:** o CSS de um LWC não passa para os componentes filhos. Por isso `.conteudo`, `.sobretitulo` e as fontes dos títulos estão copiados dentro do `portalPlanos`, com os mesmos valores do `portalMtdb.css`. Sem isso, os cartões ficam colados na borda esquerda, como aconteceu no primeiro teste.

### 5.3 LWC `portalPlanos` — `portalPlanos.html`

```html
<template>
  <div class="conteudo planos">
    <div class="planos__cab">
      <p class="sobretitulo">Bolsa Aluno</p>
      <h3 id="t-planos">Apoie hoje. Transforme todo mês.</h3>
      <p class="planos__texto">
        Escolha um plano mensal. Cada plano mantém parte ou o total da bolsa de um jovem nos treinos e no acompanhamento escolar.
      </p>
    </div>

    <template lwc:if={temPlanos}>
      <ul class="planos__grade" aria-labelledby="t-planos">
        <template for:each={planos} for:item="p">
          <li key={p.codigo} class={p.classe}>
            <template lwc:if={p.selo}><span class="plano__selo">{p.selo}</span></template>
            <h4 class="plano__nome">{p.rotulo}</h4>
            <p class="plano__preco">
              <span class="plano__moeda">R$</span>{p.valorTexto}<span class="plano__periodo">/mês</span>
            </p>
            <p class="plano__equivalencia">{p.equivalencia}</p>
            <ul class="plano__beneficios">
              <template for:each={p.beneficios} for:item="b">
                <li key={b.chave} class={b.classe}>{b.texto}</li>
              </template>
            </ul>
            <button type="button" class="plano__botao" data-codigo={p.codigo} onclick={escolher}>
              {p.textoBotao}
            </button>
          </li>
        </template>
      </ul>
      <p class="planos__nota">Prefere uma doação única? Use o Pix abaixo, com qualquer valor.</p>
    </template>
  </div>
</template>
```

### 5.4 LWC `portalPlanos` — `portalPlanos.js` e `portalPlanos.js-meta.xml`

```js
import { LightningElement, wire } from "lwc";
import buscarPlanos from "@salesforce/apex/PortalApoioController.planos";

const NUMERO = new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 0 });

/**
 * Cartões do Bolsa Aluno. Os planos vêm de MTDB_Plano_Doacao__mdt pelo Apex;
 * o clique avisa o portalMtdb, que preenche o formulário "Quero apoiar".
 */
export default class PortalPlanos extends LightningElement {
  planos = [];

  @wire(buscarPlanos)
  receberPlanos({ data, error }) {
    if (data) {
      this.planos = data.map((p) => ({
        ...p,
        valorTexto: NUMERO.format(p.valor),
        classe: p.destaque ? "plano plano--destaque" : "plano",
        // "Padrinho / Madrinha" vira "Quero ser Padrinho", como no mockup aprovado.
        textoBotao: `Quero ser ${p.rotulo.split(" /")[0]}`,
        beneficios: (p.beneficios || []).map((texto, i) => ({
          chave: `${p.codigo}-${i}`,
          texto,
          classe: i === 0 && texto.startsWith("Tudo do") ? "herda" : ""
        }))
      }));
    } else if (error) {
      this.planos = [];
    }
  }

  get temPlanos() {
    return this.planos.length > 0;
  }

  escolher(evento) {
    const codigo = evento.currentTarget.dataset.codigo;
    const plano = this.planos.find((p) => p.codigo === codigo);
    this.dispatchEvent(
      new CustomEvent("planoescolhido", {
        detail: { codigo, rotulo: plano?.rotulo, valor: plano?.valor }
      })
    );
  }
}
```

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>62.0</apiVersion>
    <isExposed>false</isExposed>
    <masterLabel>Portal MTDB - Planos Bolsa Aluno</masterLabel>
    <description>Cartões dos planos mensais do Bolsa Aluno, usados dentro do portalMtdb.</description>
</LightningComponentBundle>
```

`isExposed` fica `false` porque o componente só existe dentro do `portalMtdb`, não como bloco solto no Experience Builder.

### 5.5 LWC `portalPlanos` — `portalPlanos.css`

```css
/*
 * Planos Bolsa Aluno. Tokens, .conteudo e .sobretitulo repetidos do
 * portalMtdb.css: o CSS do pai não alcança este componente.
 */
:host {
  --vermelho: #e02126;
  --vermelho-escuro: #b91c1c;
  --laranja: #f07620;
  --azul: #1b3a5c;
  --tinta: #0b1120;
  --texto: #334155;
  --suave: #64748b;
  --borda: #e2e8f0;
  --largura: 72rem;
  --respiro: clamp(1rem, 4vw, 2rem);
  display: block;
  color: var(--texto);
  font-family: "Lato", system-ui, sans-serif;
  line-height: 1.5;
}
*,
*::before,
*::after {
  box-sizing: border-box;
}
h3,
h4,
p {
  margin: 0;
}
h3,
h4 {
  font-family: "Poppins", "Lato", sans-serif;
  color: var(--tinta);
}
.conteudo {
  margin-inline: auto;
  max-width: var(--largura);
  padding-inline: var(--respiro);
  width: 100%;
}
.sobretitulo {
  margin: 0 0 0.25rem;
  font-size: 0.8rem;
  font-weight: 700;
  letter-spacing: 0.12em;
  text-transform: uppercase;
  color: var(--vermelho);
}

/* ===== Cabeçalho do Bolsa Aluno ===== */
.planos {
  padding-bottom: clamp(2rem, 5vw, 3rem);
}
.planos__cab {
  margin: 0.5rem 0 1.5rem;
  padding-top: 1.75rem;
  border-top: 1px solid #f3dcc8;
}
.planos__cab h3 {
  margin: 0 0 0.5rem;
  font-size: clamp(1.25rem, 2.4vw, 1.6rem);
  line-height: 1.2;
}
.planos__texto {
  max-width: 60ch;
  color: var(--suave);
  font-size: 1.05rem;
}

/* ===== Grade: 1 coluna (celular) · 2 (tablet) · 4 (desktop) ===== */
.planos__grade {
  display: grid;
  gap: 1.25rem;
  grid-template-columns: minmax(0, 1fr);
  list-style: none;
  margin: 0;
  padding: 1rem 0 0; /* espaço para o selo "Mais popular" */
}
@media (min-width: 600px) {
  .planos__grade {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    row-gap: 2rem;
  }
}
@media (min-width: 1024px) {
  .planos__grade {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}

/* ===== Cartão ===== */
.plano {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  min-width: 0;
  padding: 1.75rem 1.5rem 1.5rem;
  background: #fff;
  border: 1px solid var(--borda);
  border-top: 4px solid var(--azul);
  border-radius: 12px;
  box-shadow: 0 2px 12px rgba(11, 17, 32, 0.05);
}
.plano--destaque {
  border: 2px solid var(--laranja);
  border-top-width: 4px;
  box-shadow: 0 10px 28px rgba(240, 118, 32, 0.22);
}
.plano__selo {
  position: absolute;
  top: -0.9rem;
  left: 50%;
  transform: translateX(-50%);
  padding: 0.3rem 1rem;
  border-radius: 999px;
  background: var(--laranja);
  color: var(--tinta); /* branco sobre laranja não passa contraste AA */
  font: 700 0.72rem/1.4 "Poppins", sans-serif;
  letter-spacing: 0.08em;
  text-transform: uppercase;
  white-space: nowrap;
}
.plano__nome {
  color: var(--azul);
  font: 700 1.05rem/1.3 "Poppins", sans-serif;
  letter-spacing: 0.04em;
  text-transform: uppercase;
}
/* Nome com altura fixa a partir do tablet: "Padrinho / Madrinha" quebra em
   duas linhas e, sem isto, desalinharia os preços. */
@media (min-width: 600px) {
  .plano__nome {
    min-height: 2.6em;
    display: flex;
    align-items: flex-end;
  }
}
.plano__preco {
  color: var(--tinta);
  font: 700 2.6rem/1 "Poppins", sans-serif;
  letter-spacing: -0.02em;
}
.plano__moeda,
.plano__periodo {
  font-size: 1rem;
  font-weight: 600;
  color: var(--suave);
  letter-spacing: 0;
}
.plano__moeda {
  margin-right: 0.25rem;
}
.plano__equivalencia {
  padding-bottom: 0.9rem;
  border-bottom: 1px solid var(--borda);
  color: var(--vermelho-escuro); /* laranja em texto pequeno não passa contraste AA */
  font-weight: 700;
}
.plano__beneficios {
  display: grid;
  gap: 0.5rem;
  align-content: start;
  flex: 1;
  margin: 0;
  padding: 0;
  list-style: none;
}
.plano__beneficios li {
  position: relative;
  padding-left: 1.4rem;
  line-height: 1.45;
}
.plano__beneficios li::before {
  content: "+";
  position: absolute;
  left: 0;
  color: var(--vermelho);
  font-weight: 700;
}
.plano__beneficios li.herda {
  color: var(--tinta);
  font-weight: 700;
}
.plano__botao {
  min-height: 46px;
  margin-top: 0.5rem;
  border: 0;
  border-radius: 999px;
  background: var(--vermelho);
  color: #fff;
  font: 700 0.95rem "Poppins", sans-serif;
  cursor: pointer;
}
.plano__botao:hover {
  background: var(--vermelho-escuro);
}
.plano--destaque .plano__botao {
  background: var(--laranja);
  color: var(--tinta);
}
.plano--destaque .plano__botao:hover {
  background: #d9661a;
}
.plano__botao:focus-visible {
  outline: 3px solid #145a8a; /* mesmo foco do portal */
  outline-offset: 2px;
}
.planos__nota {
  margin-top: 1.75rem;
  color: var(--suave);
  font-size: 0.9rem;
  text-align: center;
}
@media (prefers-reduced-motion: reduce) {
  * {
    transition: none !important;
  }
}
```

### 5.6 Ajustes em `portalMtdb`

**`portalMtdb.html`: subtítulo novo e o componente entre o topo e o Pix**

```html
<div class="conteudo secao doacoes__topo">
  <p class="sobretitulo">Doações</p>
  <h2 id="t-doacoes">Faça parte desta história</h2>
  <p class="secao__sub">Escolha um plano mensal do Bolsa Aluno, doe por Pix agora ou conte como quer apoiar: voluntariado ou parceria.</p>
</div>
<c-portal-planos onplanoescolhido={aoEscolherPlano}></c-portal-planos>
<c-mtdb-pix-copiar ...></c-mtdb-pix-copiar>   <!-- sem mudança -->
```

**`portalMtdb.html`: no formulário, logo acima do `<fieldset class="grupo">`**

```html
<template lwc:if={planoEscolhido}>
  <p class="plano-escolhido">
    Plano escolhido: <strong>{planoEscolhido.rotulo} — R$ {planoEscolhido.valor}/mês</strong>
    <button type="button" class="link" onclick={limparPlano}>trocar</button>
  </p>
</template>
```

**`portalMtdb.js`**

```js
  planoEscolhido;

  aoEscolherPlano(evento) {
    this.planoEscolhido = evento.detail;
    if (!this.selecionadas.includes("Doacao_Mensal")) {
      this.selecionadas = [...this.selecionadas, "Doacao_Mensal"];
    }
    // As caixas do formulário não são controladas: marca a "Doação mensal" na tela também.
    const caixa = this.template.querySelector('input[type="checkbox"][value="Doacao_Mensal"]');
    if (caixa) caixa.checked = true;
    this.irPara("quero-apoiar");
  }

  limparPlano() {
    this.planoEscolhido = undefined;
    this.irPara("doacoes");
  }
```

No `enviar`, inclua o plano na chamada que já existe:

```js
      const r = await registrar({
        // ...parâmetros atuais...
        plano: this.planoEscolhido?.codigo || null
      });
```

**`portalMtdb.css`**

```css
.plano-escolhido {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.25rem 0.75rem;
  padding: 0.75rem 1rem;
  border: 1px solid var(--borda);
  border-left: 4px solid var(--laranja);
  border-radius: 12px;
  background: #fff7f0;
}
.plano-escolhido .link {
  border: 0;
  background: none;
  padding: 0;
  cursor: pointer;
  font: inherit;
}
```

### 5.7 Diferenças em relação à arte de referência

A arte usa fundo preto e dourado. A tela aprovada segue a identidade do portal:

| Na arte | Na tela aprovada |
| --- | --- |
| Cartões escuros sobre fundo preto | Cartões brancos com borda superior azul (`--azul`), sobre o fundo creme da seção de doações (`#fff7f0`) |
| Moldura e selo dourados no destaque (Patrono) | Borda, selo e botão laranja (`--laranja`), com texto escuro (`--tinta`) |
| Equivalência em dourado | `--vermelho-escuro` (laranja em texto pequeno não tem contraste suficiente) |
| "+" dourado | "+" vermelho (`--vermelho`); a linha "Tudo do …" em negrito |
| Título serifado em itálico | Poppins, como os outros títulos do portal |
| Botão "Quero ser …" ausente | Botão em cada cartão, que leva ao formulário já preenchido |

---

## 6. Como cada benefício é entregue

| Benefício | Plano | Como | Fase |
| --- | --- | --- | --- |
| Certificado digital de apoiador | Apoiador+ | E-mail de boas-vindas (Flow 2.3) com o certificado em HTML (Lightning Email Template com nome e data de ativação) | 2 |
| Newsletter mensal | Apoiador+ | Membro da campanha "Newsletter Apoiadores" (Flow 2.3); envio pela equipe via List Email | 2 |
| Nome no mural digital | Apoiador+ | `Exibir_no_Mural__c` + `Nome_no_Mural__c`; faixa pública no portal | 4 |
| Relatório trimestral | Parceiro+ | Flow existente `Apadrinhamento_Relatorio_Trimestral`, com o filtro revisado | 2 |
| Badge nas redes sociais | Parceiro+ | Imagem (Static Resource) baixada em "Meu plano" | 4 |
| Conheça seu(sua) afilhado(a) | Padrinho+ | `Jovem_Apadrinhado__c` vinculado pela coordenação (Task do Flow 2.3); exibe só o primeiro nome e o nível | 2 e 4 |
| Updates mensais personalizados | Padrinho+ | Flow agendado 2.5 | 2 |
| Visita ao Instituto | Patrono | Task para a captação (Flow 2.3) | 2 |
| Placa de reconhecimento | Patrono | Task para a captação (Flow 2.3) | 2 |
| 1 bolsa + material | Patrono | Alocação em GAU (decisão 9.2) | 2 |

---

## 7. Versionamento

Depois de cada fase, baixe a metadata da sandbox para o repositório:

```bash
sf project retrieve start -o devmtdb -m "CustomObject:MTDB_Plano_Doacao__mdt" -m "CustomMetadata:MTDB_Plano_Doacao" -m "CustomField:npe03__Recurring_Donation__c.Exibir_no_Mural__c" -m "CustomField:npe03__Recurring_Donation__c.Nome_no_Mural__c" -m "CustomField:npe03__Recurring_Donation__c.Plano_Ativado_Em__c" -m "CustomField:Lead.Plano_Interesse__c" -m "Flow:MTDB_RD_Define_Plano" -m "Flow:MTDB_Ativar_Plano_Bolsa" -m "Flow:MTDB_Plano_Boas_Vindas" -m "ApexClass:PortalApoioController" -m "ApexClass:ApoiadorService" -m "LightningComponentBundle:portalPlanos" -m "LightningComponentBundle:portalMtdb"
```

Use um commit por fase, por exemplo `feat(portal): planos Bolsa Aluno no portal público`.

### 7.1 Ajustes de 07/12/2026 (feitos na branch `feat/leilao-portal`)

- **Ordem dos cartões:** `PortalApoioController.planos()` passou a ordenar por `Valor_Minimo__c` (do menor para o maior), com `Ordem__c` como desempate. `Ordem__c` precisa estar no `SELECT`: sem ele, a org ignorava o `ORDER BY`. O teste `PortalApoioControllerTest` confere a ordem crescente.
- **Efeito nos cartões:** `portalPlanos.css` ganhou o mesmo destaque ao passar o cursor usado nos lotes do leilão (só em telas com mouse; respeita `prefers-reduced-motion`).
- **Portal principal:** banner novo e carrossel de fotos na seção Histórias. Detalhes em `docs/planos/leilao.md`, item 2.4e.

---

## 8. Testes de aceite

| # | Cenário | Resultado esperado |
| --- | --- | --- |
| 1 | Visitante abre o portal no celular (390 px) | 4 cartões empilhados, selo do destaque visível, sem rolagem horizontal; igual a `mockup/bolsa-aluno-celular.png` |
| 1b | Tablet (768 px) | Cartões em 2 colunas (2 + 2), nunca 3 + 1 |
| 1c | Desktop (1440 px) | 4 cartões lado a lado, preços na mesma linha, alinhados ao título da seção; igual a `mockup/bolsa-aluno-desktop.png` |
| 2 | Clica em "Quero ser Patrono" | Rola até o formulário; "Doação mensal" marcada; "Plano escolhido: Patrono — R$ 500/mês" |
| 3 | Envia o formulário com consentimento | Lead criado com `Plano_Interesse__c = Patrono` na fila de captação |
| 4 | Portal recém-publicado | Só o cartão Patrono tem borda laranja e o selo "Mais popular" |
| 4b | Admin move o destaque para outro plano no CMDT | O portal mostra o destaque no novo plano sem nenhum deploy |
| 5 | Captação ativa o plano com R$ 280 | Recurring Donation com Faixa "Padrinho", alocação "Bolsa Aluno", e-mail de boas-vindas, Task "Vincular afilhado(a)" |
| 6 | Valor de um Recurring Donation passa de R$ 280 para R$ 90 | `Faixa_Nivel__c` vira "Apoiador" |
| 7 | Doador sem `Exibir_no_Mural__c` | O nome não aparece no mural |
| 8 | Tentar vincular afilhado a um plano Parceiro | Validation Rule bloqueia |
| 9 | Update mensal do afilhado | O e-mail tem só o primeiro nome, o nível e a situação escolar, sem sobrenome, notas ou saúde |

---

## 9. Decisões em aberto

| # | Tema | Opções | Recomendação |
| --- | --- | --- | --- |
| 9.1 | Selo "Mais popular" | **Decidido: Patrono**, como na arte | Registro `Patrono` com `Destaque__c = true` e `Selo_Destaque__c = "Mais popular"`; os outros três com `Destaque__c = false`. Como o selo vem do CMDT, dá para trocar depois sem deploy |
| 9.2 | Divisão do Patrono (R$ 500) | 100% Bolsa Aluno · R$ 200 bolsa + R$ 300 Kits e equipamento | Validar com a diretoria; implementar como duas alocações percentuais (40% / 60%) |
| 9.3 | Quem cria o Recurring Donation | Automático na conversão do Lead · Screen Flow após o primeiro Pix | **Screen Flow após o primeiro Pix** (seção 2) |
| 9.4 | Acesso do doador à Minha área | Equipe cria o usuário de portal na ativação · autocadastro | Equipe cria o usuário na ativação (o texto atual do login já orienta isso). Exige licença Customer Community; confirmar quantas a ONG tem |
| 9.5 | Pix recorrente automático | Manter conferência manual · gateway (Pix Automático/cartão) | Manual nesta fase. O gateway é um projeto separado |
| 9.6 | Doações abaixo de R$ 50 | Fora do Bolsa Aluno · plano "Amigo" livre | Fora do Bolsa Aluno: continuam como Recurring Donation comum |
