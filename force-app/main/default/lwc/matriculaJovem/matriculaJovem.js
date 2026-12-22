import { LightningElement, wire } from "lwc";
import opcoes from "@salesforce/apex/MatriculaJovemController.opcoes";
import buscar from "@salesforce/apex/MatriculaJovemController.buscarResponsavel";
import matricular from "@salesforce/apex/MatriculaJovemController.matricular";

const hoje = () => new Date().toISOString().slice(0, 10);
const vazio = () => ({
  consentimento: false,
  autorizacaoImagem: false,
  dataInicio: hoje()
});
const BOOLEANOS = new Set(["consentimento", "autorizacaoImagem"]);

export default class MatriculaJovem extends LightningElement {
  dados = vazio();
  opcoesNucleo = [];
  opcoesSituacao = [];
  opcoesTurma = [];
  versaoTermo = "";
  responsavelEncontrado;
  abaAtiva = "jovem";
  salvando = false;
  erro;
  concluido;

  @wire(opcoes)
  receberOpcoes({ data, error }) {
    if (data) {
      this.opcoesNucleo = data.nucleos;
      this.opcoesSituacao = data.situacoesEscolares;
      this.opcoesTurma = data.turmas;
      this.versaoTermo = data.versaoTermo;
    } else if (error) {
      this.erro = this.mensagem(error);
    }
  }

  mudar(event) {
    const { name } = event.target;
    const valor = BOOLEANOS.has(name)
      ? event.target.checked
      : event.detail.value;
    this.dados = { ...this.dados, [name]: valor };
  }

  trocarAba(event) {
    this.abaAtiva = event.target.value;
  }

  get pctJovem() {
    const c = [
      "jovemNome",
      "jovemSobrenome",
      "nascimento",
      "nucleo",
      "escola",
      "situacaoEscolar",
      "jovemCpf"
    ];
    return this.pct(c);
  }
  get pctResponsavel() {
    if (this.responsavelEncontrado) return 100;
    return this.pct([
      "responsavelNome",
      "responsavelSobrenome",
      "responsavelCpf",
      "responsavelTelefone",
      "parentesco"
    ]);
  }
  pct(campos) {
    const ok = campos.filter((c) => this.dados[c]).length;
    return Math.round((ok * 100) / campos.length);
  }
  get etapas() {
    const etapa = (rotulo, pct, legenda, tom) => ({
      rotulo,
      pct,
      legenda,
      classe: `barra barra--${tom}`,
      estilo: `width:${pct}%`
    });
    const c = this.dados.consentimento ? 100 : 0;
    return [
      etapa(
        "Dados do jovem",
        this.pctJovem,
        `${this.pctJovem}% preenchido`,
        this.pctJovem === 100 ? "sucesso" : "info"
      ),
      etapa(
        "Responsável legal",
        this.pctResponsavel,
        this.responsavelEncontrado
          ? "Cadastro existente"
          : `${this.pctResponsavel}% preenchido`,
        this.pctResponsavel === 100 ? "sucesso" : "info"
      ),
      etapa(
        "Consentimento LGPD",
        c,
        c ? "Termo aceito" : "Falta o aceite do termo",
        c ? "sucesso" : "aviso"
      ),
      etapa(
        "Matrícula",
        this.pctMatricula,
        this.pctMatricula === 100
          ? "Turma e data definidas"
          : "Falta turma ou data",
        this.pctMatricula === 100 ? "sucesso" : "info"
      )
    ];
  }
  get pctMatricula() {
    return this.pct(["turma", "dataInicio"]);
  }
  get semConsentimento() {
    return !this.dados.consentimento;
  }
  get bloqueado() {
    return this.salvando || !this.dados.consentimento || !!this.concluido;
  }
  /** Só fica pronta com o termo aceito e todos os campos obrigatórios. */
  get pronta() {
    const d = this.dados;
    return !!(
      d.consentimento &&
      d.jovemNome &&
      d.jovemSobrenome &&
      d.nascimento &&
      d.nucleo &&
      d.turma &&
      d.dataInicio &&
      (this.responsavelEncontrado || d.responsavelSobrenome)
    );
  }
  get rotuloSelo() {
    if (this.concluido) return "Ativa";
    return this.pronta ? "Pronta para ativar" : "Rascunho";
  }
  get classeSelo() {
    return `selo ${this.concluido || this.pronta ? "selo--sucesso" : "selo--aviso"}`;
  }
  get nomeCompletoJovem() {
    return `${this.dados.jovemNome || ""} ${this.dados.jovemSobrenome || ""}`.trim();
  }

  async buscarResponsavel() {
    this.erro = undefined;
    try {
      const achado = await buscar({ cpf: this.dados.responsavelCpf });
      this.responsavelEncontrado = achado || undefined;
      if (!achado)
        this.erro =
          "Nenhum responsável com este CPF. Preencha os dados para cadastrar.";
    } catch (e) {
      this.erro = this.mensagem(e);
    }
  }
  descartarResponsavel() {
    this.responsavelEncontrado = undefined;
  }

  validarCampos() {
    const campos = [
      ...this.template.querySelectorAll("lightning-input, lightning-combobox")
    ];
    return campos.reduce((ok, c) => c.reportValidity() && ok, true);
  }

  async ativar() {
    this.erro = undefined;
    if (!this.validarCampos()) {
      this.erro = "Revise os campos obrigatórios em todas as abas.";
      return;
    }
    this.salvando = true;
    try {
      const d = { ...this.dados, versaoTermo: this.versaoTermo };
      if (this.responsavelEncontrado)
        d.responsavelId = this.responsavelEncontrado.Id;
      this.concluido = await matricular({ d });
    } catch (e) {
      this.erro = this.mensagem(e);
    } finally {
      this.salvando = false;
    }
  }

  novaMatricula() {
    this.dados = vazio();
    this.responsavelEncontrado = undefined;
    this.concluido = undefined;
    this.abaAtiva = "jovem";
  }

  mensagem(e) {
    return (
      e?.body?.message ||
      e?.message ||
      "Não foi possível concluir. Tente novamente."
    );
  }
}