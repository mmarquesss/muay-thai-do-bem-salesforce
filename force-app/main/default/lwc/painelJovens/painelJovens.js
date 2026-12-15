import { LightningElement, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import carregar from "@salesforce/apex/PainelJovensController.carregar";
import { prepararPainel } from "c/mtdbPainelBase";

const NUCLEOS = [
  { label: "Todos os núcleos", value: "" },
  { label: "Taboão da Serra", value: "Taboao da Serra" },
  { label: "Butantã", value: "Butanta" }
];

export default class PainelJovens extends LightningElement {
  opcoesNucleo = NUCLEOS;
  nucleo = "";
  painel;
  erro;
  carregando = true;
  resultado;

  @wire(carregar, { nucleo: "$nucleo" })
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

  mudarNucleo(e) {
    this.carregando = true;
    this.nucleo = e.detail.value;
  }

  atualizar() {
    this.carregando = true;
    return refreshApex(this.resultado).finally(() => {
      this.carregando = false;
    });
  }
}