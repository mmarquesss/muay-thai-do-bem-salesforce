/**
 * Testes da Ficha do Jovem.
 *
 * O que estes testes protegem, em ordem de importância:
 *  1. a ficha não inventa nível — exame "Em avaliacao" é pendência, não
 *     conquista, e jovem sem graduação volta nulo com o motivo escrito;
 *  2. idade e tempo de programa saem pelo calendário, não por divisão de dias
 *     (o erro aparece justamente perto do aniversário, onde dói);
 *  3. conta que não é domicílio não vira "domicílio" na tela;
 *  4. o veredito de colocação e o alerta de frequência usam a MESMA definição
 *     do painel — um jovem não pode estar em risco lá e em dia aqui;
 *  5. um bloco sem permissão derruba só a si mesmo e é nomeado em blocosOcultos.
 */
@IsTest
private class FichaJovemControllerTest {
  private static final String NUCLEO = 'Taboao da Serra';

  private static Contact novoJovem(String sobrenome) {
    return new Contact(
      FirstName = 'Luana',
      LastName = sobrenome,
      Nucleo__c = NUCLEO,
      Status_Beneficiario__c = 'Ativo',
      Birthdate = Date.today().addYears(-17).addDays(-10),
      Data_Ingresso__c = Date.today().addMonths(-32),
      MailingStreet = 'Rua das Palmeiras, 120',
      MailingCity = 'Taboão da Serra',
      MailingState = 'SP',
      MailingPostalCode = '06754-000'
    );
  }

  private static Graduacao_CBMT__c grad(
    Id jovemId,
    String nivel,
    Date exame,
    String resultado
  ) {
    return new Graduacao_CBMT__c(
      Contato__c = jovemId,
      Nivel__c = nivel,
      Data_Exame__c = exame,
      Resultado__c = resultado
    );
  }

  // ------------------------------------------------------- caminho feliz

  @IsTest
  static void carregaOCabecalhoComIdadeETempoDePrograma() {
    Contact j = novoJovem('Ferreira da Silva');
    insert j;

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.areEqual('Luana Ferreira da Silva', f.cabecalho.nome);
    Assert.areEqual('LS', f.cabecalho.iniciais, 'primeira e última iniciais');
    Assert.areEqual(17, f.cabecalho.idade);
    Assert.areEqual(NUCLEO, f.cabecalho.nucleo);
    Assert.areEqual('Ativo', f.cabecalho.status);
    Assert.areEqual('success', f.cabecalho.tomStatus);
    Assert.areEqual(
      '2 anos e 8 meses',
      f.cabecalho.tempoNoPrograma,
      '32 meses viram 2 anos e 8 meses'
    );
    Assert.isTrue(
      f.blocosOcultos.isEmpty(),
      'admin enxerga tudo: nenhum bloco deveria estar oculto'
    );
  }

  // --------------------------------------------------------------- idade

  @IsTest
  static void idadeCaiNoDiaAnteriorAoAniversario() {
    Date nasceu = Date.newInstance(2009, 3, 15);

    Assert.areEqual(
      16,
      FichaJovemController.idadeEm(nasceu, Date.newInstance(2026, 3, 14)),
      'véspera do aniversário ainda é a idade anterior'
    );
    Assert.areEqual(
      17,
      FichaJovemController.idadeEm(nasceu, Date.newInstance(2026, 3, 15)),
      'no dia do aniversário a idade vira'
    );
    Assert.areEqual(
      16,
      FichaJovemController.idadeEm(nasceu, Date.newInstance(2026, 2, 28)),
      'mês anterior não antecipa aniversário'
    );
  }

  @IsTest
  static void idadeSemDataOuNoFuturoVoltaNulo() {
    Assert.isNull(FichaJovemController.idadeEm(null, Date.today()));
    Assert.isNull(
      FichaJovemController.idadeEm(Date.today().addDays(1), Date.today()),
      'data de nascimento no futuro é dado ruim, não idade negativa'
    );
  }

  // ------------------------------------------------------------- duração

