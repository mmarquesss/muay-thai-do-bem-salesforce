/**
 * Converte o lead de apoiador quando ele chega ao status "Engajado".
 *
 * Usa a conversao nativa do Salesforce - e nao um "cria conta, cria contato"
 * manual - para que o lead fique de fato marcado como convertido e aponte para
 * os registros gerados. Depois da conversao, a oportunidade e ajustada para o
 * combinado com a ONG: primeira etapa do funil, sem valor e fechamento em 30
 * dias.
 *
 * O funil depende de quem apoia. Pessoa fisica entra em "Apoio Individual", que
 * se resolve numa conversa; empresa entra em "Parceria Empresarial", que tem a
 * etapa de documentacao e contrato. Quem decide e o Tipo_de_Apoiador__c que o
 * ApoiadorService gravou no lead - aqui so se traduz essa classificacao para o
 * record type correspondente.
 *
 * Roda "without sharing" de proposito: o gatilho vem de um fluxo disparado por
 * quem engajou o lead, e a conversao precisa enxergar o lead da fila Captacao.
 */
public without sharing class ApoiadorConversaoService {
    private static final Integer DIAS_ATE_O_FECHAMENTO = 30;
    private static final String ETAPA_INICIAL = 'Conversa iniciada';
    private static final String SUFIXO_OPORTUNIDADE = ' - Apoio';
    private static final String TIPO_EMPRESA = 'Empresa';
    private static final String RT_INDIVIDUAL = 'Apoio_Individual';
    private static final String RT_EMPRESARIAL = 'Parceria_Empresarial';

    public class ConversaoException extends Exception {}

    @InvocableMethod(
        label='Converter apoiador engajado'
        description='Converte o lead em conta, contato e oportunidade e ajusta a oportunidade criada.'
        category='Muay Thai do Bem'
    )
    public static void converter(List<Id> leadIds) {
        if (leadIds == null || leadIds.isEmpty()) {
            return;
        }
        converterEAjustar(new Set<Id>(leadIds));
    }

    /**
     * Separado do metodo invocavel para poder ser chamado de Apex e de teste
     * sem passar pelo fluxo.
     */
    public static List<Database.LeadConvertResult> converterEAjustar(Set<Id> leadIds) {
        List<Lead> pendentes = [
            SELECT Id, Company, FirstName, LastName, Tipo_de_Apoiador__c,
                Consentimento_LGPD__c, Data_Consentimento__c, Consentimento_Versao_Termo__c
            FROM Lead
            WHERE Id IN :leadIds AND IsConverted = FALSE
        ];
        if (pendentes.isEmpty()) {
            return new List<Database.LeadConvertResult>();
        }

        String statusConvertido = statusDeConversao();
        Id novoDono = UserInfo.getUserId();

        Map<Id, String> tipoPorLead = new Map<Id, String>();
        List<Database.LeadConvert> pedidos = new List<Database.LeadConvert>();
        for (Lead pendente : pendentes) {
            tipoPorLead.put(pendente.Id, pendente.Tipo_de_Apoiador__c);
            Database.LeadConvert pedido = new Database.LeadConvert();
            pedido.setLeadId(pendente.Id);
            pedido.setConvertedStatus(statusConvertido);
            pedido.setOwnerId(novoDono);
            pedido.setDoNotCreateOpportunity(false);
            pedido.setOpportunityName(nomeDaOportunidade(pendente));
            pedido.setSendNotificationEmail(false);
            pedidos.add(pedido);
        }

        List<Database.LeadConvertResult> resultados = Database.convertLead(pedidos, false);
        ajustarOportunidades(resultados, tipoPorLead);
        levarConsentimentoAoContato(resultados, new Map<Id, Lead>(pendentes));
        return resultados;
    }

    /**
     * O consentimento LGPD nao pode se perder na conversao: o Contact criado
     * herda a prova (aceite, data e versao do termo) e a origem "Formulario do site".
     */
    @TestVisible
    private static void levarConsentimentoAoContato(
        List<Database.LeadConvertResult> resultados,
        Map<Id, Lead> leadsPorId
    ) {
        List<Contact> contatos = new List<Contact>();
        for (Database.LeadConvertResult resultado : resultados) {
            Lead origem = leadsPorId.get(resultado.getLeadId());
            if (!resultado.isSuccess() || resultado.getContactId() == null || origem == null
                || origem.Consentimento_LGPD__c != true) {
                continue;
            }
            contatos.add(new Contact(
                Id = resultado.getContactId(),
                Consentimento_LGPD__c = true,
                Consentimento_Data__c = origem.Data_Consentimento__c,
                Consentimento_Versao_Termo__c = origem.Consentimento_Versao_Termo__c,
                Consentimento_Origem__c = 'Formulario do site'
            ));
        }
        if (!contatos.isEmpty()) {
            update contatos;
        }
    }

    private static void ajustarOportunidades(
        List<Database.LeadConvertResult> resultados,
        Map<Id, String> tipoPorLead
    ) {
        Date fechamento = Date.today().addDays(DIAS_ATE_O_FECHAMENTO);
        List<Opportunity> ajustes = new List<Opportunity>();

        for (Database.LeadConvertResult resultado : resultados) {
            if (!resultado.isSuccess() || resultado.getOpportunityId() == null) {
                continue;
            }
            ajustes.add(
                new Opportunity(
                    Id = resultado.getOpportunityId(),
                    RecordTypeId = recordTypeDoFunil(tipoPorLead.get(resultado.getLeadId())),
                    StageName = ETAPA_INICIAL,
                    CloseDate = fechamento,
                    Amount = null
                )
            );
        }

        if (!ajustes.isEmpty()) {
            update ajustes;
        }
    }

    /**
     * Na duvida cai no funil individual, que e o mais curto: e mais barato
     * promover um apoio individual para parceria do que explicar por que uma
     * doacao de cinquenta reais esta parada esperando contrato.
     */
    @TestVisible
    private static Id recordTypeDoFunil(String tipoDeApoiador) {
        String desejado = TIPO_EMPRESA.equals(tipoDeApoiador) ? RT_EMPRESARIAL : RT_INDIVIDUAL;
        Schema.RecordTypeInfo info = Opportunity.SObjectType.getDescribe()
            .getRecordTypeInfosByDeveloperName()
            .get(desejado);
        if (info == null || !info.isAvailable()) {
            throw new ConversaoException(
                'Record type "' + desejado + '" nao existe ou nao esta disponivel para este usuario.'
            );
        }
        return info.getRecordTypeId();
    }

    private static String nomeDaOportunidade(Lead pendente) {
        String base = String.isNotBlank(pendente.Company) ? pendente.Company : pendente.LastName;
        return base + SUFIXO_OPORTUNIDADE;
    }

    private static String statusDeConversao() {
        List<LeadStatus> convertidos = [
            SELECT MasterLabel
            FROM LeadStatus
            WHERE IsConverted = TRUE
            ORDER BY SortOrder
            LIMIT 1
        ];
        if (convertidos.isEmpty()) {
            throw new ConversaoException(
                'Nenhum status de lead marcado como convertido foi encontrado na org.'
            );
        }
        return convertidos[0].MasterLabel;
    }
}