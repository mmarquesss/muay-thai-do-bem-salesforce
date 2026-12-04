import { LightningElement, wire } from "lwc";
import buscarPlanos from "@salesforce/apex/PortalApoioController.planos";

const NUMERO = new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 0 });

/**
 * Cartões do Bolsa Aluno. Os planos vêm de MTDB_Plano_Doacao__mdt pelo Apex;
 * o clique avisa o portalMtdb, que preenche o formulário "Quero apoiar".
 */
export default class PortalPlanos extends LightningElement {
  planos = [];

  @wire(buscarPlanos)
  receberPlanos({ data, error }) {
    if (data) {
      this.planos = data.map((p) => ({
        ...p,
        valorTexto: NUMERO.format(p.valor),
        classe: p.destaque ? "plano plano--destaque" : "plano",
        // "Padrinho / Madrinha" vira "Quero ser Padrinho", como no mockup aprovado.
        textoBotao: `Quero ser ${p.rotulo.split(" /")[0]}`,
        beneficios: (p.beneficios || []).map((texto, i) => ({
          chave: `${p.codigo}-${i}`,
          texto,
          classe: i === 0 && texto.startsWith("Tudo do") ? "herda" : ""
        }))
      }));
    } else if (error) {
      this.planos = [];
    }
  }

  get temPlanos() {
    return this.planos.length > 0;
  }

  escolher(evento) {
    const codigo = evento.currentTarget.dataset.codigo;
    const plano = this.planos.find((p) => p.codigo === codigo);
    this.dispatchEvent(
      new CustomEvent("planoescolhido", {
        detail: { codigo, rotulo: plano?.rotulo, valor: plano?.valor }
      })
    );
  }
}
