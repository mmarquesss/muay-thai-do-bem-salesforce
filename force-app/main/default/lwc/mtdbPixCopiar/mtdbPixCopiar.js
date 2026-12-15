import { LightningElement, api } from "lwc";

/**
 * Único componente do portal que não é padrão: só copia a chave para a área
 * de transferência. A chave real é propriedade configurada no Experience
 * Builder pela diretoria; nunca fica no código.
 */
export default class MtdbPixCopiar extends LightningElement {
  @api titulo = "Doe por Pix";
  @api chavePix = "";
  @api tipoChave = "CNPJ";
  @api recebedor = "Instituto Muay Thai do Bem";
  @api instituicao = "";
  @api urlQrCode = "";
  @api linkFormulario = "#quero-apoiar";
  /** Dentro de outro bloco (Minha área): sem largura máxima nem respiro de página. */
  @api embutido = false;
  get classePix() {
    return this.embutido ? "pix pix--embutido" : "pix";
  }
  mensagemStatus = "";

  get chaveExibida() {
    return this.chavePix || "Chave ainda não configurada";
  }

  async copiarChave() {
    if (!this.chavePix) {
      this.mensagemStatus = "Chave Pix não configurada.";
      return;
    }
    try {
      await navigator.clipboard.writeText(this.chavePix);
      this.mensagemStatus = "Chave Pix copiada.";
    } catch {
      this.mensagemStatus =
        "Não foi possível copiar automaticamente. Selecione a chave e copie manualmente.";
    }
  }

  /** Link interno (#secao) num site de página única: pede ao portal para rolar até lá. */
  irFormulario(e) {
    const href = this.linkFormulario || "";
    if (!href.startsWith("#")) return;
    e.preventDefault();
    this.dispatchEvent(
      new CustomEvent("irpara", {
        detail: { secao: href.slice(1) },
        bubbles: true,
        composed: true
      })
    );
  }
}