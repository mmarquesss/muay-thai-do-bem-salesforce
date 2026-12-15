@IsTest
private class PortalLoginControllerTest {
  @IsTest
  static void soAceitaDestinoInterno() {
    Assert.areEqual(
      '/minha-area',
      PortalLoginController.destinoSeguro('/minha-area')
    );
    Assert.areEqual('/minha-area', PortalLoginController.destinoSeguro(null));
    Assert.areEqual(
      '/minha-area',
      PortalLoginController.destinoSeguro('https://malicioso.com')
    );
    Assert.areEqual(
      '/minha-area',
      PortalLoginController.destinoSeguro('//malicioso.com')
    );
    Assert.areEqual(
      '/minha-area',
      PortalLoginController.destinoSeguro('/\\malicioso.com')
    );
    Assert.areEqual(
      '/portal/minha-area',
      PortalLoginController.destinoSeguro('/portal/minha-area')
    );
  }

  @IsTest
  static void loginInvalidoTemMensagemGenerica() {
    try {
      PortalLoginController.entrar(
        'ninguem@example.com',
        'errada',
        '/minha-area'
      );
      Assert.fail('Credencial inválida deveria falhar.');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
    try {
      PortalLoginController.entrar('', '', null);
      Assert.fail('Campos vazios deveriam falhar.');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
  }

  @IsTest
  static void esqueciSenhaNaoRevelaSeOEmailExiste() {
    Assert.isTrue(PortalLoginController.esqueciSenha('ninguem@example.com'));
    try {
      PortalLoginController.esqueciSenha(' ');
      Assert.fail('E-mail vazio deveria falhar.');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
  }
}