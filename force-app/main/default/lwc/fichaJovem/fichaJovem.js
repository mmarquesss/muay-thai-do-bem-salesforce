import { LightningElement, api, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import carregar from "@salesforce/apex/FichaJovemController.carregar";

const TOM_BADGE = {
  success: "slds-badge slds-theme_success",
  warning: "slds-badge slds-theme_warning",
  error: "slds-badge slds-theme_error",
  neutral: "slds-badge"
};
const TRACO = "—";

const dataBr = (iso) => {
  if (!iso) {
    return TRACO;
  }
  const [ano, mes, dia] = String(iso).slice(0, 10).split("-");
  return `${dia}/${mes}/${ano}`;
};
const ou = (valor) => {
  return valor === null || valor === undefined || valor === "" ? TRACO : valor;
};
const classeTom = (tom) => TOM_BADGE[tom] || TOM_BADGE.neutral;

export default class FichaJovem extends NavigationMixin(LightningElement) {
  // Com undefined o wire não dispara e a tela ficaria carregando para sempre.
  @api recordId = null;
  ficha;
  erro;

  @wire(carregar, { jovemId: "$recordId" })
  receber({ data, error }) {
    if (data) {
      this.ficha = data;
      this.erro = undefined;
    } else if (error) {
      this.ficha = undefined;
      this.erro =
        error?.body?.message || "Não foi possível carregar a ficha do jovem.";
    }
  }

  get carregando() {
    return !this.ficha && !this.erro;
  }
  get cab() {
    return this.ficha.cabecalho;
  }
  get subtitulo() {
    const c = this.cab;
    const partes = [];
    if (c.idade !== null && c.idade !== undefined) {
      partes.push(`${c.idade} anos`);
    }
    if (c.nucleo) {
      partes.push(`Núcleo ${c.nucleo}`);
    }
    if (c.dataIngresso) {
      partes.push(`ingressou em ${dataBr(c.dataIngresso)}`);
    }
    if (c.tempoNoPrograma) {
      partes.push(c.tempoNoPrograma);
    }
    return partes.length ? partes.join(" · ") : TRACO;
  }
  get statusTexto() {
    return ou(this.cab.status);
  }
  get classeStatus() {
    return classeTom(this.cab.tomStatus);
  }
  get temOcultos() {
    return this.ficha.blocosOcultos?.length > 0;
  }
  get textoOcultos() {
    return this.ficha.blocosOcultos.join(", ");
  }

  get nivel() {
    const n = this.ficha.nivelCbmt;
    return n
      ? {
          atual: ou(n.nivel),
          delta: n.delta,
          motivo: n.motivoSemDelta,
          exame: dataBr(n.dataExame),
          certificado: n.certificadoEmitido
            ? `Emitido em ${dataBr(n.dataCertificado)}`
            : "Não emitido",
          instrutor: ou(n.instrutor),
          emAvaliacao: n.exameEmAvaliacao === true,
          dataAvaliacao: dataBr(n.dataExameEmAvaliacao)
        }
      : null;
  }
  get graduacoes() {
    return (this.ficha.graduacoes || []).map((g) => ({
      id: g.registroId,
      nivel: ou(g.nivel),
      data: dataBr(g.dataExame),
      resultado: ou(g.resultado),
      classe: classeTom(g.tomResultado),
      instrutor: ou(g.instrutor),
      certificado: g.certificadoEmitido ? dataBr(g.dataCertificado) : TRACO,
      observacoes: g.observacoes
    }));
  }
  get temGraduacoes() {
    return this.graduacoes.length > 0;
  }
  get responsaveis() {
    return (this.ficha.responsaveis || []).map((r) => ({
      id: r.contatoId,
      nome: r.nome,
      parentesco: ou(r.parentesco),
      telefone: ou(r.telefone),
      email: ou(r.email),
      atual: r.atual
    }));
  }
  get temResponsaveis() {
    return this.responsaveis.length > 0;
  }
  get domicilio() {
    const d = this.ficha.domicilio;
    return d
      ? {
          nome: ou(d.nome),
          endereco: ou(d.endereco),
          pessoas: ou(d.pessoasNaCasa)
        }
      : null;
  }
  get escolar() {
    const e = this.ficha.escolar;
    if (!e) {
      return null;
    }
    const temFrequencia = e.frequencia !== null && e.frequencia !== undefined;
    return {
      situacao: ou(e.situacao),
      nivel: ou(e.nivelEscolar),
      curso: ou(e.cursoSuperior),
      frequencia: temFrequencia ? `${e.frequencia}%` : TRACO,
      classe: classeTom(e.tomFrequencia),
      alerta: e.alertaFrequencia
    };
  }
  get profissional() {
    const p = this.ficha.profissional;
    return p
      ? {
          situacao: ou(p.situacao),
          cargo: ou(p.cargo),
          colocado: p.contaComoColocado === true
        }
      : null;
  }

  abrirContato(event) {
    event.preventDefault();
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: {
        recordId: event.currentTarget.dataset.id,
        actionName: "view"
      }
    });
  }
}