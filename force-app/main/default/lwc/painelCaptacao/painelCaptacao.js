import { LightningElement, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import carregar from "@salesforce/apex/PainelCaptacaoController.carregar";
import { prepararPainel } from "c/mtdbPainelBase";

const PERIODOS = [
  { label: "Últimos 3 meses", value: "3" },
  { label: "Últimos 6 meses", value: "6" },
  { label: "Últimos 12 meses", value: "12" }
];

export default class PainelCaptacao extends LightningElement {
  opcoesPeriodo = PERIODOS;
  periodo = "6";
  painel;
  erro;
  carregando = true;
  resultado;

  get meses() {
    return Number(this.periodo);
  }

  @wire(carregar, { meses: "$meses" })
  receber(resultado) {
    this.resultado = resultado;
    const { data, error } = resultado;
    if (data) {
      this.painel = prepararPainel(data);
      this.erro = undefined;
      this.carregando = false;
    } else if (error) {
      this.erro = error?.body?.message || "Não foi possível carregar o painel.";
      this.carregando = false;
    }
  }

  mudarPeriodo(e) {
    this.carregando = true;
    this.periodo = e.detail.value;
  }

  atualizar() {
    this.carregando = true;
    return refreshApex(this.resultado).finally(() => {
      this.carregando = false;
    });
  }
}