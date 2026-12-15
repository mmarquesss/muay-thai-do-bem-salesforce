import { LightningElement, api, wire, track } from "lwc";
import { refreshApex } from "@salesforce/apex";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";

import carregar from "@salesforce/apex/InicioImpactoController.carregar";
import acionarFamilias from "@salesforce/apex/InicioImpactoController.acionarFamilias";

const PAINEL_VAZIO = {
  indicadores: [],
  origens: [],
  alertas: [],
  opcoesNucleo: [],
  opcoesSituacao: [],
  restricoes: []
};

/** Cartões do topo, na ordem da moldura aprovada. O rodapé de cada um diz de
 *  QUE recorte o número veio — sem isso, "Egressos empregados: 60%" não
 *  informa sobre quem. */
const CARTOES = [
  {
    chave: "jovensAtendidos",
    rotulo: "Jovens atendidos",
    escopo: "mes",
    motivoSemDelta:
      "Sem jovens com data de ingresso no mês anterior para comparar."
  },
  {
    chave: "frequencia",
    rotulo: "Frequência nos núcleos",
    escopo: "mes",
    motivoSemDelta:
      "A fotografia mensal ainda não rodou — o primeiro comparativo sai no mês que vem."
  },
  {
    chave: "evasao",
    rotulo: "Evasão no trimestre",
    escopo: "trimestre",
    motivoSemDelta: "Sem fotografia de trimestre anterior para comparar."
  },
  {
    chave: "egressosEmpregados",
    rotulo: "Egressos empregados",
    escopo: "egressos",
    motivoSemDelta:
      "A fotografia mensal ainda não rodou — o primeiro comparativo sai no mês que vem."
  }
];

const TONS = {
  success: "slds-theme_success",
  warning: "slds-theme_warning",
  error: "slds-theme_error"
};

const CONTATO = {
  todos: "Qualquer data",
  sem: "Nunca contatado",
  7: "Nos últimos 7 dias",
  30: "Nos últimos 30 dias",
  "30mais": "Há mais de 30 dias"
};

export default class InicioImpacto extends NavigationMixin(LightningElement) {
  @api recordId;

  @track painel = PAINEL_VAZIO;
  viewState = "loading";
  mensagemErro = "";

  // Núcleo e situação vão ao servidor (mudam a conta). Busca e último
  // contato filtram a lista já carregada.
  filtroNucleo = "";
  filtroSituacao = "";
  filtroBusca = "";
  filtroContato = "todos";

  selecionados = new Set();
  aviso = "";
  avisoTom = "success";
  mostrarEvidencia = false;

  resultadoApex;

  @wire(carregar, { nucleo: "$filtroNucleo", situacao: "$filtroSituacao" })
  recebeuPainel(resultado) {
    this.resultadoApex = resultado;
    const { data, error } = resultado;
    if (data) {
      this.painel = data;
      this.selecionados = new Set();
      this.viewState = "default";
    } else if (error) {
      this.mensagemErro = this.textoDoErro(error);
      this.viewState = "error";
    }
  }

  textoDoErro(error) {
    if (error && error.body && error.body.message) {
      return error.body.message;
    }
    return "Erro inesperado ao consultar os dados. Tente novamente em instantes.";
  }

  // ---------------------------------------------------------------- estados
  get showLoading() {
    return this.viewState === "loading";
  }
  get showError() {
    return this.viewState === "error";
  }

  get temRestricoes() {
    return (this.painel.restricoes || []).length > 0;
  }
  get restricoesTexto() {
    return (this.painel.restricoes || []).join(", ");
  }

  get avisoClasse() {
    return `slds-box slds-var-m-bottom_medium ${TONS[this.avisoTom] || TONS.success}`;
  }

  // ------------------------------------------------------------- cabeçalho
  get subtitulo() {
    const periodo = this.painel.periodo;
    if (!periodo) {
      return "Indicadores de impacto, arrecadação do mês e fila de alertas de evasão dos núcleos.";
    }
    return `Período de referência: ${periodo}. Indicadores de impacto, arrecadação do mês e fila de alertas de evasão dos núcleos.`;
  }

  // --------------------------------------------------------------- números
  formatar(valor, unidade) {
    if (valor === null || valor === undefined) {
      return "Sem dado";
    }
    if (unidade === "Moeda") {
      return new Intl.NumberFormat("pt-BR", {
        style: "currency",
        currency: "BRL",
        maximumFractionDigits: 0
      }).format(valor);
    }
    if (unidade === "Percentual") {
      return `${new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 1 }).format(valor)}%`;
    }
    return new Intl.NumberFormat("pt-BR").format(valor);
  }