  @IsTest
  static void duracaoEscreveAnosEMesesEmPortugues() {
    Date hoje = Date.newInstance(2026, 10, 30);

    Assert.areEqual(
      '1 ano',
      FichaJovemController.duracao(Date.newInstance(2025, 10, 30), hoje)
    );
    Assert.areEqual(
      '1 mês',
      FichaJovemController.duracao(Date.newInstance(2026, 9, 30), hoje)
    );
    Assert.areEqual(
      '2 anos e 8 meses',
      FichaJovemController.duracao(Date.newInstance(2024, 2, 29), hoje)
    );
    Assert.areEqual(
      'menos de um mês',
      FichaJovemController.duracao(Date.newInstance(2026, 10, 20), hoje),
      'mês que ainda não fechou não conta como um mês'
    );
    Assert.isNull(FichaJovemController.duracao(null, hoje));
  }

  @IsTest
  static void iniciaisLidamComNomeSimples() {
    Assert.areEqual('L', FichaJovemController.iniciais('Luana'));
    Assert.areEqual('LS', FichaJovemController.iniciais('Luana Silva'));
    Assert.areEqual(
      'LS',
      FichaJovemController.iniciais('  luana  ferreira da silva  '),
      'espaço sobrando não quebra nem vira inicial'
    );
    Assert.isNull(FichaJovemController.iniciais(null));
  }

  // ---------------------------------------------------------- nível CBMT

  @IsTest
  static void nivelEhAUltimaAprovadaEMedeOAvanco() {
    Contact j = novoJovem('Com Trilha');
    insert j;
    insert new List<Graduacao_CBMT__c>{
      grad(j.Id, 'Iniciante', Date.today().addMonths(-20), 'Aprovado'),
      grad(j.Id, 'Atleta', Date.today().addMonths(-4), 'Aprovado')
    };

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.areEqual('Atleta', f.nivelCbmt.nivel, 'a mais recente aprovada');
    Assert.areEqual(
      '+2 níveis',
      f.nivelCbmt.delta,
      'Iniciante(1) para Atleta(3) são dois níveis'
    );
    Assert.isNull(f.nivelCbmt.motivoSemDelta);
    Assert.areEqual(2, f.graduacoes.size());
    Assert.areEqual(
      'success',
      f.graduacoes[0].tomResultado,
      'aprovada pinta de sucesso'
    );
  }

  @IsTest
  static void exameEmAvaliacaoNaoViraNivelConquistado() {
    Contact j = novoJovem('Aguardando Banca');
    insert j;
    insert new List<Graduacao_CBMT__c>{
      grad(j.Id, 'Iniciante', Date.today().addMonths(-12), 'Aprovado'),
      grad(j.Id, 'Intermediario', Date.today().addDays(-5), 'Em avaliacao')
    };

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.areEqual(
      'Iniciante',
      f.nivelCbmt.nivel,
      'o nível é o último APROVADO, não o que está em banca'
    );
    Assert.isTrue(f.nivelCbmt.exameEmAvaliacao, 'a pendência aparece');
    Assert.areEqual(Date.today().addDays(-5), f.nivelCbmt.dataExameEmAvaliacao);
    Assert.areEqual('Primeira graduação', f.nivelCbmt.motivoSemDelta);
    Assert.isNull(f.nivelCbmt.delta);
  }

  @IsTest
  static void semGraduacaoVoltaNuloComMotivoEscrito() {
    Contact j = novoJovem('Sem Trilha');
    insert j;

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.isNull(f.nivelCbmt.nivel, 'não inventa nível');
    Assert.areEqual('Nenhuma graduação registrada', f.nivelCbmt.motivoSemDelta);
    Assert.isTrue(f.graduacoes.isEmpty());
  }

  @IsTest
  static void reprovadoNaoViraNivelEExplicaAAusencia() {
    Contact j = novoJovem('Reprovado Na Banca');
    insert j;
    insert grad(j.Id, 'Intermediario', Date.today().addMonths(-2), 'Reprovado');

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.isNull(f.nivelCbmt.nivel);
    Assert.areEqual(
      'Nenhuma graduação aprovada ainda',
      f.nivelCbmt.motivoSemDelta,
      'a ficha distingue "nunca prestou exame" de "prestou e não passou"'
    );
    Assert.areEqual('error', f.graduacoes[0].tomResultado);
  }

