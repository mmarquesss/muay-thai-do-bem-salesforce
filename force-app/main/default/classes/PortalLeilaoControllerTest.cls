@IsTest
private class PortalLeilaoControllerTest {
  private static final String TEL_A = '(11) 91111-1111';
  private static final String TEL_B = '(11) 92222-2222';

  private static Leilao_Lote__c preparar(Boolean aberto) {
    insert new MTDB_Configuracao__c(
      SetupOwnerId = UserInfo.getOrganizationId(),
      Leilao_Aberto__c = aberto,
      Leilao_Incremento__c = 50
    );
    Leilao_Lote__c lote = new Leilao_Lote__c(
      Name = 'Kimono autografado',
      Descricao__c = 'Assinado pelo Mestre',
      Lance_Minimo__c = 500,
      Ordem__c = 1
    );
    insert lote;
    return lote;
  }

  private static PortalLeilaoController.Resposta lance(
    Id loteId,
    Decimal valor,
    String nome,
    String telefone
  ) {
    return PortalLeilaoController.darLance(
      loteId,
      valor,
      nome,
      telefone,
      null,
      true,
      null
    );
  }

  private static Leilao_Lote__c recarregar(Id loteId) {
    return [
      SELECT Maior_Lance__c, Total_Lances__c, Lider__c
      FROM Leilao_Lote__c
      WHERE Id = :loteId
    ];
  }

  @IsTest
  static void painelListaLotesSemDadosPessoais() {
    Leilao_Lote__c lote = preparar(true);
    insert new Leilao_Lote__c(
      Name = 'Escondido',
      Lance_Minimo__c = 10,
      Ativo__c = false
    );

    PortalLeilaoController.Painel p = PortalLeilaoController.painel(null);

    Assert.isTrue(p.aberto);
    Assert.areEqual(50, p.incremento);
    Assert.areEqual(1, p.lotes.size(), 'Lote inativo não aparece');
    Assert.areEqual(lote.Id, p.lotes[0].id);
    Assert.areEqual(500, p.lotes[0].proximoLance);
    Assert.areEqual(0, p.lotes[0].totalLances);
    Assert.isNull(p.lotes[0].maiorLance);
  }

  @IsTest
  static void lanceValidoAtualizaOLote() {
    Leilao_Lote__c lote = preparar(true);

    PortalLeilaoController.Resposta r = PortalLeilaoController.darLance(
      lote.Id,
      500,
      'Maria Souza',
      '11 91111-1111',
      'maria@example.com',
      true,
      null
    );

    Assert.isTrue(r.sucesso, r.mensagem);
    Assert.isNotNull(r.codigo);
    Leilao_Lote__c depois = recarregar(lote.Id);
    Assert.areEqual(500, depois.Maior_Lance__c);
    Assert.areEqual(1, depois.Total_Lances__c);
    Assert.areEqual('Maria', depois.Lider__c, 'Só o primeiro nome');

    Leilao_Lance__c gravado = [
      SELECT
        WhatsApp__c,
        Consentimento_LGPD__c,
        Data_Consentimento__c,
        Versao_Termo__c,
        Superado__c
      FROM Leilao_Lance__c
      WHERE Codigo__c = :r.codigo
    ];
    Assert.areEqual(TEL_A, gravado.WhatsApp__c);
    Assert.isTrue(gravado.Consentimento_LGPD__c);
    Assert.isNotNull(gravado.Data_Consentimento__c);
    Assert.areEqual(PortalLeilaoController.VERSAO_TERMO, gravado.Versao_Termo__c);
    Assert.isFalse(gravado.Superado__c);

    PortalLeilaoController.Painel p = PortalLeilaoController.painel(
      new List<String>{ r.codigo }
    );
    Assert.areEqual(550, p.lotes[0].proximoLance);
    Assert.areEqual(new List<String>{ r.codigo }, p.codigosNaFrente);
  }

  @IsTest
  static void recusaAbaixoDoMinimo() {
    Leilao_Lote__c lote = preparar(true);

    PortalLeilaoController.Resposta r = lance(lote.Id, 400, 'Ana', TEL_A);

    Assert.isFalse(r.sucesso);
    Assert.isTrue(r.mensagem.contains('R$ 500'), r.mensagem);
    Assert.areEqual(0, [SELECT COUNT() FROM Leilao_Lance__c]);
  }

  @IsTest
  static void recusaAbaixoDoIncremento() {
    Leilao_Lote__c lote = preparar(true);
    Assert.isTrue(lance(lote.Id, 500, 'Ana', TEL_A).sucesso);

    PortalLeilaoController.Resposta igual = lance(lote.Id, 500, 'Bia', TEL_B);
    Assert.isFalse(igual.sucesso);
    Assert.isTrue(igual.mensagem.contains('R$ 550'), igual.mensagem);

    Assert.areEqual(500, recarregar(lote.Id).Maior_Lance__c);
    Assert.areEqual(1, [SELECT COUNT() FROM Leilao_Lance__c]);
  }

  @IsTest
  static void segundoLanceSuperaOPrimeiro() {
    Leilao_Lote__c lote = preparar(true);
    PortalLeilaoController.Resposta primeiro = PortalLeilaoController.darLance(
      lote.Id,
      500,
      'Ana Lima',
      TEL_A,
      'ana@example.com',
      true,
      null
    );
    PortalLeilaoController.Resposta segundo = lance(
      lote.Id,
      1550.5,
      'Bia Rocha',
      TEL_B
    );

    Assert.isTrue(segundo.sucesso, segundo.mensagem);
    Assert.isTrue(segundo.mensagem.contains('R$ 1.550,50'), segundo.mensagem);
    Leilao_Lote__c depois = recarregar(lote.Id);
    Assert.areEqual(1550.5, depois.Maior_Lance__c);
    Assert.areEqual(2, depois.Total_Lances__c);
    Assert.areEqual('Bia', depois.Lider__c);

    PortalLeilaoController.Painel p = PortalLeilaoController.painel(
      new List<String>{ primeiro.codigo, segundo.codigo, 'inexistente' }
    );
    Assert.areEqual(new List<String>{ primeiro.codigo }, p.codigosSuperados);
    Assert.areEqual(new List<String>{ segundo.codigo }, p.codigosNaFrente);
  }

