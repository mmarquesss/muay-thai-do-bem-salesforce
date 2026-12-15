@IsTest
private class CadastroMTDBControllerTest {
    @IsTest
    static void devolveRecordTypesPorDeveloperName() {
        Map<String, Id> ids = CadastroMTDBController.recordTypes(new List<String>{ 'Opportunity', 'Inexistente__c' });
        Assert.isTrue(ids.containsKey('Opportunity.Doacao_Financeira'), String.valueOf(ids.keySet()));
        Assert.isTrue(CadastroMTDBController.recordTypes(null).isEmpty());
    }
}