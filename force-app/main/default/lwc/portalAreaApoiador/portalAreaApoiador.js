import { LightningElement } from "lwc";
import carregar from "@salesforce/apex/PortalApoiadorController.carregar";
import registrarHoras from "@salesforce/apex/PortalApoiadorController.registrarHoras";
import transparencia from "@salesforce/apex/PortalTransparenciaController.carregar";
import configuracao from "@salesforce/apex/PortalApoioController.configuracao";
import basePath from "@salesforce/community/basePath";
import ICONE from "@salesforce/resourceUrl/MTDB_Icone";
import { formatar } from "c/mtdbPainelBase";

export const ABAS = [
  { chave: "resumo", rotulo: "Resumo" },
  { chave: "doacoes", rotulo: "Minhas doações" },
  { chave: "voluntariado", rotulo: "Voluntariado" },
  { chave: "comunicados", rotulo: "Comunicados" },
  { chave: "transparencia", rotulo: "Transparência" }
];

const TOM_SITUACAO = {
  Recebida: "sucesso",
  Aprovada: "sucesso",
  Ativa: "sucesso",
  Active: "sucesso",
  Confirmada: "info",
  Prometida: "neutro",
  Pendente: "aviso",
  Recusada: "perigo"
};

function data(d) {
  return d ? new Date(`${d}T12:00:00`).toLocaleDateString("pt-BR") : "—";
}
const selo = (s) => `selo selo--${TOM_SITUACAO[s] || "neutro"}`;
const hojeIso = () => {
  const d = new Date();
  const p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
};

/**
 * Minha área (portal logado): relacionamento do voluntário e do doador com o
 * Instituto e a transparência. Tudo o que é do apoiador vem filtrado pelo
 * contato do usuário logado no servidor (PortalApoiadorController).
 */
export default class PortalAreaApoiador extends LightningElement {
  icone = ICONE;
  abaAtual = "resumo";
  dados;
  erro;
  carregando = true;
  config;
  painel;
  erroPainel;
  carregandoPainel = false;
  enviandoHoras = false;
  erroHoras;
  sucessoHoras;
  hoje = hojeIso();

  connectedCallback() {
    try {
      const salva = window.sessionStorage.getItem("mtdbArea.aba");
      if (ABAS.some((a) => a.chave === salva)) this.abaAtual = salva;
    } catch {
      // sem sessionStorage: começa no resumo
    }
    this.buscar();
    configuracao()
      .then((c) => {
        this.config = c;
      })
      .catch(() => {
        this.config = undefined;
      });
    if (this.abaAtual === "transparencia") this.buscarTransparencia();
  }

  async buscar() {
    this.carregando = true;
    try {
      this.dados = await carregar();
      this.erro = undefined;
    } catch (e) {
      this.erro =
        e?.body?.message || "Não foi possível carregar a sua área agora.";
    } finally {
      this.carregando = false;
    }
  }

  async buscarTransparencia() {
    if (this.painel || this.carregandoPainel) return;
    this.carregandoPainel = true;
    try {
      const p = await transparencia();
      this.painel = {
        kpis: (p?.kpis || []).map((k) => ({
          ...k,
          valorTexto: formatar(k.valor, k.formato),
          classe: `kpi kpi--${k.tom || "neutro"}`
        })),
        graficos: p?.graficos || [],
        geradoEm: p?.geradoEm
      };
      this.erroPainel = undefined;
    } catch (e) {
      this.erroPainel =
        e?.body?.message || "Não foi possível carregar a transparência.";
    } finally {
      this.carregandoPainel = false;
    }
  }

  // ---------- navegação ----------
  get abas() {
    return ABAS.map((a) => ({
      ...a,
      id: `aba-${a.chave}`,
      painelId: `painel-${a.chave}`,
      selecionada: String(a.chave === this.abaAtual),
      tabindex: a.chave === this.abaAtual ? "0" : "-1",
      classe: `aba${a.chave === this.abaAtual ? " aba--ativa" : ""}`
    }));
  }
  get emResumo() {
    return this.abaAtual === "resumo";
  }
  get emDoacoes() {
    return this.abaAtual === "doacoes";
  }
  get emVoluntariado() {
    return this.abaAtual === "voluntariado";
  }
  get emComunicados() {
    return this.abaAtual === "comunicados";
  }
  get emTransparencia() {
    return this.abaAtual === "transparencia";
  }

  selecionar(chave) {
    this.abaAtual = chave;
    try {
      window.sessionStorage.setItem("mtdbArea.aba", chave);
    } catch {
      // ignora
    }
    if (chave === "transparencia") this.buscarTransparencia();
  }
  trocarAba(e) {
    this.selecionar(e.currentTarget.dataset.aba);
  }
  irParaAba(e) {
    e.preventDefault();
    this.selecionar(e.currentTarget.dataset.aba);
  }
  /** Setas, Home e End movem entre as abas (padrão WAI-ARIA de tabs). */
  teclaAba(e) {
    const i = ABAS.findIndex((a) => a.chave === this.abaAtual);
    let n = i;
    if (e.key === "ArrowRight") n = (i + 1) % ABAS.length;
    else if (e.key === "ArrowLeft") n = (i - 1 + ABAS.length) % ABAS.length;
    else if (e.key === "Home") n = 0;
    else if (e.key === "End") n = ABAS.length - 1;
    else return;
    e.preventDefault();
    this.selecionar(ABAS[n].chave);

    Promise.resolve().then(() => {
      const b = this.template.querySelector(
        `[data-aba="${ABAS[n].chave}"][role="tab"]`
      );
      if (b) b.focus();
    });
  }

