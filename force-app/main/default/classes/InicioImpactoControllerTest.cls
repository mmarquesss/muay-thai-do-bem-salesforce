/**
 * Testes do painel Início & Impacto.
 *
 * O que estes testes protegem, em ordem de importância:
 *  1. número ausente volta NULO, nunca zero — zero é uma afirmação, e afirmar
 *     "evasão de 0%" sobre uma base sem data de desligamento é mentir;
 *  2. a variação percentual de um indicador que já é percentual sai em pontos
 *     percentuais, não em variação relativa;
 *  3. o acionamento de família é idempotente — o botão não fabrica duplicata;
 *  4. um indicador que falha derruba só a si mesmo, e o painel diz o que ocultou.
 */
@IsTest
private class InicioImpactoControllerTest {
  private static final String NUCLEO = 'Taboao da Serra';

  private static Contact jovem(String nome, String status, Decimal frequencia) {
    return new Contact(
      LastName = nome,
      Nucleo__c = NUCLEO,
      Status_Beneficiario__c = status,
      Frequencia_Escolar__c = frequencia,
      Data_Ingresso__c = Date.today().addMonths(-6)
    );
  }

  @TestSetup
  static void criarBase() {
    List<Contact> base = new List<Contact>{
      jovem('Ativo Assiduo', 'Ativo', 95),
      jovem('Ativo Regular', 'Ativo', 80),
      jovem('Ativo Em Risco', 'Ativo', 40),
      jovem('Ativo Muito Em Risco', 'Ativo', 20)
    };

    Contact desligado = jovem('Saiu No Trimestre', 'Desligado', null);
    desligado.Data_Desligamento__c = Date.today().toStartOfMonth();
    base.add(desligado);

    Contact egressoCLT = jovem('Egresso Empregado', 'Egresso', null);
    egressoCLT.Situacao_Profissional__c = 'Empregado CLT';
    egressoCLT.Situacao_Escolar__c = 'Superior em curso';
    base.add(egressoCLT);

    Contact egressoSem = jovem('Egresso Sem Trabalho', 'Egresso', null);
    egressoSem.Situacao_Profissional__c = 'Desempregado';
    egressoSem.Situacao_Escolar__c = 'Fora da escola';
    base.add(egressoSem);

    insert base;
  }

  private static List<Contact> emRisco() {
    return [
      SELECT Id
      FROM Contact
      WHERE Status_Beneficiario__c = 'Ativo' AND Frequencia_Escolar__c < 75
      ORDER BY Frequencia_Escolar__c ASC
    ];
  }

  @IsTest
  static void carregaOsIndicadoresDoPeriodo() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.areEqual(
      4,
      p.jovensAtendidos.valor,
      'Deve contar só os quatro contatos com status Ativo.'
    );

    // (95 + 80 + 40 + 20) / 4
    Assert.areEqual(
      58.8,
      p.frequencia.valor.setScale(1),
      'A frequência é a média dos ativos que têm o campo preenchido.'
    );

    // 1 desligado no trimestre sobre 1 desligado + 4 ativos
    Assert.areEqual(
      20.0,
      p.evasao.valor.setScale(1),
      'A evasão é a saída do trimestre sobre o universo do período.'
    );
    Assert.isFalse(
      p.evasao.maiorEMelhor,
      'Na evasão, subir é piorar — o semáforo depende disso.'
    );

    // 1 de 2 egressos está em ocupação formal
    Assert.areEqual(
      50.0,
      p.egressosEmpregados.valor.setScale(1),
      'Egresso empregado é o que está em ocupação formal sobre o total de egressos.'
    );

