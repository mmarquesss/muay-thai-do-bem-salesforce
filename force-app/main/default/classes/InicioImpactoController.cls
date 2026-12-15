/**
 * Alimenta o painel "Início & Impacto" (LWC inicioImpacto), compilado da tela
 * aprovada no Kyrios Design.
 *
 * Duas regras valem para a classe inteira:
 *
 * 1. Nenhum número é inventado. Quando a base não tem como responder um
 *    indicador, ele volta nulo e a tela desenha travessão — nunca um valor
 *    de exemplo herdado do protótipo.
 * 2. Toda meta vive em Meta_Painel__mdt. Mudar o alvo é editar o registro em
 *    Setup; não precisa de deploy nem de desenvolvedor.
 *
 * Definições de negócio acordadas com o cliente:
 *  - "Egresso empregado" é Situação Profissional em {Empregado CLT, Aprendiz,
 *    Estágio}. Autônomo fica de fora: renda informal não conta como colocação.
 *  - O limiar de frequência (75%) é o mesmo do flow Jovem_Frequencia_Baixa_Abre_Caso.
 *    Se um mudar, o outro muda junto.
 *  - A taxa de evasão do trimestre depende de Contact.Data_Desligamento__c.
 *    O Status diz QUE o jovem saiu; só a data diz QUANDO.
 */
