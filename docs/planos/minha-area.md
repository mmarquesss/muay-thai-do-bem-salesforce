# Plano de estruturação — Minha área (portal logado)

> Levantamento feito em **07/12/2026** na sandbox `devmtdb`, só leitura: nada foi alterado na org para este plano.
> Relacionado: `docs/planos/bolsa-aluno.md` (Fase 4 e decisão em aberto 9.4).

## 1. Resumo

A Minha área **já está construída** na org: tela, login próprio e consultas no servidor. Ela "não mostra nada" porque **ninguém consegue entrar**: a sandbox não tem licença de comunidade nem usuário de portal. O trabalho, portanto, é menos "criar a tela" e mais **liberar o acesso, versionar o que existe e completar o conteúdo** ("Meu plano" do Bolsa Aluno).

## 2. Como está hoje

### 2.1 O que existe na org

| Peça | Situação |
| --- | --- |
| Rota `/portal/minha-area` | Existe, exige login (`RequiresLogin`), mostra o componente `portalAreaApoiador` |
| Rota `/portal/login` | Existe, com tela própria em português (`portalLogin`): entrar e "esqueci minha senha" |
| Botão no portal | "Entrar" para visitante (leva ao login com retorno para a Minha área); vira "Minha área" para quem está logado |
| `PortalLoginController` | Faz o login (`Site.login`) e a troca de senha, com mensagens genéricas e destino só interno |
| `PortalApoiadorController` (+ teste) | Carrega tudo filtrado pelo contato do usuário logado, resolvido no servidor |
| Permission set `MTDB — Portal Apoiador` | Dá acesso às classes da área; sem permissão direta em objetos |

Abas que a tela já tem:

| Aba | Conteúdo |
| --- | --- |
| Resumo | Doado no ano e total, doações mensais ativas, horas de voluntariado, "Meus dados" (e-mail, celular, núcleo, consentimento LGPD), último comunicado |
| Minhas doações | Doações mensais (valor, periodicidade, próxima parcela, situação), histórico de doações e Pix para doar de novo |
| Voluntariado | Formulário para registrar horas e lista das horas com situação |
| Comunicados | Histórias publicadas com público "Apoiadores" |
| Transparência | Indicadores e gráficos agregados do Instituto |

### 2.2 Por que não aparece nada

| Verificação na `devmtdb` | Resultado |
| --- | --- |
| Licenças Customer Community / Login / Plus / Partner | **Todas com 0 licenças, desativadas** |
| Usuários ligados a um Contato (usuários de portal) | **Nenhum** |
| Autocadastro no site | Desligado |
| Login de usuário interno no site | Desligado |
| Acesso como visitante a `/portal/minha-area` | Redireciona para o login (conferido no navegador) |

Sem licença não dá para criar usuário de portal; sem usuário, o login nunca passa. Um usuário interno (administrador) também não entra: o site não aceita login interno e o controller responde "Esta área é para voluntários e doadores com login no portal" para quem não tem contato.

### 2.3 Lacunas além do acesso

- **Nada disso está no repositório:** `portalAreaApoiador`, `portalLogin`, `PortalApoiadorController`, `PortalLoginController`, `PortalTransparenciaController` e as rotas de login e Minha área só existem na org (última alteração em 07/11, feita por outro administrador da org).
- **"Meu plano" não existe:** a tela mostra a doação mensal, mas não o plano do Bolsa Aluno, os benefícios, o afilhado, o botão "Quero mudar de plano" nem o badge (itens 4.2 e 4.3 do plano Bolsa Aluno).
- **Sem conteúdo para mostrar:** 14 doações recorrentes na sandbox, mas 0 horas de voluntariado e 0 histórias publicadas (a aba Comunicados ficaria vazia).
- **Páginas padrão em inglês:** a página de cadastro (`/register`) ainda é o modelo padrão da Salesforce; as de troca de senha precisam ser conferidas.
- **Não verificado:** quantas licenças de comunidade a produção tem (não há acesso à produção neste ambiente).

## 3. Decisões que destravam o plano

