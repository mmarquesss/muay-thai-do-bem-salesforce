/**
 * Testes da fotografia mensal de indicadores.
 *
 * A série histórica é o único lugar onde "a frequência melhorou?" tem resposta.
 * Três propriedades a mantêm confiável, e cada uma tem um teste:
 *  1. rodar o mesmo mês duas vezes ATUALIZA a linha, não duplica a série;
 *  2. indicador sem valor no mês NÃO vira linha — buraco é melhor que zero falso;
 *  3. a fotografia é gravada por núcleo e no consolidado, com a mesma apuração
 *     que o painel usa ao vivo.
 */
@IsTest
private class SnapshotIndicadorJobTest {
  private static Contact jovem(
    String nome,
    String nucleo,
    String status,
    Decimal freq
  ) {
    return new Contact(
      LastName = nome,
      Nucleo__c = nucleo,
      Status_Beneficiario__c = status,
      Frequencia_Escolar__c = freq,
      Data_Ingresso__c = Date.today().addMonths(-8)
    );
  }

  @TestSetup
  static void criarBase() {
    List<Contact> base = new List<Contact>{
      jovem('Taboao Um', 'Taboao da Serra', 'Ativo', 90),
      jovem('Taboao Dois', 'Taboao da Serra', 'Ativo', 70),
      jovem('Butanta Um', 'Butanta', 'Ativo', 60)
    };

    Contact egresso = jovem(
      'Egresso Taboao',
      'Taboao da Serra',
      'Egresso',
      null
    );
    egresso.Situacao_Profissional__c = 'Aprendiz';
    base.add(egresso);

    Contact egressoSem = jovem(
      'Egresso Sem Trabalho',
      'Taboao da Serra',
      'Egresso',
      null
    );
    egressoSem.Situacao_Profissional__c = 'Desempregado';
    base.add(egressoSem);

    insert base;
  }

  private static Decimal valorDe(String chave, String nucleo) {
    List<Snapshot_Indicador__c> achadas = [
      SELECT Valor__c
      FROM Snapshot_Indicador__c
      WHERE Chave__c = :chave AND Nucleo__c = :nucleo
      LIMIT 1
    ];
    return achadas.isEmpty() ? null : achadas[0].Valor__c;
  }

  @IsTest
  static void gravaAFotografiaPorNucleoENoConsolidado() {
    Date mes = Date.today().addMonths(-1);

    Test.startTest();
    Integer gravadas = SnapshotIndicadorJob.gravar(mes);
    Test.stopTest();

    Assert.isTrue(
      gravadas > 0,
      'Com base preenchida a fotografia tem de produzir linhas.'
    );

    // Consolidado: (90 + 70 + 60) / 3
    Assert.areEqual(
      73.3,
      valorDe('Frequencia_Nucleos', null),
      'O consolidado é a média de todos os ativos com frequência preenchida.'
    );
    // Taboão: (90 + 70) / 2
    Assert.areEqual(
      80.0,
      valorDe('Frequencia_Nucleos', 'Taboao da Serra'),
      'Cada núcleo é fotografado em separado — a média geral esconde o núcleo ruim.'
    );
    Assert.areEqual(60.0, valorDe('Frequencia_Nucleos', 'Butanta'));

    // 1 aprendiz entre 2 egressos, todos do Taboão
    Assert.areEqual(50.0, valorDe('Egressos_Empregados', 'Taboao da Serra'));
    Assert.areEqual(50.0, valorDe('Egressos_Empregados', null));
  }

  @IsTest
  static void carimbaOMesDeReferenciaEnaoODaExecucao() {
    Date mes = Date.today().addMonths(-1);

    Test.startTest();
    SnapshotIndicadorJob.gravar(mes);
    Test.stopTest();

    for (Snapshot_Indicador__c s : [
      SELECT Periodo__c
      FROM Snapshot_Indicador__c
    ]) {
      Assert.areEqual(
        mes.toStartOfMonth(),
        s.Periodo__c,
        'A linha pertence ao mês apurado, não ao dia em que o job rodou.'
      );
    }
  }

  @IsTest
  static void rodarDuasVezesAtualizaEmVezDeDuplicar() {
    Date mes = Date.today().addMonths(-1);
    SnapshotIndicadorJob.gravar(mes);
    Integer depoisDaPrimeira = [SELECT COUNT() FROM Snapshot_Indicador__c];

    // A frequência do Butantã muda entre as duas execuções.
    update new Contact(
      Id = [SELECT Id FROM Contact WHERE LastName = 'Butanta Um' LIMIT 1]
      .Id,
      Frequencia_Escolar__c = 30
    );

    Test.startTest();
    SnapshotIndicadorJob.gravar(mes);
    Test.stopTest();

    Assert.areEqual(
      depoisDaPrimeira,
      [SELECT COUNT() FROM Snapshot_Indicador__c],
      'Reprocessar o mesmo mês não pode criar uma segunda série paralela.'
    );
    Assert.areEqual(
      30.0,
      valorDe('Frequencia_Nucleos', 'Butanta'),
      'A linha existente é atualizada com a apuração nova.'
    );
  }

  @IsTest
  static void indicadorSemValorNaoViraLinha() {
    // Sem nenhum egresso, não há percentual de colocação a fotografar.
    delete [SELECT Id FROM Contact WHERE Status_Beneficiario__c = 'Egresso'];

    Test.startTest();
    SnapshotIndicadorJob.gravar(Date.today().addMonths(-1));
    Test.stopTest();

    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Snapshot_Indicador__c
        WHERE Chave__c = 'Egressos_Empregados'
      ],
      'Fotografia vazia não é dado: melhor um buraco na série do que um zero inventado.'
    );
    Assert.isTrue(
      [
        SELECT COUNT()
        FROM Snapshot_Indicador__c
        WHERE Chave__c = 'Frequencia_Nucleos'
      ] > 0,
      'O indicador que TEM valor continua sendo gravado.'
    );
  }

  @IsTest
  static void baseVaziaNaoGravaNada() {
    delete [SELECT Id FROM Contact];

    Test.startTest();
    Integer gravadas = SnapshotIndicadorJob.gravar(Date.today().addMonths(-1));
    Test.stopTest();

    Assert.areEqual(0, gravadas);
    Assert.areEqual(0, [SELECT COUNT() FROM Snapshot_Indicador__c]);
  }

  @IsTest
  static void oJobAgendadoFotografaOMesQueFechou() {
    Test.startTest();
    String jobId = SnapshotIndicadorJob.agendar();
    // O schedule não dispara sozinho no teste: o stopTest executa o job.
    Test.stopTest();

    Assert.isNotNull(jobId);
    CronTrigger ct = [
      SELECT CronExpression, TimesTriggered
      FROM CronTrigger
      WHERE Id = :jobId
    ];
    Assert.areEqual(
      SnapshotIndicadorJob.CRON_MENSAL,
      ct.CronExpression,
      'A frequência mensal é a razão de isto ser Apex e não flow agendado.'
    );

    Date mesFechado = Date.today().addMonths(-1).toStartOfMonth();
    Assert.isTrue(
      [
        SELECT COUNT()
        FROM Snapshot_Indicador__c
        WHERE Periodo__c = :mesFechado
      ] > 0,
      'Rodando no dia 1, o job carimba o mês anterior — o que acabou de fechar.'
    );
  }
}