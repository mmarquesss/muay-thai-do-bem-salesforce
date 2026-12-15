import { LightningElement } from "lwc";
import buscarPainel from "@salesforce/apex/PortalLeilaoController.painel";
import darLance from "@salesforce/apex/PortalLeilaoController.darLance";
import ICONE from "@salesforce/resourceUrl/MTDB_Icone";
import BANNER from "@salesforce/resourceUrl/MTDB_Leilao_Banner";
import QRCODE from "@salesforce/resourceUrl/MTDB_Leilao_QRCode";
import basePath from "@salesforce/community/basePath";

const INTERVALO_MS = 5000;
const CHAVE_LANCES = "mtdb-leilao-lances";
const CHAVE_DADOS = "mtdb-leilao-dados";
const REAIS = new Intl.NumberFormat("pt-BR", {
  style: "currency",
  currency: "BRL",
  minimumFractionDigits: 0,
  maximumFractionDigits: 2
});

function ler(chave, padrao) {
  try {
    const bruto = window.localStorage.getItem(chave);
    return bruto ? JSON.parse(bruto) : padrao;
  } catch (e) {
    return padrao;
  }
}

function gravar(chave, valor) {
  try {
    window.localStorage.setItem(chave, JSON.stringify(valor));
  } catch (e) {
    // Navegação privada sem armazenamento: a página funciona, só não lembra dos lances.
  }
}

/**
 * Página do leilão beneficente. Consulta o Apex a cada 5 segundos para mostrar
 * os lances ao vivo e guarda no navegador o código dos lances de quem está na
 * página, para avisar quando um deles for superado.
 */
export default class PortalLeilao extends LightningElement {
  icone = ICONE;
  qrcode = QRCODE;
  // Foto do banner (bola e camisa autografadas); o CSS lê em var(--banner).
  estiloHeroi = `--banner: url("${BANNER}")`;
  lotes = [];
  aberto = false;
  carregou = false;
  semConexao = false;
  urlVideo;
  textoTermo = "";
  aviso;
  loteEscolhidoId;
  erroFormulario;
  enviando = false;
  salvo = ler(CHAVE_DADOS, {});
  // { codigo: loteId } dos lances dados neste navegador.
  meusLances = ler(CHAVE_LANCES, {});
  superadosAvisados = new Set();
  relogio;
  buscando = false;

  connectedCallback() {
    this.atualizar();
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.relogio = setInterval(() => {
      if (!document.hidden) this.atualizar();
    }, INTERVALO_MS);
  }

  disconnectedCallback() {
    clearInterval(this.relogio);
  }

  async atualizar() {
    if (this.buscando) return;
    this.buscando = true;
    try {
      const painel = await buscarPainel({
        codigos: Object.keys(this.meusLances)
      });
      this.receber(painel);
      this.semConexao = false;
    } catch (e) {
      this.semConexao = this.carregou;
    } finally {
      this.buscando = false;
      this.carregou = true;
    }
  }

  receber(painel) {
    this.aberto = painel.aberto;
    this.urlVideo = painel.urlVideo;
    this.textoTermo = painel.textoTermo;

    const naFrente = new Set(
      (painel.codigosNaFrente || []).map((c) => this.meusLances[c])
    );
    const superados = new Set();
    (painel.codigosSuperados || []).forEach((codigo) => {
      const loteId = this.meusLances[codigo];
      if (!naFrente.has(loteId)) superados.add(loteId);
    });

    this.lotes = (painel.lotes || []).map((l) => {
      const temLance = l.maiorLance != null;
      const lidero = naFrente.has(l.id);
      const perdi = superados.has(l.id);
      // Lote encerrado sozinho (Encerrado__c): se comporta como leilão fechado.
      const encerrado = l.encerrado === true;
      const fechado = !this.aberto || encerrado;
      let selo;
      if (lidero) selo = fechado ? "Você arrematou" : "Seu lance lidera";
      else if (perdi) selo = "Seu lance foi superado";
      else if (encerrado && this.aberto) selo = "Lote encerrado";
      let detalhe = "Seja a primeira pessoa a dar um lance";
      if (temLance) {
        const quantos = l.totalLances === 1 ? "1 lance" : `${l.totalLances} lances`;
        detalhe = l.lider ? `${l.lider} · ${quantos}` : quantos;
      } else if (fechado) {
        detalhe = "Sem lances";
      }
      let rotuloValor = "Lance mínimo";
      if (temLance) rotuloValor = fechado ? "Arrematado por" : "Maior lance";
      return {
        ...l,
        valorTexto: REAIS.format(temLance ? l.maiorLance : l.lanceMinimo),
        proximoTexto: REAIS.format(l.proximoLance),
        rotuloValor,
        detalhe,
        selo,
        aceitaLance: !fechado,
        encerradoAoVivo: encerrado && this.aberto,
        classe: lidero ? "lote lote--meu" : "lote",
        classeBotao: l.principal ? "lote__botao lote__botao--principal" : "lote__botao",
        classeSelo: lidero
          ? "lote__selo"
          : perdi
            ? "lote__selo lote__selo--alerta"
            : "lote__selo lote__selo--encerrado",
        resumo: temLance
          ? `Maior lance: ${REAIS.format(l.maiorLance)}`
          : `Lance mínimo: ${REAIS.format(l.lanceMinimo)}`
      };
    });

    // Avisa uma vez só por lote quando um lance deste navegador é superado.
    const novos = this.lotes.filter(
      (l) => superados.has(l.id) && !this.superadosAvisados.has(l.id)
    );
    superados.forEach((id) => this.superadosAvisados.add(id));
    naFrente.forEach((id) => this.superadosAvisados.delete(id));
    if (novos.length && this.aberto) {
      this.aviso = {
        tipo: "alerta",
        texto: `Seu lance em “${novos[0].nome}” foi superado. O maior lance agora é ${novos[0].valorTexto}.`
      };
    }

    // Fecha a janela de lance se o leilão ou o lote escolhido foi encerrado.
    if (this.loteEscolhidoId && !this.loteEscolhido?.aceitaLance) {
      this.fecharLance();
    }
  }

