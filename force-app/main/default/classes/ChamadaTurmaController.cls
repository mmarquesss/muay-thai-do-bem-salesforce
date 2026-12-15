/**
 * Tela "Chamada da turma" (MUA-104): o professor escolhe núcleo, turma e data,
 * marca a turma inteira e grava tudo de uma vez.
 *
 * Idempotente: cada presença tem a chave Matrícula + data (Chave_Unica__c) e a
 * gravação é um upsert. Refazer a chamada do mesmo dia atualiza, não duplica.
 * Roda COM sharing e em USER_MODE: o professor só vê as matrículas que o
 * sharing do núcleo dele permite.
 */
public with sharing class ChamadaTurmaController {
    public class ChamadaException extends Exception {}

    public static final String FALTA_JUSTIFICADA_PADRAO = 'Sem justificativa';

    public class Linha {
        @AuraEnabled public Id matriculaId { get; set; }
        @AuraEnabled public String numeroMatricula { get; set; }
        @AuraEnabled public String nomeJovem { get; set; }
        @AuraEnabled public Id registroId { get; set; }
        /** presente | falta | justificada | null (não marcado) */
        @AuraEnabled public String situacao { get; set; }
        @AuraEnabled public String justificativa { get; set; }
    }

    public class Historico {
        @AuraEnabled public Date dataAula;
        @AuraEnabled public String numeroMatricula;
        @AuraEnabled public String nomeJovem;
        @AuraEnabled public String situacao;
    }

    public class Chamada {
        @AuraEnabled public List<Linha> linhas = new List<Linha>();
        @AuraEnabled public List<Historico> historico = new List<Historico>();
        @AuraEnabled public Integer frequenciaMesPct;
        @AuraEnabled public Integer justificadasMes = 0;
    }

    /** Turmas com matrícula ativa no núcleo, para o seletor da tela. */
    @AuraEnabled(cacheable=true)
    public static List<String> turmas(String nucleo) {
        Set<String> nomes = new Set<String>();
        for (Matricula__c m : [
            SELECT Turma__c FROM Matricula__c
            WHERE Status__c = 'Ativa' AND Nucleo__c = :nucleo AND Turma__c != null
            WITH USER_MODE
            ORDER BY Turma__c
            LIMIT 2000
        ]) {
            nomes.add(m.Turma__c);
        }
        List<String> lista = new List<String>(nomes);
        lista.sort();
        return lista;
    }

    @AuraEnabled
    public static Chamada carregar(String nucleo, String turma, Date dataAula) {
        if (String.isBlank(nucleo) || String.isBlank(turma) || dataAula == null) {
            throw aura('Escolha núcleo, turma e data da aula.');
        }
        Chamada c = new Chamada();
        List<Matricula__c> matriculas = [
            SELECT Id, Name, Jovem__r.Name,
                (SELECT Id, Presente__c, Justificativa__c FROM Registros_Frequencia__r WHERE Data_Aula__c = :dataAula LIMIT 1)
            FROM Matricula__c
            WHERE Status__c = 'Ativa' AND Nucleo__c = :nucleo AND Turma__c = :turma
            WITH USER_MODE
            ORDER BY Jovem__r.Name
            LIMIT 200
        ];
        Set<Id> ids = new Set<Id>();
        for (Matricula__c m : matriculas) {
            ids.add(m.Id);
            Linha l = new Linha();
            l.matriculaId = m.Id;
            l.numeroMatricula = m.Name;
            l.nomeJovem = m.Jovem__r.Name;
            if (!m.Registros_Frequencia__r.isEmpty()) {
                RegistroFrequencia__c r = m.Registros_Frequencia__r[0];
                l.registroId = r.Id;
                l.justificativa = r.Justificativa__c;
                l.situacao = situacaoDe(r);
            }
            c.linhas.add(l);
        }

        Date inicioMes = dataAula.toStartOfMonth();
        Integer total = 0;
        Integer presentes = 0;
        for (RegistroFrequencia__c r : [
            SELECT Data_Aula__c, Presente__c, Justificativa__c, Matricula__r.Name, Matricula__r.Jovem__r.Name
            FROM RegistroFrequencia__c
            WHERE Matricula__c IN :ids AND Data_Aula__c >= :inicioMes.addMonths(-1) AND Data_Aula__c < :dataAula
            WITH USER_MODE
            ORDER BY Data_Aula__c DESC
            LIMIT 2000
        ]) {
            if (c.historico.size() < 20) {
                Historico h = new Historico();
                h.dataAula = r.Data_Aula__c;
                h.numeroMatricula = r.Matricula__r.Name;
                h.nomeJovem = r.Matricula__r.Jovem__r.Name;
                h.situacao = situacaoDe(r);
                c.historico.add(h);
            }
            if (r.Data_Aula__c >= inicioMes) {
                total++;
                if (r.Presente__c) presentes++;
                if (situacaoDe(r) == 'justificada') c.justificadasMes++;
            }
        }
        c.frequenciaMesPct = total == 0 ? null : (Integer) Math.round(presentes * 100.0 / total);
        return c;
    }

    @AuraEnabled
    public static Integer salvar(List<Linha> linhas, Date dataAula, String turma) {
        if (dataAula == null) throw aura('Informe a data da aula.');
        if (dataAula > Date.today()) throw aura('Não dá para lançar chamada de aula futura.');
        if (linhas == null || linhas.isEmpty()) throw aura('A turma não tem jovens para marcar.');

        List<RegistroFrequencia__c> registros = new List<RegistroFrequencia__c>();
        Set<Id> matriculas = new Set<Id>();
        for (Linha l : linhas) {
            if (l == null || l.matriculaId == null || String.isBlank(l.situacao)) continue; // não marcado
            Boolean presente = l.situacao == 'presente';
            String justificativa = presente ? null
                : (l.situacao == 'justificada'
                    ? (String.isBlank(l.justificativa) ? 'Compromisso escolar' : l.justificativa)
                    : FALTA_JUSTIFICADA_PADRAO);
            registros.add(new RegistroFrequencia__c(
                Matricula__c = l.matriculaId,
                Data_Aula__c = dataAula,
                Presente__c = presente,
                Justificativa__c = justificativa,
                Turma__c = turma,
                Chave_Unica__c = chave(l.matriculaId, dataAula)
            ));
            matriculas.add(l.matriculaId);
        }
        if (registros.isEmpty()) throw aura('Marque ao menos um jovem antes de salvar.');

        try {
            Database.upsert(registros, RegistroFrequencia__c.Chave_Unica__c, true, AccessLevel.USER_MODE);
        } catch (DmlException e) {
            throw aura(e.getDmlMessage(0));
        }
        atualizarFaltasConsecutivas(matriculas);
        return registros.size();
    }

    /**
     * Conta as faltas sem justificativa seguidas, da aula mais recente para trás.
     * Falta justificada não zera nem soma: o jovem não evadiu, avisou.
     * Atualizado em modo sistema porque o professor só lança presença; o
     * contador é derivado, não é dado que ele edita.
     */
    @TestVisible
    private static void atualizarFaltasConsecutivas(Set<Id> matriculaIds) {
        List<Matricula__c> atualizar = new List<Matricula__c>();
        for (Matricula__c m : [
            SELECT Id, Faltas_Consecutivas__c,
                (SELECT Presente__c, Justificativa__c FROM Registros_Frequencia__r ORDER BY Data_Aula__c DESC LIMIT 30)
            FROM Matricula__c WHERE Id IN :matriculaIds
            WITH SYSTEM_MODE
        ]) {
            Integer seguidas = 0;
            for (RegistroFrequencia__c r : m.Registros_Frequencia__r) {
                String s = situacaoDe(r);
                if (s == 'presente') break;
                if (s == 'falta') seguidas++;
            }
            if (m.Faltas_Consecutivas__c != seguidas) {
                atualizar.add(new Matricula__c(Id = m.Id, Faltas_Consecutivas__c = seguidas));
            }
        }
        if (!atualizar.isEmpty()) {
            Database.update(atualizar, AccessLevel.SYSTEM_MODE);
        }
    }

    @TestVisible
    private static String situacaoDe(RegistroFrequencia__c r) {
        if (r.Presente__c) return 'presente';
        return (String.isBlank(r.Justificativa__c) || r.Justificativa__c == FALTA_JUSTIFICADA_PADRAO) ? 'falta' : 'justificada';
    }

    @TestVisible
    private static String chave(Id matriculaId, Date d) {
        return String.valueOf(matriculaId).left(15) + '-' + Datetime.newInstance(d, Time.newInstance(0, 0, 0, 0)).format('yyyyMMdd');
    }

    private static AuraHandledException aura(String msg) {
        AuraHandledException e = new AuraHandledException(msg);
        e.setMessage(msg);
        return e;
    }
}