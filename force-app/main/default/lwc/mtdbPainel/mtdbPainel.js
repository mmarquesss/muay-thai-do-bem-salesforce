import { LightningElement, api } from "lwc";

export default class MtdbPainel extends LightningElement {
  @api sobretitulo;
  @api titulo;
  @api subtitulo;
  @api painel;
  @api carregando = false;
  @api erro;

  get geradoEmTexto() {
    if (!this.painel?.geradoEm) return "";
    return new Date(this.painel.geradoEm).toLocaleString("pt-BR", {
      dateStyle: "short",
      timeStyle: "short"
    });
  }
}