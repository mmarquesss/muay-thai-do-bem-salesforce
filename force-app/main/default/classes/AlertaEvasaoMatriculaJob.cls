/**
 * Alerta diário de evasão (MUA-104): toda matrícula ativa com
 * Faltas_Consecutivas__c no limiar ou acima gera UMA tarefa para quem cuida da
 * matrícula, sem repetir enquanto a tarefa anterior estiver aberta.
 *
 * O limiar (3 faltas seguidas sem justificativa) é a sugestão do plano e
 * precisa ser confirmado com o Instituto; muda-se só a constante.
 *
 * Agendar: System.schedule('MTDB - Alerta de evasao', '0 0 7 * * ?', new AlertaEvasaoMatriculaJob());
 */
public with sharing class AlertaEvasaoMatriculaJob implements Schedulable {
  /** Padrão; o valor vigente vem de ConfiguracaoMTDB.limiarFaltas(). */
    public static final Integer LIMIAR_FALTAS = ConfiguracaoMTDB.LIMIAR_PADRAO;
  public static final String ASSUNTO = 'Risco de evasão: faltas seguidas';

  public void execute(SchedulableContext ctx) {
    executar();
  }

  public static Integer executar() {
    Integer limiar = ConfiguracaoMTDB.limiarFaltas();
    List<Matricula__c> emRisco = [
      SELECT
        Id,
        Name,
        OwnerId,
        Faltas_Consecutivas__c,
        Jovem__c,
        Jovem__r.Name,
        Nucleo__c,
        Turma__c
      FROM Matricula__c
      WHERE Status__c = 'Ativa' AND Faltas_Consecutivas__c >= :limiar
      WITH SYSTEM_MODE
      LIMIT 2000
    ];
    if (emRisco.isEmpty())
      return 0;

    Set<Id> comTarefaAberta = new Set<Id>();
    for (Task t : [
      SELECT WhatId
      FROM Task
      WHERE
        WhatId IN :new Map<Id, Matricula__c>(emRisco).keySet()
        AND IsClosed = FALSE
        AND Subject = :ASSUNTO
      WITH SYSTEM_MODE
    ]) {
      comTarefaAberta.add(t.WhatId);
    }

    List<Task> novas = new List<Task>();
    for (Matricula__c m : emRisco) {
      if (comTarefaAberta.contains(m.Id))
        continue;
      novas.add(
        new Task(
          Subject = ASSUNTO,
          WhatId = m.Id,
          OwnerId = m.OwnerId,
          ActivityDate = Date.today().addDays(2),
          Priority = 'High',
          Status = 'Not Started',
          Description = m.Jovem__r.Name +
            ' (' +
            m.Name +
            ', ' +
            m.Nucleo__c +
            ' / ' +
            m.Turma__c +
            ') tem ' +
            m.Faltas_Consecutivas__c.intValue() +
            ' faltas seguidas sem justificativa. ' +
            'Fale com o jovem e com o responsável legal.'
        )
      );
    }
    if (!novas.isEmpty()) {
      Database.insert(novas, AccessLevel.SYSTEM_MODE);
    }
    return novas.size();
  }
}