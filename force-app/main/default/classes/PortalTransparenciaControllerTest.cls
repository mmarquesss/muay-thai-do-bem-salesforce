@IsTest
private class PortalTransparenciaControllerTest {
  @IsTest
  static void soNumerosAgregadosComAsRegrasDeCaixa() {
    Id rtJovem = Contact.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get('Beneficiario_Jovem')
      .getRecordTypeId();
    Contact jovem = new Contact(
      RecordTypeId = rtJovem,
      LastName = 'Transparencia',
      Nucleo__c = 'Butanta',
      Status_Beneficiario__c = 'Ativo',
      Consentimento_LGPD__c = true,
      Birthdate = Date.today().addYears(-14)
    );
    Contact voluntario = new Contact(LastName = 'Voluntario Transp');
    insert new List<Contact>{ jovem, voluntario };
    Matricula__c m = new Matricula__c(
      Jovem__c = jovem.Id,
      Nucleo__c = 'Butanta',
      Turma__c = 'T1',
      Data_Inicio__c = Date.today().addMonths(-1),
      Status__c = 'Ativa'
    );
    insert m;
    insert new List<RegistroFrequencia__c>{
      new RegistroFrequencia__c(
        Matricula__c = m.Id,
        Data_Aula__c = Date.today().addDays(-3),
        Presente__c = true,
        Turma__c = 'T1'
      ),
      new RegistroFrequencia__c(
        Matricula__c = m.Id,
        Data_Aula__c = Date.today().addDays(-1),
        Presente__c = true,
        Turma__c = 'T1'
      )
    };
    Account a = new Account(Name = 'Doador Transp');
    insert a;
    Map<String, Schema.RecordTypeInfo> rts = Opportunity.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName();
    Campaign canal = new Campaign(
      Name = 'Canal portal',
      Type = 'Leilao',
      IsActive = true
    );
    insert canal;
    insert new List<Opportunity>{
      new Opportunity(
        Name = 'Caixa',
        AccountId = a.Id,
        RecordTypeId = rts.get('Doacao_Financeira').getRecordTypeId(),
        CampaignId = canal.Id,
        StageName = 'Recebida',
        CloseDate = Date.today(),
        Data_Recebimento__c = Date.today(),
        Forma_Recebimento__c = 'Pix',
        Amount = 400
      ),
      new Opportunity(
        Name = 'Promessa',
        AccountId = a.Id,
        RecordTypeId = rts.get('Doacao_Financeira').getRecordTypeId(),
        CampaignId = canal.Id,
        StageName = 'Prometida',
        CloseDate = Date.today().addDays(5),
        Amount = 5000
      ),
      new Opportunity(
        Name = 'Kit',
        AccountId = a.Id,
        RecordTypeId = rts.get('Doacao_Material').getRecordTypeId(),
        CampaignId = canal.Id,
        StageName = 'Recebida',
        CloseDate = Date.today(),
        Data_Recebimento__c = Date.today(),
        Forma_Recebimento__c = 'Especie ou material',
        Valor_Estimado_Especie__c = 120
      )
    };
    insert new List<Hora_Voluntariado__c>{
      new Hora_Voluntariado__c(
        Voluntario__c = voluntario.Id,
        Data__c = Date.today().addDays(-1),
        Horas__c = 4,
        Status__c = 'Aprovada'
      ),
      new Hora_Voluntariado__c(
        Voluntario__c = voluntario.Id,
        Data__c = Date.today().addDays(-1),
        Horas__c = 6,
        Status__c = 'Pendente'
      )
    };

    Test.startTest();
    PainelDados.Painel p = PortalTransparenciaController.carregar();
    Test.stopTest();

    Map<String, PainelDados.Kpi> k = new Map<String, PainelDados.Kpi>();
    for (PainelDados.Kpi x : p.kpis)
      k.put(x.chave, x);
    Assert.areEqual(1, k.get('jovens').valor);
    Assert.areEqual(100.0, k.get('frequencia').valor);
    Assert.areEqual(400, k.get('recebidoAno').valor, 'Promessa não é caixa.');
    Assert.areEqual(120, k.get('especie').valor, 'Espécie fica à parte.');
    Assert.areEqual(4, k.get('horas').valor, 'Só horas aprovadas.');
    Assert.areEqual(12, p.graficos[0].barras.size(), 'Um ponto por mês.');
    Assert.isTrue(p.listas.isEmpty(), 'Transparência não lista registros.');
  }
}