  get temLotes() {
    return this.lotes.length > 0;
  }

  get houveLances() {
    return this.lotes.some((l) => l.totalLances > 0);
  }

  get textoEstado() {
    if (!this.carregou) return "Carregando";
    if (this.aberto) return "Lances abertos";
    return this.houveLances ? "Leilão encerrado" : "Em breve";
  }

  get classeEstado() {
    return this.aberto ? "estado estado--aberto" : "estado";
  }

  get subtituloLotes() {
    if (this.aberto) return "Escolha seu lote. Apoie uma causa. Os valores atualizam sozinhos.";
    return this.houveLances
      ? "Leilão encerrado. Obrigado a todos que participaram!"
      : "Os lances abrem durante a apresentação. Conheça os lotes.";
  }

  get classeAviso() {
    return `aviso aviso--${this.aviso?.tipo || "ok"}`;
  }

  get urlInicio() {
    return `${basePath || ""}/`;
  }

  get loteEscolhido() {
    return this.lotes.find((l) => l.id === this.loteEscolhidoId);
  }

  get rotuloEnviar() {
    return this.enviando ? "Enviando…" : "Confirmar lance";
  }

  irParaLotes(evento) {
    evento.preventDefault();
    this.template
      .querySelector('[data-id="lotes"]')
      ?.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  abrirLance(evento) {
    this.erroFormulario = undefined;
    this.loteEscolhidoId = evento.currentTarget.dataset.id;
    // Os campos não têm "value" no HTML de propósito: a página se redesenha a
    // cada 5 segundos e um valor ligado no template apagaria o que a pessoa
    // está digitando. O preenchimento inicial é feito uma vez, aqui.
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      const lote = this.loteEscolhido;
      if (!lote) return;
      this.campo("valor").value = lote.proximoLance;
      this.campo("nome").value = this.salvo.nome || "";
      this.campo("whatsapp").value = this.salvo.whatsapp || "";
      this.campo("email").value = this.salvo.email || "";
      this.campo("valor").focus();
    }, 0);
  }

  fecharLance() {
    this.loteEscolhidoId = undefined;
    this.erroFormulario = undefined;
  }

  fecharPeloFundo(evento) {
    if (evento.target === evento.currentTarget) this.fecharLance();
  }

  aoTeclar(evento) {
    if (evento.key === "Escape") this.fecharLance();
  }

  campo(nome) {
    return this.template.querySelector(`[data-campo="${nome}"]`);
  }

  async enviar(evento) {
    evento.preventDefault();
    if (this.enviando) return;
    const lote = this.loteEscolhido;
    if (!lote) return;

    const valor = Number(String(this.campo("valor").value).replace(",", "."));
    const nome = this.campo("nome").value.trim();
    const whatsapp = this.campo("whatsapp").value.trim();
    const email = this.campo("email").value.trim();
    const consentimento = this.campo("consentimento").checked;

    if (!valor || valor < lote.proximoLance) {
      this.erroFormulario = `O lance precisa ser de pelo menos ${lote.proximoTexto}.`;
      return;
    }
    if (!nome || !whatsapp) {
      this.erroFormulario = "Preencha seu nome e seu WhatsApp.";
      return;
    }
    if (!consentimento) {
      this.erroFormulario = "Marque a autorização de uso dos dados para dar o lance.";
      return;
    }

    this.enviando = true;
    this.erroFormulario = undefined;
    try {
      const r = await darLance({
        loteId: lote.id,
        valor,
        nome,
        whatsapp,
        email: email || null,
        consentimento,
        armadilha: this.campo("armadilha").value || null
      });
      if (r.sucesso) {
        this.salvo = { nome, whatsapp, email };
        gravar(CHAVE_DADOS, this.salvo);
        if (r.codigo) {
          this.meusLances = { ...this.meusLances, [r.codigo]: lote.id };
          gravar(CHAVE_LANCES, this.meusLances);
        }
        this.aviso = { tipo: "ok", texto: r.mensagem };
        this.fecharLance();
      } else {
        this.erroFormulario = r.mensagem;
      }
    } catch (e) {
      this.erroFormulario =
        "Não conseguimos enviar seu lance. Confira a conexão e tente de novo.";
    } finally {
      this.enviando = false;
      this.atualizar();
    }
  }
}
