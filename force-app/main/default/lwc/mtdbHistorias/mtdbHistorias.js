import { LightningElement } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import listar from "@salesforce/apex/HistoriaController.listar";
import publicar from "@salesforce/apex/HistoriaController.publicar";
import anexarImagem from "@salesforce/apex/HistoriaController.anexarImagem";

const FILTROS = [
  { valor: "todas", rotulo: "Todas" },
  { valor: "publicadas", rotulo: "Publicadas" },
  { valor: "rascunhos", rotulo: "Rascunhos" }
];

export default class MtdbHistorias extends LightningElement {
  itens = [];
  filtro = "todas";
  selecionadaId;
  editando = false;
  salvando = false;
  erro;
  tiposImagem = [".jpg", ".jpeg", ".png", ".webp"];

  connectedCallback() {
    this.carregar();
  }

  async carregar() {
    try {
      this.itens = (await listar()) || [];
      this.erro = undefined;
    } catch (e) {
      this.erro = this.texto(e);
    }
  }

  get filtros() {
    return FILTROS.map((f) => ({
      ...f,
      marcado: String(this.filtro === f.valor),
      classe: `chip${this.filtro === f.valor ? " chip--ativo" : ""}`
    }));
  }
  get atual() {
    return this.itens.find((i) => i.id === this.selecionadaId);
  }
  get itensVisiveis() {
    return this.itens
      .filter(
        (i) =>
          this.filtro === "todas" ||
          (this.filtro === "publicadas" ? i.publicado : !i.publicado)
      )
      .map((i) => ({
        ...i,
        categoria: i.categoria || "Sem categoria",
        dataTexto: i.dataPublicacao
          ? new Date(i.dataPublicacao).toLocaleDateString("pt-BR")
          : "não publicada",
        status: i.publicado
          ? i.destaque
            ? "Publicada · destaque"
            : "Publicada"
          : "Rascunho",
        seloClasse: `selo ${i.publicado ? "selo--sucesso" : "selo--neutro"}`,
        classe: `item${i.id === this.selecionadaId ? " item--ativo" : ""}`,
        atual: i.id === this.selecionadaId ? "true" : "false"
      }));
  }
  get temItens() {
    return this.itensVisiveis.length > 0;
  }
  get resumoContagem() {
    const pub = this.itens.filter((i) => i.publicado).length;
    return `${pub} publicada(s) · ${this.itens.length - pub} rascunho(s)`;
  }
  get imagemAtual() {
    return this.atual?.imagemUrl;
  }
  get tituloEditor() {
    return this.selecionadaId ? "Editar história" : "Nova história";
  }
  get rotuloPublicar() {
    return this.atual?.publicado ? "Tirar do portal" : "Publicar no portal";
  }
  get variantePublicar() {
    return this.atual?.publicado ? "destructive-text" : "success";
  }

  filtrar(e) {
    this.filtro = e.currentTarget.dataset.valor;
  }
  nova() {
    this.selecionadaId = undefined;
    this.editando = true;
  }
  selecionar(e) {
    this.selecionadaId = e.currentTarget.dataset.id;
    this.editando = true;
  }
  fechar() {
    this.editando = false;
    this.selecionadaId = undefined;
  }
  enviando() {
    this.salvando = true;
  }
  async salvo(e) {
    this.salvando = false;
    this.selecionadaId = e.detail.id;
    this.toast(
      "História salva",
      "Ela continua como rascunho até você publicar.",
      "success"
    );
    await this.carregar();
  }
  falhou() {
    this.salvando = false;
  }

  async alternarPublicacao() {
    const publicarAgora = !this.atual?.publicado;
    this.salvando = true;
    try {
      await publicar({
        historiaId: this.selecionadaId,
        publicado: publicarAgora
      });
      this.toast(
        publicarAgora ? "Publicada no portal" : "Retirada do portal",
        "",
        "success"
      );
      await this.carregar();
    } catch (e) {
      this.toast("Não foi possível publicar", this.texto(e), "error");
    } finally {
      this.salvando = false;
    }
  }

  async imagemEnviada(e) {
    const arquivo = (e.detail.files || [])[0];
    if (!arquivo) return;
    try {
      await anexarImagem({
        historiaId: this.selecionadaId,
        contentDocumentId: arquivo.documentId
      });
      this.toast(
        "Imagem anexada",
        "Ela já aparece na história quando publicada.",
        "success"
      );
      await this.carregar();
    } catch (err) {
      this.toast("Não foi possível usar a imagem", this.texto(err), "error");
    }
  }

  toast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
  texto(e) {
    return e?.body?.message || e?.message || "Não foi possível concluir.";
  }
}