import { LightningElement, wire } from "lwc";
import opcoes from "@salesforce/apex/MatriculaJovemController.opcoes";
import turmas from "@salesforce/apex/ChamadaTurmaController.turmas";
import carregar from "@salesforce/apex/ChamadaTurmaController.carregar";
import salvarChamada from "@salesforce/apex/ChamadaTurmaController.salvar";

const SITUACOES = [
  { valor: "presente", rotulo: "Presente", tom: "sucesso" },
  { valor: "falta", rotulo: "Falta", tom: "erro" },
  { valor: "justificada", rotulo: "Justificada", tom: "aviso" }
];
const ROTULO = {
  presente: "Presente",
  falta: "Falta",
  justificada: "Falta justificada"
};
const TOM = { presente: "sucesso", falta: "erro", justificada: "aviso" };
const hojeIso = () => new Date().toISOString().slice(0, 10);

export default class ChamadaTurma extends LightningElement {
  nucleo;
  turma;
  dataAula = hojeIso();
  hoje = hojeIso();
  opcoesNucleo = [];
  opcoesTurma = [];
  chamada;
  linhas = [];
  busca = "";
  carregando = false;
  salvando = false;
  erro;
  mensagem;
  alterada = false;

  @wire(opcoes)
  receberOpcoes({ data }) {
    if (data) this.opcoesNucleo = data.nucleos;
  }

  @wire(turmas, { nucleo: "$nucleo" })
  receberTurmas({ data, error }) {
    if (data) this.opcoesTurma = data.map((t) => ({ label: t, value: t }));
    if (error) this.erro = this.texto(error);
  }

  mudarNucleo(e) {
    this.nucleo = e.detail.value;
    this.turma = undefined;
    this.chamada = undefined;
  }
  mudarTurma(e) {
    this.turma = e.detail.value;
    this.recarregar();
  }
  mudarData(e) {
    this.dataAula = e.detail.value;
    this.recarregar();
  }
  mudarBusca(e) {
    this.busca = (e.detail.value || "").toLowerCase();
  }

  async recarregar() {
    if (!this.nucleo || !this.turma || !this.dataAula) return;
    this.erro = undefined;
    this.mensagem = undefined;
    this.carregando = true;
    try {
      this.chamada = await carregar({
        nucleo: this.nucleo,
        turma: this.turma,
        dataAula: this.dataAula
      });
      this.linhas = this.chamada.linhas.map((l) => ({ ...l }));
      this.alterada = false;
    } catch (e) {
      this.erro = this.texto(e);
    } finally {
      this.carregando = false;
    }
  }

  marcar(e) {
    const { id, valor } = e.currentTarget.dataset;
    this.linhas = this.linhas.map((l) => {
      return l.matriculaId === id ? { ...l, situacao: valor } : l;
    });
    this.alterada = true;
    this.mensagem = undefined;
  }
  todosPresentes() {
    this.linhas = this.linhas.map((l) => ({ ...l, situacao: "presente" }));
    this.alterada = true;
  }

  async salvar() {
    this.erro = undefined;
    this.salvando = true;
    try {
      const linhas = this.linhas.map(
        ({
          matriculaId,
          numeroMatricula,
          nomeJovem,
          registroId,
          situacao,
          justificativa
        }) => ({
          matriculaId,
          numeroMatricula,
          nomeJovem,
          registroId,
          situacao,
          justificativa
        })
      );
      const n = await salvarChamada({
        linhas,
        dataAula: this.dataAula,
        turma: this.turma
      });
      await this.recarregar();
      this.mensagem = `Chamada salva: ${n} jovens marcados.`;
    } catch (e) {
      this.erro = this.texto(e);
    } finally {
      this.salvando = false;
    }
  }

  get contexto() {
    const n = this.opcoesNucleo.find((o) => o.value === this.nucleo);
    return (
      [this.turma, n && `Núcleo ${n.label}`].filter(Boolean).join(" · ") ||
      "Escolha o núcleo e a turma"
    );
  }
  get subtitulo() {
    const data = this.dataAula
      ? this.dataAula.split("-").reverse().join("/")
      : "";
    const estado = this.alterada ? " · rascunho não salvo" : "";
    return `Aula de ${data}${estado} · marque a turma inteira e salve de uma vez`;
  }
  get semNucleo() {
    return !this.nucleo;
  }
  get temChamada() {
    return !!this.chamada;
  }
  get semLinhas() {
    return !this.linhas.length;
  }
  get naoPodeSalvar() {
    return this.salvando || !this.linhas.some((l) => l.situacao);
  }
  get nenhumNaTurma() {
    return this.chamada && !this.linhas.length;
  }
  get presentes() {
    return this.linhas.filter((l) => l.situacao === "presente").length;
  }
  get faltas() {
    return this.linhas.filter(
      (l) => l.situacao === "falta" || l.situacao === "justificada"
    ).length;
  }
  get linhasVisiveis() {
    return this.linhas
      .filter(
        (l) => !this.busca || l.nomeJovem.toLowerCase().includes(this.busca)
      )
      .map((l) => ({
        ...l,
        rotuloGrupo: `Presença de ${l.nomeJovem}`,
        botoes: SITUACOES.map((s) => ({
          ...s,
          marcado: String(l.situacao === s.valor),
          classe: `opcao opcao--${s.tom}${l.situacao === s.valor ? " opcao--ativa" : ""}`
        }))
      }));
  }
  get temFrequencia() {
    return (
      this.chamada &&
      this.chamada.frequenciaMesPct !== null &&
      this.chamada.frequenciaMesPct !== undefined
    );
  }
  get estiloFrequencia() {
    return `width:${this.chamada?.frequenciaMesPct || 0}%`;
  }
  get historico() {
    return (this.chamada?.historico || []).map((h, i) => ({
      ...h,
      chave: `${h.numeroMatricula}-${h.dataAula}-${i}`,
      data: h.dataAula ? h.dataAula.split("-").reverse().join("/") : "",
      rotulo: ROTULO[h.situacao],
      classe: `selo selo--${TOM[h.situacao]}`
    }));
  }

  texto(e) {
    return (
      e?.body?.message ||
      e?.message ||
      "Não foi possível concluir. Tente novamente."
    );
  }
}