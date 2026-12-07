delete [SELECT Id FROM Leilao_Lance__c];
List<Leilao_Lote__c> lotes = [SELECT Id FROM Leilao_Lote__c];
for (Leilao_Lote__c l : lotes) {
    l.Maior_Lance__c = null;
    l.Total_Lances__c = 0;
    l.Lider__c = null;
}
update lotes;
System.debug('Lances apagados e lotes zerados com sucesso: ' + lotes.size());
