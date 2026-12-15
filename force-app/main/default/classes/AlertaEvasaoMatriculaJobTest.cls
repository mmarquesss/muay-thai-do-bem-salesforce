@IsTest
private class AlertaEvasaoMatriculaJobTest {
    @IsTest
    static void semRiscoNaoCriaTarefa() {
        Assert.areEqual(0, AlertaEvasaoMatriculaJob.executar());
    }

    @IsTest
    static void matriculaEncerradaNaoGeraAlerta() {
        Id rtJovem = Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Beneficiario_Jovem').getRecordTypeId();
        Contact c = new Contact(RecordTypeId = rtJovem, LastName = 'Alerta', Nucleo__c = 'Butanta', Consentimento_LGPD__c = true);
        insert c;
        insert new Matricula__c(Jovem__c = c.Id, Nucleo__c = 'Butanta', Turma__c = 'T', Data_Inicio__c = Date.today(),
            Status__c = 'Encerrada', Data_Saida__c = Date.today(), Motivo_Saida__c = 'Evasao', Faltas_Consecutivas__c = 5);
        Assert.areEqual(0, AlertaEvasaoMatriculaJob.executar());
    }
}