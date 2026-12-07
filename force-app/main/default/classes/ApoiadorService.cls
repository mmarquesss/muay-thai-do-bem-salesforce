/**
 * Regras de captacao de apoiadores vindos do formulario publico.
 *
 * Roda SEM sharing de proposito: quem preenche o formulario e um visitante
 * anonimo (guest user), que nao enxerga nenhum lead pelo modelo de
 * compartilhamento e mesmo assim precisa conferir duplicatas e gravar o
 * registro na fila de captacao. O guest nunca recebe acesso de leitura a
 * Lead no perfil; todo o acesso acontece aqui dentro, de forma controlada.
 */
public without sharing class ApoiadorService {
  public class ApoiadorException extends Exception {
  }

  @TestVisible
  private static final String FILA_CAPTACAO = 'Captacao';
  private static final String ORIGEM = 'Portal';
  private static final String STATUS_INICIAL = 'Novo';
  private static final String CANAL_WHATSAPP = 'WhatsApp';
  private static final Integer JANELA_ANTIFLOOD_SEGUNDOS = 60;

  private static final String APOIO_MENSAL = 'Doacao_Mensal';
  private static final String APOIO_VOLUNTARIADO = 'Voluntariado';
  private static final String APOIO_PARCERIA = 'Parceria_Incentivo';

  /** Dados crus que chegam da pagina publica. */
  public class Inscricao {
    public String nome;
    public String whatsapp;
    public String email;
    /** So vem preenchido quando a pessoa marca parceria. */
    public String empresa;
    public List<String> formasDeApoio;
    public Boolean consentimento;
    /** Campo invisivel no formulario. Preenchido = robo. */
    public String armadilha;
    /** Texto livre: valores, prazos, materiais ou horas disponiveis. */
    public String mensagem;
    /** URL da pagina onde o aceite aconteceu (prova do consentimento). */
    public String origem;
    /** DeveloperName do plano Bolsa Aluno escolhido no portal (opcional). */
    public String plano;
  }

  public static final String VERSAO_TERMO = 'v1.0-2026-11';
  public static final String TEXTO_TERMO =
    'Autorizo o Instituto Muay Thai do Bem a tratar meus dados de contato para falar comigo sobre o apoio ' +
    'que manifestei, conforme a LGPD. Posso pedir a exclusao a qualquer momento.';

  /** Resposta devolvida para a tela. */
  public class Resultado {
    public Boolean sucesso;
    public Boolean jaCadastrado;
    public String mensagem;

    private Resultado(Boolean sucesso, Boolean jaCadastrado, String mensagem) {
      this.sucesso = sucesso;
      this.jaCadastrado = jaCadastrado;
      this.mensagem = mensagem;
    }
  }

  /**
   * Cria (ou atualiza) o lead do apoiador.
   *
   * @throws ApoiadorException quando o preenchimento nao permite gravar.
   */
  public static Resultado registrar(Inscricao dados) {
    if (dados == null) {
      throw new ApoiadorException(
        'Nao recebemos os dados do formulario. Tente novamente.'
      );
    }

    // Armadilha para robo: finge que deu certo e nao grava nada.
    if (String.isNotBlank(dados.armadilha)) {
      return new Resultado(true, false, mensagemDeSucesso());
    }

    String nome = dados.nome == null ? '' : dados.nome.trim();
    if (String.isBlank(nome)) {
      throw new ApoiadorException('Preencha seu nome.');
    }

    String telefone = formatarTelefone(dados.whatsapp);
    if (telefone == null) {
      throw new ApoiadorException(
        'Informe um WhatsApp valido com DDD, por exemplo (21) 99999-9999.'
      );
    }

    String email = dados.email == null ? null : dados.email.trim();
    if (
      String.isNotBlank(email) &&
      !Pattern.matches('^[^@\\s]+@[^@\\s.]+\\.[^@\\s]+$', email)
    ) {
      throw new ApoiadorException('O e-mail informado nao parece valido.');
    }

    if (dados.consentimento != true) {
      throw new ApoiadorException(
        'Precisamos da sua autorizacao para entrar em contato pelo WhatsApp.'
      );
    }

    String planoValidado = validarPlano(dados.plano);

    List<String> formas = normalizarFormas(dados.formasDeApoio);

    String empresa = dados.empresa == null ? '' : dados.empresa.trim();
    if (formas.contains(APOIO_PARCERIA) && String.isBlank(empresa)) {
      throw new ApoiadorException('Informe o nome da empresa da parceria.');
    }

    List<Lead> existentes = [
      SELECT
        Id,
        Status,
        Email,
        Formas_de_Apoio__c,
        Plano_Interesse__c,
        Consentimento_LGPD__c,
        CreatedDate
      FROM Lead
      WHERE MobilePhone = :telefone AND IsConverted = FALSE
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];

    if (!existentes.isEmpty()) {
      Lead atual = existentes[0];
      Long segundosDesdeCriacao =
        (System.now().getTime() - atual.CreatedDate.getTime()) / 1000;
      if (segundosDesdeCriacao < JANELA_ANTIFLOOD_SEGUNDOS) {
        return new Resultado(true, true, mensagemDeSucesso());
      }
      return atualizar(atual, email, empresa, formas, planoValidado, dados);
    }

    return criar(nome, telefone, email, empresa, formas, planoValidado, dados);
  }

  private static String validarPlano(String bruto) {
    if (String.isBlank(bruto)) {
      return null;
    }
    String codigo = bruto.trim();
    List<MTDB_Plano_Doacao__mdt> ativos = [
      SELECT DeveloperName
      FROM MTDB_Plano_Doacao__mdt
      WHERE Ativo__c = true AND DeveloperName = :codigo
      LIMIT 1
    ];
    if (ativos.isEmpty()) {
      throw new ApoiadorException('Plano de apoio invalido ou indisponivel.');
    }
    return ativos[0].DeveloperName;
  }

  private static Resultado criar(
    String nome,
    String telefone,
    String email,
    String empresa,
    List<String> formas,
    String planoValidado,
    Inscricao dados
  ) {
    Boolean ehEmpresa = formas.contains(APOIO_PARCERIA);
    String formasTexto = String.join(formas, ';');

    Lead novo = new Lead(
      OwnerId = idDaFilaDeCaptacao(),
      FirstName = primeiroNome(nome),
      LastName = sobrenome(nome),
      Company = ehEmpresa ? empresa : nome,
      MobilePhone = telefone,
      Email = String.isBlank(email) ? null : email,
      Status = STATUS_INICIAL,
      LeadSource = ORIGEM,
      Canal_Preferido__c = CANAL_WHATSAPP,
      Tipo_de_Apoiador__c = ehEmpresa ? 'Empresa' : 'Pessoa_Fisica',
      Segmento__c = segmentoPara(formas),
      Formas_de_Apoio__c = String.isBlank(formasTexto) ? null : formasTexto,
      Plano_Interesse__c = planoValidado,
      Consentimento_LGPD__c = true,
      Data_Consentimento__c = System.now(),
      Description = 'Cadastro feito pelo formulario publico Muay Thai do Bem.'
    );
    carimbarConsentimento(novo, dados);

    Database.SaveResult resultado = Database.insert(novo, opcoesDeGravacao());
    if (!resultado.isSuccess()) {
      throw new ApoiadorException(primeiroErro(resultado.getErrors()));
    }
    return new Resultado(true, false, mensagemDeSucesso());
  }

  private static Resultado atualizar(
    Lead atual,
    String email,
    String empresa,
    List<String> formas,
    String planoValidado,
    Inscricao dados
  ) {
    Set<String> uniao = new Set<String>();
    if (String.isNotBlank(atual.Formas_de_Apoio__c)) {
      uniao.addAll(atual.Formas_de_Apoio__c.split(';'));
    }
    uniao.addAll(formas);

    List<String> consolidadas = new List<String>(uniao);
    atual.Formas_de_Apoio__c = consolidadas.isEmpty()
      ? null
      : String.join(consolidadas, ';');
    atual.Canal_Preferido__c = CANAL_WHATSAPP;
    atual.Segmento__c = segmentoPara(consolidadas);

    if (String.isNotBlank(planoValidado)) {
      atual.Plano_Interesse__c = planoValidado;
    }

    if (String.isNotBlank(empresa)) {
      atual.Company = empresa;
      atual.Tipo_de_Apoiador__c = 'Empresa';
    }
    if (String.isNotBlank(email)) {
      atual.Email = email;
    }
    atual.Consentimento_LGPD__c = true;
    atual.Data_Consentimento__c = System.now();
    carimbarConsentimento(atual, dados);

    Database.SaveResult resultado = Database.update(atual, opcoesDeGravacao());
    if (!resultado.isSuccess()) {
      throw new ApoiadorException(primeiroErro(resultado.getErrors()));
    }
    return new Resultado(
      true,
      true,
      'Voce ja estava na nossa lista. Atualizamos seus dados e a equipe fala com voce em breve.'
    );
  }

  private static Id idDaFilaDeCaptacao() {
    List<Group> filas = [
      SELECT Id
      FROM Group
      WHERE Type = 'Queue' AND DeveloperName = :FILA_CAPTACAO
      LIMIT 1
    ];
    if (filas.isEmpty()) {
      throw new ApoiadorException(
        'A fila de captacao nao foi encontrada na org. Rode scripts/setup.sh antes.'
      );
    }
    return filas[0].Id;
  }

  private static Database.DMLOptions opcoesDeGravacao() {
    Database.DMLOptions opcoes = new Database.DMLOptions();
    opcoes.assignmentRuleHeader.useDefaultRule = false;
    opcoes.DuplicateRuleHeader.allowSave = true;
    opcoes.optAllOrNone = false;
    return opcoes;
  }

  @TestVisible
  private static String segmentoPara(List<String> formas) {
    if (formas.contains(APOIO_PARCERIA)) {
      return 'Empresa';
    }
    if (formas.contains(APOIO_MENSAL)) {
      return 'PF_Recorrente';
    }
    if (formas.contains(APOIO_VOLUNTARIADO)) {
      return 'Voluntario';
    }
    return 'PF_Pontual';
  }

  @TestVisible
  private static String formatarTelefone(String bruto) {
    if (String.isBlank(bruto)) {
      return null;
    }
    String digitos = bruto.replaceAll('[^0-9]', '');
    if (
      digitos.startsWith('55') &&
      (digitos.length() == 12 ||
      digitos.length() == 13)
    ) {
      digitos = digitos.substring(2);
    }
    if (digitos.length() == 11) {
      return '(' +
        digitos.substring(0, 2) +
        ') ' +
        digitos.substring(2, 7) +
        '-' +
        digitos.substring(7);
    }
    if (digitos.length() == 10) {
      return '(' +
        digitos.substring(0, 2) +
        ') ' +
        digitos.substring(2, 6) +
        '-' +
        digitos.substring(6);
    }
    return null;
  }

  private static List<String> normalizarFormas(List<String> escolhidas) {
    Set<String> validas = new Set<String>{
      APOIO_MENSAL,
      'Doacao_Pontual',
      'Materiais_Uniformes',
      APOIO_VOLUNTARIADO,
      APOIO_PARCERIA
    };
    List<String> limpas = new List<String>();
    if (escolhidas != null) {
      for (String forma : escolhidas) {
        if (validas.contains(forma) && !limpas.contains(forma)) {
          limpas.add(forma);
        }
      }
    }
    return limpas;
  }

  private static String primeiroNome(String nomeCompleto) {
    Integer corte = nomeCompleto.lastIndexOf(' ');
    return corte > 0 ? nomeCompleto.substring(0, corte) : null;
  }

  private static String sobrenome(String nomeCompleto) {
    Integer corte = nomeCompleto.lastIndexOf(' ');
    String resultado = corte > 0
      ? nomeCompleto.substring(corte + 1)
      : nomeCompleto;
    return resultado.length() > 80 ? resultado.substring(0, 80) : resultado;
  }

  private static String mensagemDeSucesso() {
    return 'Recebemos seu cadastro. A equipe do Muay Thai do Bem fala com voce pelo WhatsApp em breve.';
  }

  private static String primeiroErro(List<Database.Error> erros) {
    return erros.isEmpty()
      ? 'Nao foi possivel salvar seu cadastro.'
      : erros[0].getMessage();
  }

  @TestVisible
  private static void carimbarConsentimento(Lead alvo, Inscricao dados) {
    alvo.Consentimento_Versao_Termo__c = VERSAO_TERMO;
    alvo.Consentimento_Texto__c = TEXTO_TERMO;
    String origem = dados == null ? null : dados.origem;
    alvo.Consentimento_Origem__c = String.isBlank(origem)
      ? null
      : origem.left(255);
    String mensagem = dados == null ? null : dados.mensagem;
    if (String.isNotBlank(mensagem)) {
      alvo.Mensagem_do_Interessado__c = mensagem.trim().left(2000);
    }
  }
}
