@IsTest
private class ChamadaTurmaControllerTest {
    @TestSetup
    static void setup() {
        Id rtJovem = Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Beneficiario_Jovem').getRecordTypeId();
        List<Contact> jovens = new List<Contact>();
        for (Integer i = 0; i < 3; i++) {
            jovens.add(new Contact(RecordTypeId = rtJovem, FirstName = 'Jovem' + i, LastName = 'Chamada',
                Nucleo__c = 'Butanta', Consentimento_LGPD__c = true));
        }
        insert jovens;
        List<Matricula__c> ms = new List<Matricula__c>();
        for (Contact c : jovens) {
            ms.add(new Matricula__c(Jovem__c = c.Id, Nucleo__c = 'Butanta', Turma__c = 'Turma 7B', Data_Inicio__c = Date.today().addMonths(-2), Status__c = 'Ativa'));
        }
        insert ms;
    }

    static List<ChamadaTurmaController.Linha> marcar(Date dia, String situacao) {
        List<ChamadaTurmaController.Linha> linhas = ChamadaTurmaController.carregar('Butanta', 'Turma 7B', dia).linhas;
        for (ChamadaTurmaController.Linha l : linhas) l.situacao = situacao;
        return linhas;
    }

    @IsTest
    static void carregaTurmaESalvaEmLoteSemDuplicar() {
        Assert.areEqual(new List<String>{ 'Turma 7B' }, ChamadaTurmaController.turmas('Butanta'));
        Date hoje = Date.today();
        Assert.areEqual(3, ChamadaTurmaController.salvar(marcar(hoje, 'presente'), hoje, 'Turma 7B'));
        // refazer a chamada do mesmo dia atualiza em vez de duplicar
        List<ChamadaTurmaController.Linha> linhas = marcar(hoje, 'falta');
        Assert.isNotNull(linhas[0].registroId, 'A chamada salva deve voltar carregada.');
        ChamadaTurmaController.salvar(linhas, hoje, 'Turma 7B');
        Assert.areEqual(3, [SELECT COUNT() FROM RegistroFrequencia__c]);
        Assert.areEqual(3, [SELECT COUNT() FROM RegistroFrequencia__c WHERE Presente__c = FALSE]);
    }

    @IsTest
    static void contaFaltasSeguidasEDisparaAlerta() {
        Date d0 = Date.today().addDays(-14);
        for (Integer i = 0; i < 3; i++) {
            Date dia = d0.addDays(i * 7);
            ChamadaTurmaController.salvar(marcar(dia, 'falta'), dia, 'Turma 7B');
        }
        for (Matricula__c m : [SELECT Faltas_Consecutivas__c FROM Matricula__c]) {
            Assert.areEqual(3, m.Faltas_Consecutivas__c);
        }
        Test.startTest();
        System.schedule('teste alerta evasao', '0 0 7 * * ?', new AlertaEvasaoMatriculaJob());
        Test.stopTest();
        Assert.areEqual(3, [SELECT COUNT() FROM Task WHERE Subject = :AlertaEvasaoMatriculaJob.ASSUNTO]);
        // nao repete enquanto houver tarefa aberta
        Assert.areEqual(0, AlertaEvasaoMatriculaJob.executar());

        // presenca zera o contador; justificada nao soma
        Date hoje = Date.today();
        ChamadaTurmaController.salvar(marcar(hoje, 'justificada'), hoje, 'Turma 7B');
        Assert.areEqual(3, [SELECT Faltas_Consecutivas__c FROM Matricula__c LIMIT 1].Faltas_Consecutivas__c);
        ChamadaTurmaController.salvar(marcar(hoje, 'presente'), hoje, 'Turma 7B');
        Assert.areEqual(0, [SELECT Faltas_Consecutivas__c FROM Matricula__c LIMIT 1].Faltas_Consecutivas__c);
    }

    @IsTest
    static void recusaEntradasInvalidas() {
        try { ChamadaTurmaController.carregar('Butanta', null, Date.today()); Assert.fail(); } catch (AuraHandledException e) {}
        try { ChamadaTurmaController.salvar(marcar(Date.today(), 'presente'), Date.today().addDays(1), 'Turma 7B'); Assert.fail(); }
        catch (AuraHandledException e) { Assert.isTrue(e.getMessage().contains('futura'), e.getMessage()); }
        try { ChamadaTurmaController.salvar(marcar(Date.today(), null), Date.today(), 'Turma 7B'); Assert.fail(); }
        catch (AuraHandledException e) { Assert.isTrue(e.getMessage().contains('Marque'), e.getMessage()); }
        ChamadaTurmaController.Chamada c = ChamadaTurmaController.carregar('Butanta', 'Turma 7B', Date.today());
        Assert.areEqual(3, c.linhas.size());
        Assert.isNull(c.frequenciaMesPct);
    }
}