/**
 * Transparência do Instituto, mostrada na área logada do portal.
 *
 * Só números AGREGADOS (contagens e somas): nenhum nome, contato ou dado de
 * jovem sai daqui. Roda em SYSTEM_MODE porque o apoiador logado não enxerga os
 * registros de origem; justamente por isso a classe nunca devolve registro.
 * Mesmas regras dos painéis internos: caixa é só doação financeira Recebida,
 * espécie e serviço ficam à parte, horas só contam depois de aprovadas.
 */
public with sharing class PortalTransparenciaController {
  static final String[] NOMES_MES = new List<String>{
    'jan',
    'fev',
    'mar',
    'abr',
    'mai',
    'jun',
    'jul',
    'ago',
    'set',
    'out',
    'nov',
    'dez'
  };

  @AuraEnabled(cacheable=true)
  public static PainelDados.Painel carregar() {
    if (Auth.CommunitiesUtil.isGuestUser()) {
      throw new AuraHandledException(
        'Entre no portal para ver a transparência do Instituto.'
      );
    }
    Date hoje = Date.today();
    Date inicio12 = hoje.toStartOfMonth().addMonths(-11);
    Date inicioAno = Date.newInstance(hoje.year(), 1, 1);
    PainelDados.Painel p = new PainelDados.Painel();

    // ---- Jovens atendidos
    Integer jovens = [
      SELECT COUNT()
      FROM Contact
      WHERE
        RecordType.DeveloperName = 'Beneficiario_Jovem'
        AND Status_Beneficiario__c = 'Ativo'
      WITH SYSTEM_MODE
    ];
    PainelDados.Grafico porNucleo = new PainelDados.Grafico(
      'nucleo',
      'Jovens ativos por núcleo',
      'matrículas ativas hoje',
      'inteiro',
      null
    );
    for (AggregateResult ar : [
      SELECT Nucleo__c nucleo, COUNT(Id) n
      FROM Matricula__c
      WHERE Status__c = 'Ativa'
      WITH SYSTEM_MODE
      GROUP BY Nucleo__c
    ]) {
      porNucleo.add(
        PainelDados.rotuloPicklist(
          Matricula__c.Nucleo__c,
          (String) ar.get('nucleo')
        ),
        (Decimal) ar.get('n'),
        null
      );
    }

    // ---- Frequência média nos últimos 90 dias
    Decimal presentes = 0, aulas = 0;
    for (AggregateResult ar : [
      SELECT Presente__c presente, COUNT(Id) n
      FROM RegistroFrequencia__c
      WHERE Data_Aula__c >= :hoje.addDays(-90)
      WITH SYSTEM_MODE
      GROUP BY Presente__c
    ]) {
      Decimal n = (Decimal) ar.get('n');
      aulas += n;
      if ((Boolean) ar.get('presente'))
        presentes += n;
    }
    Decimal frequencia = PainelDados.pct(presentes, aulas);

    Integer graduacoes = [
      SELECT COUNT()
      FROM Graduacao_CBMT__c
      WHERE Resultado__c = 'Aprovado' AND Data_Exame__c >= :inicioAno
      WITH SYSTEM_MODE
    ];

    // ---- Recursos recebidos (caixa) nos últimos 12 meses
    Map<String, Decimal> porMes = new Map<String, Decimal>();
    for (Integer i = 0; i < 12; i++) {
      Date d = inicio12.addMonths(i);
      porMes.put(rotuloMes(d), 0);
    }
    Decimal recebido12 = 0, recebidoAno = 0;
    for (AggregateResult ar : [
      SELECT
        CALENDAR_YEAR(Data_Recebimento__c) ano,
        CALENDAR_MONTH(Data_Recebimento__c) mes,
        SUM(Amount) total
      FROM Opportunity
      WHERE
        RecordType.DeveloperName = 'Doacao_Financeira'
        AND StageName = 'Recebida'
        AND Data_Recebimento__c >= :inicio12
        AND Data_Recebimento__c <= :hoje
      WITH SYSTEM_MODE
      GROUP BY
        CALENDAR_YEAR(Data_Recebimento__c),
        CALENDAR_MONTH(Data_Recebimento__c)
    ]) {
      Date d = Date.newInstance(
        (Integer) ar.get('ano'),
        (Integer) ar.get('mes'),
        1
      );
      Decimal v = PainelDados.dec(ar.get('total'));
      recebido12 += v;
      if (d.year() == hoje.year())
        recebidoAno += v;
      String chave = rotuloMes(d);
      if (porMes.containsKey(chave))
        porMes.put(chave, porMes.get(chave) + v);
    }
    PainelDados.Grafico mensal = new PainelDados.Grafico(
      'recebidoMes',
      'Doações recebidas por mês',
      'últimos 12 meses, só o que entrou no caixa',
      'moeda',
      null
    );
    for (String m : porMes.keySet())
      mensal.add(m, porMes.get(m), null);

    // ---- De onde vem o recurso (tipo de campanha)
    PainelDados.Grafico origem = new PainelDados.Grafico(
      'origem',
      'De onde vêm as doações',
      'últimos 12 meses',
      'moeda',
      null
    );
    for (AggregateResult ar : [
      SELECT Campaign.Type tipo, SUM(Amount) total
      FROM Opportunity
      WHERE
        RecordType.DeveloperName = 'Doacao_Financeira'
        AND StageName = 'Recebida'
        AND Data_Recebimento__c >= :inicio12
        AND Data_Recebimento__c <= :hoje
      WITH SYSTEM_MODE
      GROUP BY Campaign.Type
    ]) {
      String tipo = (String) ar.get('tipo');
      origem.add(
        tipo == null
          ? 'Doação direta'
          : PainelDados.rotuloPicklist(Campaign.Type, tipo),
        (Decimal) ar.get('total'),
        null
      );
    }

    Decimal especie = 0;
    for (AggregateResult ar : [
      SELECT SUM(Valor_Estimado_Especie__c) total
      FROM Opportunity
      WHERE
        RecordType.DeveloperName IN ('Doacao_Material', 'Doacao_Servico')
        AND StageName = 'Recebida'
        AND Data_Recebimento__c >= :inicio12
      WITH SYSTEM_MODE
    ]) {
      especie = PainelDados.dec(ar.get('total'));
    }

    Integer padrinhos = [
      SELECT COUNT()
      FROM npe03__Recurring_Donation__c
      WHERE npsp__Status__c = 'Active'
      WITH SYSTEM_MODE
    ];

    // ---- Voluntariado (só horas aprovadas)
    Decimal horas = 0;
    Set<Id> voluntarios = new Set<Id>();
    for (AggregateResult ar : [
      SELECT Voluntario__c v, SUM(Horas__c) h
      FROM Hora_Voluntariado__c
      WHERE Status__c = 'Aprovada' AND Data__c >= :inicio12
      WITH SYSTEM_MODE
      GROUP BY Voluntario__c
    ]) {
      horas += PainelDados.dec(ar.get('h'));
      voluntarios.add((Id) ar.get('v'));
    }

    p.kpis.add(
      new PainelDados.Kpi(
        'jovens',
        'Jovens atendidos',
        jovens,
        'inteiro',
        'beneficiários ativos hoje',
        'info',
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'frequencia',
        'Frequência nos treinos',
        frequencia,
        'percentual',
        'média dos últimos 90 dias',
        frequencia == null
          ? 'neutro'
          : (frequencia >= 75 ? 'sucesso' : 'aviso'),
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'graduacoes',
        'Graduações no ano',
        graduacoes,
        'inteiro',
        'exames CBMT aprovados em ' + hoje.year(),
        'info',
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'recebidoAno',
        'Doações recebidas no ano',
        recebidoAno,
        'moeda',
        'caixa de ' + hoje.year() + '; 12 meses: ' + moeda(recebido12),
        'sucesso',
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'padrinhos',
        'Apadrinhamentos ativos',
        padrinhos,
        'inteiro',
        'doações mensais em dia ou em andamento',
        'info',
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'especie',
        'Materiais e serviços doados',
        especie,
        'moeda',
        'valor estimado, fora do caixa (12 meses)',
        'neutro',
        null
      )
    );
    p.kpis.add(
      new PainelDados.Kpi(
        'horas',
        'Horas de voluntariado',
        horas,
        'inteiro',
        voluntarios.size() + ' voluntários nos últimos 12 meses',
        'info',
        null
      )
    );
    p.graficos.add(mensal);
    p.graficos.add(origem);
    p.graficos.add(porNucleo);
    return p;
  }

  static String rotuloMes(Date d) {
    return NOMES_MES[d.month() - 1] + '/' + String.valueOf(d.year()).right(2);
  }

  static String moeda(Decimal v) {
    Decimal x = v == null ? 0 : v.setScale(2);
    return 'R$ ' + x.format();
  }
}