public with sharing class InicioImpactoController {
  /** Público porque o SnapshotIndicadorJob apura o mesmo indicador: a
   *  definição de "egresso empregado" tem de existir em um lugar só. */
  public static final Set<String> OCUPACAO_EMPREGADO = new Set<String>{
    'Empregado CLT',
    'Aprendiz',
    'Estagio'
  };
  private static final Set<String> ESCOLA_SUPERIOR = new Set<String>{
    'Superior em curso',
    'Superior completo'
  };
  /** Público pelo mesmo motivo de OCUPACAO_EMPREGADO: a Ficha do Jovem
   *  (FichaJovemController) pinta o alerta de frequência com este limiar, e
   *  o flow Jovem_Frequencia_Baixa_Abre_Caso usa o mesmo número. Um jovem
   *  não pode estar "em risco" no painel e "em dia" na ficha dele. */
  public static final Decimal LIMIAR_FREQUENCIA = 75;
  private static final Integer TETO_ALERTAS = 200;
  private static final String ASSUNTO_ACIONAMENTO = 'Acionar família';

  // ------------------------------------------------------------------ DTOs

  public class Metrica {
    @AuraEnabled
    public Decimal valor;
    @AuraEnabled
    public Decimal meta;
    @AuraEnabled
    public String unidade; // Percentual | Contagem | Moeda
    @AuraEnabled
    public Boolean maiorEMelhor = true;
    @AuraEnabled
    public Decimal delta; // nulo = sem base de comparação
    @AuraEnabled
    public String deltaUnidade; // 'p.p.' | '%'
    @AuraEnabled
    public String deltaRotulo;
    @AuraEnabled
    public String semaforo; // No alvo | Atenção | Fora da meta
    @AuraEnabled
    public String tom; // success | warning | error
  }

  public class Indicador {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String indicador;
    @AuraEnabled
    public String valor;
    @AuraEnabled
    public String meta;
    @AuraEnabled
    public String periodo;
    @AuraEnabled
    public String semaforo;
    @AuraEnabled
    public String tomSemaforo;
  }

  public class Origem {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String origem;
    @AuraEnabled
    public Decimal valorMes;
    @AuraEnabled
    public Integer doacoes;
    /** Quanto a origem representa do arrecadado no mês. Ocupa, na tabela, o
     *  lugar que o protótipo reservava a "Meta" e "Variação" por origem —
     *  nenhuma das duas tem fonte: só existe meta do mês inteiro. */
    @AuraEnabled
    public Decimal percentual;
  }

  public class Alerta {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String jovem;
    @AuraEnabled
    public String nucleo;
    @AuraEnabled
    public Decimal frequencia;
    @AuraEnabled
    public String situacao;
    @AuraEnabled
    public String tomSituacao;
    @AuraEnabled
    public Date ultimoContato;
  }

  public class Opcao {
    @AuraEnabled
    public String label;
    @AuraEnabled
    public String value;
    public Opcao(String l, String v) {
      this.label = l;
      this.value = v;
    }
  }

  // Gate de evidência: o número que o painel afirma, acompanhado de onde ele
  // veio e das linhas que entraram na conta. A org não tem infraestrutura de
  // proveniência, então a evidência é construída da própria consulta — o que
  // é verificável, e basta para defender o número numa reunião de conselho.

  public class EvidenciaLinha {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String campo;
    @AuraEnabled
    public String valor;
  }
  public class Evidencia {
    @AuraEnabled
    public String afirmacao;
    @AuraEnabled
    public String fonte;
    @AuraEnabled
    public String referencia;
    @AuraEnabled
    public String coletadoEm;
    @AuraEnabled
    public String coletadoPor;
    @AuraEnabled
    public String considerados;
    @AuraEnabled
    public List<EvidenciaLinha> linhas = new List<EvidenciaLinha>();
  }

  public class Painel {
    @AuraEnabled
    public String periodo;
    @AuraEnabled
    public Integer diasRestantes;
    @AuraEnabled
    public Metrica jovensAtendidos;
    @AuraEnabled
    public Metrica frequencia;
    @AuraEnabled
    public Metrica evasao;
    @AuraEnabled
    public Metrica egressosEmpregados;
    @AuraEnabled
    public Metrica arrecadacao;
    @AuraEnabled
    public Decimal arrecadacaoAnoAnterior;
    @AuraEnabled
    public Decimal faltaParaMeta;
    @AuraEnabled
    public Decimal avancoMeta;
    @AuraEnabled
    public List<Indicador> indicadores = new List<Indicador>();
    @AuraEnabled
    public List<Origem> origens = new List<Origem>();
    @AuraEnabled
    public List<Alerta> alertas = new List<Alerta>();
    @AuraEnabled
    public String afirmacaoAlertas;
    @AuraEnabled
    public Evidencia evidenciaAlertas;
    @AuraEnabled
    public List<Opcao> opcoesNucleo = new List<Opcao>();
    @AuraEnabled
    public List<Opcao> opcoesSituacao = new List<Opcao>();
    /** Blocos que as permissões do usuário esconderam. Vazio = painel inteiro. */
    @AuraEnabled
    public List<String> restricoes = new List<String>();
  }

  // --------------------------------------------------------------- Entrada

  /**
   * Carrega o painel inteiro numa chamada só.
   *
   * @param nucleo   valor de Contact.Nucleo__c; vazio = todos os núcleos.
   * @param situacao valor de Contact.Status_Beneficiario__c; vazio = 'Ativo'.
   *                 Afeta o universo de "jovens atendidos" e de frequência;
   *                 evasão e egressos têm definição fixa e ignoram o filtro.
   */
  @AuraEnabled(cacheable=true)
  public static Painel carregar(String nucleo, String situacao) {
    try {
      Painel p = new Painel();
      Map<String, Meta_Painel__mdt> metas = Meta_Painel__mdt.getAll();

      Date hoje = Date.today();
      Date inicioMes = hoje.toStartOfMonth();
      Date fimMes = inicioMes.addMonths(1).addDays(-1);
      p.periodo = rotuloMes(hoje);
      p.diasRestantes =
        inicioMes.daysBetween(fimMes) - inicioMes.daysBetween(hoje);

      String situacaoAlvo = String.isBlank(situacao) ? 'Ativo' : situacao;
      String filtroNucleo = String.isBlank(nucleo) ? null : nucleo;

      // Cada indicador cai sozinho. Um usuário sem FLS num campo perde
      // aquele número — não o painel inteiro. O que ele não pode ver
      // vira travessão, e o rodapé diz quantos blocos ficaram ocultos.
      try {
        p.jovensAtendidos = beneficiarios(situacaoAlvo, filtroNucleo, metas);
      } catch (Exception e) {
        p.jovensAtendidos = indisponivel(
          metas.get('Jovens_Atendidos'),
          'Jovens atendidos',
          e,
          p
        );
      }
      try {
        p.frequencia = frequenciaMedia(situacaoAlvo, filtroNucleo, metas);
      } catch (Exception e) {
        p.frequencia = indisponivel(
          metas.get('Frequencia_Nucleos'),
          'Frequência',
          e,
          p
        );
      }
      try {
        p.evasao = taxaEvasao(filtroNucleo, metas);
      } catch (Exception e) {
        p.evasao = indisponivel(metas.get('Evasao_Trimestre'), 'Evasão', e, p);
      }
      try {
        p.egressosEmpregados = colocacaoEgressos(filtroNucleo, metas);
      } catch (Exception e) {
        p.egressosEmpregados = indisponivel(
          metas.get('Egressos_Empregados'),
          'Egressos empregados',
          e,
          p
        );
      }
      try {
        arrecadacaoDoMes(p, inicioMes, fimMes, metas);
      } catch (Exception e) {
        p.arrecadacao = indisponivel(
          metas.get('Arrecadacao_Mensal'),
          'Arrecadação',
          e,
          p
        );
      }
      try {
        p.indicadores = indicadores(filtroNucleo);
      } catch (Exception e) {
        registrarRestricao(p, 'Demais indicadores', e);
      }
      try {
        p.alertas = alertas(filtroNucleo);
        p.afirmacaoAlertas = afirmacao(
          p.alertas.size(),
          filtroNucleo,
          p.periodo
        );
        p.evidenciaAlertas = evidenciar(
          p.alertas,
          p.afirmacaoAlertas,
          p.jovensAtendidos == null ? null : p.jovensAtendidos.valor
        );
      } catch (Exception e) {
        registrarRestricao(p, 'Fila de evasão', e);
      }
      p.opcoesNucleo = opcoes(Contact.Nucleo__c);
      p.opcoesSituacao = opcoes(Contact.Status_Beneficiario__c);
      return p;
    } catch (Exception e) {
      // O AuraHandledException some com a causa no caminho até a tela.
      // Registrar antes de embrulhar é o que torna o erro diagnosticável.
      System.debug(
        LoggingLevel.ERROR,
        'InicioImpactoController.carregar falhou: ' +
          e.getTypeName() +
          ' — ' +
          e.getMessage() +
          ' @ ' +
          e.getStackTraceString()
      );
      throw new AuraHandledException(
        'Não foi possível carregar o painel: ' + e.getMessage()
      );
    }
  }

  /**
   * Abre uma tarefa de acionamento para cada jovem em alerta de frequência.
   * Idempotente no dia: jovem que já tem tarefa aberta de acionamento não
   * ganha outra — senão o botão vira uma fábrica de duplicata.
   */
  @AuraEnabled
  public static Integer acionarFamilias(List<Id> jovens) {
    if (jovens == null || jovens.isEmpty()) {
      return 0;
    }
    try {
      String prefixoAssunto = ASSUNTO_ACIONAMENTO + '%';
      Set<Id> jaAcionados = new Set<Id>();
      for (Task t : [
        SELECT WhoId
        FROM Task
        WHERE
          WhoId IN :jovens
          AND IsClosed = FALSE
          AND Subject LIKE :prefixoAssunto
        WITH USER_MODE
      ]) {
        jaAcionados.add(t.WhoId);
      }

      List<Task> novas = new List<Task>();
      for (Id jovem : jovens) {
        if (jaAcionados.contains(jovem)) {
          continue;
        }
        novas.add(
          new Task(
            WhoId = jovem,
            Subject = ASSUNTO_ACIONAMENTO + ' — frequência abaixo de 75%',
            Description = 'Aberta pelo painel Início & Impacto. ' +
              'Contatar a família e registrar o retorno nesta tarefa.',
            ActivityDate = Date.today().addDays(2),
            Priority = 'High',
            Status = 'Not Started'
          )
        );
      }
      if (!novas.isEmpty()) {
        insert as user novas;
      }
      return novas.size();
    } catch (Exception e) {
      throw new AuraHandledException(
        'Não foi possível abrir as tarefas de acionamento: ' + e.getMessage()
      );
    }
  }

  // ------------------------------------------------------------ Indicadores

  private static Metrica beneficiarios(
    String situacao,
    String nucleo,
    Map<String, Meta_Painel__mdt> metas
  ) {
    Metrica m = aplicarMeta(new Metrica(), metas.get('Jovens_Atendidos'));

    List<AggregateResult> r = (List<AggregateResult>) Database.query(
      'SELECT COUNT(Id) total FROM Contact WHERE Status_Beneficiario__c = :situacao' +
        (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
        ' WITH USER_MODE'
    );
    m.valor = (Decimal) r[0].get('total');

    // Base de comparação: quantos estavam no programa no fim do mês passado.
    Date corte = Date.today().toStartOfMonth().addDays(-1);
    List<AggregateResult> anterior = (List<AggregateResult>) Database.query(
      'SELECT COUNT(Id) total FROM Contact' +
        ' WHERE Data_Ingresso__c != NULL AND Data_Ingresso__c <= :corte' +
        ' AND (Data_Desligamento__c = NULL OR Data_Desligamento__c > :corte)' +
        (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
        ' WITH USER_MODE'
    );
    Decimal base = (Decimal) anterior[0].get('total');
    if (base != null && base > 0) {
      m.delta = ((m.valor - base) / base * 100).setScale(1);
      m.deltaUnidade = '%';
      m.deltaRotulo = 'vs. mês anterior';
    }
    return avaliar(m);
  }

  private static Metrica frequenciaMedia(
    String situacao,
    String nucleo,
    Map<String, Meta_Painel__mdt> metas
  ) {
    Metrica m = aplicarMeta(new Metrica(), metas.get('Frequencia_Nucleos'));
    List<AggregateResult> r = (List<AggregateResult>) Database.query(
      'SELECT AVG(Frequencia_Escolar__c) media FROM Contact' +
        ' WHERE Status_Beneficiario__c = :situacao AND Frequencia_Escolar__c != NULL' +
        (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
        ' WITH USER_MODE'
    );
    Decimal media = (Decimal) r[0].get('media');
    m.valor = media == null ? null : media.setScale(1);
    deltaPorFotografia(m, 'Frequencia_Nucleos', nucleo);
    return avaliar(m);
  }

  /**
   * Desligados no trimestre sobre o universo que havia no início dele.
   * Sem Data_Desligamento__c preenchida o indicador volta nulo — é o único
   * resultado honesto quando a base não registra a saída.
   */
  private static Metrica taxaEvasao(
    String nucleo,
    Map<String, Meta_Painel__mdt> metas
  ) {
    Metrica m = aplicarMeta(new Metrica(), metas.get('Evasao_Trimestre'));
    m.maiorEMelhor = false;

    Date hoje = Date.today();
    Integer mesInicioTri = (((hoje.month() - 1) / 3) * 3) + 1;
    Date inicioTri = Date.newInstance(hoje.year(), mesInicioTri, 1);

    List<AggregateResult> saidas = (List<AggregateResult>) Database.query(
      'SELECT COUNT(Id) total FROM Contact' +
        ' WHERE Status_Beneficiario__c = \'Desligado\'' +
        ' AND Data_Desligamento__c >= :inicioTri AND Data_Desligamento__c <= :hoje' +
        (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
        ' WITH USER_MODE'
    );
    List<AggregateResult> ativos = (List<AggregateResult>) Database.query(
      'SELECT COUNT(Id) total FROM Contact' +
        ' WHERE Status_Beneficiario__c IN (\'Ativo\', \'Afastado\')' +
        (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
        ' WITH USER_MODE'
    );

    Decimal saiu = (Decimal) saidas[0].get('total');
    Decimal ficou = (Decimal) ativos[0].get('total');
    Decimal universo = saiu + ficou;
    m.valor = universo > 0 ? (saiu / universo * 100).setScale(1) : null;
    return avaliar(m);
  }

  private static Metrica colocacaoEgressos(
    String nucleo,
    Map<String, Meta_Painel__mdt> metas
  ) {
    Metrica m = aplicarMeta(new Metrica(), metas.get('Egressos_Empregados'));
    Integer total = 0;
    Integer empregados = 0;

    String soql =
      'SELECT Situacao_Profissional__c ocupacao, COUNT(Id) total FROM Contact' +
      ' WHERE Status_Beneficiario__c = \'Egresso\'' +
      (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
      ' WITH USER_MODE GROUP BY Situacao_Profissional__c';

    for (AggregateResult r : (List<AggregateResult>) Database.query(soql)) {
      Integer qtd = (Integer) r.get('total');
      total += qtd;
      if (OCUPACAO_EMPREGADO.contains((String) r.get('ocupacao'))) {
        empregados += qtd;
      }
    }
    m.valor = total > 0
      ? (Decimal.valueOf(empregados) / total * 100).setScale(1)
      : null;
    deltaPorFotografia(m, 'Egressos_Empregados', nucleo);
    return avaliar(m);
  }

  /**
   * Varia\u00e7\u00e3o de um indicador de estado, contra a \u00faltima fotografia mensal.
   *
   * Frequ\u00eancia e colocação de egressos vivem em campos que são sobrescritos:
   * a única base de comparação possível é o Snapshot_Indicador__c. Enquanto o
   * job não tiver rodado pelo menos uma vez, o delta fica nulo e a tela
   * desenha travessão — que é a verdade, e não um zero disfarçado de
   * estabilidade.
   */
  private static void deltaPorFotografia(
    Metrica m,
    String chave,
    String nucleo
  ) {
    if (m.valor == null) {
      return;
    }
    Date limite = Date.today().toStartOfMonth();
    List<Snapshot_Indicador__c> fotos = [
      SELECT Valor__c, Periodo__c
      FROM Snapshot_Indicador__c
      WHERE
        Chave__c = :chave
        AND Periodo__c < :limite
        AND Valor__c != NULL
        AND Nucleo__c = :nucleo
      WITH USER_MODE
      ORDER BY Periodo__c DESC
      LIMIT 1
    ];
    if (fotos.isEmpty() || fotos[0].Valor__c == 0) {
      return;
    }
    Decimal anterior = fotos[0].Valor__c;

    // Indicador que JÁ é percentual varia em pontos percentuais. Dizer que
    // uma frequência de 85% para 88% "subiu 3,5%" é verdade aritmética e
    // mentira de leitura — quem lê entende 3,5 pontos.
    if (m.unidade == 'Percentual') {
      m.delta = (m.valor - anterior).setScale(1);
      m.deltaUnidade = 'p.p.';
    } else {
      m.delta = ((m.valor - anterior) / anterior * 100).setScale(1);
      m.deltaUnidade = '%';
    }
    m.deltaRotulo = 'vs. ' + rotuloMes(fotos[0].Periodo__c);
  }

  private static void arrecadacaoDoMes(
    Painel p,
    Date inicioMes,
    Date fimMes,
    Map<String, Meta_Painel__mdt> metas
  ) {
    Metrica m = aplicarMeta(new Metrica(), metas.get('Arrecadacao_Mensal'));
    Decimal total = 0;

    for (AggregateResult r : [
      SELECT RecordType.Name origem, SUM(Amount) valor, COUNT(Id) qtd
      FROM Opportunity
      WHERE IsWon = TRUE AND CloseDate >= :inicioMes AND CloseDate <= :fimMes
      WITH USER_MODE
      GROUP BY RecordType.Name
      ORDER BY SUM(Amount) DESC
    ]) {
      Decimal valor = (Decimal) r.get('valor');
      if (valor == null) {
        continue;
      }
      total += valor;
      Origem o = new Origem();
      o.origem = (String) r.get('origem');
      o.id = o.origem;
      o.valorMes = valor;
      o.doacoes = (Integer) r.get('qtd');
      p.origens.add(o);
    }

    // O percentual só fecha depois de somar todas as origens.
    for (Origem o : p.origens) {
      o.percentual = total == 0 ? null : (o.valorMes / total * 100).setScale(1);
    }

    m.valor = total;
    Date inicioAnoAnterior = inicioMes.addYears(-1);
    Date fimAnoAnterior = fimMes.addYears(-1);
    AggregateResult[] passado = [
      SELECT SUM(Amount) valor
      FROM Opportunity
      WHERE
        IsWon = TRUE
        AND CloseDate >= :inicioAnoAnterior
        AND CloseDate <= :fimAnoAnterior
      WITH USER_MODE
    ];
    p.arrecadacaoAnoAnterior = (Decimal) passado[0].get('valor');

    if (p.arrecadacaoAnoAnterior != null && p.arrecadacaoAnoAnterior > 0) {
      m.delta = ((total - p.arrecadacaoAnoAnterior) /
        p.arrecadacaoAnoAnterior *
        100)
        .setScale(1);
      m.deltaUnidade = '%';
      m.deltaRotulo =
        'vs. mesmo mês de ' + String.valueOf(inicioAnoAnterior.year());
    }
    if (m.meta != null && m.meta > 0) {
      p.avancoMeta = (total / m.meta * 100).setScale(0);
      p.faltaParaMeta = m.meta - total;
      if (p.faltaParaMeta < 0) {
        p.faltaParaMeta = 0;
      }
    }
    p.arrecadacao = avaliar(m);
  }

  private static List<Indicador> indicadores(String nucleo) {
    List<Indicador> linhas = new List<Indicador>();
    String ano = String.valueOf(Date.today().year());

    Integer superior = 0;
    Integer foraDaEscola = 0;
    Integer comEscolaridade = 0;
    String soql =
      'SELECT Situacao_Escolar__c etapa, COUNT(Id) total FROM Contact' +
      ' WHERE Status_Beneficiario__c IN (\'Ativo\', \'Egresso\')' +
      ' AND Situacao_Escolar__c != NULL' +
      (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
      ' WITH USER_MODE GROUP BY Situacao_Escolar__c';
    for (AggregateResult r : (List<AggregateResult>) Database.query(soql)) {
      Integer qtd = (Integer) r.get('total');
      String etapa = (String) r.get('etapa');
      comEscolaridade += qtd;
      if (ESCOLA_SUPERIOR.contains(etapa)) {
        superior += qtd;
      }
      if (etapa == 'Fora da escola') {
        foraDaEscola += qtd;
      }
    }
    linhas.add(
      linha(
        'Ensino superior (em curso ou concluído)',
        percentual(superior, comEscolaridade),
        null,
        'Acumulado'
      )
    );
    linhas.add(
      linha(
        'Jovens fora da escola',
        percentual(foraDaEscola, comEscolaridade),
        null,
        'Acumulado'
      )
    );

    Integer anoAtual = Date.today().year();
    linhas.add(
      linha(
        'Graduações CBMT no ano',
        String.valueOf(
          [
            SELECT COUNT()
            FROM Graduacao_CBMT__c
            WHERE CALENDAR_YEAR(CreatedDate) = :anoAtual
            WITH USER_MODE
          ]
        ),
        null,
        ano
      )
    );

    linhas.add(
      linha(
        'Doações recorrentes ativas',
        String.valueOf(
          [
            SELECT COUNT()
            FROM npe03__Recurring_Donation__c
            WHERE npe03__Open_Ended_Status__c = 'Open'
            WITH USER_MODE
          ]
        ),
        null,
        'Posição de hoje'
      )
    );

    return linhas;
  }

  private static List<Alerta> alertas(String nucleo) {
    List<Alerta> saida = new List<Alerta>();

    Decimal limiar = LIMIAR_FREQUENCIA;
    String soql =
      'SELECT Id, Name, Nucleo__c, Frequencia_Escolar__c, LastActivityDate' +
      ' FROM Contact WHERE Status_Beneficiario__c = \'Ativo\'' +
      ' AND Frequencia_Escolar__c != NULL AND Frequencia_Escolar__c < :limiar' +
      (nucleo == null ? '' : ' AND Nucleo__c = :nucleo') +
      ' WITH USER_MODE ORDER BY Frequencia_Escolar__c ASC LIMIT ' +
      TETO_ALERTAS;

    List<Contact> jovens = (List<Contact>) Database.query(soql);
    if (jovens.isEmpty()) {
      return saida;
    }

    String prefixoAssunto = ASSUNTO_ACIONAMENTO + '%';
    Set<Id> comTarefa = new Set<Id>();
    for (Task t : [
      SELECT WhoId
      FROM Task
      WHERE
        WhoId IN :jovens
        AND IsClosed = FALSE
        AND Subject LIKE :prefixoAssunto
      WITH USER_MODE
    ]) {
      comTarefa.add(t.WhoId);
    }

    Set<Id> comCaso = new Set<Id>();
    for (Case c : [
      SELECT ContactId
      FROM Case
      WHERE
        ContactId IN :jovens
        AND IsClosed = FALSE
        AND RecordType.DeveloperName = 'Risco_Evasao'
      WITH USER_MODE
    ]) {
      comCaso.add(c.ContactId);
    }

    for (Contact c : jovens) {
      Alerta a = new Alerta();
      a.id = c.Id;
      a.jovem = c.Name;
      a.nucleo = c.Nucleo__c;
      a.frequencia = c.Frequencia_Escolar__c;
      a.ultimoContato = c.LastActivityDate;
      // Token (success|warning|error), não classe CSS: quem escolhe como
      // pintar é a tela, e o Apex não tem de saber o nome da classe.
      if (comTarefa.contains(c.Id)) {
        a.situacao = 'Família acionada';
        a.tomSituacao = 'success';
      } else if (comCaso.contains(c.Id)) {
        a.situacao = 'Em acompanhamento';
        a.tomSituacao = 'warning';
      } else {
        a.situacao = 'Sem contato';
        a.tomSituacao = 'error';
      }
      saida.add(a);
    }
    return saida;
  }

  // ------------------------------------------------------------- Evidência

  private static String afirmacao(
    Integer quantos,
    String nucleo,
    String periodo
  ) {
    String onde = nucleo == null ? 'nos núcleos' : 'no núcleo ' + nucleo;
    String sujeito = quantos == 1
      ? '1 jovem está'
      : String.valueOf(quantos) + ' jovens estão';
    return sujeito +
      ' com frequência abaixo de ' +
      String.valueOf(LIMIAR_FREQUENCIA.setScale(0)) +
      '% ' +
      onde +
      ' em ' +
      periodo +
      '.';
  }

  /**
   * A evidência é a própria consulta: a fonte é o campo lido, a coleta é
   * agora, quem coletou é quem está olhando, e o dado bruto são as linhas
   * que entraram na conta. Nada aqui é declarado sem ter sido medido.
   */
  private static Evidencia evidenciar(
    List<Alerta> alertas,
    String afirmacao,
    Decimal considerados
  ) {
    Evidencia ev = new Evidencia();
    ev.afirmacao = afirmacao;
    ev.fonte = 'Salesforce — Contact.Frequencia_Escolar__c';
    ev.referencia =
      'Contact WHERE Status_Beneficiario__c = \'Ativo\'' +
      ' AND Frequencia_Escolar__c < ' +
      String.valueOf(LIMIAR_FREQUENCIA.setScale(0));
    ev.coletadoEm = Datetime.now().format('dd/MM/yyyy HH:mm');
    ev.coletadoPor = UserInfo.getName();
    // O denominador: sem ele, "5 jovens" não diz se é pouco ou muito.
    ev.considerados = considerados == null
      ? 'indisponível'
      : String.valueOf(considerados.setScale(0)) + ' jovens ativos';

    for (Alerta a : alertas) {
      EvidenciaLinha l = new EvidenciaLinha();
      l.id = a.id;
      l.campo = a.jovem;
      l.valor =
        (a.nucleo == null ? 'Sem núcleo' : a.nucleo) +
        ' — ' +
        String.valueOf(a.frequencia) +
        '%' +
        ' — ' +
        a.situacao;
      ev.linhas.add(l);
    }
    return ev;
  }

  // ----------------------------------------------------------------- Apoio

  /**
   * Indicador que o usuário não tem permissão de ver (ou que falhou).
   * Volta com a meta preenchida e o valor nulo: a tela desenha o alvo e um
   * travessão no lugar do número, em vez de fingir um zero.
   */
  private static Metrica indisponivel(
    Meta_Painel__mdt registro,
    String rotulo,
    Exception e,
    Painel p
  ) {
    registrarRestricao(p, rotulo, e);
    return aplicarMeta(new Metrica(), registro);
  }

  private static void registrarRestricao(Painel p, String rotulo, Exception e) {
    System.debug(
      LoggingLevel.WARN,
      'Painel Início & Impacto — "' +
        rotulo +
        '" indisponível para ' +
        UserInfo.getUsername() +
        ': ' +
        e.getTypeName() +
        ' — ' +
        e.getMessage()
    );
    p.restricoes.add(rotulo);
  }

  private static Metrica aplicarMeta(Metrica m, Meta_Painel__mdt registro) {
    if (registro != null) {
      m.meta = registro.Valor__c;
      m.unidade = registro.Unidade__c;
      m.maiorEMelhor = registro.Maior_e_melhor__c;
    }
    return m;
  }

  private static Metrica avaliar(Metrica m) {
    if (m.valor == null || m.meta == null || m.meta == 0) {
      return m;
    }
    Decimal razao = m.maiorEMelhor
      ? m.valor / m.meta
      : (m.valor == 0 ? 2 : m.meta / m.valor);

    if (razao >= 1) {
      m.semaforo = 'No alvo';
      m.tom = 'success';
    } else if (razao >= 0.9) {
      m.semaforo = 'Atenção';
      m.tom = 'warning';
    } else {
      m.semaforo = 'Fora da meta';
      m.tom = 'error';
    }
    return m;
  }

  private static Indicador linha(
    String nome,
    String valor,
    String meta,
    String periodo
  ) {
    Indicador i = new Indicador();
    i.id = nome;
    i.indicador = nome;
    i.valor = valor;
    i.meta = meta == null ? '—' : meta;
    i.periodo = periodo;
    i.semaforo = '—';
    return i;
  }

  private static String percentual(Integer parte, Integer todo) {
    if (todo == null || todo == 0) {
      return '—';
    }
    return (Decimal.valueOf(parte) / todo * 100).setScale(1) + '%';
  }

  private static List<Opcao> opcoes(Schema.SObjectField campo) {
    List<Opcao> saida = new List<Opcao>{ new Opcao('Todos', '') };
    for (Schema.PicklistEntry e : campo.getDescribe().getPicklistValues()) {
      if (e.isActive()) {
        saida.add(new Opcao(e.getLabel(), e.getValue()));
      }
    }
    return saida;
  }

  private static String rotuloMes(Date d) {
    List<String> meses = new List<String>{
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro'
    };
    return meses[d.month() - 1] + '/' + String.valueOf(d.year());
  }
}