| # | Decisão | Opções | Recomendação |
| --- | --- | --- | --- |
| D1 | Licença | Customer Community (por usuário) · Customer Community Login (por acesso) | Confirmar o que a ONG tem em produção e o que o programa para organizações sem fins lucrativos cobre. Doador entra poucas vezes por mês, perfil típico de licença por login |
| D2 | Quem cria o usuário | Equipe, na ativação do plano · autocadastro | Equipe na ativação (já é o que o texto do login orienta e a recomendação 9.4 do Bolsa Aluno) |
| D3 | Público | Só doadores · doadores e voluntários | Os dois: a tela já tem a aba de voluntariado |
| D4 | Mudança de plano | Doador altera sozinho · pedido vira tarefa para a captação | Tarefa para a captação (como previsto no Bolsa Aluno 4.2) |

## 4. Fases

### Fase 0 — Versionar o que já existe (sem mudar a org)

- [ ] Baixar para o repositório os dois componentes, as três classes com testes, o permission set `MTDB — Portal Apoiador` e as rotas/views de login e Minha área.
- [ ] Rodar os testes Apex dessas classes e registrar a cobertura.
- [ ] Abrir PR só com esse versionamento.

**Pronto quando:** o repositório reproduz a Minha área que está na org.

### Fase 1 — Liberar o acesso

- [ ] Resolver D1 e ter licenças disponíveis na sandbox (as licenças da sandbox vêm da produção).
- [ ] Criar o perfil de apoiador a partir do perfil da licença escolhida e incluí-lo como membro do site Portal MTDB.
- [ ] Atribuir `MTDB — Portal Apoiador` e conferir que o dono da conta do contato tem papel na hierarquia (exigência para criar usuário de portal).
- [ ] Criar um contato de teste com doação recorrente e o usuário de portal dele.
- [ ] Entrar pelo `/portal/login` e percorrer as cinco abas.

**Pronto quando:** o usuário de teste entra e vê os próprios dados, e um segundo usuário de teste não vê os dados do primeiro.

### Fase 2 — "Meu plano" (Bolsa Aluno)

- [ ] Levar ao controller o plano da doação recorrente, a data de ativação e os benefícios vindos de `MTDB_Plano_Doacao__mdt`.
- [ ] Mostrar o afilhado só pelo primeiro nome, quando houver.
- [ ] Botão "Quero mudar de plano" criando uma tarefa para a captação (D4).
- [ ] Badge para redes sociais com botão de download (Parceiro em diante).
- [ ] Cobrir os novos métodos com testes.

**Pronto quando:** o usuário de teste vê "Meu plano: Padrinho/Madrinha" com os benefícios certos.

### Fase 3 — Conteúdo e estados vazios

- [ ] Publicar ao menos uma história com público "Apoiadores" e conferir a aba Comunicados.
- [ ] Testar o registro de horas de ponta a ponta, incluindo a aprovação pela coordenação.
- [ ] Revisar as mensagens de quando não há doação, hora ou comunicado.
- [ ] Traduzir e padronizar as páginas de cadastro e de troca de senha, ou desativar o cadastro se D2 for "equipe cria".

### Fase 4 — Entrada do apoiador

- [ ] Criar o usuário de portal no momento da ativação do plano (D2) e enviar o acesso no e-mail de boas-vindas.
- [ ] Definir o que acontece quando o plano é cancelado (desativar o usuário ou manter o histórico visível).
- [ ] Documentar para a equipe como criar, reenviar e desativar acessos.

### Fase 5 — Segurança, testes e publicação

- [ ] Confirmar que o visitante não consegue chamar as classes da área e que nenhum identificador vindo da tela decide de quem é o dado.
- [ ] Testar em celular e computador com o usuário de teste.
- [ ] Revisar LGPD: quais dados aparecem, como o apoiador pede correção ou exclusão.
- [ ] Publicar o site e levar para produção.

## 5. Riscos

- **Licença é o caminho crítico:** sem ela nenhuma fase depois da 0 pode ser testada.
- **Dados pessoais e financeiros:** a área mostra doações por pessoa; qualquer falha de filtro expõe dados de terceiros. Por isso o teste com dois usuários na Fase 1.
- **Código só na org:** enquanto a Fase 0 não for feita, uma atualização da sandbox apaga a Minha área.
