# Arquitetura do RunnerBay

`bash build.sh` concatena os módulos Bash na ordem definida pelo build, incorpora `src/workflows.py` em um heredoc e atualiza o SHA-256 de `install.sh`. Distribua o instalador e `runnerbay.sh` da mesma revisão. O hash detecta truncamento e mistura de versões. A confiança no instalador depende da origem escolhida. `bash tests/smoke.sh` recompila em um diretório temporário e compara os dois arquivos byte a byte.

- `cli.sh` interpreta a sintaxe antiga e nova e separa consultas de comandos com efeitos.
- `github.sh` resolve URLs, exige projeto privado ativo, lista runners com paginação e confere nome, etiqueta, ID, estado e ocupação. O Mac usa `gh`. Só o token temporário segue por stdin para o configurador. Cada serviço mantém as credenciais próprias do runner no ambiente de execução.
- `inventory.sh` calcula identidades e grava um JSON por sistema, modo e ID em `~/.config/runnerbay`. Diretório 0700, entradas 0600, substituição por rename e exclusão mútua com `shlock`. O inventário contém projeto, IDs, máquina, sistema, modo e compartilhamento, sem tokens.
- `runners.sh` coordena capacidade, registro, consulta e operações por máquina. `src/providers` encapsula OrbStack, Docker, launchd, Tart e UTM. Uma falha por projeto ou plataforma produz saída não zero e preserva sucessos anteriores.
- `workflows.py` só roda com `--ajustar` após sucesso de todos os registros. Usa um subconjunto conservador de YAML, exige arquivo limpo igual ao HEAD, evita links e preserva comentários e quebras. Revise o diff.

## Seleção e identidade

A CLI valida o par sistema/modo antes de autenticar. A resolução usa uma lista fechada de provedores. O ciclo comum consulta identidade e ocupação no GitHub antes de parar, verifica o serviço e aguarda confirmação online após registro ou inicialização.

Entradas antigas `SISTEMA-ID.json` sem `mode` representam `vm`. A leitura preserva o arquivo. Os modos novos usam `linux-container-ID.json` e `macos-native-ID.json`. O primeiro guarda também o ID completo da instância Docker. O segundo depende do vínculo entre o proprietário, o projeto e os UIDs do operador e do serviço em arquivo administrado pelo root.

O nome remoto dos novos modos é `runnerbay-SISTEMA-MODO-ID`. Os registros usam `--no-default-labels` e uma etiqueta específica por sistema, modo e arquitetura. Uma etiqueta adicional bloqueia a reconciliação. Quem pode alterar workflows pode selecionar a etiqueta. Revise permissões, eventos e código de terceiros.

## Validação dos provedores

| Sistema e modo | Ambiente | Evidência disponível |
| --- | --- | --- |
| Linux `vm` | Ubuntu no OrbStack | Job ARM64 e reinício em validação anterior. Regressão local com mocks. |
| Linux `container` | Docker do OrbStack | [Jobs ARM64](container.md#validação-em-apple-silicon), repetição de registro, recusa de parada durante job e retomada. |
| macOS `native` | Conta padrão e LaunchDaemon | [Jobs ARM64 em conta dedicada](macos.md#macos-nativo), isolamento de arquivo privado, bloqueio de parada durante o job e reinício do serviço. |
| macOS `vm` | Tart | Operações simuladas. Falta executar o ciclo completo em VM. |
| Windows `vm` | UTM | Operações simuladas e XML validado. Falta qualificar instalação e job na VM. |

Em 15/12/2026, os modos nativo e container concluíram quatro jobs cada no mesmo repositório privado. Na última rodada, os dois apareceram ocupados simultaneamente e concluíram os jobs com suas respectivas etiquetas. O teste incluiu espera controlada para observar a ocupação. A duração não mede desempenho de build.

## Compatibilidade e limites

O Ubuntu tradicional conserva `gha-repo-ID` ou `gha-user-OWNER`, `/etc/orb-actions-owner`, `/var/lib/orb-actions-ready-v1`, `ghaID`, `/home/ghaID/actions-runner`, `orb-ID`, etiqueta `orbstack` e unidades do systemd. Uma lista vazia confirmada difere de falha de consulta. Com identidade local comprovada e registro remoto ausente, a CLI para a unidade, guarda a configuração anterior em `.previous.*` no convidado e registra sem `--replace`. Um ID conflitante bloqueia a operação.

A parada exige confirmação de todos os runners inventariados da máquina. Em modo compartilhado, uma unidade extra bloqueia a operação. A API não reserva o runner entre a consulta e a parada. Suspenda novos disparos se precisar de uma janela sem concorrência. A exclusão entre Tart e UTM cobre VMs RunnerBay visíveis aos provedores. Não gerencia máquinas externas.

Os limites locais de RAM total e disco livre são orçamentos conservadores de provisionamento, não mínimos publicados pelos fornecedores. Linux e macOS nativo exigem 4/8 GiB, Tart 12/80 e UTM 12/96. Reserve espaço adicional para SDKs e builds. O disco é verificado no destino e em TMPDIR. A checagem não reserva recursos nem mede a pressão instantânea de RAM. Nenhuma imagem é excluída para abrir espaço.
