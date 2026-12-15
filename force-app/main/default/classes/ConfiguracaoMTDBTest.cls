@IsTest
private class ConfiguracaoMTDBTest {
    static User adminInterno() {
        Profile p = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Salesforce' AND PermissionsModifyAllData = FALSE AND UserType = 'Standard' ORDER BY CreatedDate LIMIT 1];
        String s = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        User u = new User(ProfileId = p.Id, LastName = 'Admin Interno', Alias = 'admint', Email = 'adm' + s + '@example.invalid',
            Username = 'adm' + s + '@mtdb.example.invalid', TimeZoneSidKey = 'America/Sao_Paulo', LocaleSidKey = 'pt_BR',
            LanguageLocaleKey = 'pt_BR', EmailEncodingKey = 'UTF-8');
        insert u;
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'MTDB_Admin_Interno'].Id);
        return u;
    }

    @IsTest
    static void usaPadroesQuandoVazio() {
        ConfiguracaoMTDB.Dados d = ConfiguracaoMTDB.obter();
        Assert.areEqual(ApoiadorService.VERSAO_TERMO, d.versaoTermo);
        Assert.areEqual(ConfiguracaoMTDB.LIMIAR_PADRAO, d.limiarFaltas);
        Assert.areEqual('CNPJ', d.tipoChavePix);
    }

    @IsTest
    static void salvaEPassaAValerNoSistema() {
        System.runAs(adminInterno()) {
        ConfiguracaoMTDB.Dados d = ConfiguracaoMTDB.obter();
        d.chavePix = '12.345.678/0001-90';
        d.versaoTermo = 'v2.0-2027';
        d.textoTermo = 'Termo de teste.';
        d.limiarFaltas = 4;
        d.metaArrecadacaoMensal = 25000;
        ConfiguracaoMTDB.Dados salvo = ConfiguracaoMTDB.salvar(d);
        Assert.areEqual('12.345.678/0001-90', salvo.chavePix);
        Assert.areEqual(4, ConfiguracaoMTDB.limiarFaltas());
        Assert.areEqual(25000, ConfiguracaoMTDB.metaMensal());
        Assert.areEqual('v2.0-2027', PortalApoioController.configuracao().versaoTermo);
        }
    }

    @IsTest
    static void recusaValoresInvalidos() {
        System.runAs(adminInterno()) {
        ConfiguracaoMTDB.Dados d = ConfiguracaoMTDB.obter();
        d.limiarFaltas = 0;
        try { ConfiguracaoMTDB.salvar(d); Assert.fail(); } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('limiar'), e.getMessage());
        }
        d.limiarFaltas = 3;
        d.textoTermo = 'x'.repeat(300);
        try { ConfiguracaoMTDB.salvar(d); Assert.fail(); } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('255'), e.getMessage());
        }
        }
    }
}