/** Apoio da aba Cadastros: Ids dos record types disponíveis ao usuário, por DeveloperName. */
public with sharing class CadastroMTDBController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Id> recordTypes(List<String> objetos) {
        Map<String, Id> ids = new Map<String, Id>();
        Map<String, Schema.SObjectType> todos = Schema.getGlobalDescribe();
        for (String nome : objetos == null ? new List<String>() : objetos) {
            Schema.SObjectType tipo = todos.get(nome);
            if (tipo == null) continue;
            for (Schema.RecordTypeInfo rt : tipo.getDescribe().getRecordTypeInfos()) {
                if (rt.isAvailable() && !rt.isMaster()) ids.put(nome + '.' + rt.getDeveloperName(), rt.getRecordTypeId());
            }
        }
        return ids;
    }
}