/**
 * Pagina publica /leilao do portal (leilao beneficente de 08/12/2026).
 *
 * Roda SEM sharing de proposito, como o PortalApoioController: quem da o lance
 * e um visitante anonimo, que nao recebe acesso aos objetos do leilao e so
 * alcanca os metodos daqui. A classe devolve apenas o que a pagina mostra:
 * valor, total de lances e o primeiro nome de quem lidera. Nunca WhatsApp,
 * e-mail ou nome completo.
 *
 * Estrutura temporaria: ver docs/planos/leilao.md (secao 8, limpeza).
 */
public without sharing class PortalLeilaoController {
  public static final String VERSAO_TERMO = 'leilao-v1.0-2026-12';
  public static final String TEXTO_TERMO =
    'Autorizo o Instituto Muay Thai do Bem a usar meu nome, WhatsApp e e-mail ' +
    'somente para este leilão e para falar comigo caso eu vença. Meu primeiro ' +
    'nome aparece na página enquanto meu lance for o maior. Os dados dos ' +
    'lances são apagados em até 30 dias.';

  private static final Integer JANELA_ANTIFLOOD_SEGUNDOS = 10;
  private static final Decimal INCREMENTO_PADRAO = 50;
  private static final Decimal LANCE_MAXIMO = 1000000;
  private static final Integer MAXIMO_DE_CODIGOS = 50;

  public class Lote {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String nome;
    @AuraEnabled
    public String descricao;
    @AuraEnabled
    public Boolean principal;
    /** Lote ja arrematado: nao aceita mais lances, mesmo com o leilao aberto. */
    @AuraEnabled
    public Boolean encerrado;
    @AuraEnabled
    public Decimal lanceMinimo;
    @AuraEnabled
    public Decimal maiorLance;
    @AuraEnabled
    public Integer totalLances;
    @AuraEnabled
    public String lider;
    /** Menor valor que o proximo lance precisa ter. */
    @AuraEnabled
    public Decimal proximoLance;
  }

  public class Painel {
    @AuraEnabled
    public Boolean aberto;
    @AuraEnabled
    public Decimal incremento;
    @AuraEnabled
    public String urlVideo;
    @AuraEnabled
    public String textoTermo;
    @AuraEnabled
    public List<Lote> lotes;
    /** Dos codigos enviados pelo navegador, os que ainda lideram um lote. */
    @AuraEnabled
    public List<String> codigosNaFrente;
    /** Dos codigos enviados pelo navegador, os que ja foram superados. */
    @AuraEnabled
    public List<String> codigosSuperados;
  }

  public class Resposta {
    @AuraEnabled
    public Boolean sucesso;
    @AuraEnabled
    public String mensagem;
    /** Codigo do lance aceito, guardado no navegador de quem deu o lance. */
    @AuraEnabled
    public String codigo;
  }

  /**
   * Estado do leilao. Sem cache: e a consulta que a pagina repete para
   * mostrar os lances ao vivo.
   */
  @AuraEnabled
  public static Painel painel(List<String> codigos) {
    MTDB_Configuracao__c config = MTDB_Configuracao__c.getOrgDefaults();
    Decimal incremento = incrementoDe(config);

    Painel saida = new Painel();
    saida.aberto = config.Leilao_Aberto__c == true;
    saida.incremento = incremento;
    saida.urlVideo = config.Leilao_URL_Video__c;
    saida.textoTermo = TEXTO_TERMO;
    saida.lotes = new List<Lote>();
    saida.codigosNaFrente = new List<String>();
    saida.codigosSuperados = new List<String>();

    for (Leilao_Lote__c l : [
      SELECT
        Id,
        Name,
        Descricao__c,
        Lance_Minimo__c,
        Maior_Lance__c,
        Total_Lances__c,
        Lider__c,
        Principal__c,
        Encerrado__c
      FROM Leilao_Lote__c
      WHERE Ativo__c = TRUE
      ORDER BY Ordem__c NULLS LAST, Name
      LIMIT 50
    ]) {
      Lote item = new Lote();
      item.id = l.Id;
      item.nome = l.Name;
      item.descricao = l.Descricao__c;
      item.principal = l.Principal__c;
      item.encerrado = l.Encerrado__c;
      item.lanceMinimo = l.Lance_Minimo__c;
      item.maiorLance = l.Maior_Lance__c;
      item.totalLances = l.Total_Lances__c == null
        ? 0
        : l.Total_Lances__c.intValue();
      item.lider = l.Lider__c;
      item.proximoLance = proximoLance(l, incremento);
      saida.lotes.add(item);
    }

    List<String> limpos = codigosLimpos(codigos);
    if (!limpos.isEmpty()) {
      for (Leilao_Lance__c lance : [
        SELECT Codigo__c, Superado__c
        FROM Leilao_Lance__c
        WHERE Codigo__c IN :limpos
        LIMIT 50
      ]) {
        if (lance.Superado__c) {
          saida.codigosSuperados.add(lance.Codigo__c);
        } else {
          saida.codigosNaFrente.add(lance.Codigo__c);
        }
      }
    }
    return saida;
  }

  /**
   * Registra um lance. Recusas de regra (valor baixo, leilao fechado, campo
   * faltando) voltam em Resposta.sucesso = false com a mensagem para a tela.
   */
  @AuraEnabled
  public static Resposta darLance(
    Id loteId,
    Decimal valor,
    String nome,
    String whatsapp,
    String email,
    Boolean consentimento,
    String armadilha
  ) {
    // Armadilha para robo: finge que deu certo e nao grava nada.
    if (String.isNotBlank(armadilha)) {
      return resposta(true, 'Lance registrado.', null);
    }

    MTDB_Configuracao__c config = MTDB_Configuracao__c.getOrgDefaults();
    if (config.Leilao_Aberto__c != true) {
      return recusa('O leilão não está aberto para lances neste momento.');
    }

    String nomeLimpo = nome == null ? '' : nome.trim();
    if (String.isBlank(nomeLimpo)) {
      return recusa('Preencha seu nome.');
    }
    if (nomeLimpo.length() > 120) {
      nomeLimpo = nomeLimpo.substring(0, 120);
    }

    String telefone = formatarTelefone(whatsapp);
    if (telefone == null) {
      return recusa(
        'Informe um WhatsApp válido com DDD, por exemplo (11) 99999-9999.'
      );
    }

    String emailLimpo = String.isBlank(email) ? null : email.trim();
    if (
      emailLimpo != null &&
      !Pattern.matches('^[^@\\s]+@[^@\\s.]+\\.[^@\\s]+$', emailLimpo)
    ) {
      return recusa('O e-mail informado não parece válido.');
    }

    if (consentimento != true) {
      return recusa('Marque a autorização de uso dos dados para dar o lance.');
    }

    if (loteId == null || valor == null) {
      return recusa('Escolha um lote e informe o valor do lance.');
    }
    Decimal valorLimpo = valor.setScale(2, RoundingMode.DOWN);
    if (valorLimpo <= 0 || valorLimpo > LANCE_MAXIMO) {
      return recusa('Informe um valor de lance válido.');
    }

    List<Leilao_Lance__c> recentes = [
      SELECT CreatedDate
      FROM Leilao_Lance__c
      WHERE WhatsApp__c = :telefone
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
    if (!recentes.isEmpty()) {
      Long segundos =
        (System.now().getTime() - recentes[0].CreatedDate.getTime()) / 1000;
      if (segundos < JANELA_ANTIFLOOD_SEGUNDOS) {
        return recusa('Aguarde alguns segundos antes de dar outro lance.');
      }
    }

    // Trava o lote: dois lances simultaneos sao comparados um de cada vez.
    List<Leilao_Lote__c> lotes = [
      SELECT
        Id,
        Name,
        Lance_Minimo__c,
        Maior_Lance__c,
        Total_Lances__c,
        Encerrado__c
      FROM Leilao_Lote__c
      WHERE Id = :loteId AND Ativo__c = TRUE
      FOR UPDATE
    ];
    if (lotes.isEmpty()) {
      return recusa('Este lote não está disponível.');
    }
    Leilao_Lote__c lote = lotes[0];
    // Conferido com o lote travado: um lance que chega junto com o
    // encerramento nao passa.
    if (lote.Encerrado__c) {
      return recusa('Este lote já foi encerrado e não recebe mais lances.');
    }

    Decimal minimoAceito = proximoLance(lote, incrementoDe(config));
    if (valorLimpo < minimoAceito) {
      return recusa(
        lote.Maior_Lance__c == null
          ? 'O lance mínimo deste lote é ' + reais(minimoAceito) + '.'
          : 'Esse valor já foi superado. O maior lance agora é ' +
              reais(lote.Maior_Lance__c) +
              '; o próximo precisa ser de pelo menos ' +
              reais(minimoAceito) +
              '.'
      );
    }

    List<Leilao_Lance__c> anteriores = [
      SELECT Id, Nome__c, Email__c, Valor__c
      FROM Leilao_Lance__c
      WHERE Lote__c = :lote.Id AND Superado__c = FALSE
    ];
    for (Leilao_Lance__c anterior : anteriores) {
      anterior.Superado__c = true;
    }

    Leilao_Lance__c novo = new Leilao_Lance__c(
      Lote__c = lote.Id,
      Valor__c = valorLimpo,
      Nome__c = nomeLimpo,
      WhatsApp__c = telefone,
      Email__c = emailLimpo,
      Consentimento_LGPD__c = true,
      Data_Consentimento__c = System.now(),
      Versao_Termo__c = VERSAO_TERMO,
      Codigo__c = UUID.randomUUID().toString()
    );

    lote.Maior_Lance__c = valorLimpo;
    lote.Total_Lances__c = (lote.Total_Lances__c == null
        ? 0
        : lote.Total_Lances__c) + 1;
    lote.Lider__c = primeiroNome(nomeLimpo);

    Savepoint ponto = Database.setSavepoint();
    try {
      update anteriores;
      insert novo;
      update lote;
    } catch (DmlException e) {
      Database.rollback(ponto);
      return recusa(
        'Não conseguimos registrar seu lance agora. Tente de novo em instantes.'
      );
    }

    avisarSuperados(anteriores, lote, valorLimpo);

    return resposta(
      true,
      'Lance de ' + reais(valorLimpo) + ' registrado em "' + lote.Name + '".',
      novo.Codigo__c
    );
  }

  private static Decimal incrementoDe(MTDB_Configuracao__c config) {
    return config.Leilao_Incremento__c == null ||
      config.Leilao_Incremento__c <= 0
      ? INCREMENTO_PADRAO
      : config.Leilao_Incremento__c;
  }

  private static Decimal proximoLance(Leilao_Lote__c lote, Decimal incremento) {
    return lote.Maior_Lance__c == null
      ? lote.Lance_Minimo__c
      : lote.Maior_Lance__c + incremento;
  }

  private static List<String> codigosLimpos(List<String> codigos) {
    List<String> limpos = new List<String>();
    if (codigos != null) {
      for (String c : codigos) {
        if (
          String.isNotBlank(c) &&
          c.length() <= 36 &&
          limpos.size() < MAXIMO_DE_CODIGOS
        ) {
          limpos.add(c);
        }
      }
    }
    return limpos;
  }

  /**
   * Reforco por e-mail para quem foi superado. O aviso principal e o da
   * propria pagina; uma falha aqui nunca derruba o lance ja gravado.
   */
  private static void avisarSuperados(
    List<Leilao_Lance__c> superados,
    Leilao_Lote__c lote,
    Decimal novoValor
  ) {
    try {
      List<Messaging.SingleEmailMessage> mensagens = new List<Messaging.SingleEmailMessage>();
      for (Leilao_Lance__c s : superados) {
        if (String.isBlank(s.Email__c)) {
          continue;
        }
        Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
        m.setToAddresses(new List<String>{ s.Email__c });
        m.setSubject('Seu lance em "' + lote.Name + '" foi superado');
        m.setPlainTextBody(
          'Olá, ' +
            primeiroNome(s.Nome__c) +
            '!\n\nSeu lance de ' +
            reais(s.Valor__c) +
            ' no lote "' +
            lote.Name +
            '" foi superado. O maior lance agora é ' +
            reais(novoValor) +
            '.\n\nVolte à página do leilão para dar um novo lance.\n\n' +
            'Instituto Muay Thai do Bem'
        );
        m.setSaveAsActivity(false);
        mensagens.add(m);
      }
      if (!mensagens.isEmpty()) {
        Messaging.sendEmail(mensagens, false);
      }
    } catch (Exception e) {
      System.debug(LoggingLevel.WARN, 'Leilao: aviso por e-mail falhou: ' + e);
    }
  }

  private static String primeiroNome(String nomeCompleto) {
    String limpo = nomeCompleto == null ? '' : nomeCompleto.trim();
    String primeiro = limpo.contains(' ') ? limpo.substringBefore(' ') : limpo;
    return primeiro.length() > 40 ? primeiro.substring(0, 40) : primeiro;
  }

  /** Mesmo formato do ApoiadorService: (DD) 99999-9999. */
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

  private static String reais(Decimal valor) {
    Decimal arredondado = valor.setScale(2);
    String inteiro = String.valueOf(arredondado.longValue());
    String comPontos = '';
    while (inteiro.length() > 3) {
      comPontos = '.' + inteiro.right(3) + comPontos;
      inteiro = inteiro.left(inteiro.length() - 3);
    }
    comPontos = inteiro + comPontos;
    Integer centavos = ((arredondado - arredondado.longValue()) * 100)
      .intValue();
    return 'R$ ' +
      comPontos +
      (centavos == 0 ? '' : ',' + String.valueOf(centavos).leftPad(2, '0'));
  }

  private static Resposta recusa(String mensagem) {
    return resposta(false, mensagem, null);
  }

  private static Resposta resposta(
    Boolean sucesso,
    String mensagem,
    String codigo
  ) {
    Resposta r = new Resposta();
    r.sucesso = sucesso;
    r.mensagem = mensagem;
    r.codigo = codigo;
    return r;
  }
}
