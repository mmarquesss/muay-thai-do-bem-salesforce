import { LightningElement, wire } from "lwc";
import ICONE from "@salesforce/resourceUrl/MTDB_Icone";
import NOME from "@salesforce/schema/User.FirstName";
import USER_ID from "@salesforce/user/Id";
import { getRecord, getFieldValue } from "lightning/uiRecordApi";

const ATALHOS = [
  {
    aba: "matricula",
    rotulo: "Matricular jovem",
    descricao: "Jovem, responsável e termo LGPD",
    icone: "utility:adduser"
  },
  {
    aba: "chamada",
    rotulo: "Fazer a chamada",
    descricao: "Turma inteira de uma vez",
    icone: "utility:task"
  },
  {
    aba: "cadastros",
    rotulo: "Novo cadastro",
    descricao: "Doador, parceiro, doação, graduação",
    icone: "utility:record_create"
  },
  {
    aba: "historias",
    rotulo: "Publicar história",
    descricao: "Conquistas no portal público",
    icone: "utility:news"
  }
];
const ABAS = [
  "paineis",
  "matricula",
  "chamada",
  "cadastros",
  "historias",
  "configuracoes"
];
const CHAVE = "mtdbInicio.aba";

/**
 * Página inicial do MTDB Console. Cada aba só é montada na primeira vez que
 * é aberta (e fica montada depois), para a Início abrir rápido.
 */
export default class MtdbInicio extends LightningElement {
  icone = ICONE;
  atalhos = ATALHOS;
  aba = "paineis";
  painel = "impacto";
  mostrar = { paineis: true };
  mostrarPainel = { impacto: true };
  nome;

  @wire(getRecord, { recordId: USER_ID, fields: [NOME] })
  usuario({ data }) {
    if (data) this.nome = getFieldValue(data, NOME);
  }

  connectedCallback() {
    try {
      const salva = window.sessionStorage.getItem(CHAVE);
      if (ABAS.includes(salva)) this.abrir(salva);
    } catch {
      // armazenamento indisponível: fica na aba padrão
    }
  }

  get saudacao() {
    const h = new Date().getHours();
    const periodo = h < 12 ? "Bom dia" : h < 18 ? "Boa tarde" : "Boa noite";
    return this.nome ? `${periodo}, ${this.nome}` : periodo;
  }

  abrir(aba) {
    this.aba = aba;
    this.mostrar = { ...this.mostrar, [aba]: true };
    try {
      window.sessionStorage.setItem(CHAVE, aba);
    } catch {
      // sem persistência, sem problema
    }
  }

  ativar(e) {
    this.abrir(e.target.value);
  }
  ativarPainel(e) {
    const p = e.target.value;
    this.painel = p;
    this.mostrarPainel = { ...this.mostrarPainel, [p]: true };
  }
  irPara(e) {
    this.abrir(e.currentTarget.dataset.aba);
  }
}