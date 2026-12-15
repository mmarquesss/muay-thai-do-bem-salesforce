# Muay Thai do Bem — Salesforce

Projeto Salesforce DX do **Instituto Muay Thai do Bem**: CRM em NPSP (Nonprofit Success Pack) e o **Portal MTDB**, um site Experience Cloud (LWR) onde o público conhece o Instituto, escolhe um plano de doação e participa do leilão beneficente.

- **Org de trabalho:** sandbox `devmtdb` (passar sempre `-o devmtdb` nos comandos `sf`)
- **Site:** `Portal MTDB` — `https://institutoesportivoculturaleeducaci--devmtdb.sandbox.my.site.com/portal`
- **Branch ativa:** `feat/leilao-portal` (baseada em `feat/bolsa-aluno-portal`)
- **Estado em 07/12/2026:** leilão beneficente pronto para o evento de **08/12/2026**

## O que existe hoje

### Portal público (`/portal`) — LWC `portalMtdb`

| Parte | Componente | Observação |
| --- | --- | --- |
| Banner e chamada | `portalMtdb` | Foto em `MTDB_Portal_Banner`, botão para o leilão |
| Bolsa Aluno (planos) | `portalPlanos` | Planos vêm de `MTDB_Plano_Doacao__mdt`, em ordem crescente de valor |
| Histórias | `portalFotos` + `portalTimeline` | Carrossel automático com 42 fotos (`MTDB_Fotos_Historias`), em ordem aleatória |
| Formulário "Quero apoiar" e Pix | `portalMtdb` + `PortalApoioController` | Cria Lead; chave Pix em `MTDB_Configuracao__c` |
| Minha área (`/portal/minha-area`) | só na org | Ainda sem uso: ver [plano](docs/planos/minha-area.md) |

### Leilão beneficente (`/portal/leilao`) — LWC `portalLeilao`

Página sem login, com lances ao vivo (atualiza a cada 5 s), banner dos lotes principais, QR Code para a plateia e modo "vencedores" ao encerrar.

- **Objetos:** `Leilao_Lote__c` e `Leilao_Lance__c` (separados do NPSP, para apagar até **07/01/2027** — LGPD)
- **Apex:** `PortalLeilaoController` (painel e lance, com trava de concorrência) e `LeilaoAdmin` (limpar lances)
- **Operação pela org:** app **MTDB** → guia **Lotes do Leilão** → botões **Abrir lances**, **Fechar lances**, **Encerrar lote**, **Reabrir lote** e **Limpar lances**; guia **Lances do Leilão** mostra quem deu lance
- **Permissões:** `MTDB_Leilao` (equipe) e `MTDB_Leilao_Visitante` (visitante do site)

### CRM (NPSP)

Planos Bolsa Aluno em doações recorrentes, fluxos de ativação e boas-vindas, layouts e relatórios. Detalhes em [docs/planos/bolsa-aluno.md](docs/planos/bolsa-aluno.md).

## Documentos

| Documento | Conteúdo |
| --- | --- |
| [docs/planos/leilao.md](docs/planos/leilao.md) | Plano vivo do leilão: página, lotes, operação no dia e limpeza LGPD |
| [docs/planos/bolsa-aluno.md](docs/planos/bolsa-aluno.md) | Planos de doação no portal e automação no CRM |
| [docs/planos/minha-area.md](docs/planos/minha-area.md) | Diagnóstico e plano de estruturação da Minha área |
| [docs/requisitos.md](docs/requisitos.md) | Histórias de usuário e requisitos do projeto |
| [docs/plano-acao-fase1.md](docs/plano-acao-fase1.md) | Plano de ação da Fase 1 do CRM |
| [docs/planner-fase1-passo-a-passo.md](docs/planner-fase1-passo-a-passo.md) | Passo a passo da Fase 1 |
| [CLAUDE.md](CLAUDE.md) | Diretrizes para trabalhar no projeto com o Claude Code |

## Como trabalhar

Fazer o deploy só do que mudou, com simulação antes:

```bash
sf project deploy start -o devmtdb --source-dir force-app/main/default/lwc/portalLeilao --dry-run
```

```bash
sf project deploy start -o devmtdb --source-dir force-app/main/default/lwc/portalLeilao
```

Mudanças em LWC ou em recursos estáticos só aparecem no site depois de republicar (leva cerca de 1 minuto):

```bash
sf community publish -n "Portal MTDB" -o devmtdb
```

Rodar os testes Apex do portal:

```bash
sf apex run test -o devmtdb --class-names PortalApoioControllerTest --class-names PortalLeilaoControllerTest --class-names LeilaoAdminTest --result-format human --wait 10
```

Mudanças em registros (`Leilao_Lote__c`, `MTDB_Configuracao__c`) valem na hora, sem republicar.

## Cuidados

- **Não fazer deploy da pasta `layouts` inteira:** os layouts de Contato do repositório diferem dos da org. Passar o arquivo do layout que mudou.
- **Não dar refresh na sandbox `devmtdb`** antes de concluir o pós-evento do leilão (Fase 5 do plano).
- **Dados de teste:** a chave Pix da sandbox é de homologação; conferir antes do evento.
- **Fotos do portal:** `MTDB_Portal_Banner` e `MTDB_Fotos_Historias` estão na org, mas não neste repositório, que é público (ver [docs/planos/leilao.md](docs/planos/leilao.md), seção 6).
