import { LightningElement, api } from "lwc";
import entrar from "@salesforce/apex/PortalLoginController.entrar";
import esqueciSenha from "@salesforce/apex/PortalLoginController.esqueciSenha";
import basePath from "@salesforce/community/basePath";
import ICONE from "@salesforce/resourceUrl/MTDB_Icone";

/**
 * Entrada da Minha área (voluntários e doadores), no visual do portal.
 * modo "entrar": e-mail + senha; "esqueci": pede o link de nova senha;
 * "enviado": confirmação (usada também na página CheckPasswordResetEmail).
 */
export default class PortalLogin extends LightningElement {
  @api modo = "entrar";
  icone = ICONE;
  enviando = false;
  erro;
  _modoAtual;
  mostrarSenha = false;

  get modoAtual() {
    return this._modoAtual || this.modo || "entrar";
  }
  get emEntrar() {
    return this.modoAtual === "entrar";
  }
  get emEsqueci() {
    return this.modoAtual === "esqueci";
  }
  get emEnviado() {
    return this.modoAtual === "enviado";
  }
  get urlPortal() {
    return `${basePath || ""}/`;
  }
  /** Para onde voltar depois do login: o startURL da página ou a Minha área. */
  get destino() {
    try {
      const p = new URLSearchParams(window.location.search);
      const d = p.get("startURL") || p.get("startUrl");
      if (d && d.startsWith("/") && !d.startsWith("//")) return d;
    } catch {
      // segue com o padrão
    }
    return `${basePath || ""}/minha-area`;
  }
  get tipoSenha() {
    return this.mostrarSenha ? "text" : "password";
  }
  get rotuloMostrar() {
    return this.mostrarSenha ? "Ocultar" : "Mostrar";
  }
  get ariaMostrar() {
    return String(this.mostrarSenha);
  }
  get rotuloEntrar() {
    return this.enviando ? "Entrando…" : "Entrar";
  }
  get rotuloEnviarLink() {
    return this.enviando ? "Enviando…" : "Enviar link";
  }

  campo(nome) {
    const el = this.template.querySelector(`[name="${nome}"]`);
    return el ? el.value.trim() : "";
  }

  alternarSenha() {
    this.mostrarSenha = !this.mostrarSenha;
  }
  irEsqueci(e) {
    e.preventDefault();
    this.erro = undefined;
    this._modoAtual = "esqueci";
  }
  irEntrar(e) {
    e.preventDefault();
    this.erro = undefined;
    this._modoAtual = "entrar";
  }

  async enviarLogin(e) {
    e.preventDefault();
    this.erro = undefined;
    const usuario = this.campo("usuario");
    const senha = this.template.querySelector('[name="senha"]')?.value || "";
    if (!usuario || !senha) {
      this.erro = "Informe o e-mail de acesso e a senha.";
      return;
    }
    this.enviando = true;
    try {
      const url = await entrar({ usuario, senha, destino: this.destino });
      if (url) window.location.assign(url);
    } catch (err) {
      this.erro =
        err?.body?.message || "Não foi possível entrar agora. Tente de novo.";
      this.enviando = false;
    }
  }

  async enviarEsqueci(e) {
    e.preventDefault();
    this.erro = undefined;
    const usuario = this.campo("usuario");
    if (!usuario) {
      this.erro = "Informe o e-mail de acesso.";
      return;
    }
    this.enviando = true;
    try {
      await esqueciSenha({ usuario });
      this._modoAtual = "enviado";
    } catch (err) {
      this.erro =
        err?.body?.message || "Não foi possível enviar agora. Tente de novo.";
    } finally {
      this.enviando = false;
    }
  }
}