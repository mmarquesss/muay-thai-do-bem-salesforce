/**
 * Guarda, uma vez por mês, os indicadores que a base só conhece no presente.
 *
 * Frequência escolar e situação profissional são campos de ESTADO: quando o
 * educador atualiza a frequência de um jovem, o valor de ontem é sobrescrito e
 * desaparece. Sem esta fotografia, a pergunta "a frequência melhorou?" não tem
 * resposta possível — nem hoje, nem daqui a cinco anos.
 *
 * Os demais indicadores do painel NÃO entram aqui de propósito: jovens
 * atendidos, evasão e arrecadação são reconstruíveis a partir de datas
 * (Data_Ingresso__c, Data_Desligamento__c, CloseDate). Fotografar o que já é
 * reconstruível só criaria uma segunda versão da verdade.
 *
 * Roda como job agendado — flow agendado não oferece frequência mensal.
 * Agendar uma vez, em Apex anônimo: SnapshotIndicadorJob.agendar();
 */
public without sharing class SnapshotIndicadorJob implements Schedulable {
  /** 01:10 do dia 1 de cada mês. */
  public static final String CRON_MENSAL = '0 10 1 1 * ? *';
  public static final String NOME_JOB = 'MTDB — Fotografia mensal de indicadores';

  public void execute(SchedulableContext ctx) {
    // Roda no dia 1 e carimba o mês que acabou de fechar.
    gravar(Date.today().addMonths(-1));
  }

  public static String agendar() {
    return System.schedule(NOME_JOB, CRON_MENSAL, new SnapshotIndicadorJob());
  }

  /**
   * Apura e grava a fotografia de um mês.
   *
   * O valor apurado é o do INSTANTE da execução — é o mais próximo do
   * fechamento que a base permite, já que o histórico não existe. Rodar de
   * novo o mesmo mês atualiza a linha (upsert por chave única) em vez de
   * duplicar a série.
   *
   * @return quantas linhas foram gravadas.
   */
  public static Integer gravar(Date mes) {
    Date periodo = mes.toStartOfMonth();

    List<String> recortes = new List<String>{ null };
    for (
      Schema.PicklistEntry e : Contact.Nucleo__c.getDescribe()
        .getPicklistValues()
    ) {
      if (e.isActive()) {
        recortes.add(e.getValue());
      }
    }

    List<Snapshot_Indicador__c> linhas = new List<Snapshot_Indicador__c>();
    for (String nucleo : recortes) {
      // Indicador sem valor no mês não vira linha: uma fotografia vazia
      // não é um dado, e poluiria a série com buracos disfarçados de zero.
      acrescentar(
        linhas,
        'Frequencia_Nucleos',
        periodo,
        nucleo,
        frequencia(nucleo)
      );
      acrescentar(
        linhas,
        'Egressos_Empregados',
        periodo,
        nucleo,
        egressos(nucleo)
      );
    }
    if (linhas.isEmpty()) {
      return 0;
    }
    upsert linhas Chave_Unica__c;
    return linhas.size();
  }

  // ------------------------------------------------------------------ Apuração

  private static Decimal frequencia(String nucleo) {
    String soql =
      'SELECT AVG(Frequencia_Escolar__c) media FROM Contact' +
      ' WHERE Status_Beneficiario__c = \'Ativo\' AND Frequencia_Escolar__c != NULL' +
      (nucleo == null ? '' : ' AND Nucleo__c = :nucleo');
    AggregateResult r = ((List<AggregateResult>) Database.query(soql))[0];
    Decimal media = (Decimal) r.get('media');
    return media == null ? null : media.setScale(1);
  }

  private static Decimal egressos(String nucleo) {
    Integer total = 0;
    Integer empregados = 0;
    String soql =
      'SELECT Situacao_Profissional__c ocupacao, COUNT(Id) total FROM Contact' +
      ' WHERE Status_Beneficiario__c = \'Egresso\'' +
      (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
      ' GROUP BY Situacao_Profissional__c';

    for (AggregateResult r : (List<AggregateResult>) Database.query(soql)) {
      Integer qtd = (Integer) r.get('total');
      total += qtd;
      // A definição de "egresso empregado" mora no controller, e só lá.
      if (
        InicioImpactoController.OCUPACAO_EMPREGADO.contains(
          (String) r.get('ocupacao')
        )
      ) {
        empregados += qtd;
      }
    }
    return total == 0
      ? null
      : (Decimal.valueOf(empregados) / total * 100).setScale(1);
  }

  private static void acrescentar(
    List<Snapshot_Indicador__c> destino,
    String chave,
    Date periodo,
    String nucleo,
    Decimal valor
  ) {
    if (valor == null) {
      return;
    }
    destino.add(
      new Snapshot_Indicador__c(
        Chave__c = chave,
        Periodo__c = periodo,
        Nucleo__c = nucleo,
        Valor__c = valor,
        Chave_Unica__c = chave +
          '|' +
          String.valueOf(periodo) +
          '|' +
          (nucleo == null ? '*' : nucleo)
      )
    );
  }
}