    Assert.areEqual(
      Date.today()
        .toStartOfMonth()
        .daysBetween(Date.today().toStartOfMonth().addMonths(1).addDays(-1)) -
      Date.today().toStartOfMonth().daysBetween(Date.today()),
      p.diasRestantes,
      'Dias restantes é o que falta até o fim do mês.'
    );
    Assert.isTrue(
      p.restricoes.isEmpty(),
      'Admin de teste enxerga tudo: nenhum bloco deveria ficar oculto.'
    );
  }

  @IsTest
  static void filtraPorNucleoESituacao() {
    Test.startTest();
    InicioImpactoController.Painel doNucleo = InicioImpactoController.carregar(
      NUCLEO,
      null
    );
    InicioImpactoController.Painel deEgressos = InicioImpactoController.carregar(
      null,
      'Egresso'
    );
    Test.stopTest();

    Assert.areEqual(
      4,
      doNucleo.jovensAtendidos.valor,
      'Todos os jovens da massa estão no mesmo núcleo.'
    );
    Assert.areEqual(
      2,
      deEgressos.jovensAtendidos.valor,
      'Trocar a situação troca o universo contado, não só o rótulo.'
    );
  }

  @IsTest
  static void semDadoOIndicadorVoltaNuloEnaoZero() {
    // Zera as duas fontes: nenhum desligamento registrado e nenhum egresso.
    delete [
      SELECT Id
      FROM Contact
      WHERE Status_Beneficiario__c IN ('Desligado', 'Egresso')
    ];

    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.areEqual(
      0,
      p.evasao.valor,
      'Com universo de ativos e nenhuma saída, a evasão é zero de verdade.'
    );
    Assert.isNull(
      p.egressosEmpregados.valor,
      'Sem nenhum egresso não existe percentual de colocação: tem de ser nulo, não 0%.'
    );
    Assert.isNull(
      p.egressosEmpregados.semaforo,
      'Indicador sem valor não pode ganhar semáforo.'
    );
  }

  @IsTest
  static void variacaoDePercentualSaiEmPontosPercentuais() {
    // Fotografia do mês passado: frequência média de 50%.
    Date mesPassado = Date.today().toStartOfMonth().addMonths(-1);
    insert new Snapshot_Indicador__c(
      Chave__c = 'Frequencia_Nucleos',
      Periodo__c = mesPassado,
      Valor__c = 50,
      Chave_Unica__c = 'Frequencia_Nucleos|' + String.valueOf(mesPassado) + '|'
    );

    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    // 58,8% hoje contra 50% no mês passado = +8,8 pontos, não +17,6%.
    Assert.areEqual(
      'p.p.',
      p.frequencia.deltaUnidade,
      'Indicador percentual varia em pontos percentuais.'
    );
    Assert.areEqual(
      8.8,
      p.frequencia.delta.setScale(1),
      'A variação é a diferença absoluta entre os dois percentuais.'
    );
    Assert.isNotNull(
      p.frequencia.deltaRotulo,
      'O delta precisa dizer contra que período está comparando.'
    );
  }

  @IsTest
  static void semFotografiaAnteriorNaoInventaVariacao() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.isNull(
      p.frequencia.delta,
      'Sem fotografia anterior o delta fica nulo e a tela desenha travessão.'
    );
  }

  @IsTest
  static void montaAFilaDeAlertasOrdenadaPelaPiorFrequencia() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.areEqual(
      2,
      p.alertas.size(),
      'Só os ativos abaixo de 75% entram na fila.'
    );
    Assert.areEqual(
      20,
      p.alertas[0].frequencia,
      'A fila abre pelo caso mais grave.'
    );
    Assert.areEqual('Sem contato', p.alertas[0].situacao);
    Assert.areEqual(
      'error',
      p.alertas[0].tomSituacao,
      'O tom é um token, não uma classe CSS: quem pinta é a tela.'
    );
  }

  @IsTest
  static void aEvidenciaSustentaAAfirmacao() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.areEqual(
      '2 jovens estão com frequência abaixo de 75% nos núcleos em ' +
        p.periodo +
        '.',
      p.afirmacaoAlertas
    );

    InicioImpactoController.Evidencia ev = p.evidenciaAlertas;
    Assert.areEqual(
      2,
      ev.linhas.size(),
      'A evidência é a própria lista que sustenta o número afirmado.'
    );
    Assert.isTrue(
      ev.referencia.contains('Frequencia_Escolar__c'),
      'A referência mostra o filtro que produziu a conta.'
    );
    Assert.areEqual(
      '4 jovens ativos',
      ev.considerados,
      'Sem o denominador, "2 jovens" não diz se é pouco ou muito.'
    );
    Assert.areEqual(UserInfo.getName(), ev.coletadoPor);
  }

  @IsTest
  static void afirmacaoNoSingularQuandoHaUmSoJovem() {
    update new Contact(Id = emRisco()[0].Id, Frequencia_Escolar__c = 90);

    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.isTrue(
      p.afirmacaoAlertas.startsWith('1 jovem está'),
      'Texto gerado precisa concordar em número: "1 jovens estão" é defeito visível.'
    );
  }

  @IsTest
  static void acionarFamiliasAbreUmaTarefaPorJovem() {
    List<Id> ids = new List<Id>(new Map<Id, Contact>(emRisco()).keySet());

    Test.startTest();
    Integer abertas = InicioImpactoController.acionarFamilias(ids);
    Test.stopTest();

    Assert.areEqual(2, abertas);
    List<Task> tarefas = [SELECT WhoId, Priority, Status FROM Task];
    Assert.areEqual(2, tarefas.size());
    Assert.areEqual(
      'High',
      tarefas[0].Priority,
      'Risco de evasão não entra na fila como tarefa comum.'
    );
  }

  @IsTest
  static void acionarDuasVezesNaoDuplicaTarefa() {
    List<Id> ids = new List<Id>(new Map<Id, Contact>(emRisco()).keySet());
    InicioImpactoController.acionarFamilias(ids);

    Test.startTest();
    Integer segundaVez = InicioImpactoController.acionarFamilias(ids);
    Test.stopTest();

    Assert.areEqual(
      0,
      segundaVez,
      'Jovem com tarefa aberta não ganha outra — o botão não é fábrica de duplicata.'
    );
    Assert.areEqual(2, [SELECT COUNT() FROM Task]);
  }

  @IsTest
  static void acionarListaVaziaNaoFazNada() {
    Test.startTest();
    Assert.areEqual(0, InicioImpactoController.acionarFamilias(new List<Id>()));
    Assert.areEqual(0, InicioImpactoController.acionarFamilias(null));
    Test.stopTest();

    Assert.areEqual(0, [SELECT COUNT() FROM Task]);
  }

  @IsTest
  static void jovemJaAcionadoApareceComoAcionadoNaFila() {
    List<Id> ids = new List<Id>(new Map<Id, Contact>(emRisco()).keySet());
    InicioImpactoController.acionarFamilias(ids);

    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    for (InicioImpactoController.Alerta a : p.alertas) {
      Assert.areEqual(
        'Família acionada',
        a.situacao,
        'A fila precisa refletir o acionamento já feito, senão alguém liga de novo.'
      );
      Assert.areEqual('success', a.tomSituacao);
    }
  }

  @IsTest
  static void trazAsOpcoesDeFiltroDoProprioSchema() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.isFalse(
      p.opcoesNucleo.isEmpty(),
      'Os filtros vêm da picklist, não de lista escrita à mão na tela.'
    );
    Assert.isFalse(p.opcoesSituacao.isEmpty());
  }

  @IsTest
  static void listaOsDemaisIndicadores() {
    Test.startTest();
    InicioImpactoController.Painel p = InicioImpactoController.carregar(
      null,
      null
    );
    Test.stopTest();

    Assert.areEqual(
      4,
      p.indicadores.size(),
      'A tabela de apoio tem quatro linhas fixas.'
    );
    for (InicioImpactoController.Indicador i : p.indicadores) {
      Assert.isNotNull(i.valor);
      Assert.isNotNull(i.periodo);
    }
  }

  /**
   * Usuário sem FLS nos campos do programa. O painel tem de sobreviver
   * mostrando o que pode e dizendo o que escondeu — nunca uma tela de erro.
   */
  @IsTest
  static void usuarioSemAcessoPerdeOIndicadorNaoOPainel() {
    User magro = new User(
      Alias = 'mtdbmin',
      Email = 'minimo@mtdb.test',
      EmailEncodingKey = 'UTF-8',
      LastName = 'Sem Acesso',
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = [
        SELECT Id
        FROM Profile
        WHERE Name IN ('Standard User', 'Usuário Padrão')
        LIMIT 1
      ]
      .Id,
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = 'minimo' + DateTime.now().getTime() + '@mtdb.test.invalid'
    );
    insert magro;

    Test.startTest();
    System.runAs(magro) {
      InicioImpactoController.Painel p = InicioImpactoController.carregar(
        null,
        null
      );
      Assert.isNotNull(p, 'O painel não pode morrer por falta de permissão.');
      Assert.isNotNull(
        p.periodo,
        'O cabeçalho sobrevive a qualquer restrição.'
      );
    }
    Test.stopTest();
  }
}