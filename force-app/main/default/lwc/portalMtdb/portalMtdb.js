import { LightningElement, api, wire } from "lwc";
import configuracao from "@salesforce/apex/PortalApoioController.configuracao";
import historias from "@salesforce/apex/PortalApoioController.historias";
import ICONE from "@salesforce/resourceUrl/MTDB_Icone";
import BANNER from "@salesforce/resourceUrl/MTDB_Portal_Banner";
import registrar from "@salesforce/apex/PortalApoioController.registrarManifestacao";
import isGuest from "@salesforce/user/isGuest";
import basePath from "@salesforce/community/basePath";

export const VERSAO_TERMO = "v1.0-2026-11";

const FORMAS = [
  { valor: "Doacao_Mensal", rotulo: "Doação mensal" },
  { valor: "Voluntariado", rotulo: "Voluntariado" },
  {
    valor: "Parceria_Incentivo",
    rotulo: "Parceria ou lei de incentivo (empresa)"
  }
];

const MENU = [
  { secao: "inicio", rotulo: "Início" },
  { secao: "nossa-historia", rotulo: "Nossa história" },
  { secao: "quem-somos", rotulo: "Quem somos" },
  { secao: "historias", rotulo: "Histórias" },
  { secao: "doacoes", rotulo: "Doações" },
  { secao: "contato", rotulo: "Contato" }
];

export default class PortalMtdb extends LightningElement {
  secaoAtual = "inicio";
  menuAberto = false;
  rolou = false;
  observador;
  aoRolar;
  @api chavePix = "";
  @api urlQrCode = "";
  @api instituicaoPix = "";
  icone = ICONE;
  banner = BANNER;
  config;
  listaHistorias = [];
  planoEscolhido;

  @wire(configuracao)
  receberConfig({ data }) {
    if (data) this.config = data;
  }

  @wire(historias)
  receberHistorias({ data }) {
    if (data) {
      this.listaHistorias = data.map((h) => ({
        ...h,
        dataTexto: h.dataPublicacao
          ? new Date(`${h.dataPublicacao}T12:00:00`).toLocaleDateString("pt-BR")
          : "",
        temImagem: !!h.imagemUrl
      }));
    }
  }

  connectedCallback() {
    this.aoRolar = () => {
      const r = window.scrollY > 24;
      if (r !== this.rolou) this.rolou = r;
    };
    window.addEventListener("scroll", this.aoRolar, { passive: true });
  }

  renderedCallback() {
    if (this.observador || typeof window.IntersectionObserver !== "function")
      return;
    const secoes = this.template.querySelectorAll("[data-secao-alvo]");
    if (!secoes.length) return;
    this.observador = new window.IntersectionObserver(
      (entradas) => {
        entradas
          .filter((e) => e.isIntersecting)
          .forEach((e) => {
            const s = e.target.dataset.secaoAlvo;
            if (MENU.some((m) => m.secao === s)) this.secaoAtual = s;
          });
      },
      { rootMargin: "-45% 0px -50% 0px" }
    );
    secoes.forEach((el) => this.observador.observe(el));
  }

  disconnectedCallback() {
    window.removeEventListener("scroll", this.aoRolar);
    if (this.observador) this.observador.disconnect();
  }

  get menu() {
    return MENU.map((m) => ({
      ...m,
      href: `#${m.secao}`,
      atual: m.secao === this.secaoAtual ? "location" : undefined,
      classe: `menu__link${m.secao === this.secaoAtual ? " menu__link--ativo" : ""}`
    }));
  }
  get urlArea() {
    const base = basePath || "";
    return isGuest
      ? `${base}/login?startURL=${encodeURIComponent(`${base}/minha-area`)}`
      : `${base}/minha-area`;
  }
  /** Página do leilão beneficente (docs/planos/leilao.md). Remover junto com ela. */
  get urlLeilao() {
    return `${basePath || ""}/leilao`;
  }
  get rotuloArea() {
    return isGuest ? "Entrar" : "Minha área";
  }
  get classeTopo() {
    return `topo${this.rolou ? " topo--rolado" : ""}`;
  }
  get classeMenu() {
    return `menu${this.menuAberto ? " menu--aberto" : ""}`;
  }
  get ariaMenu() {
    return String(this.menuAberto);
  }
  get emailContato() {
    return this.config?.emailContato;
  }
  get mailtoContato() {
    return this.emailContato ? `mailto:${this.emailContato}` : undefined;
  }