  @IsTest
  static void regressaoDeNivelNaoViraDeltaNegativo() {
    List<Graduacao_CBMT__c> gs = new List<Graduacao_CBMT__c>{
      grad(null, 'Iniciante', Date.today().addMonths(-1), 'Aprovado'),
      grad(null, 'Atleta', Date.today().addMonths(-10), 'Aprovado')
    };

    FichaJovemController.ResumoNivel r = FichaJovemController.resumoNivel(gs);

    Assert.areEqual('Iniciante', r.nivel);
    Assert.isNull(r.delta, 'delta negativo não é avanço, é dado estranho');
    Assert.areEqual('Sem avanço desde a graduação anterior', r.motivoSemDelta);
  }

  @IsTest
  static void nivelForaDaTrilhaNaoGeraDelta() {
    List<Graduacao_CBMT__c> gs = new List<Graduacao_CBMT__c>{
      grad(null, 'Faixa Nova', Date.today(), 'Aprovado'),
      grad(null, 'Iniciante', Date.today().addMonths(-6), 'Aprovado')
    };

    FichaJovemController.ResumoNivel r = FichaJovemController.resumoNivel(gs);

    Assert.areEqual('Faixa Nova', r.nivel, 'mostra o que está gravado');
    Assert.isNull(r.delta);
    Assert.areEqual('Nível fora da trilha conhecida', r.motivoSemDelta);
  }

  // -------------------------------------------------------- responsáveis

  @IsTest
  static void responsaveisSaemTraduzidosEComOExVinculoMarcado() {
    Contact j = novoJovem('Com Familia');
    Contact mae = new Contact(
      FirstName = 'Marta',
      LastName = 'Ferreira',
      Phone = '11 98888-0000'
    );
    Contact padrasto = new Contact(FirstName = 'Jorge', LastName = 'Antunes');
    insert new List<Contact>{ j, mae, padrasto };

    insert new List<npe4__Relationship__c>{
      new npe4__Relationship__c(
        npe4__Contact__c = j.Id,
        npe4__RelatedContact__c = mae.Id,
        npe4__Type__c = 'Mother',
        npe4__Status__c = 'Current'
      ),
      new npe4__Relationship__c(
        npe4__Contact__c = j.Id,
        npe4__RelatedContact__c = padrasto.Id,
        npe4__Type__c = 'Partner',
        npe4__Status__c = 'Former'
      )
    };

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Map<String, FichaJovemController.Responsavel> porNome = new Map<String, FichaJovemController.Responsavel>();
    for (FichaJovemController.Responsavel r : f.responsaveis) {
      porNome.put(r.nome, r);
    }

    Assert.isTrue(
      porNome.containsKey('Marta Ferreira'),
      'o vínculo do jovem aparece; o reverso criado pelo NPSP não'
    );
    Assert.areEqual('Mãe', porNome.get('Marta Ferreira').parentesco);
    Assert.areEqual('11 98888-0000', porNome.get('Marta Ferreira').telefone);
    Assert.isTrue(porNome.get('Marta Ferreira').atual);

    Assert.areEqual('Companheiro(a)', porNome.get('Jorge Antunes').parentesco);
    Assert.isFalse(
      porNome.get('Jorge Antunes').atual,
      'ex-vínculo continua visível, mas marcado — some seria apagar histórico'
    );
  }

  @IsTest
  static void parentescoDesconhecidoPassaComoVeio() {
    Assert.areEqual('Pai', FichaJovemController.parentescoPt('Father'));
    Assert.areEqual(
      'Stepmother',
      FichaJovemController.parentescoPt('Stepmother'),
      'melhor ler em inglês do que ver o parentesco errado'
    );
    Assert.isNull(FichaJovemController.parentescoPt(null));
  }

  // ------------------------------------------------------------ domicílio

  @IsTest
  static void contaQueNaoEhDomicilioNaoViraDomicilio() {
    Assert.isTrue(
      FichaJovemController.ehDomicilio(
        new Account(npe01__SYSTEM_AccountType__c = 'Household Account')
      )
    );
    Assert.isFalse(
      FichaJovemController.ehDomicilio(
        new Account(npe01__SYSTEM_AccountType__c = 'Organization')
      ),
      'conta de empresa não é a casa do jovem'
    );
    Assert.isFalse(
      FichaJovemController.ehDomicilio(new Account()),
      'tipo em branco: na dúvida não afirma'
    );
    Assert.isFalse(FichaJovemController.ehDomicilio(null));
  }

