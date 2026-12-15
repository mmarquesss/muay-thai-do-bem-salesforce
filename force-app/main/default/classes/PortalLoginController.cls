/**
 * Login da área de apoiadores do portal (LWR). O componente portalLogin chama
 * aqui; o Site.login valida a senha e devolve a URL de entrada (frontdoor), que
 * a tela abre. Mensagens de erro são sempre genéricas: não revelam se o e-mail
 * existe. O destino aceito é só caminho interno do site (evita open redirect).
 */
public with sharing class PortalLoginController {
  @TestVisible
  static final String DESTINO_PADRAO = '/minha-area';

  @TestVisible
  static String destinoSeguro(String destino) {
    if (
      String.isBlank(destino) ||
      !destino.startsWith('/') ||
      destino.startsWith('//') ||
      destino.contains('\\') ||
      destino.containsIgnoreCase('javascript:')
    ) {
      return DESTINO_PADRAO;
    }
    return destino.abbreviate(255);
  }

  @AuraEnabled
  public static String entrar(String usuario, String senha, String destino) {
    if (String.isBlank(usuario) || String.isBlank(senha)) {
      throw new AuraHandledException('Informe o e-mail de acesso e a senha.');
    }
    PageReference pagina;
    try {
      pagina = Site.login(usuario.trim(), senha, destinoSeguro(destino));
    } catch (Exception e) {
      pagina = null;
    }
    if (pagina == null) {
      throw new AuraHandledException(
        'E-mail ou senha não conferem. Confira e tente de novo.'
      );
    }
    return pagina.getUrl();
  }

  /** Sempre "ok" para quem pede: não confirma se o e-mail tem acesso. */
  @AuraEnabled
  public static Boolean esqueciSenha(String usuario) {
    if (String.isBlank(usuario)) {
      throw new AuraHandledException('Informe o e-mail de acesso.');
    }
    try {
      Site.forgotPassword(usuario.trim());
    } catch (Exception e) {
      // resposta igual para e-mail existente ou não
      System.debug(LoggingLevel.FINE, 'forgotPassword: ' + e.getMessage());
    }
    return true;
  }
}