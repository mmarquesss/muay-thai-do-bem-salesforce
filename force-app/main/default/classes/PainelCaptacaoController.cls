/**
 * Painel Captação (LWC): caixa recebido x meta, recebido por canal e por mês,
 * pipeline (promessa, nunca somada ao caixa), apadrinhamento sem baixa,
 * espécie/serviço à parte, origem, núcleo e parceiros a vencer. Substitui os
 * painéis padrão "Captação MTDB por canal" e "Painel de Captação".
 */
public with sharing class PainelCaptacaoController {
    static final Set<String> RT_DOACAO = new Set<String>{ 'Doacao_Financeira', 'Doacao_Material', 'Doacao_Servico' };
    static final Set<String> RT_ESPECIE = new Set<String>{ 'Doacao_Material', 'Doacao_Servico' };
    static final Set<String> ABERTAS = new Set<String>{ 'Prometida', 'Confirmada' };
    static final String[] NOMES_MES = new String[]{ 'jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez' };

    @AuraEnabled(cacheable=true)
    public static PainelDados.Painel carregar(Integer meses) {
        Integer janela = (meses == null || meses < 1 || meses > 24) ? 6 : meses;
        Date hoje = Date.today();
        Date inicioJanela = hoje.toStartOfMonth().addMonths(-(janela - 1));
        Date inicioMes = hoje.toStartOfMonth();
        PainelDados.Painel p = new PainelDados.Painel();

        // ---- Caixa: só Doacao_Financeira Recebida, pela data em que o dinheiro entrou
        Decimal recebidoMes = 0, recebidoJanela = 0;
        Map<String, Decimal> porCanal = new Map<String, Decimal>();
        Map<String, Decimal> porMes = new Map<String, Decimal>();
        for (Integer i = 0; i < janela; i++) {
            Date d = inicioJanela.addMonths(i);
            porMes.put(NOMES_MES[d.month() - 1] + '/' + String.valueOf(d.year()).right(2), 0);
        }
        for (Opportunity o : [
            SELECT Amount, Data_Recebimento__c, Campaign.Type
            FROM Opportunity
            WHERE RecordType.DeveloperName = 'Doacao_Financeira' AND StageName = 'Recebida'
              AND Data_Recebimento__c >= :inicioJanela AND Data_Recebimento__c <= :hoje
            WITH USER_MODE
            LIMIT 20000
        ]) {
            Decimal v = PainelDados.dec(o.Amount);
            recebidoJanela += v;
            if (o.Data_Recebimento__c >= inicioMes) recebidoMes += v;
            String canal = canal(o.Campaign == null ? null : o.Campaign.Type);
            porCanal.put(canal, (porCanal.containsKey(canal) ? porCanal.get(canal) : 0) + v);
            String chaveMes = NOMES_MES[o.Data_Recebimento__c.month() - 1] + '/' + String.valueOf(o.Data_Recebimento__c.year()).right(2);
            if (porMes.containsKey(chaveMes)) porMes.put(chaveMes, porMes.get(chaveMes) + v);
        }

        // ---- Pipeline (promessa)
        Decimal pipeline = 0;
        Map<String, Decimal> pipelinePorCanal = new Map<String, Decimal>();
        for (Opportunity o : [
            SELECT Amount, Campaign.Type FROM Opportunity
            WHERE RecordType.DeveloperName = 'Doacao_Financeira' AND StageName IN :ABERTAS
            WITH USER_MODE LIMIT 20000
        ]) {
            Decimal v = PainelDados.dec(o.Amount);
            pipeline += v;
            String canal = canal(o.Campaign == null ? null : o.Campaign.Type);
            pipelinePorCanal.put(canal, (pipelinePorCanal.containsKey(canal) ? pipelinePorCanal.get(canal) : 0) + v);
        }

        // ---- Apadrinhamento: parcelas vencidas sem baixa
        Decimal semBaixaValor = 0;
        Integer semBaixa = 0;
        PainelDados.Lista cobranca = new PainelDados.Lista('semBaixa', 'Parcelas de apadrinhamento sem baixa',
            'Nenhuma parcela vencida sem baixa.', 'Parcelas_Apadrinhamento_Sem_Baixa');
        for (Opportunity o : [
            SELECT Id, Name, Amount, CloseDate, Account.Name FROM Opportunity
            WHERE npe03__Recurring_Donation__c != null AND IsClosed = FALSE AND CloseDate < :hoje
            WITH USER_MODE ORDER BY CloseDate LIMIT 2000
        ]) {
            semBaixa++;
            semBaixaValor += PainelDados.dec(o.Amount);
            if (cobranca.linhas.size() < 8) {
                cobranca.linhas.add(new PainelDados.Linha(o.Id, o.Account == null ? o.Name : o.Account.Name,
                    'Venceu em ' + o.CloseDate.format(), moeda(o.Amount), 'aviso'));
            }
        }

        // ---- Espécie e serviço (nunca no total financeiro)
        Decimal especie = 0;
        for (AggregateResult ar : [
            SELECT SUM(Valor_Estimado_Especie__c) total FROM Opportunity
            WHERE RecordType.DeveloperName IN :RT_ESPECIE AND StageName = 'Recebida'
            WITH USER_MODE
        ]) {
            especie = PainelDados.dec(ar.get('total'));
        }

        Integer apadrinhamentos = [
            SELECT COUNT() FROM npe03__Recurring_Donation__c WHERE npsp__Status__c = 'Active' WITH USER_MODE
        ];

        Decimal meta = metaMensal();
        Decimal atingido = PainelDados.pct(recebidoMes, meta);
        p.kpis.add(new PainelDados.Kpi('recebidoMes', 'Recebido no mês', recebidoMes, 'moeda',
            meta == null ? 'doações financeiras com baixa' : (atingido + '% da meta de ' + moeda(meta)),
            atingido == null ? 'neutro' : (atingido >= 100 ? 'sucesso' : 'aviso'), 'Recursos_Recebidos_Por_Canal'));
        p.kpis.add(new PainelDados.Kpi('pipeline', 'Pipeline (promessa)', pipeline, 'moeda',
            'prometido e confirmado, ainda não é caixa', 'info', 'Pipeline_De_Captacao'));
        p.kpis.add(new PainelDados.Kpi('semBaixa', 'Parcelas sem baixa', semBaixa, 'inteiro',
            moeda(semBaixaValor) + ' a conferir no extrato', semBaixa == 0 ? 'sucesso' : 'aviso', 'Parcelas_Apadrinhamento_Sem_Baixa'));
        p.kpis.add(new PainelDados.Kpi('apadrinhamentos', 'Apadrinhamentos ativos', apadrinhamentos, 'inteiro',
            'doações recorrentes ativas', 'neutro', null));
        p.kpis.add(new PainelDados.Kpi('especie', 'Espécie e serviço', especie, 'moeda',
            'valor estimado, fora do total financeiro', 'neutro', 'Doacoes_Em_Especie_E_Servico'));

        PainelDados.Grafico gMes = new PainelDados.Grafico('porMes', 'Recebido por mês',
            'Últimos ' + janela + ' meses · só caixa', 'moeda', 'Recursos_Recebidos_Por_Canal');
        for (String m : porMes.keySet()) gMes.add(m, porMes.get(m), null);
        p.graficos.add(gMes);

        PainelDados.Grafico gCanal = new PainelDados.Grafico('porCanal', 'Recebido por canal',
            'Últimos ' + janela + ' meses · ' + moeda(recebidoJanela), 'moeda', 'Recursos_Recebidos_Por_Canal');
        for (String c : porCanal.keySet()) gCanal.add(c, porCanal.get(c), null);
        p.graficos.add(gCanal);

        PainelDados.Grafico gPipe = new PainelDados.Grafico('pipelineCanal', 'Pipeline por canal',
            'Promessa: nunca somar com o caixa', 'moeda', 'Pipeline_De_Captacao');
        for (String c : pipelinePorCanal.keySet()) gPipe.add(c, pipelinePorCanal.get(c), null);
        p.graficos.add(gPipe);

        PainelDados.Grafico gOrigem = new PainelDados.Grafico('origem', 'Origem das doações',
            'Valor ganho, todos os funis', 'moeda', 'Origem_Das_Doacoes');
        for (AggregateResult ar : [
            SELECT Origem_Captacao__c o, SUM(Amount) total FROM Opportunity WHERE IsWon = TRUE
            WITH USER_MODE GROUP BY Origem_Captacao__c
        ]) {
            gOrigem.add(PainelDados.rotuloPicklist(Opportunity.Origem_Captacao__c, (String) ar.get('o')), PainelDados.dec(ar.get('total')), null);
        }
        p.graficos.add(gOrigem);

        PainelDados.Grafico gNucleo = new PainelDados.Grafico('nucleo', 'Doações por núcleo beneficiado',
            'Valor ganho, todos os funis', 'moeda', 'Doacoes_Por_Nucleo_Beneficiado');
        for (AggregateResult ar : [
            SELECT Nucleo_Beneficiado__c n, SUM(Amount) total FROM Opportunity WHERE IsWon = TRUE
            WITH USER_MODE GROUP BY Nucleo_Beneficiado__c
        ]) {
            gNucleo.add(PainelDados.rotuloPicklist(Opportunity.Nucleo_Beneficiado__c, (String) ar.get('n')), PainelDados.dec(ar.get('total')), null);
        }
        p.graficos.add(gNucleo);

        PainelDados.Lista parceiros = new PainelDados.Lista('parceiros', 'Parceiros com vigência a vencer (90 dias)',
            'Nenhuma parceria vence nos próximos 90 dias.', 'Parceiros_Vigencia_A_Vencer');
        for (Account a : [
            SELECT Id, Name, Vigencia_Fim__c, Contrapartida__c FROM Account
            WHERE Vigencia_Fim__c >= :hoje AND Vigencia_Fim__c <= :hoje.addDays(90)
            WITH USER_MODE ORDER BY Vigencia_Fim__c LIMIT 8
        ]) {
            parceiros.linhas.add(new PainelDados.Linha(a.Id, a.Name,
                String.isBlank(a.Contrapartida__c) ? 'Sem contrapartida registrada' : a.Contrapartida__c.abbreviate(90),
                'vence ' + a.Vigencia_Fim__c.format(), 'aviso'));
        }
        p.listas.add(cobranca);
        p.listas.add(parceiros);

        p.relatorios = PainelDados.relatorios(new Set<String>{
            'Recursos_Recebidos_Por_Canal', 'Pipeline_De_Captacao', 'Parcelas_Apadrinhamento_Sem_Baixa',
            'Doacoes_Em_Especie_E_Servico', 'Parceiros_Vigencia_A_Vencer', 'Origem_Das_Doacoes', 'Doacoes_Por_Nucleo_Beneficiado'
        });
        return p;
    }

    private static String canal(String tipo) {
        return String.isBlank(tipo) ? 'Sem campanha' : PainelDados.rotuloPicklist(Campaign.Type, tipo);
    }

    @TestVisible
    private static Decimal metaMensal() {
        return ConfiguracaoMTDB.metaMensal();
    }

    private static String moeda(Decimal v) {
        return 'R$ ' + (v == null ? 0 : v).setScale(0).format();
    }
}