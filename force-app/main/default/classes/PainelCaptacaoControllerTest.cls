@IsTest
private class PainelCaptacaoControllerTest {
    static Id rt(String n) {
        return Opportunity.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get(n).getRecordTypeId();
    }

    @IsTest
    static void separaCaixaDePromessaEEspecie() {
        Account a = new Account(Name = 'Parceiro Painel', Vigencia_Fim__c = Date.today().addDays(30), Contrapartida__c = 'Logo na camiseta');
        insert a;
        Campaign c = new Campaign(Name = 'Canal teste', Type = 'Leilao', IsActive = true);
        insert c;
        insert new List<Opportunity>{
            new Opportunity(Name = 'Recebida', AccountId = a.Id, RecordTypeId = rt('Doacao_Financeira'), StageName = 'Recebida',
                CloseDate = Date.today(), Amount = 300, Data_Recebimento__c = Date.today(), Forma_Recebimento__c = 'Pix', CampaignId = c.Id),
            new Opportunity(Name = 'Prometida', AccountId = a.Id, RecordTypeId = rt('Doacao_Financeira'), StageName = 'Prometida',
                CloseDate = Date.today().addDays(10), Amount = 1000, CampaignId = c.Id),
            new Opportunity(Name = 'Material', AccountId = a.Id, RecordTypeId = rt('Doacao_Material'), StageName = 'Recebida',
                CloseDate = Date.today(), Valor_Estimado_Especie__c = 250, Data_Recebimento__c = Date.today(),
                Forma_Recebimento__c = 'Especie ou material', CampaignId = c.Id)
        };

        PainelDados.Painel p = PainelCaptacaoController.carregar(6);
        Map<String, PainelDados.Kpi> k = new Map<String, PainelDados.Kpi>();
        for (PainelDados.Kpi x : p.kpis) k.put(x.chave, x);
        Assert.areEqual(300, k.get('recebidoMes').valor, 'Caixa = so Doacao_Financeira recebida.');
        Assert.areEqual(1000, k.get('pipeline').valor, 'Promessa fica fora do caixa.');
        Assert.areEqual(250, k.get('especie').valor, 'Especie fica a parte.');
        Assert.areEqual(6, p.graficos[0].barras.size(), 'Um ponto por mes da janela.');
        Assert.areEqual(1, p.listas[1].linhas.size(), 'Parceiro vencendo em 30 dias.');
        Assert.areEqual(6, PainelCaptacaoController.carregar(null).graficos[0].barras.size());
    }
}