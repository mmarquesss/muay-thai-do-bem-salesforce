@IsTest
private class ApoiadorServiceTest {
    private static ApoiadorService.Inscricao inscricaoValida() {
        ApoiadorService.Inscricao dados = new ApoiadorService.Inscricao();
        dados.nome = 'Joana Ribeiro Pacheco';
        dados.whatsapp = '(21) 98888-7777';
        dados.email = 'joana@exemplo.com.br';
        dados.consentimento = true;
        dados.formasDeApoio = new List<String>{ 'Doacao_Mensal' };
        return dados;
    }

    private static Lead leadPorTelefone(String telefone) {
        return [
            SELECT Id, OwnerId, FirstName, LastName, Company, MobilePhone, Email, Status,
                   LeadSource, Canal_Preferido__c, Tipo_de_Apoiador__c, Segmento__c,
                   Formas_de_Apoio__c, Plano_Interesse__c, Consentimento_LGPD__c, Data_Consentimento__c
            FROM Lead
            WHERE MobilePhone = :telefone
            LIMIT 1
        ];
    }

    @IsTest
    static void gravaPlanoValidoAceitaVazioERecusaPlanoInexistente() {
        ApoiadorService.Inscricao comPlano = inscricaoValida();
        comPlano.plano = 'Padrinho';
        ApoiadorService.registrar(comPlano);
        Assert.areEqual('Padrinho', leadPorTelefone('(21) 98888-7777').Plano_Interesse__c);

        ApoiadorService.Inscricao semPlano = inscricaoValida();
        semPlano.whatsapp = '(21) 97777-6666';
        semPlano.plano = '';
        ApoiadorService.registrar(semPlano);
        Assert.isNull(leadPorTelefone('(21) 97777-6666').Plano_Interesse__c);

        ApoiadorService.Inscricao invalido = inscricaoValida();
        invalido.whatsapp = '(21) 96666-5555';
        invalido.plano = 'Diamante';
        try {
            ApoiadorService.registrar(invalido);
            Assert.fail('Plano inexistente nao deveria gravar.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('invalido'), e.getMessage());
        }
    }

    @IsTest
    static void gravaLeadNaFilaDeCaptacaoComConsentimentoCarimbado() {
        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(inscricaoValida());
        Test.stopTest();

        Assert.isTrue(resultado.sucesso);
        Assert.isFalse(resultado.jaCadastrado);

        Lead gravado = leadPorTelefone('(21) 98888-7777');
        Group fila = [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = 'Captacao' LIMIT 1];

        Assert.areEqual(fila.Id, gravado.OwnerId);
        Assert.areEqual('Joana Ribeiro', gravado.FirstName);
        Assert.areEqual('Pacheco', gravado.LastName);
        Assert.areEqual('Novo', gravado.Status);
        Assert.areEqual('Portal', gravado.LeadSource);
        Assert.areEqual('WhatsApp', gravado.Canal_Preferido__c);
        Assert.areEqual('Pessoa_Fisica', gravado.Tipo_de_Apoiador__c);
        Assert.areEqual('PF_Recorrente', gravado.Segmento__c);
        Assert.areEqual('Doacao_Mensal', gravado.Formas_de_Apoio__c);
        Assert.isTrue(gravado.Consentimento_LGPD__c);
        Assert.isNotNull(gravado.Data_Consentimento__c);
    }

    @IsTest
    static void recusaCadastroSemConsentimento() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.consentimento = false;
        try {
            ApoiadorService.registrar(dados);
            Assert.fail('Sem consentimento o cadastro nao pode ser gravado.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('autorizacao'));
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Lead]);
    }

    @IsTest
    static void recusaWhatsappInvalidoEEmailInvalido() {
        ApoiadorService.Inscricao curto = inscricaoValida();
        curto.whatsapp = '9999';
        try {
            ApoiadorService.registrar(curto);
            Assert.fail();
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('WhatsApp'));
        }

        ApoiadorService.Inscricao semNome = inscricaoValida();
        semNome.nome = '   ';
        try {
            ApoiadorService.registrar(semNome);
            Assert.fail();
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('nome'));
        }

        ApoiadorService.Inscricao emailRuim = inscricaoValida();
        emailRuim.email = 'invalido';
        try {
            ApoiadorService.registrar(emailRuim);
            Assert.fail();
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('e-mail'));
        }

        try {
            ApoiadorService.registrar(null);
            Assert.fail();
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isNotNull(e.getMessage());
        }
    }

    @IsTest
    static void naoDuplicaQuandoOMesmoWhatsappVoltaEUneAsFormasDeApoio() {
        ApoiadorService.registrar(inscricaoValida());
        Lead primeiro = leadPorTelefone('(21) 98888-7777');
        Test.setCreatedDate(primeiro.Id, System.now().addMinutes(-10));

        ApoiadorService.Inscricao volta = inscricaoValida();
        volta.whatsapp = '+55 21 98888-7777';
        volta.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        volta.empresa = 'Padaria Pao de Mel';
        volta.plano = 'Parceiro';

        ApoiadorService.Resultado resultado = ApoiadorService.registrar(volta);
        Assert.isTrue(resultado.jaCadastrado);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead]);

        Lead atualizado = leadPorTelefone('(21) 98888-7777');
        Assert.isTrue(atualizado.Formas_de_Apoio__c.contains('Doacao_Mensal'));
        Assert.isTrue(atualizado.Formas_de_Apoio__c.contains('Parceria_Incentivo'));
        Assert.areEqual('Empresa', atualizado.Tipo_de_Apoiador__c);
        Assert.areEqual('Parceiro', atualizado.Plano_Interesse__c);
    }

    @IsTest
    static void antifloodArmadilhaEParceria() {
        ApoiadorService.registrar(inscricaoValida());
        Assert.isTrue(ApoiadorService.registrar(inscricaoValida()).sucesso);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead]);

        ApoiadorService.Inscricao robo = inscricaoValida();
        robo.whatsapp = '(21) 95555-1111';
        robo.armadilha = 'spam';
        Assert.isTrue(ApoiadorService.registrar(robo).sucesso);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead]);

        ApoiadorService.Inscricao emp = inscricaoValida();
        emp.whatsapp = '(21) 94444-2222';
        emp.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        emp.empresa = '  Construtora Vale Norte  ';
        ApoiadorService.registrar(emp);
        Assert.areEqual('Construtora Vale Norte', leadPorTelefone('(21) 94444-2222').Company);
    }

    @IsTest
    static void utilitariosERegrasComplementares() {
        ApoiadorService.Inscricao semEmp = inscricaoValida();
        semEmp.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        semEmp.empresa = ' ';
        try {
            ApoiadorService.registrar(semEmp);
            Assert.fail();
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.areEqual('Informe o nome da empresa da parceria.', e.getMessage());
        }

        ApoiadorService.Inscricao umaPalavra = inscricaoValida();
        umaPalavra.nome = 'Madonna';
        umaPalavra.formasDeApoio = null;
        ApoiadorService.registrar(umaPalavra);
        Lead l = leadPorTelefone('(21) 98888-7777');
        Assert.areEqual('Madonna', l.LastName);
        Assert.areEqual('PF_Pontual', l.Segmento__c);

        Assert.areEqual('(21) 98888-7777', ApoiadorService.formatarTelefone('21988887777'));
        Assert.areEqual('(21) 3888-7777', ApoiadorService.formatarTelefone('2138887777'));
        Assert.isNull(ApoiadorService.formatarTelefone('123'));
    }
}
