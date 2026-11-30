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
  }

  /**
   * Versao e texto do termo vivem no servidor de proposito: o navegador do
   * visitante nao escolhe qual termo "aceitou". Trocar o termo = trocar a
   * versao aqui e o texto exibido no portal (portalMtdb) no mesmo deploy.
   */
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

    List<String> formas = normalizarFormas(dados.formasDeApoio);

    // Sem o nome da empresa toda parceria vira uma conta generica, e duas
    // parcerias seguidas colidem na mesma. Quem marca parceria precisa dizer
    // de quem esta falando.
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
      return atualizar(atual, email, empresa, formas, dados);
    }

    return criar(nome, telefone, email, empresa, formas, dados);
  }

  private static Resultado criar(
    String nome,
    String telefone,
    String email,
    String empresa,
    List<String> formas,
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

    // Quem se cadastrou como pessoa fisica e volta marcando parceria vira
    // empresa - senao o lead seguiria para o funil individual, que nao tem
    // a etapa de contrato que essa parceria vai exigir. O caminho inverso
    // nao existe de proposito: ninguem deixa de ser empresa.
    if (String.isNotBlank(empresa)) {
      atual.Company = empresa;
      atual.Tipo_de_Apoiador__c = 'Empresa';
    }
    if (String.isNotBlank(email)) {
      atual.Email = email;
    }
    // Cada envio e um novo aceite: a prova passa a ser a do envio mais recente.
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

  /**
   * Guest user nao pode ser dono de registro, entao o dono precisa ser a
   * fila. Sem a fila o formulario nao tem para onde mandar o lead.
   */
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

  /**
   * A org tem regra de atribuicao ativa em Lead; se ela rodar, o lead sai
   * da fila de captacao. Por isso ela fica explicitamente desligada aqui.
   */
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

  /**
   * Normaliza para um formato unico, o que tambem e o que torna a busca por
   * duplicata confiavel: todo lead do formulario e gravado igual.
   * Aceita com ou sem o codigo do pais.
   */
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

  /** Grava a prova do aceite (versao, texto literal, origem) e a mensagem. */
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