  rodapeDoCartao(cartao, metrica) {
    const meta =
      metrica.meta === null || metrica.meta === undefined
        ? null
        : this.formatar(metrica.meta, metrica.unidade);
    const recorte = {
      mes: this.painel.periodo,
      trimestre: this.trimestreCorrente,
      egressos: "Todos os egressos"
    }[cartao.escopo];

    if (!meta) {
      return recorte || "";
    }
    return `Meta ${meta} · ${recorte || ""}`.trim();
  }

  get trimestreCorrente() {
    const hoje = new Date();
    return `${Math.floor(hoje.getMonth() / 3) + 1}º tri/${hoje.getFullYear()}`;
  }

  /** Transforma a Metrica crua do Apex no que o cartão precisa desenhar. */
  cartao(cartao) {
    const m = this.painel[cartao.chave];
    if (!m) {
      return {
        chave: cartao.chave,
        rotulo: cartao.rotulo,
        valorTexto: "Sem acesso",
        temDelta: false,
        motivoSemDelta: "Você não tem permissão para ver este indicador.",
        rodape: ""
      };
    }

    const temDelta = m.delta !== null && m.delta !== undefined;
    const sobe = temDelta && m.delta > 0;
    // "Subiu" não é "melhorou": na evasão, subir é piorar.
    const bom = temDelta && (m.maiorEMelhor ? m.delta >= 0 : m.delta <= 0);

    return {
      chave: cartao.chave,
      rotulo: cartao.rotulo,
      valorTexto: this.formatar(m.valor, m.unidade),
      semaforo: m.semaforo,
      classeBadge: this.classeBadge(m.tom),
      temDelta,
      seta: sobe ? "▲" : "▼",
      deltaTexto: temDelta
        ? `${sobe ? "+" : ""}${new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 1 }).format(m.delta)} ${m.deltaUnidade || "%"} ${m.deltaRotulo || ""}`.trim()
        : "",
      direcaoLeitor: temDelta ? (bom ? "(melhora)" : "(piora)") : "",
      classeDelta: bom ? "slds-text-color_success" : "slds-text-color_error",
      motivoSemDelta: cartao.motivoSemDelta,
      rodape: this.rodapeDoCartao(cartao, m)
    };
  }

  classeBadge(tom) {
    const mapa = {
      success: "slds-badge_lightest slds-theme_success",
      warning: "slds-badge_lightest slds-theme_warning",
      error: "slds-badge_lightest slds-theme_error"
    };
    return mapa[tom] || "slds-badge_lightest";
  }

  get metricas() {
    return CARTOES.map((c) => this.cartao(c));
  }

  get indicadores() {
    return (this.painel.indicadores || []).map((i) => ({
      ...i,
      // O controller devolve '—' quando o indicador não tem meta: aí não
      // há semáforo para pintar, e um selo cinza mentiria menos do que um
      // verde, mas ainda assim mentiria.
      temSemaforo: !!i.semaforo && i.semaforo !== "—",
      classeBadge: this.classeBadge(i.tomSemaforo)
    }));
  }

  get temIndicadores() {
    return (this.painel.indicadores || []).length > 0;
  }

  // ----------------------------------------------------------- arrecadação
  get tituloArrecadado() {
    return this.painel.periodo
      ? `Arrecadado em ${this.painel.periodo}`
      : "Arrecadado no mês";
  }

  get arrecadado() {
    const m = this.painel.arrecadacao;
    if (!m) {
      return {
        valorTexto: "Sem acesso",
        temDelta: false,
        motivoSemDelta: "Você não tem permissão para ver a arrecadação.",
        rodape: ""
      };
    }
    const temDelta = m.delta !== null && m.delta !== undefined;
    const sobe = temDelta && m.delta > 0;
    return {
      valorTexto: this.formatar(m.valor, "Moeda"),
      temDelta,
      seta: sobe ? "▲" : "▼",
      deltaTexto: temDelta
        ? `${sobe ? "+" : ""}${new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 1 }).format(m.delta)}% ${m.deltaRotulo || ""}`.trim()
        : "",
      direcaoLeitor: sobe ? "(melhora)" : "(piora)",
      classeDelta: sobe ? "slds-text-color_success" : "slds-text-color_error",
      motivoSemDelta:
        "Sem arrecadação no mesmo mês do ano anterior para comparar.",
      rodape: m.meta ? `Meta ${this.formatar(m.meta, "Moeda")}` : ""
    };
  }