  @IsTest
  static void enderecoJuntaOsPedacosEIgnoraOsVazios() {
    Contact completo = new Contact(
      MailingStreet = 'Rua das Palmeiras, 120\nApto 42',
      MailingCity = 'Taboão da Serra',
      MailingState = 'SP',
      MailingPostalCode = '06754-000'
    );
    Assert.areEqual(
      'Rua das Palmeiras, 120, Apto 42, Taboão da Serra - SP, CEP 06754-000',
      FichaJovemController.endereco(completo)
    );

    Assert.areEqual(
      'Taboão da Serra - SP',
      FichaJovemController.endereco(
        new Contact(MailingCity = 'Taboão da Serra', MailingState = 'SP')
      )
    );
    Assert.isNull(
      FichaJovemController.endereco(new Contact()),
      'sem endereço a tela desenha travessão, não uma vírgula solta'
    );
  }

  @IsTest
  static void domicilioTrazEnderecoENumeroDePessoas() {
    Account casa = new Account(
      Name = 'Família Ferreira',
      npe01__SYSTEM_AccountType__c = 'Household Account',
      npsp__Number_of_Household_Members__c = 4
    );
    // Quem decide o tipo da conta no NPSP é o record type. Só que existir não
    // basta: o record type precisa estar liberado para QUEM roda o teste, ou
    // o insert morre com INVALID_CROSS_REFERENCE_KEY. isAvailable() é a
    // pergunta certa — containsKey() só diz que o record type existe na org.
    // Sem ele o teste ainda vale: mede o endereço, que vem do contato.
    RecordTypeInfo rtDomicilio = Account.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get('HH_Account');
    if (rtDomicilio != null && rtDomicilio.isAvailable()) {
      casa.RecordTypeId = rtDomicilio.getRecordTypeId();
    }
    insert casa;

    Contact j = novoJovem('Da Casa');
    j.AccountId = casa.Id;
    insert j;

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.areEqual(
      'Rua das Palmeiras, 120, Taboão da Serra - SP, CEP 06754-000',
      f.domicilio.endereco,
      'o endereço vem do contato e não depende do NPSP'
    );

    // Nome e número de pessoas são do NPSP, não nossos: o pacote renomeia o
    // household para "<Sobrenome> Household" e recalcula os membros. Cravar
    // 'Família Ferreira' aqui testaria o pacote, e quebraria a cada mudança
    // de regra dele. O que é NOSSO é a ficha mostrar o que está na conta.
    Account comoFicou = [
      SELECT Name, npsp__Number_of_Household_Members__c
      FROM Account
      WHERE Id = :casa.Id
    ];
    Assert.areEqual(
      comoFicou.Name,
      f.domicilio.nome,
      'a ficha mostra o nome do domicílio como ele está na conta'
    );
    Assert.areEqual(
      Integer.valueOf(comoFicou.npsp__Number_of_Household_Members__c),
      f.domicilio.pessoasNaCasa,
      'quantas pessoas na casa é o rollup do NPSP, repassado sem recontar'
    );
  }

  // --------------------------------------------------- escola e trabalho

  @IsTest
  static void frequenciaAbaixoDoLimiarDoPainelAcendeAlerta() {
    Contact emDia = novoJovem('Em Dia');
    emDia.Frequencia_Escolar__c = InicioImpactoController.LIMIAR_FREQUENCIA;
    emDia.Situacao_Escolar__c = 'Medio em curso';

    Contact atencao = novoJovem('Em Atencao');
    atencao.Frequencia_Escolar__c =
      InicioImpactoController.LIMIAR_FREQUENCIA - 5;

    Contact critico = novoJovem('Critico');
    critico.Frequencia_Escolar__c =
      InicioImpactoController.LIMIAR_FREQUENCIA - 40;

    insert new List<Contact>{ emDia, atencao, critico };

    Test.startTest();
    FichaJovemController.Ficha fEmDia = FichaJovemController.carregar(emDia.Id);
    FichaJovemController.Ficha fAtencao = FichaJovemController.carregar(
      atencao.Id
    );
    FichaJovemController.Ficha fCritico = FichaJovemController.carregar(
      critico.Id
    );
    Test.stopTest();

    Assert.areEqual('success', fEmDia.escolar.tomFrequencia, 'no limiar passa');
    Assert.isNull(fEmDia.escolar.alertaFrequencia);
    Assert.areEqual('Medio em curso', fEmDia.escolar.situacao);

    Assert.areEqual('warning', fAtencao.escolar.tomFrequencia);
    Assert.isNotNull(fAtencao.escolar.alertaFrequencia);

    Assert.areEqual('error', fCritico.escolar.tomFrequencia);
    Assert.isTrue(
      fCritico.escolar.alertaFrequencia.contains('crítica'),
      'o texto diz o que o flow faz a partir do limiar'
    );
  }

