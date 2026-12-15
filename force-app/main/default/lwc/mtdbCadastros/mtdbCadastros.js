import { LightningElement, wire } from "lwc";
import { getObjectInfos } from "lightning/uiObjectInfoApi";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { NavigationMixin } from "lightning/navigation";
import recordTypes from "@salesforce/apex/CadastroMTDBController.recordTypes";
import { CADASTROS } from "./cadastros";

const OBJETOS = [...new Set(CADASTROS.map((c) => c.objeto))];

export default class MtdbCadastros extends NavigationMixin(LightningElement) {
  infos = {};
  rts = {};
  carregando = true;
  ativa = CADASTROS[0].chave;
  salvando = false;

  @wire(getObjectInfos, { objectApiNames: OBJETOS })
  receber({ data, error }) {
    if (data) {
      const infos = {};
      (data.results || []).forEach((r) => {
        if (r.statusCode === 200) infos[r.result.apiName] = r.result;
      });
      this.infos = infos;
      this.carregando = false;
    } else if (error) {
      this.carregando = false;
    }
  }

  @wire(recordTypes, { objetos: OBJETOS })
  receberRts({ data }) {
    if (data) this.rts = data;
  }

  /** Só mostra o cadastro que a pessoa pode criar (ex.: saúde só para quem tem o PS). */
  get disponiveis() {
    return CADASTROS.filter((c) => {
      const info = this.infos[c.objeto];
      if (!info || !info.createable) return false;
      return !c.recordType || this.recordTypeId(info, c.recordType);
    }).map((c) => ({
      ...c,
      recordTypeId: c.recordType
        ? this.recordTypeId(this.infos[c.objeto], c.recordType)
        : undefined,
      ativo: c.chave === this.ativa
    }));
  }

  recordTypeId(info, developerName) {
    return this.rts[`${info.apiName}.${developerName}`];
  }

  trocar(e) {
    this.ativa = e.target.value;
  }
  enviando() {
    this.salvando = true;
  }
  falhou() {
    this.salvando = false;
  }
  salvo(e) {
    this.salvando = false;
    const id = e.detail.id;
    this.dispatchEvent(
      new ShowToastEvent({
        title: "Cadastro salvo",
        message: "Abrindo o registro.",
        variant: "success"
      })
    );
    this.limparForm(e.target);
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: { recordId: id, actionName: "view" }
    });
  }
  limpar(e) {
    const form = this.template.querySelector(
      `lightning-record-edit-form[data-chave="${e.target.dataset.chave}"]`
    );
    this.limparForm(form);
  }
  limparForm(form) {
    if (!form) return;
    form.querySelectorAll("lightning-input-field").forEach((f) => f.reset());
  }
}