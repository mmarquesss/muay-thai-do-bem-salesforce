@IsTest
private class LeilaoAdminTest {
  @IsTest
  static void limpaLancesEZeraLotes() {
    Leilao_Lote__c lote = new Leilao_Lote__c(
      Name = 'Bola autografada',
      Lance_Minimo__c = 500,
      Maior_Lance__c = 700,
      Total_Lances__c = 2,
      Lider__c = 'Ana',
      Encerrado__c = true
    );
    insert lote;
    insert new List<Leilao_Lance__c>{
      new Leilao_Lance__c(
        Lote__c = lote.Id,
        Valor__c = 600,
        Nome__c = 'Bia',
        WhatsApp__c = '11999990001',
        Superado__c = true
      ),
      new Leilao_Lance__c(
        Lote__c = lote.Id,
        Valor__c = 700,
        Nome__c = 'Ana',
        WhatsApp__c = '11999990002'
      )
    };

    Test.startTest();
    LeilaoAdmin.limparLances();
    Test.stopTest();

    Assert.areEqual(0, [SELECT COUNT() FROM Leilao_Lance__c], 'Não pode sobrar lance.');
    Leilao_Lote__c depois = [
      SELECT Maior_Lance__c, Total_Lances__c, Lider__c, Lance_Minimo__c, Encerrado__c
      FROM Leilao_Lote__c
      WHERE Id = :lote.Id
    ];
    Assert.isNull(depois.Maior_Lance__c);
    Assert.isNull(depois.Lider__c);
    Assert.isFalse(depois.Encerrado__c, 'Lote encerrado volta a aceitar lances.');
    Assert.areEqual(0, depois.Total_Lances__c);
    Assert.areEqual(500, depois.Lance_Minimo__c, 'O lance mínimo do lote não muda.');
  }

  @IsTest
  static void recusaQuemNaoPodeApagarLances() {
    User semAcesso = new User(
      ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' OR Name = 'Usuário padrão' LIMIT 1].Id,
      LastName = 'Sem Acesso Leilao',
      Alias = 'semleil',
      Email = 'sem.acesso.leilao@example.invalid',
      Username = 'sem.acesso.leilao.' + Datetime.now().getTime() + '@example.invalid',
      TimeZoneSidKey = 'America/Sao_Paulo',
      LocaleSidKey = 'pt_BR',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'pt_BR'
    );
    System.runAs(semAcesso) {
      try {
        LeilaoAdmin.limparLances();
        Assert.fail('Deveria recusar quem não tem permissão.');
      } catch (LeilaoAdmin.SemPermissaoException e) {
        Assert.isTrue(e.getMessage().contains('permissão'));
      }
    }
  }
}
