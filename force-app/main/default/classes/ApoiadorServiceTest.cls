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

    private static Lead ultimoLead() {
        return [
            SELECT Id, OwnerId, FirstName, LastName, Company, MobilePhone, Email, Status,
                   LeadSource, Canal_Preferido__c, Tipo_de_Apoiador__c, Segmento__c,
                   Formas_de_Apoio__c, Consentimento_LGPD__c, Data_Consentimento__c
            FROM Lead
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
    }

    @IsTest
    static void gravaLeadNaFilaDeCaptacaoComConsentimentoCarimbado() {
        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(inscricaoValida());
        Test.stopTest();

        Assert.isTrue(resultado.sucesso, 'O cadastro deveria ter sido aceito.');
        Assert.isFalse(resultado.jaCadastrado, 'Era um cadastro novo.');

        Lead gravado = ultimoLead();
        Group fila = [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = 'Captacao' LIMIT 1];

        Assert.areEqual(fila.Id, gravado.OwnerId, 'O dono precisa ser a fila: guest nao pode ser dono.');
        Assert.areEqual('Joana Ribeiro', gravado.FirstName);
        Assert.areEqual('Pacheco', gravado.LastName);
        Assert.areEqual('Novo', gravado.Status);
        Assert.areEqual('Portal', gravado.LeadSource);
        Assert.areEqual('WhatsApp', gravado.Canal_Preferido__c);
        Assert.areEqual('Pessoa_Fisica', gravado.Tipo_de_Apoiador__c);
        Assert.areEqual('PF_Recorrente', gravado.Segmento__c);
        Assert.areEqual('Doacao_Mensal', gravado.Formas_de_Apoio__c);
        Assert.isTrue(gravado.Consentimento_LGPD__c, 'O consentimento deveria estar marcado.');
        Assert.isNotNull(gravado.Data_Consentimento__c, 'A data do consentimento precisa ser carimbada.');
    }

    @IsTest
    static void recusaCadastroSemConsentimento() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.consentimento = false;

        Test.startTest();
        try {
            ApoiadorService.registrar(dados);
            Assert.fail('Sem consentimento o cadastro nao pode ser gravado.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('autorizacao'), 'Mensagem inesperada: ' + e.getMessage());
        }
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Lead], 'Nenhum lead deveria ter sido criado.');
    }

    @IsTest
    static void recusaWhatsappInvalido() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.whatsapp = '9999';

        Test.startTest();
        try {
            ApoiadorService.registrar(dados);
            Assert.fail('Telefone curto nao deveria passar.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('WhatsApp'), 'Mensagem inesperada: ' + e.getMessage());
        }
        Test.stopTest();
    }

    @IsTest
    static void recusaNomeVazioEEmailInvalido() {
        ApoiadorService.Inscricao semNome = inscricaoValida();
        semNome.nome = '   ';
        try {
            ApoiadorService.registrar(semNome);
            Assert.fail('Nome em branco nao deveria passar.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('nome'), 'Mensagem inesperada: ' + e.getMessage());
        }

        ApoiadorService.Inscricao emailRuim = inscricaoValida();
        emailRuim.email = 'isso-nao-e-email';
        try {
            ApoiadorService.registrar(emailRuim);
            Assert.fail('E-mail invalido nao deveria passar.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isTrue(e.getMessage().contains('e-mail'), 'Mensagem inesperada: ' + e.getMessage());
        }

        Assert.areEqual(0, [SELECT COUNT() FROM Lead], 'Nenhum lead deveria ter sido criado.');
    }

    @IsTest
    static void naoDuplicaQuandoOMesmoWhatsappVoltaEUneAsFormasDeApoio() {
        ApoiadorService.registrar(inscricaoValida());

        // Empurra a criacao para tras para sair da janela antiflood de 60s.
        Lead primeiro = ultimoLead();
        Test.setCreatedDate(primeiro.Id, System.now().addMinutes(-10));

        ApoiadorService.Inscricao volta = inscricaoValida();
        volta.whatsapp = '+55 21 98888-7777';
        volta.formasDeApoio = new List<String>{ 'Voluntariado' };

        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(volta);
        Test.stopTest();

        Assert.isTrue(resultado.jaCadastrado, 'Deveria ter reconhecido o cadastro anterior.');
        Assert.areEqual(1, [SELECT COUNT() FROM Lead], 'Nao pode criar um segundo lead com o mesmo WhatsApp.');

        Lead atualizado = ultimoLead();
        Assert.isTrue(atualizado.Formas_de_Apoio__c.contains('Doacao_Mensal'), 'Perdeu a forma de apoio original.');
        Assert.isTrue(atualizado.Formas_de_Apoio__c.contains('Voluntariado'), 'Nao somou a nova forma de apoio.');
    }

    @IsTest
    static void reenvioImediatoNaoCriaSegundoLead() {
        ApoiadorService.registrar(inscricaoValida());

        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(inscricaoValida());
        Test.stopTest();

        Assert.isTrue(resultado.sucesso, 'O visitante nao precisa ver erro em um duplo clique.');
        Assert.areEqual(1, [SELECT COUNT() FROM Lead], 'O antiflood deveria ter barrado o segundo insert.');
    }

    @IsTest
    static void armadilhaDeRoboNaoGravaNada() {
        ApoiadorService.Inscricao robo = inscricaoValida();
        robo.armadilha = 'http://spam.example.com';

        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(robo);
        Test.stopTest();

        Assert.isTrue(resultado.sucesso, 'Para o robo, a resposta finge sucesso.');
        Assert.areEqual(0, [SELECT COUNT() FROM Lead], 'Robo nao pode gerar lead.');
    }

    @IsTest
    static void parceriaViraLeadDeEmpresa() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        dados.empresa = '  Construtora Vale Norte  ';

        Test.startTest();
        ApoiadorService.registrar(dados);
        Test.stopTest();

        Lead gravado = ultimoLead();
        Assert.areEqual('Empresa', gravado.Tipo_de_Apoiador__c);
        Assert.areEqual('Empresa', gravado.Segmento__c);
        Assert.areEqual(
            'Construtora Vale Norte',
            gravado.Company,
            'A conta precisa nascer com o nome real da empresa, sem os espacos da digitacao.'
        );
        Assert.areEqual(
            'Joana Ribeiro',
            gravado.FirstName,
            'A pessoa de contato nao se perde quando a Company vira a empresa.'
        );
        Assert.areEqual('Pacheco', gravado.LastName);
    }

    @IsTest
    static void parceriaSemNomeDaEmpresaERecusada() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        dados.empresa = '   ';

        Test.startTest();
        String recusa;
        try {
            ApoiadorService.registrar(dados);
        } catch (ApoiadorService.ApoiadorException e) {
            recusa = e.getMessage();
        }
        Test.stopTest();

        Assert.areEqual('Informe o nome da empresa da parceria.', recusa);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead], 'Parceria sem empresa nao vira lead.');
    }

    @IsTest
    static void empresaSoEExigidaDeQuemMarcaParceria() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.formasDeApoio = new List<String>{ 'Doacao_Mensal' };
        dados.empresa = null;

        Test.startTest();
        ApoiadorService.registrar(dados);
        Test.stopTest();

        Lead gravado = ultimoLead();
        Assert.areEqual('Pessoa_Fisica', gravado.Tipo_de_Apoiador__c);
        Assert.areEqual(
            'Joana Ribeiro Pacheco',
            gravado.Company,
            'Pessoa fisica continua usando o proprio nome como Company.'
        );
    }

    @IsTest
    static void apoiadorQueVoltaMarcandoParceriaViraEmpresa() {
        ApoiadorService.registrar(inscricaoValida());
        Lead antes = ultimoLead();
        Assert.areEqual('Pessoa_Fisica', antes.Tipo_de_Apoiador__c, 'Comeca como pessoa fisica.');

        // O antiflood guarda os primeiros 60 segundos; sem recuar a criacao, a
        // segunda inscricao seria tratada como clique duplo e nao atualizaria nada.
        Test.setCreatedDate(antes.Id, System.now().addMinutes(-10));

        ApoiadorService.Inscricao segunda = inscricaoValida();
        segunda.formasDeApoio = new List<String>{ 'Parceria_Incentivo' };
        segunda.empresa = 'Padaria Pao de Mel';

        Test.startTest();
        ApoiadorService.Resultado resultado = ApoiadorService.registrar(segunda);
        Test.stopTest();

        Assert.isTrue(resultado.jaCadastrado, 'E o mesmo WhatsApp: atualiza, nao duplica.');
        Assert.areEqual(1, [SELECT COUNT() FROM Lead], 'Nao pode ter virado dois leads.');

        Lead depois = ultimoLead();
        Assert.areEqual('Padaria Pao de Mel', depois.Company);
        Assert.areEqual(
            'Empresa',
            depois.Tipo_de_Apoiador__c,
            'Sem isso o lead seguiria para o funil individual, que nao tem etapa de contrato.'
        );
        Assert.areEqual('Empresa', depois.Segmento__c, 'O segmento acompanha a reclassificacao.');
        Assert.isTrue(
            depois.Formas_de_Apoio__c.contains('Doacao_Mensal')
                && depois.Formas_de_Apoio__c.contains('Parceria_Incentivo'),
            'As duas formas de apoio convivem.'
        );
    }

    @IsTest
    static void semFormaDeApoioCaiEmDoacaoPontual() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.formasDeApoio = null;

        Test.startTest();
        ApoiadorService.registrar(dados);
        Test.stopTest();

        Lead gravado = ultimoLead();
        Assert.areEqual('PF_Pontual', gravado.Segmento__c);
        Assert.isNull(gravado.Formas_de_Apoio__c);
    }

    @IsTest
    static void nomeDeUmaPalavraVaiTodoParaOSobrenome() {
        ApoiadorService.Inscricao dados = inscricaoValida();
        dados.nome = 'Madonna';

        Test.startTest();
        ApoiadorService.registrar(dados);
        Test.stopTest();

        Lead gravado = ultimoLead();
        Assert.isNull(gravado.FirstName);
        Assert.areEqual('Madonna', gravado.LastName);
    }

    @IsTest
    static void normalizaTelefoneEmQualquerFormato() {
        Assert.areEqual('(21) 98888-7777', ApoiadorService.formatarTelefone('21988887777'));
        Assert.areEqual('(21) 98888-7777', ApoiadorService.formatarTelefone('+55 (21) 98888-7777'));
        Assert.areEqual('(21) 3888-7777', ApoiadorService.formatarTelefone('2138887777'));
        Assert.isNull(ApoiadorService.formatarTelefone('123'));
        Assert.isNull(ApoiadorService.formatarTelefone(null));
    }

    @IsTest
    static void inscricaoNulaEhRecusada() {
        try {
            ApoiadorService.registrar(null);
            Assert.fail('Inscricao nula nao deveria passar.');
        } catch (ApoiadorService.ApoiadorException e) {
            Assert.isNotNull(e.getMessage());
        }
    }
}