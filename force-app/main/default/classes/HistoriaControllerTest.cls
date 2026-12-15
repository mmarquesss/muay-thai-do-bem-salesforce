@IsTest
private class HistoriaControllerTest {
  static User adminInterno() {
    Profile p = [
      SELECT Id
      FROM Profile
      WHERE
        UserLicense.Name = 'Salesforce'
        AND PermissionsModifyAllData = FALSE
        AND UserType = 'Standard'
      ORDER BY CreatedDate
      LIMIT 1
    ];
    String s = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
    User u = new User(
      ProfileId = p.Id,
      LastName = 'Admin Interno',
      Alias = 'admint',
      Email = 'adm' + s + '@example.invalid',
      Username = 'adm' + s + '@mtdb.example.invalid',
      TimeZoneSidKey = 'America/Sao_Paulo',
      LocaleSidKey = 'pt_BR',
      LanguageLocaleKey = 'pt_BR',
      EmailEncodingKey = 'UTF-8'
    );
    insert u;
    insert new PermissionSetAssignment(
      AssigneeId = u.Id,
      PermissionSetId = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'MTDB_Admin_Interno'
      ]
      .Id
    );
    return u;
  }

  @IsTest
  static void publicaEApareceNoPortal() {
    System.runAs(adminInterno()) {
      Historia__c h = new Historia__c(
        Titulo__c = 'Graduação de novembro',
        Resumo__c = 'Doze jovens graduados.',
        Categoria__c = 'Graduacao'
      );
      insert h;
      Assert.areEqual(
        0,
        PortalApoioController.historias().size(),
        'Rascunho não aparece no portal.'
      );

      HistoriaController.publicar(h.Id, true);
      Assert.areEqual(1, PortalApoioController.historias().size());
      Assert.isTrue(HistoriaController.listar()[0].publicado);

      HistoriaController.publicar(h.Id, false);
      Assert.areEqual(0, PortalApoioController.historias().size());
    }
  }

  @IsTest
  static void jovemSemAutorizacaoNaoPublica() {
    System.runAs(adminInterno()) {
      Historia__c h = new Historia__c(
        Titulo__c = 'Treino',
        Mostra_Jovem__c = true
      );
      insert h;
      try {
        HistoriaController.publicar(h.Id, true);
        Assert.fail('Deveria barrar pela regra do ECA.');
      } catch (AuraHandledException e) {
        Assert.isTrue(
          e.getMessage().contains('autorização de imagem'),
          e.getMessage()
        );
      }
    }
  }

    @IsTest
    static void casoComPedidoDeDoacaoMostraPixEProgresso() {
        System.runAs(adminInterno()) {
            Historia__c h = new Historia__c(Titulo__c = 'Campeonato estadual', Pede_Doacao__c = true,
                Chamada_Doacao__c = 'Leve a equipe ao estadual', Meta_Doacao__c = 1000, Chave_Pix_Caso__c = 'caso@pix.test');
            insert h;
            HistoriaController.publicar(h.Id, true);
            Opportunity o = new Opportunity(Name = 'Doação caso', StageName = 'Recebida', CloseDate = Date.today(), Amount = 250,
                Data_Recebimento__c = Date.today(), Forma_Recebimento__c = 'Pix', Historia__c = h.Id,
                RecordTypeId = Opportunity.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Doacao_Financeira').getRecordTypeId());
            Campaign c = new Campaign(Name = 'Canal caso', IsActive = true);
            insert c;
            o.CampaignId = c.Id;
            insert o;
            PortalApoioController.HistoriaPublica x = PortalApoioController.historias()[0];
            Assert.isTrue(x.pedeDoacao);
            Assert.areEqual('caso@pix.test', x.chavePix);
            Assert.areEqual(250, x.arrecadado);
            Assert.isTrue(x.codigo.startsWith('HIS-'));
        }
    }

    @IsTest
    static void anexaImagemComLinkPublico() {
        System.runAs(adminInterno()) {
            Historia__c h = new Historia__c(Titulo__c = 'Com foto');
            insert h;
            ContentVersion cv = new ContentVersion(Title = 'treino', PathOnClient = 'treino.png', VersionData = Blob.valueOf('png'));
            insert cv;
            Id doc = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
            String url = HistoriaController.anexarImagem(h.Id, doc);
            Assert.isNotNull(url);
            Assert.areEqual(url, [SELECT Imagem_URL__c FROM Historia__c WHERE Id = :h.Id].Imagem_URL__c);

            ContentVersion pdf = new ContentVersion(Title = 'doc', PathOnClient = 'doc.pdf', VersionData = Blob.valueOf('pdf'));
            insert pdf;
            try {
                HistoriaController.anexarImagem(h.Id, [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :pdf.Id].ContentDocumentId);
                Assert.fail();
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('imagem'), e.getMessage());
            }
        }
    }
}