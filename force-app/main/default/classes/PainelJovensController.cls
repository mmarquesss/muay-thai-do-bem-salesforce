/**
 * Painel Jovens (LWC): cobertura do KPI de 100% dos jovens ativos matriculados,
 * completude do cadastro, frequência, risco de evasão, situação escolar,
 * egressos e graduações. Substitui os painéis padrão "Painel Jovens MTDB" e
 * "Painel de Impacto".
 */
public with sharing class PainelJovensController {
    @TestVisible static final String RT_JOVEM = 'Beneficiario_Jovem';
    

    @AuraEnabled(cacheable=true)
    public static PainelDados.Painel carregar(String nucleo) {
        String filtroNucleo = String.isBlank(nucleo) ? null : nucleo;
        Integer LIMIAR_FALTAS = ConfiguracaoMTDB.limiarFaltas();
        PainelDados.Painel p = new PainelDados.Painel();

        // ---- Jovens ativos e cobertura
        Integer ativos = 0;
        Integer incompletos = 0;
        Map<String, Integer> ativosPorNucleo = new Map<String, Integer>();
        Map<String, Integer> situacao = new Map<String, Integer>();
        for (Contact c : [
            SELECT Id, Nucleo__c, Situacao_Escolar__c, Consentimento_LGPD__c, Birthdate, Responsavel_Legal__c
            FROM Contact
            WHERE RecordType.DeveloperName = :RT_JOVEM AND Status_Beneficiario__c = 'Ativo'
            WITH USER_MODE
            LIMIT 5000
        ]) {
            if (filtroNucleo != null && c.Nucleo__c != filtroNucleo) continue;
            ativos++;
            String n = PainelDados.rotuloPicklist(Contact.Nucleo__c, c.Nucleo__c);
            ativosPorNucleo.put(n, (ativosPorNucleo.containsKey(n) ? ativosPorNucleo.get(n) : 0) + 1);
            String s = PainelDados.rotuloPicklist(Contact.Situacao_Escolar__c, c.Situacao_Escolar__c);
            situacao.put(s, (situacao.containsKey(s) ? situacao.get(s) : 0) + 1);
            if (c.Consentimento_LGPD__c != true || c.Birthdate == null || c.Responsavel_Legal__c == null) incompletos++;
        }

        Map<String, Set<Id>> matriculadosPorNucleo = new Map<String, Set<Id>>();
        Set<Id> matriculados = new Set<Id>();
        Integer emRisco = 0;
        PainelDados.Lista risco = new PainelDados.Lista('risco', 'Matrículas com ' + LIMIAR_FALTAS + '+ faltas seguidas',
            'Nenhuma matrícula em risco agora.', 'Matriculas_Em_Risco_Faltas');
        for (Matricula__c m : [
            SELECT Id, Name, Jovem__c, Jovem__r.Name, Nucleo__c, Turma__c, Faltas_Consecutivas__c
            FROM Matricula__c
            WHERE Status__c = 'Ativa' AND Jovem__r.Status_Beneficiario__c = 'Ativo'
            WITH USER_MODE
            ORDER BY Faltas_Consecutivas__c DESC NULLS LAST
            LIMIT 5000
        ]) {
            if (filtroNucleo != null && m.Nucleo__c != filtroNucleo) continue;
            matriculados.add(m.Jovem__c);
            String n = PainelDados.rotuloPicklist(Matricula__c.Nucleo__c, m.Nucleo__c);
            if (!matriculadosPorNucleo.containsKey(n)) matriculadosPorNucleo.put(n, new Set<Id>());
            matriculadosPorNucleo.get(n).add(m.Jovem__c);
            if (m.Faltas_Consecutivas__c != null && m.Faltas_Consecutivas__c >= LIMIAR_FALTAS) {
                emRisco++;
                if (risco.linhas.size() < 8) {
                    risco.linhas.add(new PainelDados.Linha(m.Id, m.Jovem__r.Name, m.Name + ' · ' + n + ' / ' + m.Turma__c,
                        m.Faltas_Consecutivas__c.intValue() + ' faltas', 'perigo'));
                }
            }
        }

        // ---- Frequência das últimas 4 semanas por turma
        Map<String, Integer[]> porTurma = new Map<String, Integer[]>();
        Integer presentes = 0, aulas = 0;
        Date inicio = Date.today().addDays(-28);
        for (RegistroFrequencia__c r : [
            SELECT Presente__c, Turma__c, Matricula__r.Nucleo__c
            FROM RegistroFrequencia__c
            WHERE Data_Aula__c >= :inicio
            WITH USER_MODE
            LIMIT 20000
        ]) {
            if (filtroNucleo != null && r.Matricula__r.Nucleo__c != filtroNucleo) continue;
            String t = String.isBlank(r.Turma__c) ? 'Sem turma' : r.Turma__c;
            if (!porTurma.containsKey(t)) porTurma.put(t, new Integer[]{ 0, 0 });
            porTurma.get(t)[1]++;
            aulas++;
            if (r.Presente__c) { porTurma.get(t)[0]++; presentes++; }
        }

        Decimal cobertura = PainelDados.pct(matriculados.size(), ativos);
        Decimal frequencia = PainelDados.pct(presentes, aulas);
        p.kpis.add(new PainelDados.Kpi('cobertura', 'Cobertura do KPI', cobertura, 'percentual',
            matriculados.size() + ' de ' + ativos + ' jovens ativos com matrícula', cobertura == null ? 'neutro' : (cobertura >= 100 ? 'sucesso' : 'aviso'),
            'Cobertura_Jovens_Ativos_Por_Nucleo'));
        p.kpis.add(new PainelDados.Kpi('incompletos', 'Cadastros incompletos', incompletos, 'inteiro',
            'sem consentimento, nascimento ou responsável', incompletos == 0 ? 'sucesso' : 'aviso', 'Completude_Cadastro_Jovens'));
        p.kpis.add(new PainelDados.Kpi('frequencia', 'Frequência (4 semanas)', frequencia, 'percentual',
            aulas + ' presenças lançadas', frequencia == null ? 'neutro' : (frequencia >= 75 ? 'sucesso' : 'perigo'), 'Frequencia_Ultimas_4_Semanas'));
        p.kpis.add(new PainelDados.Kpi('risco', 'Em risco de evasão', emRisco, 'inteiro',
            LIMIAR_FALTAS + '+ faltas seguidas sem justificativa', emRisco == 0 ? 'sucesso' : 'perigo', 'Matriculas_Em_Risco_Faltas'));

        PainelDados.Grafico gCob = new PainelDados.Grafico('cobertura', 'Cobertura por núcleo',
            '% dos jovens ativos com matrícula ativa', 'percentual', 'Cobertura_Jovens_Ativos_Por_Nucleo');
        for (String n : ativosPorNucleo.keySet()) {
            Integer a = ativosPorNucleo.get(n);
            Integer mat = matriculadosPorNucleo.containsKey(n) ? matriculadosPorNucleo.get(n).size() : 0;
            gCob.add(n, PainelDados.pct(mat, a), mat + ' de ' + a + ' jovens');
        }
        p.graficos.add(gCob);

        PainelDados.Grafico gFreq = new PainelDados.Grafico('frequencia', 'Frequência por turma',
            'Presenças nas últimas 4 semanas', 'percentual', 'Frequencia_Ultimas_4_Semanas');
        for (String t : porTurma.keySet()) {
            Integer[] v = porTurma.get(t);
            gFreq.add(t, PainelDados.pct(v[0], v[1]), v[0] + ' de ' + v[1] + ' presenças');
        }
        p.graficos.add(gFreq);

        PainelDados.Grafico gEsc = new PainelDados.Grafico('escolar', 'Situação escolar', 'Jovens ativos', 'inteiro',
            'Situacao_Escolar_Dos_Jovens');
        for (String s : situacao.keySet()) gEsc.add(s, situacao.get(s), null);
        p.graficos.add(gEsc);

        // ---- Graduações e egressos (visão do programa inteiro)
        PainelDados.Grafico gGrad = new PainelDados.Grafico('graduacoes', 'Graduações aprovadas por nível',
            'Trilha CBMT', 'inteiro', 'Graduacoes_Aprovadas_Por_Nivel');
        for (AggregateResult ar : [
            SELECT Nivel__c nivel, COUNT(Id) n FROM Graduacao_CBMT__c WHERE Resultado__c = 'Aprovado'
            WITH USER_MODE GROUP BY Nivel__c
        ]) {
            gGrad.add(PainelDados.rotuloPicklist(Graduacao_CBMT__c.Nivel__c, (String) ar.get('nivel')), (Decimal) ar.get('n'), null);
        }
        p.graficos.add(gGrad);

        PainelDados.Grafico gEgr = new PainelDados.Grafico('egressos', 'Egressos por situação profissional',
            'Jovens que concluíram o programa', 'inteiro', 'Situacao_Profissional_Dos_Egressos');
        for (AggregateResult ar : [
            SELECT Situacao_Profissional__c s, COUNT(Id) n FROM Contact
            WHERE RecordType.DeveloperName = :RT_JOVEM AND Status_Beneficiario__c = 'Egresso'
            WITH USER_MODE GROUP BY Situacao_Profissional__c
        ]) {
            gEgr.add(PainelDados.rotuloPicklist(Contact.Situacao_Profissional__c, (String) ar.get('s')), (Decimal) ar.get('n'), null);
        }
        p.graficos.add(gEgr);

        p.listas.add(risco);
        p.relatorios = PainelDados.relatorios(new Set<String>{
            'Cobertura_Jovens_Ativos_Por_Nucleo', 'Completude_Cadastro_Jovens', 'Frequencia_Ultimas_4_Semanas',
            'Matriculas_Em_Risco_Faltas', 'Situacao_Escolar_Dos_Jovens', 'Graduacoes_Aprovadas_Por_Nivel',
            'Situacao_Profissional_Dos_Egressos'
        });
        return p;
    }
}