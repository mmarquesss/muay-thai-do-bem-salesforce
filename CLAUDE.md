# Diretrizes do Projeto — Muay Thai do Bem (Salesforce)

## Contexto e Ambiente
- **Diretório canônico:** `/Users/marlonmarques/Projetos/muay-thai-do-bem-salesforce` (ignorar clone antigo em `~/Documents/...`).
- **Branch ativa:** `feat/leilao-portal` (baseada em `feat/bolsa-aluno-portal` — PR 54).
- **Org padrão:** Sandbox `devmtdb` (alias do `sf`). Sempre verificar ou passar `-o devmtdb` nos comandos `sf`.
- **Plano vivo:** `docs/planos/leilao.md` (evento em **08/12/2026**, limpeza LGPD até **07/01/2027**). Outros planos: `docs/planos/bolsa-aluno.md` e `docs/planos/minha-area.md`.
- **Site:** `Portal MTDB` (publicar com `sf community publish -n "Portal MTDB" -o devmtdb`).
- **Repositório público no GitHub:** não versionar fotos de alunos nem dados pessoais. `MTDB_Portal_Banner` e `MTDB_Fotos_Historias` ficam só na org e na pasta local (ver `docs/planos/leilao.md`, seção 6).

## Como Atuar
1. **Execução passo a passo:** Avance em etapas curtas, claras e verificáveis. Antes de alterar arquivos ou dados na org, confirme o estado atual via Git e `sf`.
2. **Compatibilidade com Zsh (macOS):** Ao gerar comandos shell, use `printf` em vez de `echo -e`, evite `!` dentro de aspas duplas e garanta que heredocs (`cat << 'EOF'`) fechem sem blocos markdown conflitantes no meio.
3. **Integridade do leilão:**
   - Objetos `Leilao_Lote__c` e `Leilao_Lance__c` devem permanecer desacoplados do NPSP para limpeza segura até `07/01/2027`.
   - Mudanças em LWC ou em Static Resource exigem `sf project deploy start` (só dos arquivos alterados, nunca a pasta `layouts` inteira) e republicação do site (`Portal_MTDB1`); alterações em registros (`Leilao_Lote__c`, `MTDB_Configuracao__c`) refletem ao vivo sem republicar.
   - Abrir, fechar e limpar lances, e encerrar ou reabrir um lote: botões da guia **Lotes do Leilão** (flows `MTDB_Leilao_Abrir_Fechar`, `MTDB_Leilao_Limpar_Lances` e `MTDB_Leilao_Encerrar_Lote`).
   - Sempre manter `docs/planos/leilao.md` atualizado conforme os itens forem concluídos.
4. **Comunicação:** Seja direto, técnico e objetivo em português. Destaque riscos (como dados de teste, Pix de homologação ou limite de 5 MB para Static Resource de vídeo) antes de executar ações destrutivas ou de publicação.
