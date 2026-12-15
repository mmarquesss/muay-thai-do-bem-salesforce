import { LightningElement, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import obter from "@salesforce/apex/ConfiguracaoMTDB.obter";
import salvar from "@salesforce/apex/ConfiguracaoMTDB.salvar";

const NUMEROS = new Set(["limiarFaltas", "metaArrecadacaoMensal"]);

export default class MtdbConfiguracoes extends LightningElement {
  dados;
  erro;
  mensagem;
  salvando = false;
  resultado;

  @wire(obter)
  receber(resultado) {
    this.resultado = resultado;
    if (resultado.data) this.dados = { ...resultado.data };
    if (resultado.error) this.erro = this.texto(resultado.error);
  }

  get somenteLeitura() {
    return this.dados && !this.dados.podeEditar;
  }
  get bloqueado() {
    return this.salvando || this.somenteLeitura;
  }

  mudar(e) {
    const { name } = e.target;
    let valor = e.detail.value;
    if (NUMEROS.has(name))
      valor = valor === "" || valor === null ? null : Number(valor);
    this.dados = { ...this.dados, [name]: valor };
    this.mensagem = undefined;
  }

  async salvar() {
    this.erro = undefined;
    this.salvando = true;
    try {
      const d = { ...this.dados };
      delete d.podeEditar;
      this.dados = { ...(await salvar({ d })) };
      await refreshApex(this.resultado);
      this.mensagem =
        "Configurações salvas. O portal e o CRM já usam os novos valores.";
    } catch (e) {
      this.erro = this.texto(e);
    } finally {
      this.salvando = false;
    }
  }

  texto(e) {
    return e?.body?.message || e?.message || "Não foi possível concluir.";
  }
}