  alternarMenu() {
    this.menuAberto = !this.menuAberto;
  }

  navegar(e) {
    e.preventDefault();
    this.irPara(e.currentTarget.dataset.secao);
  }

  irParaEvento(e) {
    e.stopPropagation();
    this.irPara(e.detail?.secao);
  }

  irPara(secao) {
    const alvo = this.template.querySelector(`[data-secao-alvo="${secao}"]`);
    this.menuAberto = false;
    if (!alvo) return;
    if (MENU.some((m) => m.secao === secao)) this.secaoAtual = secao;
    const reduzir =
      window.matchMedia &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    alvo.scrollIntoView({
      behavior: reduzir ? "auto" : "smooth",
      block: "start"
    });
    try {
      window.history.replaceState(null, "", `#${secao}`);
    } catch {
      // ambiente sem history (teste): segue
    }
  }

  aoEscolherPlano(evento) {
    this.planoEscolhido = evento.detail;
    if (!this.selecionadas.includes("Doacao_Mensal")) {
      this.selecionadas = [...this.selecionadas, "Doacao_Mensal"];
    }
    const caixa = this.template.querySelector(
      'input[type="checkbox"][value="Doacao_Mensal"]'
    );
    if (caixa) caixa.checked = true;
    this.irPara("quero-apoiar");
  }

  limparPlano() {
    this.planoEscolhido = undefined;
    this.irPara("doacoes");
  }

  get temHistorias() {
    return this.listaHistorias.length > 0;
  }
  get versaoTermo() {
    return this.config?.versaoTermo || VERSAO_TERMO;
  }
  get textoTermo() {
    return (
      this.config?.textoTermo ||
      "Autorizo o Instituto Muay Thai do Bem a tratar meus dados de contato para falar comigo sobre o apoio que manifestei, conforme a LGPD. Posso pedir a exclusão a qualquer momento."
    );
  }
  get pixChave() {
    return this.chavePix || this.config?.chavePix || "";
  }
  get pixQr() {
    return this.urlQrCode || this.config?.urlQrCode || "";
  }
  get pixInstituicao() {
    return this.instituicaoPix || this.config?.instituicaoPix || "";
  }
  get pixTipo() {
    return this.config?.tipoChavePix || "CNPJ";
  }
  formas = FORMAS;
  selecionadas = [];
  enviando = false;
  erro;
  mensagemSucesso;

  get parceria() {
    return this.selecionadas.includes("Parceria_Incentivo");
  }
  get rotuloBotao() {
    return this.enviando ? "Enviando…" : "Quero apoiar";
  }

  alternarForma(event) {
    const { value, checked } = event.target;
    this.selecionadas = checked
      ? [...this.selecionadas, value]
      : this.selecionadas.filter((v) => v !== value);
  }

  campo(nome) {
    const el = this.template.querySelector(`[name="${nome}"]`);
    return el ? el.value : null;
  }

  async enviar(event) {
    event.preventDefault();
    this.erro = undefined;
    if (!this.selecionadas.length) {
      this.erro = "Escolha ao menos uma forma de apoio.";
      return;
    }
    this.enviando = true;
    try {
      const r = await registrar({
        nome: this.campo("nome"),
        whatsapp: this.campo("whatsapp"),
        email: this.campo("email"),
        empresa: this.campo("empresa"),
        formasDeApoio: this.selecionadas,
        consentimento: this.template.querySelector('[name="consentimento"]')
          .checked,
        armadilha: this.campo("site"),
        mensagem: this.campo("mensagem"),
        origem: window.location.href,
        plano: this.planoEscolhido?.codigo || null
      });
      this.mensagemSucesso = r.mensagem;
    } catch (e) {
      this.erro =
        e?.body?.message || "Não foi possível enviar. Tente novamente.";
    } finally {
      this.enviando = false;
    }
  }
}
