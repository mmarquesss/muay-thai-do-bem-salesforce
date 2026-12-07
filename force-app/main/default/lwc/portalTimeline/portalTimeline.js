import { LightningElement, api } from "lwc";

const POR_PAGINA = 5;
const MOEDA = new Intl.NumberFormat("pt-BR", {
  style: "currency",
  currency: "BRL",
  maximumFractionDigits: 0
});

/**
 * Linha do tempo das histórias publicadas (formato blog). Uma história pode
 * pedir doação para o próprio caso: o botão revela a chave Pix (a do caso ou a
 * geral) e o código da história, que o doador escreve na descrição do Pix para
 * a conciliação ligar a doação ao caso.
 */
export default class PortalTimeline extends LightningElement {
  @api chavePixGeral = "";
  _historias = [];
  limite = POR_PAGINA;
  abertos = {};
  doando = {};
  status = {};

  @api
  get historias() {
    return this._historias;
  }
  set historias(v) {
    this._historias = Array.isArray(v) ? v : [];
  }

  get vazio() {
    return this._historias.length === 0;
  }
  get temMais() {
    return this._historias.length > this.limite;
  }

  get visiveis() {
    return this._historias.slice(0, this.limite).map((h) => {
      const meta = Number(h.metaDoacao) || 0;
      const arrecadado = Number(h.arrecadado) || 0;
      const pct = meta
        ? Math.min(100, Math.round((arrecadado / meta) * 100))
        : 0;
      const chave = h.chavePix || this.chavePixGeral;
      const conteudo = (h.conteudo || "").trim();
      return {
        ...h,
        categoria: h.categoria || "História",
        idTitulo: `titulo-${h.id}`,
        dataTexto: h.dataPublicacao
          ? new Date(`${h.dataPublicacao}T12:00:00`).toLocaleDateString(
              "pt-BR",
              { day: "2-digit", month: "long", year: "numeric" }
            )
          : "",
        temConteudo: conteudo.length > 0,
        paragrafos: conteudo
          .split(/\n+/)
          .filter(Boolean)
          .map((texto, i) => ({ chave: `${h.id}-${i}`, texto })),
        aberto: !!this.abertos[h.id],
        ariaAberto: String(!!this.abertos[h.id]),
        rotuloLer: this.abertos[h.id]
          ? "Mostrar menos"
          : "Ler a história completa",
        rotuloCaso: `Doação para: ${h.titulo}`,
        temMeta: meta > 0,
        pct,
        pctTexto: `${pct}%`,
        metaTexto: MOEDA.format(meta),
        arrecadadoTexto: MOEDA.format(arrecadado),
        rotuloProgresso: `Arrecadado para ${h.titulo}`,
        estiloProgresso: `width:${pct}%`,
        doando: !!this.doando[h.id],
        chavePixTexto: chave || "Chave Pix ainda não configurada",
        status: this.status[h.id] || ""
      };
    });
  }

  verMais() {
    this.limite += POR_PAGINA;
  }
  alternarTexto(e) {
    const id = e.currentTarget.dataset.id;
    this.abertos = { ...this.abertos, [id]: !this.abertos[id] };
  }
  abrirDoacao(e) {
    const id = e.currentTarget.dataset.id;
    this.doando = { ...this.doando, [id]: true };
  }

  async copiar(e) {
    const id = e.currentTarget.dataset.id;
    const h = this._historias.find((x) => x.id === id);
    const chave = h?.chavePix || this.chavePixGeral;
    let msg;
    if (!chave) {
      msg = "Chave Pix não configurada.";
    } else {
      try {
        await navigator.clipboard.writeText(chave);
        msg = `Chave Pix copiada. Escreva ${h.codigo} na descrição do Pix.`;
      } catch {
        msg =
          "Não foi possível copiar automaticamente. Selecione a chave e copie manualmente.";
      }
    }
    this.status = { ...this.status, [id]: msg };
  }

  avisar() {
    this.dispatchEvent(
      new CustomEvent("irpara", {
        detail: { secao: "doacoes" },
        bubbles: true,
        composed: true
      })
    );
  }
}