  get avanco() {
    const v = this.painel.avancoMeta;
    return v === null || v === undefined ? null : v;
  }
  get avancoTexto() {
    return this.avanco === null
      ? "Sem dado"
      : `${this.formatar(this.avanco, "Percentual")}`;
  }
  get avancoAria() {
    // A barra nunca passa de 100 visualmente, mas o número real continua
    // no rótulo ao lado — quem bateu 120% da meta precisa ver 120%.
    return this.avanco === null ? 0 : Math.min(Math.round(this.avanco), 100);
  }
  get estiloAvanco() {
    return `width: ${this.avancoAria}%`;
  }
  get legendaAvanco() {
    if (this.avanco === null) {
      return "Sem meta cadastrada para o mês.";
    }
    return this.avanco >= 100
      ? "Meta do mês batida."
      : "Percentual da meta do mês já arrecadado.";
  }

  get faltaParaMetaTexto() {
    const v = this.painel.faltaParaMeta;
    if (v === null || v === undefined) {
      return "Sem dado";
    }
    return v <= 0 ? "Meta batida" : this.formatar(v, "Moeda");
  }
  get legendaDiasRestantes() {
    const d = this.painel.diasRestantes;
    if (d === null || d === undefined) {
      return "";
    }
    return d === 1 ? "Resta 1 dia no mês" : `Restam ${d} dias no mês`;
  }

  get rotuloAnoAnterior() {
    const ano = new Date().getFullYear() - 1;
    return `Mesmo mês de ${ano}`;
  }
  get anoAnteriorTexto() {
    return this.formatar(this.painel.arrecadacaoAnoAnterior, "Moeda");
  }
  get legendaAnoAnterior() {
    return this.painel.arrecadacaoAnoAnterior === null ||
      this.painel.arrecadacaoAnoAnterior === undefined
      ? "Sem registro no período equivalente."
      : "Base da comparação ao lado.";
  }

  get origens() {
    return (this.painel.origens || []).map((o) => ({
      ...o,
      valorTexto: this.formatar(o.valorMes, "Moeda"),
      percentualTexto: this.formatar(o.percentual, "Percentual")
    }));
  }
  get temOrigens() {
    return (this.painel.origens || []).length > 0;
  }

  // ---------------------------------------------------------------- alertas
  get tituloAlertas() {
    return "Alertas de evasão";
  }

  get opcoesContato() {
    return Object.keys(CONTATO).map((valor) => ({
      label: CONTATO[valor],
      value: valor
    }));
  }

  /** O Apex manda Date como "2026-10-12". new Date() leria isso como meia-noite
   *  UTC e, em BRT, "hoje" viraria "ontem". Monta a data no fuso local. */
  diasDesde(iso) {
    if (!iso) {
      return null;
    }
    const [ano, mes, dia] = iso.split("-").map(Number);
    const alvo = new Date(ano, mes - 1, dia);
    const hoje = new Date();
    const zerado = new Date(
      hoje.getFullYear(),
      hoje.getMonth(),
      hoje.getDate()
    );
    return Math.round((zerado - alvo) / 86400000);
  }

  get alertasVisiveis() {
    const busca = this.filtroBusca.trim().toLowerCase();

    return (this.painel.alertas || [])
      .filter((a) => {
        if (busca && !(a.jovem || "").toLowerCase().includes(busca)) {
          return false;
        }
        if (this.filtroContato === "todos") {
          return true;
        }
        const dias = this.diasDesde(a.ultimoContato);
        if (this.filtroContato === "sem") {
          return dias === null;
        }
        if (dias === null) {
          return false;
        }
        if (this.filtroContato === "7") {
          return dias <= 7;
        }
        if (this.filtroContato === "30") {
          return dias <= 30;
        }
        return dias > 30;
      })
      .map((a) => ({
        ...a,
        nucleoTexto: a.nucleo || "Sem núcleo",
        frequenciaTexto: this.formatar(a.frequencia, "Percentual"),
        ultimoContatoTexto: this.textoUltimoContato(a.ultimoContato),
        classeBadge: this.classeBadge(a.tomSituacao),
        rotuloSelecao: `Selecionar ${a.jovem}`,
        selecionado: this.selecionados.has(a.id)
      }));
  }

  textoUltimoContato(iso) {
    const dias = this.diasDesde(iso);
    if (dias === null) {
      return "Nunca";
    }
    if (dias === 0) {
      return "Hoje";
    }
    if (dias === 1) {
      return "Ontem";
    }
    return `Há ${dias} dias`;
  }

  get temAlertasVisiveis() {
    return this.alertasVisiveis.length > 0;
  }
  get semAlertas() {
    return (this.painel.alertas || []).length === 0;
  }
  get semSelecao() {
    return this.selecionados.size === 0;
  }

