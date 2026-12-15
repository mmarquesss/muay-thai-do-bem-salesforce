/**
 * Área logada do portal ("Minha área") para voluntários e doadores.
 *
 * Quem entra é um usuário externo (Experience Cloud) ligado a um Contact. O
 * usuário externo não enxerga Opportunity nem Recurring Donation pelo sharing
 * (licença de comunidade), por isso as consultas rodam em SYSTEM_MODE, mas
 * SEMPRE filtradas pelo contato do próprio usuário logado, resolvido aqui no
 * servidor: nenhum id vindo da tela é usado para decidir de quem é o dado.
 */
public with sharing class PortalApoiadorController {
  @TestVisible
  static Id contatoParaTeste;

  public class Doacao {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public Date data;
    @AuraEnabled
    public Decimal valor;
    @AuraEnabled
    public String situacao;
    @AuraEnabled
    public String forma;
    @AuraEnabled
    public String destino;
  }

  public class Recorrente {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public Decimal valor;
    @AuraEnabled
    public String periodicidade;
    @AuraEnabled
    public String situacao;
    @AuraEnabled
    public Date proximaParcela;
    @AuraEnabled
    public Boolean ativa = false;
  }

  public class Hora {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public Date data;
    @AuraEnabled
    public Decimal horas;
    @AuraEnabled
    public String atividade;
    @AuraEnabled
    public String situacao;
  }

  public class Comunicado {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String titulo;
    @AuraEnabled
    public String resumo;
    @AuraEnabled
    public String conteudo;
    @AuraEnabled
    public String imagemUrl;
    @AuraEnabled
    public String textoAlternativo;
    @AuraEnabled
    public Date data;
  }

  public class MinhaArea {
    @AuraEnabled
    public String nome;
    @AuraEnabled
    public String email;
    @AuraEnabled
    public String celular;
    @AuraEnabled
    public String nucleo;
    @AuraEnabled
    public Boolean voluntario = false;
    @AuraEnabled
    public Boolean consentimento = false;
    @AuraEnabled
    public Datetime consentimentoData;
    @AuraEnabled
    public Decimal doadoNoAno = 0;
    @AuraEnabled
    public Decimal doadoTotal = 0;
    @AuraEnabled
    public Decimal horasNoAno = 0;
    @AuraEnabled
    public Decimal horasPendentes = 0;
    @AuraEnabled
    public List<Doacao> doacoes = new List<Doacao>();
    @AuraEnabled
    public List<Recorrente> recorrentes = new List<Recorrente>();
    @AuraEnabled
    public List<Hora> horas = new List<Hora>();
    @AuraEnabled
    public List<Comunicado> comunicados = new List<Comunicado>();
  }

  /** Contato do usuário logado; erro amigável para quem não tem login de apoiador. */
  @TestVisible
  static Id meuContato() {
    if (Test.isRunningTest() && contatoParaTeste != null)
      return contatoParaTeste;
    List<User> u = [
      SELECT ContactId
      FROM User
      WHERE Id = :UserInfo.getUserId()
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (u.isEmpty() || u[0].ContactId == null) {
      throw new AuraHandledException(
        'Esta área é para voluntários e doadores com login no portal.'
      );
    }
    return u[0].ContactId;
  }

  @AuraEnabled
  public static MinhaArea carregar() {
    Id contato = meuContato();
    MinhaArea m = new MinhaArea();

    Contact c = [
      SELECT
        FirstName,
        Name,
        Email,
        MobilePhone,
        Nucleo__c,
        RecordType.DeveloperName,
        Consentimento_LGPD__c,
        Consentimento_Data__c
      FROM Contact
      WHERE Id = :contato
      WITH SYSTEM_MODE
    ];
    m.nome = String.isNotBlank(c.FirstName) ? c.FirstName : c.Name;
    m.email = c.Email;
    m.celular = c.MobilePhone;
    m.nucleo = PainelDados.rotuloPicklist(Contact.Nucleo__c, c.Nucleo__c);
    m.consentimento = c.Consentimento_LGPD__c == true;
    m.consentimentoData = c.Consentimento_Data__c;

    // Doações: o que o Instituto registrou em nome do contato (NPSP: contato principal)
    Integer ano = Date.today().year();
    for (Opportunity o : [
      SELECT
        Id,
        Amount,
        StageName,
        CloseDate,
        Data_Recebimento__c,
        Forma_Recebimento__c,
        Campaign.Name,
        Historia__r.Titulo__c,
        RecordType.DeveloperName
      FROM Opportunity
      WHERE
        npsp__Primary_Contact__c = :contato
        AND RecordType.DeveloperName = 'Doacao_Financeira'
        AND StageName != 'Nao concretizada'
      WITH SYSTEM_MODE
      ORDER BY CloseDate DESC
      LIMIT 200
    ]) {
      Doacao d = new Doacao();
      d.id = o.Id;
      d.data = o.Data_Recebimento__c != null
        ? o.Data_Recebimento__c
        : o.CloseDate;
      d.valor = o.Amount;
      d.situacao = PainelDados.rotuloPicklist(
        Opportunity.StageName,
        o.StageName
      );
      d.forma = PainelDados.rotuloPicklist(
        Opportunity.Forma_Recebimento__c,
        o.Forma_Recebimento__c
      );
      d.destino = o.Historia__r != null
        ? o.Historia__r.Titulo__c
        : (o.Campaign != null ? o.Campaign.Name : 'Instituto (uso geral)');
      if (o.StageName == 'Recebida') {
        Decimal v = PainelDados.dec(o.Amount);
        m.doadoTotal += v;
        if (d.data != null && d.data.year() == ano)
          m.doadoNoAno += v;
      }
      if (m.doacoes.size() < 50)
        m.doacoes.add(d);
    }

    // Apadrinhamento / doação mensal (NPSP Recurring Donation)
    for (npe03__Recurring_Donation__c r : [
      SELECT
        Id,
        npe03__Amount__c,
        npe03__Installment_Period__c,
        npsp__Status__c,
        npe03__Next_Payment_Date__c
      FROM npe03__Recurring_Donation__c
      WHERE npe03__Contact__c = :contato
      WITH SYSTEM_MODE
      ORDER BY CreatedDate DESC
      LIMIT 20
    ]) {
      Recorrente x = new Recorrente();
      x.id = r.Id;
      x.valor = r.npe03__Amount__c;
      x.periodicidade = PainelDados.rotuloPicklist(
        npe03__Recurring_Donation__c.npe03__Installment_Period__c,
        r.npe03__Installment_Period__c
      );
      x.situacao = PainelDados.rotuloPicklist(
        npe03__Recurring_Donation__c.npsp__Status__c,
        r.npsp__Status__c
      );
      x.proximaParcela = r.npe03__Next_Payment_Date__c;
      x.ativa = r.npsp__Status__c == 'Active';
      m.recorrentes.add(x);
    }

    // Voluntariado
    m.horas = horasDe(contato);
    for (Hora h : m.horas) {
      if (h.situacao == 'Aprovada' && h.data != null && h.data.year() == ano)
        m.horasNoAno += PainelDados.dec(h.horas);
      if (h.situacao == 'Pendente')
        m.horasPendentes += PainelDados.dec(h.horas);
    }
    m.voluntario =
      c.RecordType?.DeveloperName == 'Voluntario' || !m.horas.isEmpty();

    // Comunicados da equipe: histórias publicadas só para apoiadores
    for (Historia__c h : [
      SELECT
        Id,
        Titulo__c,
        Resumo__c,
        Conteudo__c,
        Imagem_URL__c,
        Texto_Alternativo__c,
        Data_Publicacao__c
      FROM Historia__c
      WHERE Publicado__c = TRUE AND Publico__c = 'Apoiadores'
      WITH SYSTEM_MODE
      ORDER BY Data_Publicacao__c DESC
      LIMIT 20
    ]) {
      Comunicado x = new Comunicado();
      x.id = h.Id;
      x.titulo = h.Titulo__c;
      x.resumo = h.Resumo__c;
      x.conteudo = h.Conteudo__c;
      x.imagemUrl = h.Imagem_URL__c;
      x.textoAlternativo = h.Texto_Alternativo__c;
      x.data = h.Data_Publicacao__c == null
        ? null
        : h.Data_Publicacao__c.date();
      m.comunicados.add(x);
    }
    return m;
  }

  static List<Hora> horasDe(Id contato) {
    List<Hora> lista = new List<Hora>();
    for (Hora_Voluntariado__c h : [
      SELECT Id, Name, Data__c, Horas__c, Atividade__c, Status__c
      FROM Hora_Voluntariado__c
      WHERE Voluntario__c = :contato
      WITH SYSTEM_MODE
      ORDER BY Data__c DESC
      LIMIT 100
    ]) {
      Hora x = new Hora();
      x.id = h.Id;
      x.codigo = h.Name;
      x.data = h.Data__c;
      x.horas = h.Horas__c;
      x.atividade = h.Atividade__c;
      x.situacao = h.Status__c;
      lista.add(x);
    }
    return lista;
  }

  /**
   * O voluntário registra as horas de um dia; entram como Pendente e só contam
   * depois que a equipe aprova no CRM.
   */
  @AuraEnabled
  public static List<Hora> registrarHoras(
    Date data,
    Decimal horas,
    String atividade
  ) {
    Id contato = meuContato();
    if (data == null || horas == null) {
      throw new AuraHandledException('Informe a data e as horas.');
    }
    if (data > Date.today()) {
      throw new AuraHandledException('A data não pode ser no futuro.');
    }
    if (data < Date.today().addDays(-90)) {
      throw new AuraHandledException(
        'Registros com mais de 90 dias são lançados pela equipe. Fale com a coordenação.'
      );
    }
    if (horas <= 0 || horas > 12) {
      throw new AuraHandledException(
        'Informe entre 0,5 e 12 horas por dia de atividade.'
      );
    }
    Contact c = [
      SELECT Nucleo__c
      FROM Contact
      WHERE Id = :contato
      WITH SYSTEM_MODE
    ];
    Hora_Voluntariado__c h = new Hora_Voluntariado__c(
      Voluntario__c = contato,
      Data__c = data,
      Horas__c = horas.setScale(1),
      Atividade__c = String.isBlank(atividade)
        ? null
        : atividade.trim().abbreviate(255),
      Status__c = 'Pendente',
      Origem__c = 'Portal',
      Nucleo__c = c.Nucleo__c
    );
    Database.insert(h, AccessLevel.SYSTEM_MODE);
    return horasDe(contato);
  }
}