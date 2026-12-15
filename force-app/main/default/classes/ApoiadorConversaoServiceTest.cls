@IsTest
private class ApoiadorConversaoServiceTest {
  private static Id filaDeCaptacao() {
    return [
      SELECT Id
      FROM Group
      WHERE Type = 'Queue' AND DeveloperName = 'Captacao'
      LIMIT 1
    ]
    .Id;
  }

  private static Id recordTypeDe(String developerName) {
    return Opportunity.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get(developerName)
      .getRecordTypeId();
  }

  private static Lead leadDeApoiador(String nome, String empresa) {
    return leadDeApoiador(nome, empresa, 'Pessoa_Fisica');
  }

  private static Lead leadDeApoiador(
    String nome,
    String empresa,
    String tipoDeApoiador
  ) {
    Boolean ehEmpresa = tipoDeApoiador == 'Empresa';
    Lead apoiador = new Lead(
      FirstName = nome,
      LastName = 'Apoiador',
      Company = empresa,
      MobilePhone = '(21) 98888-1111',
      Status = 'Novo',
      LeadSource = 'Portal',
      OwnerId = filaDeCaptacao(),
      Consentimento_LGPD__c = true,
      Data_Consentimento__c = System.now(),
      Formas_de_Apoio__c = ehEmpresa ? 'Parceria_Incentivo' : 'Doacao_Mensal',
      Segmento__c = ehEmpresa ? 'Empresa' : 'PF_Recorrente',
      Tipo_de_Apoiador__c = tipoDeApoiador,
      Canal_Preferido__c = 'WhatsApp'
    );
    Database.DMLOptions semAtribuicao = new Database.DMLOptions();
    semAtribuicao.assignmentRuleHeader.useDefaultRule = false;
    apoiador.setOptions(semAtribuicao);
    insert apoiador;
    return apoiador;
  }

  @IsTest
  static void conversaoGeraContaContatoEOportunidadeNoCombinado() {
    Lead apoiador = leadDeApoiador('Marcia', 'Marcia Apoiador');

    Test.startTest();
    ApoiadorConversaoService.converter(new List<Id>{ apoiador.Id });
    Test.stopTest();

    Lead convertido = [
      SELECT
        IsConverted,
        Status,
        ConvertedAccountId,
        ConvertedContactId,
        ConvertedOpportunityId
      FROM Lead
      WHERE Id = :apoiador.Id
    ];
    Assert.isTrue(
      convertido.IsConverted,
      'O lead deveria ter sido convertido.'
    );
    Assert.isTrue(
      [
        SELECT IsConverted
        FROM LeadStatus
        WHERE ApiName = :convertido.Status
        LIMIT 1
      ]
      .IsConverted,
      'O lead deveria terminar num status marcado como convertido na org.'
    );
    Assert.isNotNull(convertido.ConvertedAccountId, 'Faltou a conta.');
    Assert.isNotNull(convertido.ConvertedContactId, 'Faltou o contato.');
    Assert.isNotNull(
      convertido.ConvertedOpportunityId,
      'Faltou a oportunidade.'
    );

    Opportunity gerada = [
      SELECT
        Name,
        StageName,
        CloseDate,
        Amount,
        OwnerId,
        AccountId,
        RecordTypeId
      FROM Opportunity
      WHERE Id = :convertido.ConvertedOpportunityId
    ];
    Assert.areEqual('Marcia Apoiador - Apoio', gerada.Name);
    Assert.areEqual('Conversa iniciada', gerada.StageName);
    Assert.areEqual(
      recordTypeDe('Apoio_Individual'),
      gerada.RecordTypeId,
      'Pessoa fisica entra no funil individual, que nao tem etapa de contrato.'
    );
    Assert.areEqual(
      Date.today().addDays(30),
      gerada.CloseDate,
      'O fechamento e em 30 dias.'
    );
    Assert.isNull(gerada.Amount, 'A oportunidade nasce sem valor.');
    Assert.areEqual(
      UserInfo.getUserId(),
      gerada.OwnerId,
      'Quem engajou assume o relacionamento.'
    );
    Assert.areEqual(convertido.ConvertedAccountId, gerada.AccountId);
  }

  @IsTest
  static void apoiadorEmpresaCaiNoFunilDeParceria() {
    Lead patrocinador = leadDeApoiador(
      'Vale',
      'Construtora Vale Norte',
      'Empresa'
    );

    Test.startTest();
    ApoiadorConversaoService.converter(new List<Id>{ patrocinador.Id });
    Test.stopTest();

    Lead convertido = [
      SELECT ConvertedOpportunityId
      FROM Lead
      WHERE Id = :patrocinador.Id
    ];
    Opportunity gerada = [
      SELECT StageName, RecordTypeId
      FROM Opportunity
      WHERE Id = :convertido.ConvertedOpportunityId
    ];
    Assert.areEqual(
      recordTypeDe('Parceria_Empresarial'),
      gerada.RecordTypeId,
      'Empresa precisa do funil que tem documentacao e contrato.'
    );
    Assert.areEqual(
      'Conversa iniciada',
      gerada.StageName,
      'Os dois funis comecam na mesma etapa; o que muda e o meio do caminho.'
    );
  }

