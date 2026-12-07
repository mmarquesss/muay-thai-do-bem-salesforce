/**
 * Porta do formulário público do portal para o ApoiadorService, que concentra
 * as regras (antirrobô, deduplicação, consentimento, fila de captação).
 * O visitante anônimo só alcança este método; não recebe acesso a Lead.
 */
public without sharing class PortalApoioController {
  public class Resposta {
    @AuraEnabled
    public Boolean sucesso;
    @AuraEnabled
    public String mensagem;
  }

  public class Plano {
    @AuraEnabled public String codigo;
    @AuraEnabled public String rotulo;
    @AuraEnabled public Decimal valor;
    @AuraEnabled public String equivalencia;
    @AuraEnabled public List<String> beneficios;
    @AuraEnabled public Boolean destaque;
    @AuraEnabled public String selo;
  }

  @AuraEnabled(cacheable=true)
  public static List<Plano> planos() {
    List<Plano> saida = new List<Plano>();
    for (MTDB_Plano_Doacao__mdt p : [
      SELECT DeveloperName, Rotulo_Portal__c, Valor_Minimo__c, Equivalencia__c,
             Beneficios__c, Destaque__c, Selo_Destaque__c, Ordem__c
      FROM MTDB_Plano_Doacao__mdt
      WHERE Ativo__c = true
      // Do menor para o maior valor; Ordem__c só desempata. Ordem__c precisa
      // estar no SELECT: sem ele a org devolvia os planos por nome.
      ORDER BY Valor_Minimo__c, Ordem__c
    ]) {
      Plano item = new Plano();
      item.codigo = p.DeveloperName;
      item.rotulo = p.Rotulo_Portal__c;
      item.valor = p.Valor_Minimo__c;
      item.equivalencia = p.Equivalencia__c;
      item.beneficios = String.isBlank(p.Beneficios__c)
        ? new List<String>()
        : p.Beneficios__c.split('\\r?\\n');
      item.destaque = p.Destaque__c;
      item.selo = p.Destaque__c ? p.Selo_Destaque__c : null;
      saida.add(item);
    }
    return saida;
  }

  @AuraEnabled
  public static Resposta registrar(
    String nome,
    String whatsapp,
    String email,
    String empresa,
    List<String> formasDeApoio,
    Boolean consentimento,
    String armadilha
  ) {
    return registrarManifestacao(
      nome,
      whatsapp,
      email,
      empresa,
      formasDeApoio,
      consentimento,
      armadilha,
      null,
      null,
      null
    );
  }

  public static Resposta registrarManifestacao(
    String nome,
    String whatsapp,
    String email,
    String empresa,
    List<String> formasDeApoio,
    Boolean consentimento,
    String armadilha,
    String mensagem,
    String origem
  ) {
    return registrarManifestacao(
      nome,
      whatsapp,
      email,
      empresa,
      formasDeApoio,
      consentimento,
      armadilha,
      mensagem,
      origem,
      null
    );
  }

  /** Versao do formulario com mensagem livre, URL de origem do aceite e plano Bolsa Aluno. */
  @AuraEnabled
  public static Resposta registrarManifestacao(
    String nome,
    String whatsapp,
    String email,
    String empresa,
    List<String> formasDeApoio,
    Boolean consentimento,
    String armadilha,
    String mensagem,
    String origem,
    String plano
  ) {
    ApoiadorService.Inscricao dados = new ApoiadorService.Inscricao();
    dados.nome = nome;
    dados.whatsapp = whatsapp;
    dados.email = email;
    dados.empresa = empresa;
    dados.formasDeApoio = formasDeApoio;
    dados.consentimento = consentimento;
    dados.armadilha = armadilha;
    dados.mensagem = mensagem;
    dados.origem = origem;
    dados.plano = plano;
    try {
      ApoiadorService.Resultado r = ApoiadorService.registrar(dados);
      Resposta saida = new Resposta();
      saida.sucesso = r.sucesso;
      saida.mensagem = r.mensagem;
      return saida;
    } catch (ApoiadorService.ApoiadorException e) {
      AuraHandledException erro = new AuraHandledException(e.getMessage());
      erro.setMessage(e.getMessage());
      throw erro;
    }
  }

  public class Publico {
    @AuraEnabled
    public String chavePix;
    @AuraEnabled
    public String tipoChavePix;
    @AuraEnabled
    public String instituicaoPix;
    @AuraEnabled
    public String urlQrCode;
    @AuraEnabled
    public String versaoTermo;
    @AuraEnabled
    public String textoTermo;
    @AuraEnabled
    public String emailContato;
  }

  public class HistoriaPublica {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String titulo;
    @AuraEnabled
    public String resumo;
    @AuraEnabled
    public String conteudo;
    @AuraEnabled
    public String categoria;
    @AuraEnabled
    public String imagemUrl;
    @AuraEnabled
    public String textoAlternativo;
    @AuraEnabled
    public Date dataPublicacao;
    @AuraEnabled
    public Boolean destaque;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public Boolean pedeDoacao;
    @AuraEnabled
    public String chamadaDoacao;
    @AuraEnabled
    public Decimal metaDoacao;
    @AuraEnabled
    public Decimal arrecadado;
    @AuraEnabled
    public String chavePix;
  }

  /** O que o visitante pode ver da configuração: nada além do que o portal exibe. */
  @AuraEnabled(cacheable=true)
  public static Publico configuracao() {
    ConfiguracaoMTDB.Dados d = ConfiguracaoMTDB.obter();
    Publico p = new Publico();
    p.chavePix = d.chavePix;
    p.tipoChavePix = d.tipoChavePix;
    p.instituicaoPix = d.instituicaoPix;
    p.urlQrCode = d.urlQrCode;
    p.versaoTermo = d.versaoTermo;
    p.textoTermo = d.textoTermo;
    p.emailContato = d.emailContato;
    return p;
  }

  /**
   * Histórias publicadas. Sem sharing de propósito (visitante anônimo), mas só
   * devolve o que foi publicado: a regra de ECA já barrou a publicação de
   * história com jovem sem autorização de imagem.
   */
  @AuraEnabled(cacheable=true)
  public static List<HistoriaPublica> historias() {
    List<HistoriaPublica> lista = new List<HistoriaPublica>();
    Set<Id> casos = new Set<Id>();
    String chaveGeral = ConfiguracaoMTDB.obter().chavePix;
    for (Historia__c h : [
      SELECT
        Id,
        Name,
        Titulo__c,
        Resumo__c,
        Conteudo__c,
        Categoria__c,
        Imagem_URL__c,
        Texto_Alternativo__c,
        Data_Publicacao__c,
        Destaque__c,
        Pede_Doacao__c,
        Chamada_Doacao__c,
        Meta_Doacao__c,
        Chave_Pix_Caso__c
      FROM Historia__c
      WHERE
        Publicado__c = TRUE
        AND (Publico__c = NULL
        OR Publico__c != 'Apoiadores')
      ORDER BY Data_Publicacao__c DESC
      LIMIT 50
    ]) {
      HistoriaPublica x = new HistoriaPublica();
      x.id = h.Id;
      x.titulo = h.Titulo__c;
      x.resumo = h.Resumo__c;
      x.conteudo = h.Conteudo__c;
      x.categoria = h.Categoria__c;
      x.imagemUrl = h.Imagem_URL__c;
      x.textoAlternativo = h.Texto_Alternativo__c;
      x.dataPublicacao = h.Data_Publicacao__c == null
        ? null
        : h.Data_Publicacao__c.date();
      x.destaque = h.Destaque__c;
      x.codigo = h.Name;
      x.pedeDoacao = h.Pede_Doacao__c;
      if (h.Pede_Doacao__c) {
        x.chamadaDoacao = h.Chamada_Doacao__c;
        x.metaDoacao = h.Meta_Doacao__c;
        x.arrecadado = 0;
        x.chavePix = String.isNotBlank(h.Chave_Pix_Caso__c)
          ? h.Chave_Pix_Caso__c
          : chaveGeral;
        casos.add(h.Id);
      }
      lista.add(x);
    }
    if (!casos.isEmpty()) {
      Map<Id, Decimal> somaPorCaso = new Map<Id, Decimal>();
      for (AggregateResult ar : [
        SELECT Historia__c caso, SUM(Amount) total
        FROM Opportunity
        WHERE
          Historia__c IN :casos
          AND StageName = 'Recebida'
          AND RecordType.DeveloperName = 'Doacao_Financeira'
        GROUP BY Historia__c
      ]) {
        somaPorCaso.put((Id) ar.get('caso'), (Decimal) ar.get('total'));
      }
      for (HistoriaPublica x : lista) {
        if (somaPorCaso.containsKey(x.id))
          x.arrecadado = somaPorCaso.get(x.id);
      }
    }
    return lista;
  }
}