  @IsTest
  static void recusaComLeilaoFechado() {
    Leilao_Lote__c lote = preparar(false);

    PortalLeilaoController.Resposta r = lance(lote.Id, 500, 'Ana', TEL_A);

    Assert.isFalse(r.sucesso);
    Assert.isFalse(PortalLeilaoController.painel(null).aberto);
    Assert.areEqual(0, [SELECT COUNT() FROM Leilao_Lance__c]);
  }

  @IsTest
  static void recusaPreenchimentoInvalido() {
    Leilao_Lote__c lote = preparar(true);

    Assert.isFalse(lance(lote.Id, 500, '  ', TEL_A).sucesso, 'nome');
    Assert.isFalse(lance(lote.Id, 500, 'Ana', '123').sucesso, 'telefone');
    Assert.isFalse(lance(lote.Id, null, 'Ana', TEL_A).sucesso, 'valor');
    Assert.isFalse(lance(lote.Id, -5, 'Ana', TEL_A).sucesso, 'negativo');
    Assert.isFalse(lance(null, 500, 'Ana', TEL_A).sucesso, 'lote');
    Assert.isFalse(
      PortalLeilaoController.darLance(
          lote.Id,
          500,
          'Ana',
          TEL_A,
          'email-ruim',
          true,
          null
        )
        .sucesso,
      'e-mail'
    );
    Assert.isFalse(
      PortalLeilaoController.darLance(
          lote.Id,
          500,
          'Ana',
          TEL_A,
          null,
          false,
          null
        )
        .sucesso,
      'consentimento'
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Leilao_Lance__c]);
  }

  @IsTest
  static void recusaLoteEncerradoEAceitaOsOutros() {
    Leilao_Lote__c encerrado = preparar(true);
    Assert.isTrue(lance(encerrado.Id, 500, 'Ana Souza', TEL_A).sucesso);
    encerrado.Encerrado__c = true;
    update encerrado;
    Leilao_Lote__c outro = new Leilao_Lote__c(
      Name = 'Aula particular',
      Lance_Minimo__c = 300,
      Ordem__c = 2
    );
    insert outro;

    PortalLeilaoController.Resposta r = lance(
      encerrado.Id,
      900,
      'Bia Lima',
      TEL_B
    );
    Assert.isFalse(r.sucesso);
    Assert.isTrue(r.mensagem.contains('encerrado'));
    Assert.areEqual(500, recarregar(encerrado.Id).Maior_Lance__c);
    Assert.isTrue(lance(outro.Id, 300, 'Bia Lima', TEL_B).sucesso);

    Map<Id, Boolean> porLote = new Map<Id, Boolean>();
    for (PortalLeilaoController.Lote l : PortalLeilaoController.painel(null).lotes) {
      porLote.put(l.id, l.encerrado);
    }
    Assert.isTrue(porLote.get(encerrado.Id));
    Assert.isFalse(porLote.get(outro.Id));
  }

  @IsTest
  static void recusaLoteInativo() {
    preparar(true);
    Leilao_Lote__c inativo = new Leilao_Lote__c(
      Name = 'Fora',
      Lance_Minimo__c = 10,
      Ativo__c = false
    );
    insert inativo;

    Assert.isFalse(lance(inativo.Id, 100, 'Ana', TEL_A).sucesso);
  }

  @IsTest
  static void roboNaoGravaNada() {
    Leilao_Lote__c lote = preparar(true);

    PortalLeilaoController.Resposta r = PortalLeilaoController.darLance(
      lote.Id,
      500,
      'Robô',
      TEL_A,
      null,
      true,
      'preenchido'
    );

    Assert.isTrue(r.sucesso, 'O robô acha que deu certo');
    Assert.isNull(r.codigo);
    Assert.areEqual(0, [SELECT COUNT() FROM Leilao_Lance__c]);
  }

  @IsTest
  static void antifloodSeguraLancesEmSequenciaDoMesmoWhatsApp() {
    Leilao_Lote__c lote = preparar(true);
    Assert.isTrue(lance(lote.Id, 500, 'Ana', TEL_A).sucesso);

    PortalLeilaoController.Resposta r = lance(lote.Id, 600, 'Ana', TEL_A);

    Assert.isFalse(r.sucesso);
    Assert.areEqual(500, recarregar(lote.Id).Maior_Lance__c);
  }

  /** O visitante anonimo do site consegue dar lance sem acesso aos objetos. */
  @IsTest
  static void visitanteDoSiteConsegueDarLance() {
    Leilao_Lote__c lote = preparar(true);
    List<User> visitantes = [
      SELECT Id
      FROM User
      WHERE UserType = 'Guest' AND IsActive = TRUE
      LIMIT 1
    ];
    if (visitantes.isEmpty()) {
      return;
    }

    PortalLeilaoController.Resposta r;
    System.runAs(visitantes[0]) {
      r = lance(lote.Id, 500, 'Visitante Teste', TEL_A);
      Assert.areEqual(1, PortalLeilaoController.painel(null).lotes.size());
    }

    Assert.isTrue(r.sucesso, r.mensagem);
    Assert.areEqual(500, recarregar(lote.Id).Maior_Lance__c);
  }
}