  @IsTest
  static void tipoDeApoiadorEmBrancoCaiNoFunilMaisCurto() {
    Id escolhido = ApoiadorConversaoService.recordTypeDoFunil(null);

    Assert.areEqual(
      recordTypeDe('Apoio_Individual'),
      escolhido,
      'Sem classificacao, o apoio nao deve ficar preso esperando contrato.'
    );
  }

  @IsTest
  static void leadJaConvertidoNaoEConvertidoDeNovo() {
    Lead apoiador = leadDeApoiador('Tadeu', 'Tadeu Apoiador');
    ApoiadorConversaoService.converter(new List<Id>{ apoiador.Id });
    Integer oportunidadesDepoisDaPrimeira = [SELECT COUNT() FROM Opportunity];

    Test.startTest();
    List<Database.LeadConvertResult> segundaTentativa = ApoiadorConversaoService.converterEAjustar(
      new Set<Id>{ apoiador.Id }
    );
    Test.stopTest();

    Assert.isTrue(
      segundaTentativa.isEmpty(),
      'Lead convertido deveria ser ignorado.'
    );
    Assert.areEqual(
      oportunidadesDepoisDaPrimeira,
      [SELECT COUNT() FROM Opportunity],
      'Nenhuma oportunidade duplicada deveria aparecer.'
    );
  }

  @IsTest
  static void converteVariosApoiadoresDeUmaVez() {
    List<Id> ids = new List<Id>{
      leadDeApoiador('Ana', 'Ana Apoiador').Id,
      leadDeApoiador('Bruno', 'Bruno Apoiador').Id,
      leadDeApoiador('Carla', 'Carla Apoiador').Id
    };

    Test.startTest();
    ApoiadorConversaoService.converter(ids);
    Test.stopTest();

    Assert.areEqual(
      3,
      [SELECT COUNT() FROM Lead WHERE Id IN :ids AND IsConverted = TRUE]
    );
    Assert.areEqual(
      3,
      [
        SELECT COUNT()
        FROM Opportunity
        WHERE
          StageName = 'Conversa iniciada'
          AND CloseDate = :Date.today().addDays(30)
      ]
    );
  }

  @IsTest
  static void listaVaziaOuNulaNaoQuebraOFluxo() {
    Test.startTest();
    ApoiadorConversaoService.converter(new List<Id>());
    ApoiadorConversaoService.converter(null);
    Test.stopTest();

    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Opportunity],
      'Nada deveria ter sido criado.'
    );
  }

  @IsTest
  static void mudarOStatusParaEngajadoDisparaAConversaoPeloFluxo() {
    Lead apoiador = leadDeApoiador('Silvana', 'Silvana Apoiador');

    Test.startTest();
    update new Lead(Id = apoiador.Id, Status = 'Engajado');
    Test.stopTest();

    Lead convertido = [
      SELECT IsConverted, ConvertedOpportunityId
      FROM Lead
      WHERE Id = :apoiador.Id
    ];
    Assert.isTrue(
      convertido.IsConverted,
      'O fluxo deveria ter convertido o lead.'
    );
    Opportunity gerada = [
      SELECT StageName, CloseDate
      FROM Opportunity
      WHERE Id = :convertido.ConvertedOpportunityId
    ];
    Assert.areEqual('Conversa iniciada', gerada.StageName);
    Assert.areEqual(Date.today().addDays(30), gerada.CloseDate);
  }

  @IsTest
  static void consentimentoChegaIntegroAoContato() {
    Lead apoiador = leadDeApoiador('Regina', 'Regina Apoiador');
    apoiador.Consentimento_Versao_Termo__c = 'v-teste';
    update apoiador;

    Test.startTest();
    ApoiadorConversaoService.converter(new List<Id>{ apoiador.Id });
    Test.stopTest();

    Lead convertido = [SELECT ConvertedContactId FROM Lead WHERE Id = :apoiador.Id];
    Contact c = [
      SELECT Consentimento_LGPD__c, Consentimento_Data__c, Consentimento_Versao_Termo__c, Consentimento_Origem__c
      FROM Contact WHERE Id = :convertido.ConvertedContactId
    ];
    Assert.isTrue(c.Consentimento_LGPD__c, 'O aceite LGPD deveria seguir para o contato.');
    Assert.isNotNull(c.Consentimento_Data__c);
    Assert.areEqual('v-teste', c.Consentimento_Versao_Termo__c);
    Assert.areEqual('Formulario do site', c.Consentimento_Origem__c);
  }
}