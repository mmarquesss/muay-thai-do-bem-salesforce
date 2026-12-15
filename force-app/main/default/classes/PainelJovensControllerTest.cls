@IsTest
private class PainelJovensControllerTest {
    @IsTest
    static void calculaCoberturaFrequenciaERisco() {
        Id rt = Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Beneficiario_Jovem').getRecordTypeId();
        Contact matriculado = new Contact(RecordTypeId = rt, LastName = 'Painel A', Nucleo__c = 'Butanta', Status_Beneficiario__c = 'Ativo',
            Consentimento_LGPD__c = true, Birthdate = Date.today().addYears(-14));
        Contact semMatricula = new Contact(RecordTypeId = rt, LastName = 'Painel B', Nucleo__c = 'Butanta', Status_Beneficiario__c = 'Ativo');
        insert new List<Contact>{ matriculado, semMatricula };
        Matricula__c m = new Matricula__c(Jovem__c = matriculado.Id, Nucleo__c = 'Butanta', Turma__c = 'T1',
            Data_Inicio__c = Date.today().addMonths(-1), Status__c = 'Ativa', Faltas_Consecutivas__c = 4);
        insert m;
        insert new List<RegistroFrequencia__c>{
            new RegistroFrequencia__c(Matricula__c = m.Id, Data_Aula__c = Date.today().addDays(-7), Presente__c = true, Turma__c = 'T1'),
            new RegistroFrequencia__c(Matricula__c = m.Id, Data_Aula__c = Date.today().addDays(-1), Presente__c = false, Turma__c = 'T1')
        };

        PainelDados.Painel p = PainelJovensController.carregar(null);
        Map<String, PainelDados.Kpi> k = new Map<String, PainelDados.Kpi>();
        for (PainelDados.Kpi x : p.kpis) k.put(x.chave, x);
        Assert.areEqual(50.0, k.get('cobertura').valor, 'Um de dois jovens ativos matriculado.');
        Assert.areEqual(50.0, k.get('frequencia').valor);
        Assert.areEqual(1, k.get('risco').valor);
        Assert.areEqual(2, k.get('incompletos').valor, 'Os dois estao sem responsavel.');
        Assert.areEqual(1, p.listas[0].linhas.size());
        Assert.areEqual(5, p.graficos.size());

        PainelDados.Painel filtrado = PainelJovensController.carregar('Taboao da Serra');
        Assert.isNull(filtrado.kpis[0].valor, 'Sem jovens no nucleo filtrado.');
    }
}