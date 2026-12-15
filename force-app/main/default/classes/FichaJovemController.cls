/**
 * Alimenta a "Ficha do Jovem" (LWC fichaJovem), compilada da tela aprovada no
 * Kyrios Design (cdf992d7-370e-4bb5-af16-661a279d69b3).
 *
 * ESCOPO — decisão do FDE em 30/10/2026
 *
 * A tela foi desenhada sobre um modelo de dados mais largo do que o que existe
 * nesta org. Em vez de inventar campo ou desenhar seção decorativa, a classe
 * entrega só o que tem lastro, e o que falta virou história no delivery:
 *
 *  - Path educacional por etapas (barra "Etapa 3 de 4", avançar etapa) → MUA-92
 *  - Presença no programa e histórico de frequência por aula ........ → MUA-90
 *  - Padrinho vinculado a um jovem (a org apadrinha por faixa e núcleo) → MUA-93
 *  - Renda, benefício social, moradia, escola/série/turno, empresa .... → MUA-94
 *
 * Duas regras herdadas do InicioImpactoController, pelo mesmo motivo:
 *
 * 1. Nada é inventado. Campo sem valor volta nulo e a tela desenha travessão.
 * 2. Cada bloco cai sozinho. Quem não tem FLS num campo perde aquele bloco e
 *    recebe o nome dele em `blocosOcultos` — não perde a ficha inteira, e
 *    sobretudo não vê um bloco vazio sem saber se é ausência de dado ou de
 *    permissão. O cabeçalho é a exceção: sem nome não há ficha.
 *
 * Definições de negócio:
 *  - "Conta como colocado" reusa InicioImpactoController.OCUPACAO_EMPREGADO.
 *    A ficha mostra o mesmo veredito que o painel conta no KPI.
 *  - O alerta de frequência usa InicioImpactoController.LIMIAR_FREQUENCIA.
 *  - O nível CBMT é a última graduação APROVADA. Exame em avaliação aparece
 *    como pendência, nunca como nível conquistado.
 */