  // ---------- links ----------
  get urlPortal() {
    return `${basePath || ""}/`;
  }
  get urlSair() {
    return `${basePath || ""}/secur/logout.jsp`;
  }

  // ---------- dados ----------
  get nome() {
    return this.dados?.nome || "";
  }
  get doadoNoAno() {
    return formatar(this.dados?.doadoNoAno || 0, "moeda");
  }
  get doadoTotal() {
    return formatar(this.dados?.doadoTotal || 0, "moeda");
  }
  get horasNoAno() {
    return formatar(this.dados?.horasNoAno || 0, "inteiro");
  }
  get horasPendentes() {
    return Number(this.dados?.horasPendentes || 0);
  }
  get temHorasPendentes() {
    return this.horasPendentes > 0;
  }
  get horasPendentesTexto() {
    return formatar(this.horasPendentes, "inteiro");
  }
  get qtdRecorrentes() {
    return (this.dados?.recorrentes || []).filter((r) => r.ativa).length;
  }
  get anoAtual() {
    return new Date().getFullYear();
  }
  get consentimentoTexto() {
    if (!this.dados?.consentimento)
      return "Sem autorização registrada. Fale com a equipe para atualizar.";
    const d = this.dados.consentimentoData
      ? new Date(this.dados.consentimentoData).toLocaleDateString("pt-BR")
      : "";
    return d ? `Autorizado em ${d}` : "Autorizado";
  }

  get doacoes() {
    return (this.dados?.doacoes || []).map((d) => ({
      ...d,
      dataTexto: data(d.data),
      valorTexto: formatar(d.valor, "moeda"),
      forma: d.forma || "—",
      classeSelo: selo(d.situacao)
    }));
  }
  get temDoacoes() {
    return this.doacoes.length > 0;
  }
  get recorrentes() {
    return (this.dados?.recorrentes || []).map((r) => ({
      ...r,
      valorTexto: formatar(r.valor, "moeda"),
      proximaTexto: data(r.proximaParcela),
      classeSelo: `selo selo--${r.ativa ? "sucesso" : "neutro"}`
    }));
  }
  get temRecorrentes() {
    return this.recorrentes.length > 0;
  }
  get horas() {
    return (this.dados?.horas || []).map((h) => ({
      ...h,
      dataTexto: data(h.data),
      horasTexto: String(h.horas ?? 0).replace(".", ","),
      atividade: h.atividade || "—",
      classeSelo: selo(h.situacao)
    }));
  }
  get temHoras() {
    return this.horas.length > 0;
  }
  get comunicados() {
    return (this.dados?.comunicados || []).map((c) => ({
      ...c,
      dataTexto: data(c.data),
      idTitulo: `com-${c.id}`
    }));
  }
  get temComunicados() {
    return this.comunicados.length > 0;
  }
  get ultimoComunicado() {
    return this.comunicados[0];
  }

  // Pix para doar de novo
  get pixChave() {
    return this.config?.chavePix || "";
  }
  get pixQr() {
    return this.config?.urlQrCode || "";
  }
  get pixInstituicao() {
    return this.config?.instituicaoPix || "";
  }
  get pixTipo() {
    return this.config?.tipoChavePix || "CNPJ";
  }
  get urlFormulario() {
    return `${basePath || ""}/#quero-apoiar`;
  }

  get geradoEmTexto() {
    if (!this.painel?.geradoEm) return "";
    return new Date(this.painel.geradoEm).toLocaleString("pt-BR", {
      dateStyle: "short",
      timeStyle: "short"
    });
  }

  // ---------- voluntariado ----------
  get rotuloEnviarHoras() {
    return this.enviandoHoras ? "Enviando…" : "Registrar horas";
  }

  campo(nome) {
    const el = this.template.querySelector(`[name="${nome}"]`);
    return el ? el.value : null;
  }

  async enviarHoras(e) {
    e.preventDefault();
    this.erroHoras = undefined;
    this.sucessoHoras = undefined;
    const dataAtividade = this.campo("data");
    const horas = Number(String(this.campo("horas") || "").replace(",", "."));
    if (!dataAtividade || !horas) {
      this.erroHoras = "Informe a data e as horas.";
      return;
    }
    if (dataAtividade > this.hoje) {
      this.erroHoras = "A data não pode ser no futuro.";
      return;
    }
    if (horas <= 0 || horas > 12) {
      this.erroHoras = "Informe entre 0,5 e 12 horas por dia de atividade.";
      return;
    }
    this.enviandoHoras = true;
    try {
      const lista = await registrarHoras({
        data: dataAtividade,
        horas,
        atividade: this.campo("atividade")
      });
      this.dados = {
        ...this.dados,
        horas: lista,
        horasPendentes: (lista || [])
          .filter((h) => h.situacao === "Pendente")
          .reduce((s, h) => s + Number(h.horas || 0), 0)
      };
      this.sucessoHoras =
        "Horas registradas. A coordenação confere e aprova em breve.";
      this.template.querySelector("form.horas")?.reset();
    } catch (err) {
      this.erroHoras =
        err?.body?.message || "Não foi possível registrar. Tente novamente.";
    } finally {
      this.enviandoHoras = false;
    }
  }
}