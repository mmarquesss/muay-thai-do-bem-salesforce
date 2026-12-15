@isTest
public class AtribuirPermissionSetNovoUsuarioTest {
    @isTest
    static void testAtribuirPermissionSet() {
        // Criar um perfil para o usuário de teste
        // O nome do perfil padrão segue o idioma da org: 'Standard User' na dev, 'Usuário Padrão' em pt-BR.
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name IN ('Standard User', 'Usuário Padrão') LIMIT 1];
        
        // Username é único em TODAS as orgs Salesforce: fixo ('testuser@example.com') ele já existia em
        // alguma e o insert falhava com DUPLICATE_USERNAME, barrando o deploy. Único por execução.
        String username = 'mtdb.ps.' + DateTime.now().getTime() + '@example.com.mtdb';
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = username,
            Alias = 'tuser',
            TimeZoneSidKey = 'America/Sao_Paulo',
            LocaleSidKey = 'pt_BR',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'pt_BR',
            ProfileId = standardProfile.Id
        );
        
        // Inserir o usuário
        insert testUser;
        
        // Verificar se a atribuição de permission set foi criada
        List<PermissionSetAssignment> assignments = [
            SELECT Id 
            FROM PermissionSetAssignment 
            WHERE AssigneeId = :testUser.Id
        ];
        
        // Verificar se há pelo menos uma atribuição (pode haver outras do próprio sistema)
        System.assert(!assignments.isEmpty(), 'Deve criar atribuição de permission set para novo usuário');
    }
}