# RunnerBay para agentes de IA

Use este guia offline com a CLI instalada no Mac, sem sudo. Os comandos de
operação podem acessar o GitHub. Substitua dono/projeto pelo nome completo
do repositório privado e ativo. Use somente código e workflows confiáveis.
Antes de alterar recursos, confira o escopo autorizado e os projetos afetados.
Nunca coloque tokens em argumentos, arquivos de inventário ou relatórios.

## Diagnóstico

- Comece com `runnerbay --help` e `runnerbay status`. Sem argumentos,
  `runnerbay` tenta registrar o origin do clone ou solicita um projeto.
- Confira a conta com `gh auth status` e a permissão para administrar runners.
  Use `runnerbay doctor --os linux --mode vm`, substituindo sistema e modo
  pelos escolhidos. Leia os avisos de ferramentas, arquitetura, RAM e disco.
- Confira o origin e a visibilidade antes do registro. Um inventário vazio
  não garante que a máquina ou o registro remoto esteja ausente.

## Escolha do ambiente e etiqueta do job

| Sistema | Modo | Quando usar | runs-on |
| --- | --- | --- | --- |
| linux | vm | Ubuntu no OrbStack, Docker, Compose ou serviços | orbstack |
| linux | container | Linux ARM64 sem Docker interno, na VM do OrbStack | runnerbay-linux-container-arm64 |
| macos | native | Mac ARM64 físico, conta padrão dedicada por projeto | runnerbay-macos-native-arm64 |
| macos | vm | Tart ARM64 experimental, sem Xcode completo na base | runnerbay-macos-arm64 |
| windows | vm | UTM ARM64 experimental, requer ISO compatível | runnerbay-windows-arm64 |

O padrão é Linux em VM. Tart e UTM exigem Apple Silicon e só uma dessas
VMs RunnerBay pode ficar ativa por vez. Os ambientes persistem entre jobs.
Para container e native, use somente a etiqueta indicada, sem self-hosted.

## Preparação e registro

`runnerbay install --os linux --mode vm` prepara o ambiente e pode instalar
dependências e abrir o navegador para autenticação. Troque o par de opções
conforme a tabela. O exemplo registra e consulta um runner Linux em VM.

```bash
runnerbay register dono/projeto --os linux --mode vm
runnerbay status linux dono/projeto --mode vm
```

Para macOS nativo, obtenha o ID com `gh api repos/dono/projeto --jq .id`.
O operador deve reservar a conta padrão rbID sem credenciais pessoais.
Somente com autorização específica para a preparação administrativa, use
`runnerbay install dono/projeto --os macos --mode native`. Depois execute
`runnerbay register dono/projeto --os macos --mode native` se autorizado.

O registro aceita vários projetos e uma lista como `--os linux,macos` em VM.
Confira a contagem final. Uma falha parcial preserva sucessos anteriores.
Repita apenas as operações necessárias, mantendo o modo e o compartilhamento.

## Compartilhamento

`runnerbay register dono/api dono/web --os linux --mode vm --compartilhar`
cria serviços separados na mesma máquina. Compartilhe apenas entre projetos
do mesmo proprietário e de confiança mútua. Docker dá controle sobre a VM.
Mesmo com filtro de projeto, parar ou reiniciar afeta toda a máquina.
Use `--todos` somente se o pedido abranger todos os projetos pessoais
privados ativos. Essa opção substitui a lista e não vale para native.

## Gerenciamento

Use o sistema logo depois do comando e especifique o modo para evitar
ambiguidade. Sem filtro de projeto a operação pode atingir várias máquinas.
Escolha somente a ação solicitada.

```bash
runnerbay status linux dono/projeto --mode vm
runnerbay logs linux dono/projeto --mode vm
runnerbay start linux dono/projeto --mode vm
runnerbay stop linux dono/projeto --mode vm
runnerbay restart linux dono/projeto --mode vm
```

Confira os outros projetos da máquina. Não force parada ou reinício com job
ativo, serviço inacessível ou estado incerto. Revise dados privados nos logs.

## Workflows

O registro comum preserva os workflows. Para registrar e ajustar o clone
atual, confira o origin, `git status --short` e a autorização para ambos.
Use `runnerbay register --os linux --mode vm --ajustar` sem listar projetos,
com Python 3.8+ e o mesmo modo e compartilhamento do registro original.
O ajuste só ocorre após o registro bem-sucedido. Preserva arquivos com
edições locais e ignora seleções complexas, como matrizes e expressões.
Revise `git diff -- .github/workflows`, dependências indiretas, arquitetura
e jobs ignorados. Não publique sem autorização. Nos jobs já ajustados e
publicados, a variável de repositório USE_GITHUB_RUNNER=true volta ao GitHub
para novas execuções. Use false para voltar ao runner local.

## Recuperação e verificação

- Em 403 ou 404, confira conta, acesso e proprietário. Diante de mudança de
  visibilidade ou identidade, suspenda novas partidas. Preserve inventário,
  serviços e configurações para investigar. Não force uma substituição.
- No Ubuntu com serviço inativo, confira logs, identidade e ausência de jobs
  antes de repetir o registro original. Para container ou serviço nativo sem
  inventário, investigue a divergência antes de registrar novamente.
- Repita o status com os mesmos filtros. Confira máquina, serviço, GitHub,
  job e eventuais avisos de ID. Depois de iniciar, espere máquina em execução,
  serviço ativo e runner online. Após parar, confirme a máquina parada.
- Para job em fila, confira Mac acordado, disponibilidade, etiqueta exata,
  variável de retorno e versão publicada do workflow. Só dispare um job
  se autorizado. Verifique no GitHub o runner selecionado e o resultado.
  Relate separadamente diagnóstico, registro online e execução real.
