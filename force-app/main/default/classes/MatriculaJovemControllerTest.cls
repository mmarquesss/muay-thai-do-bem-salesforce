@IsTest
private class MatriculaJovemControllerTest {
    /** Coordenacao de nucleo: o perfil que de fato matricula. */
    static User coordenador() {
        Profile p = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Salesforce' AND PermissionsModifyAllData = FALSE AND UserType = 'Standard' ORDER BY CreatedDate LIMIT 1];
        String sufixo = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        User u = new User(
            ProfileId = p.Id, LastName = 'Coordenacao', Alias = 'coord', Email = 'coord' + sufixo + '@example.invalid',
            Username = 'coord' + sufixo + '@mtdb.example.invalid', TimeZoneSidKey = 'America/Sao_Paulo',
            LocaleSidKey = 'pt_BR', LanguageLocaleKey = 'pt_BR', EmailEncodingKey = 'UTF-8'
        );
        insert u;
        List<PermissionSetAssignment> psas = new List<PermissionSetAssignment>();
        for (PermissionSet ps : [SELECT Id FROM PermissionSet WHERE Name = 'MTDB_Equipe_Programa']) {
            psas.add(new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id));
        }
        insert psas;
        return u;
    }

    private static String turmaValida() {
        return Matricula__c.Turma_Opcao__c.getDescribe()
            .getPicklistValues()[0].getValue();
    }

    static MatriculaJovemController.Dados dados() {
        MatriculaJovemController.Dados d = new MatriculaJovemController.Dados();
        d.jovemNome = 'Mariana';
        d.jovemSobrenome = 'Teste Souza';
        d.nascimento = Date.today().addYears(-14);
        d.jovemCpf = '52998224725';
        d.nucleo = 'Taboao da Serra';
        d.escola = 'EE Exemplo';
        d.turma = turmaValida();
        d.dataInicio = Date.today();
        d.responsavelNome = 'Rosangela';
        d.responsavelSobrenome = 'Teste Souza';
        d.responsavelCpf = '111.444.777-35';
        d.responsavelTelefone = '(11) 98888-7777';
        d.consentimento = true;
        d.autorizacaoImagem = false;
        return d;
    }

    @IsTest
    static void matriculaJovemComResponsavelEConsentimento() {
        System.runAs(coordenador()) {
            Test.startTest();
            MatriculaJovemController.Resultado r = MatriculaJovemController.matricular(dados());
            Test.stopTest();

            Assert.isNotNull(r.matriculaId);
            Assert.isTrue(r.numeroMatricula.startsWith('MAT-'), r.numeroMatricula);
        }
        Contact jovem = [
            SELECT RecordType.DeveloperName, CPF__c, Consentimento_LGPD__c, Consentimento_Versao_Termo__c,
                   Responsavel_Legal__c, AccountId, Responsavel_Legal__r.AccountId, Responsavel_Legal__r.RecordType.DeveloperName
            FROM Contact WHERE LastName = 'Teste Souza' AND FirstName = 'Mariana'
        ];
        Assert.areEqual('Beneficiario_Jovem', jovem.RecordType.DeveloperName);
        Assert.areEqual('529.982.247-25', jovem.CPF__c, 'CPF guardado no formato padrao.');
        Assert.isTrue(jovem.Consentimento_LGPD__c);
        Assert.isNotNull(jovem.Consentimento_Versao_Termo__c);
        Assert.areEqual('Responsavel_Legal', jovem.Responsavel_Legal__r.RecordType.DeveloperName);
        Assert.areEqual(jovem.Responsavel_Legal__r.AccountId, jovem.AccountId, 'Jovem e responsavel no mesmo Household.');
        Matricula__c m = [SELECT Status__c, Nucleo__c FROM Matricula__c WHERE Jovem__c = :jovem.Id];
        Assert.areEqual('Ativa', m.Status__c);
    }

    @IsTest
    static void semConsentimentoNaoMatricula() {
        MatriculaJovemController.Dados d = dados();
        d.consentimento = false;
        try {
            MatriculaJovemController.matricular(d);
            Assert.fail('Deveria recusar sem consentimento.');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('consentimento'), e.getMessage());
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Matricula__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Contact WHERE LastName = 'Teste Souza']);
    }

    @IsTest
    static void reaproveitaResponsavelExistentePeloCpf() {
        Contact existente = new Contact(FirstName = 'Rosangela', LastName = 'Teste Souza', CPF__c = '111.444.777-35',
            RecordTypeId = Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Responsavel_Legal').getRecordTypeId());
        insert existente;
        Contact achado = MatriculaJovemController.buscarResponsavel('11144477735');
        Assert.areEqual(existente.Id, achado.Id);

        MatriculaJovemController.Dados d = dados();
        d.responsavelId = achado.Id;
        MatriculaJovemController.matricular(d);
        Assert.areEqual(2, [SELECT COUNT() FROM Contact WHERE LastName = 'Teste Souza'], 'Nao pode duplicar o responsavel.');
    }

    @IsTest
    static void validacoesBasicas() {
        MatriculaJovemController.Dados d = dados();
        d.jovemCpf = '123';
        try { MatriculaJovemController.matricular(d); Assert.fail(); }
        catch (AuraHandledException e) { Assert.isTrue(e.getMessage().contains('CPF'), e.getMessage()); }
        d = dados(); d.nascimento = Date.today().addDays(3);
        try { MatriculaJovemController.matricular(d); Assert.fail(); }
        catch (AuraHandledException e) { Assert.isTrue(e.getMessage().contains('futuro'), e.getMessage()); }
        Assert.isNull(MatriculaJovemController.buscarResponsavel(''));
        MatriculaJovemController.Opcoes o = MatriculaJovemController.opcoes();
        Assert.isFalse(o.nucleos.isEmpty());
    }

    @IsTest
    static void semTurmaNaoMatricula() {
        MatriculaJovemController.Dados d = dados();
        d.turma = null;
        try {
            MatriculaJovemController.matricular(d);
            Assert.fail('Deveria recusar sem turma.');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('turma'), e.getMessage());
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Matricula__c]);
    }

    @IsTest
    static void campoAntigoAcompanhaATurmaEscolhida() {
        Id matriculaId = MatriculaJovemController.matricular(dados()).matriculaId;
        Matricula__c m = [SELECT Turma__c FROM Matricula__c WHERE Id = :matriculaId];
        Assert.areEqual(turmaValida(), m.Turma__c, 'A chamada usa Turma__c.');

        m.Turma_Opcao__c = null;
        update m;
        Assert.isNull([SELECT Turma__c FROM Matricula__c WHERE Id = :matriculaId].Turma__c,
            'Sem turma escolhida, a matricula sai da chamada.');
    }

    @IsTest
    static void turmaGravadaSoNoCampoAntigoNaoSePerde() {
        // Simula uma matricula antiga: so Turma__c preenchido.
        Id matriculaId = MatriculaJovemController.matricular(dados()).matriculaId;
        Id jovemId = [SELECT Jovem__c FROM Matricula__c WHERE Id = :matriculaId].Jovem__c;
        delete new Matricula__c(Id = matriculaId);
        Matricula__c m = new Matricula__c(Jovem__c = jovemId, Nucleo__c = 'Taboao da Serra', Turma__c = 'Turma antiga',
            Data_Inicio__c = Date.today(), Status__c = 'Ativa');
        insert m;
        m.Observacoes__c = 'Edicao em outro campo';
        update m;
        Assert.areEqual('Turma antiga', [SELECT Turma__c FROM Matricula__c WHERE Id = :m.Id].Turma__c);
    }
}
