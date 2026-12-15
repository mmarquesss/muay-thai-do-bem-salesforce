/**
 * Ações da equipe sobre o leilão beneficente, chamadas por Flow a partir da
 * lista de Lotes do Leilão. Temporário (docs/planos/leilao.md).
 */
public with sharing class LeilaoAdmin {
  public class SemPermissaoException extends Exception {
  }

  /**
   * Apaga todos os lances e devolve os lotes ao estado inicial (sem maior
   * lance, sem líder, zero lances). Não muda se o leilão está aberto.
   * Só para quem pode apagar lances e editar lotes (permission set MTDB_Leilao).
   */
  @InvocableMethod(
    label='Leilão: limpar lances'
    description='Apaga todos os lances e zera maior lance, líder e total de lances dos lotes.'
  )
  public static void limparLances() {
    if (
      !Schema.sObjectType.Leilao_Lance__c.isDeletable() ||
      !Schema.sObjectType.Leilao_Lote__c.isUpdateable()
    ) {
      throw new SemPermissaoException(
        'Você não tem permissão para limpar os lances do leilão.'
      );
    }
    delete [SELECT Id FROM Leilao_Lance__c];
    List<Leilao_Lote__c> lotes = [SELECT Id FROM Leilao_Lote__c];
    for (Leilao_Lote__c l : lotes) {
      l.Maior_Lance__c = null;
      l.Total_Lances__c = 0;
      l.Lider__c = null;
      l.Encerrado__c = false;
    }
    update lotes;
  }
}
