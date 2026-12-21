/**
 * Tela "Matrícula de jovem" (MUA-103): cadastra o jovem, o responsável legal,
 * o vínculo entre os dois e a matrícula ativa numa única transação.
 *
 * Roda COM sharing e grava em USER_MODE: quem matricula precisa ter, pelo
 * permission set, acesso de escrita a Contact e Matricula__c. Sem o
 * consentimento LGPD do responsável a matrícula não sai (regra também
 * garantida pela validation rule Exige_consentimento_LGPD).
 */
public with sharing class MatriculaJovemController {
  public class MatriculaException extends Exception {
  }

  @TestVisible
  static final String RT_JOVEM = 'Beneficiario_Jovem';
  @TestVisible
  static final String RT_RESPONSAVEL = 'Responsavel_Legal';
  @TestVisible
  static final String TIPO_RELACAO = 'Responsável legal';

  public class Dados {
    @AuraEnabled
    public String jovemNome { get; set; }
    @AuraEnabled
    public String jovemSobrenome { get; set; }
    @AuraEnabled
    public Date nascimento { get; set; }
    @AuraEnabled
    public String jovemCpf { get; set; }
    @AuraEnabled
    public String nucleo { get; set; }
    @AuraEnabled
    public String escola { get; set; }
    @AuraEnabled
    public String situacaoEscolar { get; set; }
    @AuraEnabled
    public String turma { get; set; }
    @AuraEnabled
    public Date dataInicio { get; set; }
    @AuraEnabled
    public Id responsavelId { get; set; }
    @AuraEnabled
    public String responsavelNome { get; set; }
    @AuraEnabled
    public String responsavelSobrenome { get; set; }
    @AuraEnabled
    public String responsavelCpf { get; set; }
    @AuraEnabled
    public String responsavelTelefone { get; set; }
    @AuraEnabled
    public String responsavelEmail { get; set; }
    @AuraEnabled
    public String parentesco { get; set; }
    @AuraEnabled
    public Boolean consentimento { get; set; }
    @AuraEnabled
    public Boolean autorizacaoImagem { get; set; }
    @AuraEnabled
    public String versaoTermo { get; set; }
  }

  public class Resultado {
    @AuraEnabled
    public Id jovemId;
    @AuraEnabled
    public Id matriculaId;
    @AuraEnabled
    public String numeroMatricula;
  }

  public class Opcao {
    @AuraEnabled
    public String label;
    @AuraEnabled
    public String value;
    Opcao(String label, String value) {
      this.label = label;
      this.value = value;
    }
  }

  public class Opcoes {
    @AuraEnabled
    public List<Opcao> nucleos = new List<Opcao>();
    @AuraEnabled
    public List<Opcao> situacoesEscolares = new List<Opcao>();
    @AuraEnabled
    public List<Opcao> turmas = new List<Opcao>();
    @AuraEnabled
    public String versaoTermo = ApoiadorService.VERSAO_TERMO;
  }

  @AuraEnabled(cacheable=true)
  public static Opcoes opcoes() {
    Opcoes o = new Opcoes();
    for (
      Schema.PicklistEntry p : Contact.Nucleo__c.getDescribe()
        .getPicklistValues()
    ) {
      if (p.isActive())
        o.nucleos.add(new Opcao(p.getLabel(), p.getValue()));
    }
    for (
      Schema.PicklistEntry p : Contact.Situacao_Escolar__c.getDescribe()
        .getPicklistValues()
    ) {
      if (p.isActive())
        o.situacoesEscolares.add(new Opcao(p.getLabel(), p.getValue()));
    }
    for (
      Schema.PicklistEntry p : Matricula__c.Turma_Opcao__c.getDescribe()
        .getPicklistValues()
    ) {
      if (p.isActive())
        o.turmas.add(new Opcao(p.getLabel(), p.getValue()));
    }
    return o;
  }

  /** Busca um responsável já cadastrado pelo CPF, para não duplicar. */
  @AuraEnabled
  public static Contact buscarResponsavel(String cpf) {
    String limpo = normalizarCpf(cpf);
    if (limpo == null)
      return null;
    List<Contact> achados = [
      SELECT
        Id,
        FirstName,
        LastName,
        Phone,
        Email,
        CPF__c,
        Consentimento_LGPD__c
      FROM Contact
      WHERE CPF__c = :limpo
      WITH USER_MODE
      LIMIT 1
    ];
    return achados.isEmpty() ? null : achados[0];
  }

  @AuraEnabled
  public static Resultado matricular(Dados d) {
    try {
      return executar(d);
    } catch (MatriculaException e) {
      throw aura(e.getMessage());
    } catch (DmlException e) {
      throw aura(e.getDmlMessage(0));
    }
  }

  @TestVisible
  private static Resultado executar(Dados d) {
    validar(d);
    Savepoint sp = Database.setSavepoint();
    try {
      Datetime agora = System.now();
      String versao = String.isBlank(d.versaoTermo)
        ? ApoiadorService.VERSAO_TERMO
        : d.versaoTermo;

      Contact responsavel;
      if (d.responsavelId != null) {
        responsavel = new Contact(Id = d.responsavelId);
      } else {
        responsavel = new Contact(
          RecordTypeId = rt(RT_RESPONSAVEL),
          FirstName = d.responsavelNome,
          LastName = d.responsavelSobrenome,
          CPF__c = normalizarCpf(d.responsavelCpf),
          Phone = d.responsavelTelefone,
          Email = String.isBlank(d.responsavelEmail)
            ? null
            : d.responsavelEmail.trim()
        );
      }
      responsavel.Consentimento_LGPD__c = true;
      responsavel.Consentimento_Data__c = agora;
      responsavel.Consentimento_Versao_Termo__c = versao;
      responsavel.Consentimento_Origem__c = 'Presencial';
      Database.upsert(responsavel, AccessLevel.USER_MODE);

      // O NPSP cria a conta Household do responsável; o jovem entra nela.
      Id household = [
        SELECT AccountId
        FROM Contact
        WHERE Id = :responsavel.Id
        WITH SYSTEM_MODE
      ]
      .AccountId;

      Contact jovem = new Contact(
        RecordTypeId = rt(RT_JOVEM),
        FirstName = d.jovemNome,
        LastName = d.jovemSobrenome,
        Birthdate = d.nascimento,
        CPF__c = normalizarCpf(d.jovemCpf),
        Nucleo__c = d.nucleo,
        Escola__c = d.escola,
        Situacao_Escolar__c = d.situacaoEscolar,
        Status_Beneficiario__c = 'Ativo',
        Data_Ingresso__c = d.dataInicio,
        Responsavel_Legal__c = responsavel.Id,
        Consentimento_LGPD__c = true,
        Consentimento_Data__c = agora,
        Consentimento_Versao_Termo__c = versao,
        Consentimento_Origem__c = 'Presencial',
        Autorizacao_Imagem__c = d.autorizacaoImagem == true
      );
      Database.insert(jovem, AccessLevel.USER_MODE);
      // Mover o jovem para o Household do responsável é regra do modelo
      // NPSP, não decisão de quem matricula: feito em modo sistema.
      if (household != null) {
        Database.update(
          new Contact(Id = jovem.Id, AccountId = household),
          AccessLevel.SYSTEM_MODE
        );
      }

      vincular(jovem.Id, responsavel.Id, d.parentesco);

      Matricula__c m = new Matricula__c(
        Jovem__c = jovem.Id,
        Nucleo__c = d.nucleo,
        Turma_Opcao__c = d.turma,
        Data_Inicio__c = d.dataInicio,
        Status__c = 'Ativa'
      );
      Database.insert(m, AccessLevel.USER_MODE);

      Resultado r = new Resultado();
      r.jovemId = jovem.Id;
      r.matriculaId = m.Id;
      r.numeroMatricula = [
        SELECT Name
        FROM Matricula__c
        WHERE Id = :m.Id
        WITH SYSTEM_MODE
      ]
      .Name;
      return r;
    } catch (Exception e) {
      Database.rollback(sp);
      throw e;
    }
  }

  /** Vínculo formal do NPSP (npe4__Relationship__c); o pacote cria a recíproca. */
  private static void vincular(
    Id jovemId,
    Id responsavelId,
    String parentesco
  ) {
    SObjectType tipo = Schema.getGlobalDescribe().get('npe4__Relationship__c');
    if (tipo == null)
      return; // org sem NPSP: o lookup Responsavel_Legal__c basta
    SObject rel = tipo.newSObject();
    rel.put('npe4__Contact__c', jovemId);
    rel.put('npe4__RelatedContact__c', responsavelId);
    rel.put(
      'npe4__Type__c',
      String.isBlank(parentesco) ? TIPO_RELACAO : parentesco
    );
    rel.put('npe4__Status__c', 'Current');
    insert rel;
  }

  private static void validar(Dados d) {
    if (d == null)
      throw new MatriculaException('Não recebemos os dados da matrícula.');
    if (String.isBlank(d.jovemNome) || String.isBlank(d.jovemSobrenome)) {
      throw new MatriculaException('Informe nome e sobrenome do jovem.');
    }
    if (d.nascimento == null)
      throw new MatriculaException('Informe a data de nascimento do jovem.');
    if (d.nascimento > Date.today())
      throw new MatriculaException('A data de nascimento está no futuro.');
    if (String.isBlank(d.nucleo))
      throw new MatriculaException('Escolha o núcleo.');
    if (String.isBlank(d.turma))
      throw new MatriculaException('Escolha a turma na aba Matrícula.');
    if (d.dataInicio == null)
      throw new MatriculaException('Informe a data de início da matrícula.');
    if (d.responsavelId == null && String.isBlank(d.responsavelSobrenome)) {
      throw new MatriculaException(
        'Informe o responsável legal (ou busque um já cadastrado pelo CPF).'
      );
    }
    if (d.consentimento != true) {
      throw new MatriculaException(
        'A matrícula só pode ser ativada depois que o responsável legal aceitar o termo de consentimento LGPD.'
      );
    }
    if (String.isNotBlank(d.jovemCpf) && normalizarCpf(d.jovemCpf) == null) {
      throw new MatriculaException('CPF do jovem inválido: use 11 dígitos.');
    }
  }

  /** Guarda o CPF sempre no mesmo formato (000.000.000-00), base da deduplicação. */
  @TestVisible
  private static String normalizarCpf(String cpf) {
    if (String.isBlank(cpf))
      return null;
    String d = cpf.replaceAll('[^0-9]', '');
    if (d.length() != 11)
      return null;
    return d.substring(0, 3) +
      '.' +
      d.substring(3, 6) +
      '.' +
      d.substring(6, 9) +
      '-' +
      d.substring(9);
  }

  private static Id rt(String developerName) {
    Schema.RecordTypeInfo info = Contact.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get(developerName);
    if (info == null)
      throw new MatriculaException(
        'Record type ' + developerName + ' não existe nesta org.'
      );
    return info.getRecordTypeId();
  }

  private static AuraHandledException aura(String msg) {
    AuraHandledException e = new AuraHandledException(msg);
    e.setMessage(msg);
    return e;
  }
}