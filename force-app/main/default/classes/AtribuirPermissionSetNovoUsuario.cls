public class AtribuirPermissionSetNovoUsuario {
    public static void atribuirPermissionSet(List<User> newUsers) {
        // Verificar se há usuários na lista
        if (newUsers == null || newUsers.isEmpty()) {
            return;
        }
        
        // Lista para armazenar as atribuições de permission set
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        
        // Obter o ID do Permission Set pelo nome
        PermissionSet ps;
        try {
            ps = [
                SELECT Id 
                FROM PermissionSet 
                WHERE Name = 'Opportunity_Record_Types_Padrao' 
                LIMIT 1
            ];
        } catch (Exception e) {
            // Se não encontrar o permission set, não faz nada
            System.debug('Permission Set não encontrado: ' + e.getMessage());
            return;
        }
        
        // Criar uma atribuição de permission set para cada novo usuário ativo
        for (User u : newUsers) {
            if (u != null && u.IsActive) {
                PermissionSetAssignment assignment = new PermissionSetAssignment();
                assignment.PermissionSetId = ps.Id;
                assignment.AssigneeId = u.Id;
                assignments.add(assignment);
            }
        }
        
        // Inserir todas as atribuições de uma vez
        if (!assignments.isEmpty()) {
            try {
                insert assignments;
            } catch (Exception e) {
                System.debug('Erro ao inserir atribuições: ' + e.getMessage());
            }
        }
    }
}