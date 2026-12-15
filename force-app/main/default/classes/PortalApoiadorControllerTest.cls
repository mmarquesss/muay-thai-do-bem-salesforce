@IsTest
private class PortalApoiadorControllerTest {
  static Id rtOpp(String n) {
    return Opportunity.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get(n)
      .getRecordTypeId();
  }

  static Contact apoiador() {
    Contact c = new Contact(
      RecordTypeId = Contact.SObjectType.getDescribe()
        .getRecordTypeInfosByDeveloperName()
        .get('Voluntario')
        .getRecordTypeId(),
      FirstName = 'Rita',
      LastName = 'Apoiadora',
      Email = 'rita.apoiadora@example.com',
      MobilePhone = '(11) 98888-0000',
      Nucleo__c = 'Butanta',
      Consentimento_LGPD__c = true,
      Consentimento_Data__c = System.now()
    );
    insert c;
    return [SELECT Id, AccountId FROM Contact WHERE Id = :c.Id];
  }

  @IsTest
  static void mostraSoOQueEDoProprioApoiador() {
    Contact eu = apoiador();
    Contact outro = new Contact(LastName = 'Outro Doador');
    insert outro;
    outro = [SELECT Id, AccountId FROM Contact WHERE Id = :outro.Id];
    Historia__c comunicado = new Historia__c(
      Titulo__c = 'Reunião de voluntários',
      Resumo__c = 'Sábado no núcleo.',
      Publico__c = 'Apoiadores',
      Publicado__c = true,
      Data_Publicacao__c = System.now()
    );
    Historia__c publica = new Historia__c(
      Titulo__c = 'Campeonato',
      Publicado__c = true,
      Data_Publicacao__c = System.now()
    );
    insert new List<Historia__c>{ comunicado, publica };
    Campaign canal = new Campaign(
      Name = 'Canal portal',
      Type = 'Leilao',
      IsActive = true
    );
    insert canal;
    insert new List<Opportunity>{
      new Opportunity(
        Name = 'Minha doação',
        AccountId = eu.AccountId,
        npsp__Primary_Contact__c = eu.Id,
        RecordTypeId = rtOpp('Doacao_Financeira'),
        CampaignId = canal.Id,
        StageName = 'Recebida',
        CloseDate = Date.today(),
        Data_Recebimento__c = Date.today(),
        Forma_Recebimento__c = 'Pix',
        Amount = 150
      ),
      new Opportunity(
        Name = 'Doação de outra pessoa',
        AccountId = outro.AccountId,
        npsp__Primary_Contact__c = outro.Id,
        RecordTypeId = rtOpp('Doacao_Financeira'),
        CampaignId = canal.Id,
        StageName = 'Recebida',
        CloseDate = Date.today(),
        Data_Recebimento__c = Date.today(),
        Forma_Recebimento__c = 'Pix',
        Amount = 999
      )
    };
    insert new List<Hora_Voluntariado__c>{
      new Hora_Voluntariado__c(
        Voluntario__c = eu.Id,
        Data__c = Date.today().addDays(-2),
        Horas__c = 3,
        Status__c = 'Aprovada'
      ),
      new Hora_Voluntariado__c(
        Voluntario__c = outro.Id,
        Data__c = Date.today().addDays(-2),
        Horas__c = 5,
        Status__c = 'Aprovada'
      )
    };

    PortalApoiadorController.contatoParaTeste = eu.Id;
    Test.startTest();
    PortalApoiadorController.MinhaArea m = PortalApoiadorController.carregar();
    Test.stopTest();

    Assert.areEqual('Rita', m.nome);
    Assert.isTrue(m.voluntario);
    Assert.isTrue(m.consentimento);
    Assert.areEqual(1, m.doacoes.size(), 'Só a doação do próprio contato.');
    Assert.areEqual(150, m.doacoes[0].valor);
    Assert.areEqual(150, m.doadoTotal);
    Assert.areEqual(150, m.doadoNoAno);
    Assert.areEqual(1, m.horas.size(), 'Só as horas do próprio contato.');
    Assert.areEqual(
      Date.today().addDays(-2).year() == Date.today().year() ? 3 : 0,
      m.horasNoAno
    );
    Assert.areEqual(
      1,
      m.comunicados.size(),
      'Só o comunicado para apoiadores.'
    );
    Assert.areEqual('Reunião de voluntários', m.comunicados[0].titulo);
  }

  @IsTest
  static void voluntarioRegistraHorasComoPendente() {
    Contact eu = apoiador();
    PortalApoiadorController.contatoParaTeste = eu.Id;

    Test.startTest();
    List<PortalApoiadorController.Hora> lista = PortalApoiadorController.registrarHoras(
      Date.today(),
      2.5,
      '  Aula no núcleo  '
    );
    Test.stopTest();

    Assert.areEqual(1, lista.size());
    Hora_Voluntariado__c h = [
      SELECT
        Voluntario__c,
        Horas__c,
        Status__c,
        Origem__c,
        Nucleo__c,
        Atividade__c
      FROM Hora_Voluntariado__c
    ];
    Assert.areEqual(eu.Id, h.Voluntario__c);
    Assert.areEqual(2.5, h.Horas__c);
    Assert.areEqual('Pendente', h.Status__c, 'Equipe aprova depois.');
    Assert.areEqual('Portal', h.Origem__c);
    Assert.areEqual('Butanta', h.Nucleo__c);
    Assert.areEqual('Aula no núcleo', h.Atividade__c);
  }

  @IsTest
  static void recusaHorasForaDaRegra() {
    Contact eu = apoiador();
    PortalApoiadorController.contatoParaTeste = eu.Id;
    List<String> erros = new List<String>();
    for (
      Object[] caso : new List<Object[]>{
        new List<Object>{ Date.today().addDays(1), 2 },
        new List<Object>{ Date.today().addDays(-120), 2 },
        new List<Object>{ Date.today(), 13 },
        new List<Object>{ Date.today(), 0 },
        new List<Object>{ null, 2 }
      }
    ) {
      try {
        PortalApoiadorController.registrarHoras(
          (Date) caso[0],
          (Decimal) caso[1],
          null
        );
      } catch (AuraHandledException e) {
        erros.add(e.getMessage());
      }
    }
    Assert.areEqual(5, erros.size(), 'Todos os casos devem ser recusados.');
    Assert.areEqual(0, [SELECT COUNT() FROM Hora_Voluntariado__c]);
  }

  @IsTest
  static void usuarioSemContatoNaoEntra() {
    try {
      PortalApoiadorController.carregar();
      Assert.fail('Usuário interno não tem contato: deveria recusar.');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
  }
}