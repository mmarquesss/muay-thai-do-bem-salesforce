@IsTest
private class PortalApoioControllerTest {
  @IsTest
  static void listaPlanosAtivosEmOrdemComDestaque() {
    List<PortalApoioController.Plano> lista = PortalApoioController.planos();
    Assert.areEqual(4, lista.size(), 'Devem existir os 4 planos ativos do Bolsa Aluno.');
    Assert.areEqual('Apoiador', lista[0].codigo);
    // Do menor para o maior valor mensal.
    for (Integer i = 1; i < lista.size(); i++) {
      Assert.isTrue(
        lista[i - 1].valor <= lista[i].valor,
        'Os planos devem vir em ordem crescente de valor.'
      );
    }
    Assert.isNotNull(lista[1].rotulo);
    Assert.isTrue(lista[3].destaque);
    Assert.areEqual('Mais popular', lista[3].selo);
    Assert.isNull(lista[0].selo);
  }

  @IsTest
  static void gravaLeadComPlanoValidoERejeitaInexistente() {
    PortalApoioController.Resposta r = PortalApoioController.registrarManifestacao(
      'Marcos Padrinho Teste',
      '(11) 96666-5555',
      'marcos.padrinho@example.invalid',
      null,
      new List<String>{ 'Doacao_Mensal' },
      true,
      null,
      null,
      'https://portal.exemplo/#quero-apoiar',
      'Patrono'
    );
    Assert.isTrue(r.sucesso);
    Lead gravado = [
      SELECT Plano_Interesse__c
      FROM Lead
      WHERE Email = 'marcos.padrinho@example.invalid'
    ];
    Assert.areEqual('Patrono', gravado.Plano_Interesse__c);

    try {
      PortalApoioController.registrarManifestacao(
        'Tentativa Invalida',
        '(11) 95555-4444',
        null,
        null,
        new List<String>{ 'Doacao_Mensal' },
        true,
        null,
        null,
        null,
        'PlanoInexistente'
      );
      Assert.fail('Deveria rejeitar plano inexistente.');
    } catch (AuraHandledException e) {
      Assert.isTrue(e.getMessage().contains('invalido'), e.getMessage());
    }
  }

  @IsTest
  static void configuracaoEHistoriasPublicas() {
    PortalApoioController.Publico pub = PortalApoioController.configuracao();
    Assert.isNotNull(pub);

    Historia__c h = new Historia__c(
      Titulo__c = 'Graduacao de fim de ano',
      Resumo__c = 'Resumo da graduacao',
      Conteudo__c = 'Texto completo da historia publicada.',
      Publicado__c = true,
      Data_Publicacao__c = System.now(),
      Pede_Doacao__c = true,
      Chamada_Doacao__c = 'Apoie os equipamentos',
      Meta_Doacao__c = 1000
    );
    insert h;

    List<PortalApoioController.HistoriaPublica> lista = PortalApoioController.historias();
    Assert.areEqual(1, lista.size());
    Assert.areEqual('Graduacao de fim de ano', lista[0].titulo);
    Assert.isTrue(lista[0].pedeDoacao);
  }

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
        Data_Consentimento__c,
        Plano_Interesse__c
      FROM Lead
      WHERE Email = 'carla.prova@example.invalid'
    ];
    Assert.areEqual(ApoiadorService.VERSAO_TERMO, l.Consentimento_Versao_Termo__c);
    Assert.areEqual(ApoiadorService.TEXTO_TERMO, l.Consentimento_Texto__c);
    Assert.areEqual('https://portal.exemplo/apoie', l.Consentimento_Origem__c);
    Assert.areEqual('Posso ajudar aos sabados.', l.Mensagem_do_Interessado__c);
    Assert.isNotNull(l.Data_Consentimento__c);
    Assert.isNull(l.Plano_Interesse__c);
  }
}
