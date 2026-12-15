/**
 * Aba "Histórias do portal" do MTDB Console: lista e publica/despublica.
 * O cadastro e a edição usam lightning-record-edit-form (FLS do usuário).
 * As regras de ECA ficam nas validation rules de Historia__c.
 */
public with sharing class HistoriaController {
  public class Item {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String titulo;
    @AuraEnabled
    public String resumo;
    @AuraEnabled
    public String categoria;
    @AuraEnabled
    public Boolean publicado;
    @AuraEnabled
    public Boolean destaque;
    @AuraEnabled
    public Boolean mostraJovem;
    @AuraEnabled
    public Boolean autorizacaoConfirmada;
    @AuraEnabled
    public Datetime dataPublicacao;
    @AuraEnabled
    public String imagemUrl;
  }

  @AuraEnabled
  public static List<Item> listar() {
    List<Item> itens = new List<Item>();
    for (Historia__c h : [
      SELECT
        Id,
        Titulo__c,
        Resumo__c,
        Categoria__c,
        Publicado__c,
        Destaque__c,
        Mostra_Jovem__c,
        Autorizacao_Imagem_Confirmada__c,
        Data_Publicacao__c,
        Imagem_URL__c
      FROM Historia__c
      WITH USER_MODE
      ORDER BY LastModifiedDate DESC
      LIMIT 200
    ]) {
      Item i = new Item();
      i.id = h.Id;
      i.titulo = h.Titulo__c;
      i.resumo = h.Resumo__c;
      i.categoria = h.Categoria__c;
      i.publicado = h.Publicado__c;
      i.destaque = h.Destaque__c;
      i.mostraJovem = h.Mostra_Jovem__c;
      i.autorizacaoConfirmada = h.Autorizacao_Imagem_Confirmada__c;
      i.dataPublicacao = h.Data_Publicacao__c;
      i.imagemUrl = h.Imagem_URL__c;
      itens.add(i);
    }
    return itens;
  }

  @AuraEnabled
  public static void publicar(Id historiaId, Boolean publicado) {
    Historia__c h = new Historia__c(
      Id = historiaId,
      Publicado__c = publicado == true
    );
    if (publicado == true)
      h.Data_Publicacao__c = System.now();
    try {
      Database.update(h, AccessLevel.USER_MODE);
    } catch (DmlException e) {
      AuraHandledException a = new AuraHandledException(e.getDmlMessage(0));
      a.setMessage(e.getDmlMessage(0));
      throw a;
    }
  }

    /**
     * Imagem enviada pela aba Histórias (lightning-file-upload). O portal é
     * anônimo, então a imagem ganha um link público (ContentDistribution) só
     * de visualização, sem senha nem expiração, e esse link vai para
     * Imagem_URL__c. Trocar a imagem gera um link novo.
     */
    @AuraEnabled
    public static String anexarImagem(Id historiaId, Id contentDocumentId) {
        if (historiaId == null || contentDocumentId == null) throw aura('Envie a imagem depois de salvar a história.');
        List<ContentVersion> versoes = [
            SELECT Id, Title, FileExtension FROM ContentVersion
            WHERE ContentDocumentId = :contentDocumentId AND IsLatest = TRUE
            WITH USER_MODE LIMIT 1
        ];
        if (versoes.isEmpty()) throw aura('Não encontramos o arquivo enviado.');
        String ext = versoes[0].FileExtension == null ? '' : versoes[0].FileExtension.toLowerCase();
        if (!new Set<String>{ 'jpg', 'jpeg', 'png', 'webp', 'gif' }.contains(ext)) {
            throw aura('Envie uma imagem JPG, PNG, WEBP ou GIF.');
        }
        ContentDistribution link = new ContentDistribution(
            Name = ('História ' + versoes[0].Title).left(100),
            ContentVersionId = versoes[0].Id,
            PreferencesAllowViewInBrowser = true,
            PreferencesAllowOriginalDownload = true,
            PreferencesLinkLatestVersion = true,
            PreferencesNotifyOnVisit = false,
            PreferencesPasswordRequired = false,
            PreferencesExpires = false
        );
        insert link;
        String url = [SELECT ContentDownloadUrl FROM ContentDistribution WHERE Id = :link.Id].ContentDownloadUrl;
        Historia__c h = new Historia__c(Id = historiaId, Imagem_URL__c = url, Imagem_Documento__c = contentDocumentId);
        try {
            Database.update(h, AccessLevel.USER_MODE);
        } catch (DmlException e) {
            throw aura(e.getDmlMessage(0));
        }
        return url;
    }

    private static AuraHandledException aura(String msg) {
        AuraHandledException e = new AuraHandledException(msg);
        e.setMessage(msg);
        return e;
    }
}