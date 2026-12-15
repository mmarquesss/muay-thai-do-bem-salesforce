/**
 * Configurações gerais do Instituto (aba Configurações do MTDB Console).
 * Fonte única para Pix, termo LGPD, limiar de faltas e meta mensal. Campo vazio
 * cai no valor padrão do código, então nada quebra antes da primeira edição.
 */
public with sharing class ConfiguracaoMTDB {
    public static final Integer LIMIAR_PADRAO = 3;

    public class Dados {
        @AuraEnabled public String chavePix { get; set; }
        @AuraEnabled public String tipoChavePix { get; set; }
        @AuraEnabled public String instituicaoPix { get; set; }
        @AuraEnabled public String urlQrCode { get; set; }
        @AuraEnabled public String versaoTermo { get; set; }
        @AuraEnabled public String textoTermo { get; set; }
        @AuraEnabled public Integer limiarFaltas { get; set; }
        @AuraEnabled public Decimal metaArrecadacaoMensal { get; set; }
        @AuraEnabled public String emailContato { get; set; }
        @AuraEnabled public Boolean podeEditar { get; set; }
    }

    @TestVisible
    private static MTDB_Configuracao__c registro() {
        MTDB_Configuracao__c c = MTDB_Configuracao__c.getOrgDefaults();
        return c == null ? new MTDB_Configuracao__c() : c;
    }

    @AuraEnabled(cacheable=true)
    public static Dados obter() {
        MTDB_Configuracao__c c = registro();
        Dados d = new Dados();
        d.chavePix = c.Chave_Pix__c;
        d.tipoChavePix = String.isBlank(c.Tipo_Chave_Pix__c) ? 'CNPJ' : c.Tipo_Chave_Pix__c;
        d.instituicaoPix = c.Instituicao_Pix__c;
        d.urlQrCode = c.URL_QR_Code__c;
        d.versaoTermo = versaoTermo();
        d.textoTermo = textoTermo();
        d.limiarFaltas = limiarFaltas();
        d.metaArrecadacaoMensal = metaMensal();
        d.emailContato = c.Email_Contato__c;
        d.podeEditar = podeEditar();
        return d;
    }

    @AuraEnabled
    public static Dados salvar(Dados d) {
        if (!podeEditar()) {
            throw aura('Só o admin interno do Instituto altera as configurações gerais.');
        }
        if (d == null) throw aura('Nada para salvar.');
        if (d.limiarFaltas != null && (d.limiarFaltas < 1 || d.limiarFaltas > 20)) {
            throw aura('O limiar de faltas precisa ficar entre 1 e 20.');
        }
        if (String.isNotBlank(d.textoTermo) && d.textoTermo.length() > 255) {
            throw aura('O texto do termo cabe em até 255 caracteres; o texto jurídico completo fica no documento assinado.');
        }
        MTDB_Configuracao__c c = registro();
        if (c.Id == null) c.SetupOwnerId = UserInfo.getOrganizationId();
        c.Chave_Pix__c = trim(d.chavePix);
        c.Tipo_Chave_Pix__c = trim(d.tipoChavePix);
        c.Instituicao_Pix__c = trim(d.instituicaoPix);
        c.URL_QR_Code__c = trim(d.urlQrCode);
        c.Versao_Termo__c = trim(d.versaoTermo);
        c.Texto_Termo__c = trim(d.textoTermo);
        c.Limiar_Faltas__c = d.limiarFaltas;
        c.Meta_Arrecadacao_Mensal__c = d.metaArrecadacaoMensal;
        c.Email_Contato__c = trim(d.emailContato);
        try {
            Database.upsert(c, AccessLevel.SYSTEM_MODE); // a trava é a custom permission acima
        } catch (DmlException e) {
            throw aura(e.getDmlMessage(0));
        }
        return obter();
    }

    public static String versaoTermo() {
        String v = registro().Versao_Termo__c;
        return String.isBlank(v) ? ApoiadorService.VERSAO_TERMO : v;
    }

    public static String textoTermo() {
        String t = registro().Texto_Termo__c;
        return String.isBlank(t) ? ApoiadorService.TEXTO_TERMO : t;
    }

    public static Integer limiarFaltas() {
        Decimal l = registro().Limiar_Faltas__c;
        return l == null ? LIMIAR_PADRAO : l.intValue();
    }

    public static Decimal metaMensal() {
        Decimal m = registro().Meta_Arrecadacao_Mensal__c;
        if (m != null) return m;
        Meta_Painel__mdt meta = Meta_Painel__mdt.getInstance('Arrecadacao_Mensal');
        return meta == null ? null : meta.Valor__c;
    }

    /** Só quem tem a custom permission MTDB_Gerenciar_Configuracoes (PS Admin Interno). */
    public static Boolean podeEditar() {
        return FeatureManagement.checkPermission('MTDB_Gerenciar_Configuracoes');
    }

    private static String trim(String s) {
        return String.isBlank(s) ? null : s.trim();
    }

    private static AuraHandledException aura(String msg) {
        AuraHandledException e = new AuraHandledException(msg);
        e.setMessage(msg);
        return e;
    }
}