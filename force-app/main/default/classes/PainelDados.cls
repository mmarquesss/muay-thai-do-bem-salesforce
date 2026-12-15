/**
 * Estruturas comuns dos painéis LWC (Jovens e Captação). Os painéis padrão do
 * Salesforce foram aposentados: todo número exibido sai daqui, calculado com o
 * sharing e o FLS de quem abre o painel.
 */
public with sharing class PainelDados {
    public class Kpi {
        @AuraEnabled public String chave;
        @AuraEnabled public String rotulo;
        @AuraEnabled public Decimal valor;
        /** inteiro | moeda | percentual */
        @AuraEnabled public String formato;
        @AuraEnabled public String legenda;
        /** sucesso | aviso | perigo | info | neutro */
        @AuraEnabled public String tom;
        /** Nome do relatório (DeveloperName) para abrir o detalhe. */
        @AuraEnabled public String relatorio;
        public Kpi(String chave, String rotulo, Decimal valor, String formato, String legenda, String tom, String relatorio) {
            this.chave = chave; this.rotulo = rotulo; this.valor = valor; this.formato = formato;
            this.legenda = legenda; this.tom = tom; this.relatorio = relatorio;
        }
    }

    public class Barra {
        @AuraEnabled public String rotulo;
        @AuraEnabled public Decimal valor;
        @AuraEnabled public String detalhe;
        public Barra(String rotulo, Decimal valor, String detalhe) {
            this.rotulo = rotulo; this.valor = valor; this.detalhe = detalhe;
        }
    }

    public class Grafico {
        @AuraEnabled public String chave;
        @AuraEnabled public String titulo;
        @AuraEnabled public String subtitulo;
        @AuraEnabled public String formato;
        @AuraEnabled public String relatorio;
        @AuraEnabled public List<Barra> barras = new List<Barra>();
        public Grafico(String chave, String titulo, String subtitulo, String formato, String relatorio) {
            this.chave = chave; this.titulo = titulo; this.subtitulo = subtitulo; this.formato = formato; this.relatorio = relatorio;
        }
        public Grafico add(String rotulo, Decimal valor, String detalhe) {
            barras.add(new Barra(String.isBlank(rotulo) ? 'Não informado' : rotulo, valor == null ? 0 : valor, detalhe));
            return this;
        }
    }

    public class Linha {
        @AuraEnabled public Id id;
        @AuraEnabled public String titulo;
        @AuraEnabled public String subtitulo;
        @AuraEnabled public String valor;
        @AuraEnabled public String tom;
        public Linha(Id id, String titulo, String subtitulo, String valor, String tom) {
            this.id = id; this.titulo = titulo; this.subtitulo = subtitulo; this.valor = valor; this.tom = tom;
        }
    }

    public class Lista {
        @AuraEnabled public String chave;
        @AuraEnabled public String titulo;
        @AuraEnabled public String vazio;
        @AuraEnabled public String relatorio;
        @AuraEnabled public List<Linha> linhas = new List<Linha>();
        public Lista(String chave, String titulo, String vazio, String relatorio) {
            this.chave = chave; this.titulo = titulo; this.vazio = vazio; this.relatorio = relatorio;
        }
    }

    public class Painel {
        @AuraEnabled public List<Kpi> kpis = new List<Kpi>();
        @AuraEnabled public List<Grafico> graficos = new List<Grafico>();
        @AuraEnabled public List<Lista> listas = new List<Lista>();
        @AuraEnabled public Map<String, Id> relatorios = new Map<String, Id>();
        @AuraEnabled public Datetime geradoEm = System.now();
    }

    /** Ids dos relatórios por DeveloperName, para os links "ver detalhe". */
    public static Map<String, Id> relatorios(Set<String> nomes) {
        Map<String, Id> ids = new Map<String, Id>();
        for (Report r : [SELECT Id, DeveloperName FROM Report WHERE DeveloperName IN :nomes WITH USER_MODE]) {
            ids.put(r.DeveloperName, r.Id);
        }
        return ids;
    }

    public static Decimal pct(Decimal parte, Decimal todo) {
        if (todo == null || todo == 0 || parte == null) return null;
        return (parte * 100 / todo).setScale(1);
    }

    public static Decimal dec(Object o) {
        return o == null ? 0 : (Decimal) o;
    }

    public static String rotuloPicklist(Schema.SObjectField campo, String valor) {
        if (valor == null) return null;
        for (Schema.PicklistEntry p : campo.getDescribe().getPicklistValues()) {
            if (p.getValue() == valor) return p.getLabel();
        }
        return valor;
    }
}