  get contagemAlertas() {
    const visiveis = this.alertasVisiveis.length;
    const total = (this.painel.alertas || []).length;
    const selecao = this.selecionados.size
      ? ` · ${this.selecionados.size} selecionado(s)`
      : "";
    if (visiveis === total) {
      return `${total} jovem(ns) na fila${selecao}`;
    }
    return `${visiveis} de ${total} jovem(ns)${selecao}`;
  }

  /** Lista vazia por falta de dado e lista vazia por filtro são coisas
   *  diferentes: uma é boa notícia, a outra é o usuário procurando errado. */
  get filtrando() {
    return (
      this.filtroBusca.trim() !== "" ||
      this.filtroContato !== "todos" ||
      this.filtroNucleo !== "" ||
      this.filtroSituacao !== ""
    );
  }
  get tituloVazio() {
    return this.filtrando
      ? "Nenhum jovem com esses filtros"
      : "Nenhum jovem em alerta";
  }
  get mensagemVazio() {
    return this.filtrando
      ? "Ajuste ou limpe os filtros para ver a fila completa."
      : "Nenhum jovem ativo está com frequência abaixo do limiar neste período.";
  }

  get todosSelecionados() {
    const visiveis = this.alertasVisiveis;
    return (
      visiveis.length > 0 && visiveis.every((a) => this.selecionados.has(a.id))
    );
  }

  get temLinhasEvidencia() {
    const ev = this.painel.evidenciaAlertas;
    return !!(ev && ev.linhas && ev.linhas.length);
  }
  get evidenciaAberta() {
    return this.mostrarEvidencia ? "true" : "false";
  }

  // --------------------------------------------------------------- eventos
  handleBusca(event) {
    this.filtroBusca = event.target.value;
  }
  handleNucleo(event) {
    this.filtroNucleo = event.detail.value;
  }
  handleSituacao(event) {
    this.filtroSituacao = event.detail.value;
  }
  handleContato(event) {
    this.filtroContato = event.detail.value;
  }

  handleSelecionarLinha(event) {
    const id = event.target.dataset.id;
    const copia = new Set(this.selecionados);
    if (event.target.checked) {
      copia.add(id);
    } else {
      copia.delete(id);
    }
    this.selecionados = copia;
  }

  handleSelecionarTodos(event) {
    // "Todos" é todos os VISÍVEIS: marcar o que o filtro esconde é a forma
    // clássica de acionar família que ninguém viu na tela.
    this.selecionados = event.target.checked
      ? new Set(this.alertasVisiveis.map((a) => a.id))
      : new Set();
  }

  handleAbrirFicha(event) {
    event.preventDefault();
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: {
        recordId: event.currentTarget.dataset.id,
        actionName: "view"
      }
    });
  }

  handleAbrirEvidencia() {
    this.mostrarEvidencia = true;
  }
  handleFecharEvidencia() {
    this.mostrarEvidencia = false;
  }

  handleAcionarUm(event) {
    this.acionar([event.currentTarget.dataset.id]);
  }

  handleAction(event) {
    const acao = event.currentTarget.dataset.action;
    if (acao === "tentarNovamente") {
      this.viewState = "loading";
      refreshApex(this.resultadoApex);
      return;
    }
    if (acao === "acionarSelecionadas") {
      this.acionar([...this.selecionados]);
      return;
    }
    if (acao === "acionarFamiliasEmAlerta") {
      // O botão do topo age sobre a fila inteira, não sobre o filtro.
      this.acionar((this.painel.alertas || []).map((a) => a.id));
    }
  }

  async acionar(ids) {
    if (!ids.length) {
      return;
    }
    try {
      const quantos = await acionarFamilias({ jovens: ids });
      // O controller não duplica tarefa: zero significa que todas já
      // tinham acionamento aberto. Dizer "0 famílias acionadas, os casos
      // ficaram na fila" seria anunciar um trabalho que não aconteceu.
      if (quantos === 0) {
        this.avisoTom = "warning";
        this.aviso =
          ids.length === 1
            ? "Esta família já tem um acionamento em aberto. Nada foi duplicado."
            : "Todas as famílias escolhidas já têm acionamento em aberto. Nada foi duplicado.";
      } else {
        this.avisoTom = "success";
        this.aviso =
          quantos === 1
            ? "1 família acionada. O caso ficou na fila de acompanhamento."
            : `${quantos} famílias acionadas. Os casos ficaram na fila de acompanhamento.`;
      }
      this.selecionados = new Set();
      await refreshApex(this.resultadoApex);
    } catch (error) {
      this.avisoTom = "error";
      this.aviso = `Nenhuma família foi acionada. ${this.textoDoErro(error)}`;
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Não foi possível acionar",
          message: this.textoDoErro(error),
          variant: "error"
        })
      );
    }
  }
}