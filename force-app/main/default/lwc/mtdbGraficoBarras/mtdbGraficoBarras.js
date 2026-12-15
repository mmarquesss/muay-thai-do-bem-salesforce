import { LightningElement, api } from "lwc";
import { formatar } from "c/mtdbPainelBase";

/**
 * Barras horizontais de série única: comparação de magnitude entre categorias.
 * Uma cor só (a série é nomeada pelo título), valor escrito na ponta da barra,
 * dica no foco/hover e visão em tabela para leitor de tela e impressão.
 */
export default class MtdbGraficoBarras extends LightningElement {
  @api titulo;
  @api subtitulo;
  @api formato = "inteiro";
  @api urlRelatorio;
  _barras = [];
  mostrarTabela = false;

  @api
  get barras() {
    return this._barras;
  }
  set barras(v) {
    this._barras = Array.isArray(v) ? v : [];
  }

  get vazio() {
    return !this._barras.length || this._barras.every((b) => !b.valor);
  }

  get escala() {
    if (this.formato === "percentual") return 100;
    return Math.max(...this._barras.map((b) => Number(b.valor) || 0), 1);
  }

  get linhas() {
    const max = this.escala;
    return this._barras.map((b, i) => {
      const valor = Number(b.valor) || 0;
      const largura = Math.max(0, Math.min(100, (valor / max) * 100));
      const valorTexto = formatar(valor, this.formato);
      return {
        chave: `${b.rotulo}-${i}`,
        rotulo: b.rotulo,
        detalhe: b.detalhe || "",
        valorTexto,
        dica: `${b.rotulo}: ${valorTexto}${b.detalhe ? ` (${b.detalhe})` : ""}`,
        estilo: `width:${largura}%`
      };
    });
  }

  get rotuloAlternar() {
    return this.mostrarTabela ? "Ver gráfico" : "Ver tabela";
  }
  get ariaTabela() {
    return String(this.mostrarTabela);
  }
  alternarTabela() {
    this.mostrarTabela = !this.mostrarTabela;
  }
}