public with sharing class FichaJovemController {
  /** Ordem das faixas, para medir avanço entre duas graduações. Espelha a
   *  picklist Graduacao_CBMT__c.Nivel__c; nível fora deste mapa não gera
   *  delta (preferimos travessão a um número errado). */
  private static final Map<String, Integer> ORDEM_NIVEL = new Map<String, Integer>{
    'Iniciante' => 1,
    'Intermediario' => 2,
    'Atleta' => 3,
    'Instrutor' => 4,
    'Professor' => 5
  };

  /** npe4__Type__c vem do pacote gerenciado do NPSP, só em inglês. Traduzir na
   *  exibição é remendo consciente: a correção de verdade é a picklist em
   *  português, que está na MUA-94. Valor desconhecido passa como veio — é
   *  melhor o usuário ler "Stepmother" do que a ficha mentir o parentesco. */
  private static final Map<String, String> PARENTESCO_PT = new Map<String, String>{
    'Father' => 'Pai',
    'Mother' => 'Mãe',
    'Parent' => 'Responsável',
    'Son' => 'Filho',
    'Daughter' => 'Filha',
    'Child' => 'Filho(a)',
    'Brother' => 'Irmão',
    'Sister' => 'Irmã',
    'Aunt' => 'Tia',
    'Uncle' => 'Tio',
    'Husband' => 'Marido',
    'Wife' => 'Esposa',
    'Partner' => 'Companheiro(a)',
    'Cousin' => 'Primo(a)',
    'Grandmother' => 'Avó',
    'Grandfather' => 'Avô',
    'Grandparent' => 'Avô/Avó',
    'Grandson' => 'Neto',
    'Granddaughter' => 'Neta',
    'Grandchild' => 'Neto(a)',
    'Family' => 'Familiar',
    'Friend' => 'Amigo(a)',
    'Coworker' => 'Colega de trabalho',
    'Employer' => 'Empregador',
    'Employee' => 'Empregado'
  };

  private static final Integer TETO_GRADUACOES = 50;
  private static final Integer TETO_RESPONSAVEIS = 50;

  // ------------------------------------------------------------------ DTOs

  public class Cabecalho {
    @AuraEnabled
    public Id jovemId;
    @AuraEnabled
    public String nome;
    @AuraEnabled
    public String iniciais;
    @AuraEnabled
    public Integer idade; // nulo = sem data de nascimento
    @AuraEnabled
    public Date dataIngresso;
    @AuraEnabled
    public String tempoNoPrograma; // nulo = sem data de ingresso
    @AuraEnabled
    public String nucleo;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public String tomStatus; // success | warning | error | neutral
  }

  public class ResumoNivel {
    @AuraEnabled
    public String nivel; // nulo = nenhuma graduação aprovada
    @AuraEnabled
    public Date dataExame;
    @AuraEnabled
    public Date dataCertificado;
    @AuraEnabled
    public Boolean certificadoEmitido;
    @AuraEnabled
    public String instrutor;
    @AuraEnabled
    public String delta; // '+1 nível' | nulo
    @AuraEnabled
    public String motivoSemDelta; // por que não há comparação
    @AuraEnabled
    public Boolean exameEmAvaliacao = false;
    @AuraEnabled
    public Date dataExameEmAvaliacao;
  }

  public class Graduacao {
    @AuraEnabled
    public Id registroId;
    @AuraEnabled
    public String nivel;
    @AuraEnabled
    public Date dataExame;
    @AuraEnabled
    public String resultado;
    @AuraEnabled
    public String tomResultado;
    @AuraEnabled
    public Boolean certificadoEmitido;
    @AuraEnabled
    public Date dataCertificado;
    @AuraEnabled
    public String instrutor;
    @AuraEnabled
    public String observacoes;
  }

  public class Responsavel {
    @AuraEnabled
    public Id contatoId;
    @AuraEnabled
    public String nome;
    @AuraEnabled
    public String parentesco;
    @AuraEnabled
    public String telefone;
    @AuraEnabled
    public String email;
    @AuraEnabled
    public Boolean atual = true;
  }

  public class Domicilio {
    @AuraEnabled
    public String nome; // nome do household no NPSP
    @AuraEnabled
    public String endereco;
    @AuraEnabled
    public Integer pessoasNaCasa;
  }

  public class Escolar {
    @AuraEnabled
    public String situacao;
    @AuraEnabled
    public String nivelEscolar;
    @AuraEnabled
    public String cursoSuperior;
    @AuraEnabled
    public Decimal frequencia; // frequência ESCOLAR, não a do programa
    @AuraEnabled
    public String tomFrequencia;
    @AuraEnabled
    public String alertaFrequencia;
  }

  public class Profissional {
    @AuraEnabled
    public String situacao;
    @AuraEnabled
    public String cargo;
    @AuraEnabled
    public Boolean contaComoColocado = false;
  }

  public class Ficha {
    @AuraEnabled
    public Cabecalho cabecalho;
    @AuraEnabled
    public ResumoNivel nivelCbmt;
    @AuraEnabled
    public List<Graduacao> graduacoes = new List<Graduacao>();
    @AuraEnabled
    public List<Responsavel> responsaveis = new List<Responsavel>();
    @AuraEnabled
    public Domicilio domicilio;
    @AuraEnabled
    public Escolar escolar;
    @AuraEnabled
    public Profissional profissional;
    /** Blocos que o usuário atual não pôde ver. A tela diz isso em voz alta:
     *  bloco vazio sem explicação faz o educador achar que o dado não existe. */
    @AuraEnabled
    public List<String> blocosOcultos = new List<String>();
  }

  // ------------------------------------------------------------- entrada

  @AuraEnabled(cacheable=true)
  public static Ficha carregar(Id jovemId) {
    if (jovemId == null) {
      throw new AuraHandledException('Informe o jovem para abrir a ficha.');
    }
    if (jovemId.getSobjectType() != Contact.SObjectType) {
      throw new AuraHandledException(
        'A Ficha do Jovem só abre sobre um registro de Contato.'
      );
    }

    Ficha f = new Ficha();

    // Sem cabeçalho não há ficha: aqui a falha sobe.
    f.cabecalho = montarCabecalho(jovemId);

    try {
      List<Graduacao_CBMT__c> gs = consultarGraduacoes(jovemId);
      f.nivelCbmt = resumoNivel(gs);
      f.graduacoes = historico(gs);
    } catch (Exception e) {
      f.blocosOcultos.add('Trilha CBMT');
    }

    try {
      f.responsaveis = consultarResponsaveis(jovemId);
    } catch (Exception e) {
      f.blocosOcultos.add('Responsáveis');
    }

    try {
      f.domicilio = consultarDomicilio(jovemId);
    } catch (Exception e) {
      f.blocosOcultos.add('Domicílio');
    }

    try {
      f.escolar = consultarEscolar(jovemId);
    } catch (Exception e) {
      f.blocosOcultos.add('Dados escolares');
    }

    try {
      f.profissional = consultarProfissional(jovemId);
    } catch (Exception e) {
      f.blocosOcultos.add('Dados profissionais');
    }

    return f;
  }

  // ---------------------------------------------------------- cabeçalho

  private static Cabecalho montarCabecalho(Id jovemId) {
    List<Contact> achados;
    try {
      achados = [
        SELECT
          Id,
          Name,
          Birthdate,
          Data_Ingresso__c,
          Nucleo__c,
          Status_Beneficiario__c
        FROM Contact
        WHERE Id = :jovemId
        WITH USER_MODE
        LIMIT 1
      ];
    } catch (Exception e) {
      throw new AuraHandledException(
        'Não foi possível ler os dados do jovem: ' + e.getMessage()
      );
    }
    if (achados.isEmpty()) {
      throw new AuraHandledException(
        'Jovem não encontrado, ou você não tem acesso a este registro.'
      );
    }

    Contact j = achados[0];
    Date hoje = Date.today();

    Cabecalho c = new Cabecalho();
    c.jovemId = j.Id;
    c.nome = j.Name;
    c.iniciais = iniciais(j.Name);
    c.idade = idadeEm(j.Birthdate, hoje);
    c.dataIngresso = j.Data_Ingresso__c;
    c.tempoNoPrograma = duracao(j.Data_Ingresso__c, hoje);
    c.nucleo = j.Nucleo__c;
    c.status = j.Status_Beneficiario__c;
    c.tomStatus = tomDoStatus(j.Status_Beneficiario__c);
    return c;
  }

  /** Idade em anos completos. daysBetween/365 erra em ano bissexto e perto do
   *  aniversário; aqui a conta é pelo calendário mesmo. */
  @TestVisible
  private static Integer idadeEm(Date nascimento, Date hoje) {
    if (nascimento == null || nascimento > hoje) {
      return null;
    }
    Integer anos = hoje.year() - nascimento.year();
    Boolean aindaNaoFezAniversario =
      hoje.month() < nascimento.month() ||
      (hoje.month() == nascimento.month() &&
      hoje.day() < nascimento.day());
    return aindaNaoFezAniversario ? anos - 1 : anos;
  }

  /** "2 anos e 8 meses", "8 meses", "menos de um mês". */
  @TestVisible
  private static String duracao(Date inicio, Date hoje) {
    if (inicio == null || inicio > hoje) {
      return null;
    }
    Integer meses = inicio.monthsBetween(hoje);
    if (hoje.day() < inicio.day()) {
      meses--; // mês ainda não fechou
    }
    if (meses <= 0) {
      return 'menos de um mês';
    }
    Integer anos = meses / 12;
    Integer resto = Math.mod(meses, 12);

    List<String> partes = new List<String>();
    if (anos > 0) {
      partes.add(anos + (anos == 1 ? ' ano' : ' anos'));
    }
    if (resto > 0) {
      partes.add(resto + (resto == 1 ? ' mês' : ' meses'));
    }
    return String.join(partes, ' e ');
  }

  @TestVisible
  private static String iniciais(String nome) {
    if (String.isBlank(nome)) {
      return null;
    }
    List<String> palavras = nome.trim().split('\\s+');
    String primeira = palavras[0].substring(0, 1);
    if (palavras.size() == 1) {
      return primeira.toUpperCase();
    }
    String ultima = palavras[palavras.size() - 1].substring(0, 1);
    return (primeira + ultima).toUpperCase();
  }

  private static String tomDoStatus(String status) {
    if (status == 'Ativo' || status == 'Egresso') {
      return 'success';
    }
    if (status == 'Afastado') {
      return 'warning';
    }
    if (status == 'Desligado') {
      return 'error';
    }
    return 'neutral';
  }

  // -------------------------------------------------------- trilha CBMT

  private static List<Graduacao_CBMT__c> consultarGraduacoes(Id jovemId) {
    Integer teto = TETO_GRADUACOES;
    return [
      SELECT
        Id,
        Nivel__c,
        Data_Exame__c,
        Data_Certificado__c,
        Certificado_Emitido__c,
        Resultado__c,
        Observacoes__c,
        Instrutor_Avaliador__r.Name
      FROM Graduacao_CBMT__c
      WHERE Contato__c = :jovemId
      WITH USER_MODE
      ORDER BY Data_Exame__c DESC NULLS LAST
      LIMIT :teto
    ];
  }

  @TestVisible
  private static ResumoNivel resumoNivel(List<Graduacao_CBMT__c> gs) {
    ResumoNivel r = new ResumoNivel();

    List<Graduacao_CBMT__c> aprovadas = new List<Graduacao_CBMT__c>();
    for (Graduacao_CBMT__c g : gs) {
      if (g.Resultado__c == 'Aprovado') {
        aprovadas.add(g);
      } else if (g.Resultado__c == 'Em avaliacao' && !r.exameEmAvaliacao) {
        r.exameEmAvaliacao = true;
        r.dataExameEmAvaliacao = g.Data_Exame__c;
      }
    }

    if (aprovadas.isEmpty()) {
      r.motivoSemDelta = gs.isEmpty()
        ? 'Nenhuma graduação registrada'
        : 'Nenhuma graduação aprovada ainda';
      return r;
    }

    Graduacao_CBMT__c atual = aprovadas[0];
    r.nivel = atual.Nivel__c;
    r.dataExame = atual.Data_Exame__c;
    r.dataCertificado = atual.Data_Certificado__c;
    r.certificadoEmitido = atual.Certificado_Emitido__c;
    r.instrutor = atual.Instrutor_Avaliador__r == null
      ? null
      : atual.Instrutor_Avaliador__r.Name;

    if (aprovadas.size() == 1) {
      r.motivoSemDelta = 'Primeira graduação';
      return r;
    }

    Integer ordemAtual = ORDEM_NIVEL.get(atual.Nivel__c);
    Integer ordemAnterior = ORDEM_NIVEL.get(aprovadas[1].Nivel__c);
    if (ordemAtual == null || ordemAnterior == null) {
      r.motivoSemDelta = 'Nível fora da trilha conhecida';
      return r;
    }

    Integer avanco = ordemAtual - ordemAnterior;
    if (avanco <= 0) {
      r.motivoSemDelta = 'Sem avanço desde a graduação anterior';
      return r;
    }
    r.delta = '+' + avanco + (avanco == 1 ? ' nível' : ' níveis');
    return r;
  }

  @TestVisible
  private static List<Graduacao> historico(List<Graduacao_CBMT__c> gs) {
    List<Graduacao> saida = new List<Graduacao>();
    for (Graduacao_CBMT__c g : gs) {
      Graduacao x = new Graduacao();
      x.registroId = g.Id;
      x.nivel = g.Nivel__c;
      x.dataExame = g.Data_Exame__c;
      x.resultado = g.Resultado__c;
      x.tomResultado = tomDoResultado(g.Resultado__c);
      x.certificadoEmitido = g.Certificado_Emitido__c;
      x.dataCertificado = g.Data_Certificado__c;
      x.instrutor = g.Instrutor_Avaliador__r == null
        ? null
        : g.Instrutor_Avaliador__r.Name;
      x.observacoes = g.Observacoes__c;
      saida.add(x);
    }
    return saida;
  }

  private static String tomDoResultado(String resultado) {
    if (resultado == 'Aprovado') {
      return 'success';
    }
    if (resultado == 'Reprovado') {
      return 'error';
    }
    if (resultado == 'Em avaliacao') {
      return 'warning';
    }
    return 'neutral';
  }

  // -------------------------------------------------------- responsáveis

  private static List<Responsavel> consultarResponsaveis(Id jovemId) {
    Integer teto = TETO_RESPONSAVEIS;
    List<npe4__Relationship__c> vinculos = [
      SELECT
        Id,
        npe4__Type__c,
        npe4__Status__c,
        npe4__RelatedContact__c,
        npe4__RelatedContact__r.Name,
        npe4__RelatedContact__r.Phone,
        npe4__RelatedContact__r.Email
      FROM npe4__Relationship__c
      WHERE npe4__Contact__c = :jovemId
      WITH USER_MODE
      ORDER BY npe4__Status__c ASC, npe4__Type__c ASC
      LIMIT :teto
    ];

    List<Responsavel> saida = new List<Responsavel>();
    for (npe4__Relationship__c v : vinculos) {
      if (v.npe4__RelatedContact__r == null) {
        continue; // vínculo órfão não vira linha vazia na tela
      }
      Responsavel r = new Responsavel();
      r.contatoId = v.npe4__RelatedContact__c;
      r.nome = v.npe4__RelatedContact__r.Name;
      r.parentesco = parentescoPt(v.npe4__Type__c);
      r.telefone = v.npe4__RelatedContact__r.Phone;
      r.email = v.npe4__RelatedContact__r.Email;
      r.atual = v.npe4__Status__c != 'Former';
      saida.add(r);
    }
    return saida;
  }

  @TestVisible
  private static String parentescoPt(String tipo) {
    if (String.isBlank(tipo)) {
      return null;
    }
    String pt = PARENTESCO_PT.get(tipo);
    return pt == null ? tipo : pt;
  }

  // ------------------------------------------------------------ domicílio

  private static Domicilio consultarDomicilio(Id jovemId) {
    List<Contact> achados = [
      SELECT
        Id,
        MailingStreet,
        MailingCity,
        MailingState,
        MailingPostalCode,
        Account.Name,
        Account.npe01__SYSTEM_AccountType__c,
        Account.npsp__Number_of_Household_Members__c
      FROM Contact
      WHERE Id = :jovemId
      WITH USER_MODE
      LIMIT 1
    ];
    if (achados.isEmpty()) {
      return null;
    }

    Contact j = achados[0];
    Domicilio d = new Domicilio();
    d.endereco = endereco(j);

    if (ehDomicilio(j.Account)) {
      d.nome = j.Account.Name;
      if (j.Account.npsp__Number_of_Household_Members__c != null) {
        d.pessoasNaCasa = Integer.valueOf(
          j.Account.npsp__Number_of_Household_Members__c
        );
      }
    }
    return d;
  }

  /** No NPSP a conta do contato é o domicílio. Mas um jovem pode acabar
   *  ligado a uma conta de empresa — e aí exibir o nome dela como "domicílio"
   *  seria mentira na cara do educador. Na dúvida, não mostra nada. */
  @TestVisible
  private static Boolean ehDomicilio(Account a) {
    return a != null &&
      a.npe01__SYSTEM_AccountType__c != null &&
      a.npe01__SYSTEM_AccountType__c.contains('Household');
  }

  @TestVisible
  private static String endereco(Contact j) {
    List<String> partes = new List<String>();
    if (String.isNotBlank(j.MailingStreet)) {
      partes.add(j.MailingStreet.replace('\n', ', '));
    }
    List<String> cidadeUf = new List<String>();
    if (String.isNotBlank(j.MailingCity)) {
      cidadeUf.add(j.MailingCity);
    }
    if (String.isNotBlank(j.MailingState)) {
      cidadeUf.add(j.MailingState);
    }
    if (!cidadeUf.isEmpty()) {
      partes.add(String.join(cidadeUf, ' - '));
    }
    if (String.isNotBlank(j.MailingPostalCode)) {
      partes.add('CEP ' + j.MailingPostalCode);
    }
    return partes.isEmpty() ? null : String.join(partes, ', ');
  }

  // -------------------------------------------------------------- escola

  private static Escolar consultarEscolar(Id jovemId) {
    List<Contact> achados = [
      SELECT
        Id,
        Situacao_Escolar__c,
        Nivel_Escolar__c,
        Curso_Superior__c,
        Frequencia_Escolar__c
      FROM Contact
      WHERE Id = :jovemId
      WITH USER_MODE
      LIMIT 1
    ];
    if (achados.isEmpty()) {
      return null;
    }

    Contact j = achados[0];
    Escolar e = new Escolar();
    e.situacao = j.Situacao_Escolar__c;
    e.nivelEscolar = j.Nivel_Escolar__c;
    e.cursoSuperior = j.Curso_Superior__c;
    e.frequencia = j.Frequencia_Escolar__c;

    if (j.Frequencia_Escolar__c != null) {
      Decimal limiar = InicioImpactoController.LIMIAR_FREQUENCIA;
      if (j.Frequencia_Escolar__c >= limiar) {
        e.tomFrequencia = 'success';
      } else if (j.Frequencia_Escolar__c >= limiar - 15) {
        e.tomFrequencia = 'warning';
        e.alertaFrequencia =
          'Abaixo do limiar de ' +
          limiar.format() +
          '% de frequência escolar';
      } else {
        e.tomFrequencia = 'error';
        e.alertaFrequencia =
          'Frequência escolar crítica — o flow de baixa frequência abre caso a partir de ' +
          limiar.format() +
          '%';
      }
    }
    return e;
  }

  // -------------------------------------------------------- profissional

  private static Profissional consultarProfissional(Id jovemId) {
    List<Contact> achados = [
      SELECT Id, Situacao_Profissional__c, Title
      FROM Contact
      WHERE Id = :jovemId
      WITH USER_MODE
      LIMIT 1
    ];
    if (achados.isEmpty()) {
      return null;
    }

    Contact j = achados[0];
    Profissional p = new Profissional();
    p.situacao = j.Situacao_Profissional__c;
    p.cargo = j.Title;
    // Mesma definição que o painel usa no KPI de colocação de egressos.
    p.contaComoColocado =
      j.Situacao_Profissional__c != null &&
      InicioImpactoController.OCUPACAO_EMPREGADO.contains(
        j.Situacao_Profissional__c
      );
    return p;
  }
}