  @IsTest
  static void frequenciaAusenteNaoViraZero() {
    Contact j = novoJovem('Sem Frequencia');
    insert j;

    Test.startTest();
    FichaJovemController.Ficha f = FichaJovemController.carregar(j.Id);
    Test.stopTest();

    Assert.isNull(f.escolar.frequencia, 'ausência não é zero por cento');
    Assert.isNull(f.escolar.tomFrequencia, 'sem número não há semáforo');
    Assert.isNull(f.escolar.alertaFrequencia);
  }

  @IsTest
  static void colocacaoUsaAMesmaDefinicaoDoPainel() {
    Contact clt = novoJovem('Com Carteira');
    clt.Situacao_Profissional__c = 'Empregado CLT';
    clt.Title = 'Auxiliar administrativo';

    Contact autonomo = novoJovem('Por Conta');
    autonomo.Situacao_Profissional__c = 'Autonomo';

    insert new List<Contact>{ clt, autonomo };

    Test.startTest();
    FichaJovemController.Ficha fClt = FichaJovemController.carregar(clt.Id);
    FichaJovemController.Ficha fAut = FichaJovemController.carregar(
      autonomo.Id
    );
    Test.stopTest();

    Assert.isTrue(fClt.profissional.contaComoColocado);
    Assert.areEqual('Auxiliar administrativo', fClt.profissional.cargo);
    Assert.isFalse(
      fAut.profissional.contaComoColocado,
      'autônomo fica de fora aqui pelo mesmo motivo que no painel'
    );
    Assert.areEqual('Autonomo', fAut.profissional.situacao);
  }

  // ----------------------------------------------------------- recusas

  @IsTest
  static void idNuloEhRecusado() {
    try {
      FichaJovemController.carregar(null);
      Assert.fail('deveria ter recusado id nulo');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e);
    }
  }

  @IsTest
  static void idDeOutroObjetoEhRecusado() {
    Account a = new Account(Name = 'Não é um jovem');
    insert a;

    try {
      FichaJovemController.carregar(a.Id);
      Assert.fail('deveria ter recusado id que não é de Contato');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e);
    }
  }

  @IsTest
  static void jovemForaDoAlcanceDoUsuarioEhRecusadoComClareza() {
    // OWD do Contact é Private: um usuário mínimo não enxerga o registro, e a
    // ficha precisa dizer isso em vez de desenhar uma página em branco.
    Contact j = novoJovem('Invisivel');
    insert j;

    User espectador = usuarioMinimo();

    Test.startTest();
    System.runAs(espectador) {
      try {
        FichaJovemController.carregar(j.Id);
        Assert.fail('deveria ter recusado registro fora do alcance');
      } catch (AuraHandledException e) {
        Assert.isNotNull(e);
      }
    }
    Test.stopTest();
  }

  private static User usuarioMinimo() {
    Profile p = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Minimum Access - Salesforce' OR Name = 'Standard User'
      ORDER BY Name
      LIMIT 1
    ];
    String sufixo = String.valueOf(Datetime.now().getTime());
    User u = new User(
      ProfileId = p.Id,
      LastName = 'Espectador',
      Email = 'espectador@mtdb.test',
      Username = 'espectador' + sufixo + '@mtdb.test',
      Alias = 'esp',
      TimeZoneSidKey = 'America/Sao_Paulo',
      LocaleSidKey = 'pt_BR',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'pt_BR'
    );
    insert u;
    return u;
  }
}