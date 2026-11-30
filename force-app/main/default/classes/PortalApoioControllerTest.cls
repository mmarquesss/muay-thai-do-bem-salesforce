@IsTest
private class PortalApoioControllerTest {
  @IsTest
  static void gravaLeadComConsentimento() {
    PortalApoioController.Resposta r = PortalApoioController.registrar(
      'Joana Teste Pacheco',
      '(21) 98888-7777',
      'joana@example.invalid',
      null,
      new List<String>{ 'Doacao_Mensal' },
      true,
      null
    );
    Assert.isTrue(r.sucesso);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Lead WHERE Email = 'joana@example.invalid']
    );
  }

  @IsTest
  static void semConsentimentoRecusaComMensagem() {
    try {
      PortalApoioController.registrar(
        'Joana Teste Pacheco',
        '(21) 98888-7777',
        null,
        null,
        new List<String>{ 'Voluntariado' },
        false,
        null
      );
      Assert.fail('Deveria recusar sem consentimento.');
    } catch (AuraHandledException e) {
      Assert.isTrue(e.getMessage().contains('autorizacao'), e.getMessage());
    }
    Assert.areEqual(0, [SELECT COUNT() FROM Lead]);
  }

  @IsTest
  static void roboNaoGrava() {
    PortalApoioController.Resposta r = PortalApoioController.registrar(
      'Robo',
      '(21) 98888-7777',
      null,
      null,
      new List<String>{ 'Voluntariado' },
      true,
      'preenchido'
    );
    Assert.isTrue(r.sucesso);
    Assert.areEqual(0, [SELECT COUNT() FROM Lead]);
  }

  @IsTest
  static void gravaProvaDoConsentimentoEMensagem() {
    PortalApoioController.Resposta r = PortalApoioController.registrarManifestacao(
      'Carla Prova Termo',
      '(11) 97777-6666',
      'carla.prova@example.invalid',
      null,
      new List<String>{ 'Voluntariado' },
      true,
      null,
      'Posso ajudar aos sabados.',
      'https://portal.exemplo/apoie'
    );
    Assert.isTrue(r.sucesso);
    Lead l = [
      SELECT
        Consentimento_Versao_Termo__c,
        Consentimento_Texto__c,
        Consentimento_Origem__c,
        Mensagem_do_Interessado__c,
        Data_Consentimento__c
      FROM Lead
      WHERE Email = 'carla.prova@example.invalid'
    ];
    Assert.areEqual(
      ApoiadorService.VERSAO_TERMO,
      l.Consentimento_Versao_Termo__c
    );
    Assert.areEqual(ApoiadorService.TEXTO_TERMO, l.Consentimento_Texto__c);
    Assert.areEqual('https://portal.exemplo/apoie', l.Consentimento_Origem__c);
    Assert.areEqual('Posso ajudar aos sabados.', l.Mensagem_do_Interessado__c);
    Assert.isNotNull(l.Data_Consentimento__c);
  }
}