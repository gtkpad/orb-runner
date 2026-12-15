# Arquitetura do RunnerBay

`bash build.sh` concatena os módulos Bash na ordem definida pelo build, incorpora `src/workflows.py` em um heredoc e atualiza o SHA-256 de `install.sh`. Distribua o instalador e `runnerbay.sh` da mesma revisão. O hash detecta truncamento e mistura de versões. A confiança no instalador depende da origem escolhida. `bash tests/smoke.sh` recompila em um diretório temporário e compara os dois arquivos byte a byte.

- `cli.sh` interpreta a sintaxe antiga e nova e separa consultas de comandos com efeitos.
- `github.sh` resolve URLs, exige projeto privado ativo, lista runners com paginação e confere nome, etiqueta, ID, estado e ocupação. O Mac usa `gh`. Só o token temporário segue por stdin para o configurador. Cada serviço mantém as credenciais próprias do runner no convidado.
- `inventory.sh` calcula identidades e grava um JSON por sistema e ID em `~/.config/runnerbay`. Diretório 0700, entradas 0600, substituição por rename e exclusão mútua com `shlock`. O inventário contém apenas projeto, IDs, máquina, sistema e modo.
- `runners.sh` coordena capacidade, registro, consulta e operações por máquina. `src/providers` encapsula OrbStack, Tart e UTM. Uma falha por projeto ou plataforma produz saída não zero e preserva sucessos anteriores.
- `workflows.py` só roda com `--ajustar` após sucesso de todos os registros. Usa um subconjunto conservador de YAML, exige arquivo limpo igual ao HEAD, evita links e preserva comentários e quebras. Revise o diff.

## Compatibilidade e limites

Linux conserva `gha-repo-ID` ou `gha-user-OWNER`, `/etc/orb-actions-owner`, `/var/lib/orb-actions-ready-v1`, `ghaID`, `/home/ghaID/actions-runner`, `orb-ID`, etiqueta `orbstack` e unidades do systemd. Uma lista vazia confirmada difere de falha de consulta. Com identidade local comprovada e registro remoto ausente, a CLI para a unidade, guarda a configuração anterior em `.previous.*` no convidado e registra sem `--replace`. Um ID conflitante bloqueia a operação.

A parada exige confirmação de todos os runners inventariados da máquina. Em modo compartilhado, uma unidade extra bloqueia a operação. A API não reserva o runner entre a consulta e a parada. Suspenda novos disparos se precisar de uma janela sem concorrência. A exclusão entre Tart e UTM cobre VMs RunnerBay visíveis aos provedores. Não gerencia máquinas externas.

Os limites locais de RAM total e disco livre são orçamentos conservadores de provisionamento, não mínimos publicados pelos fornecedores. Linux exige 4/8 GiB, macOS 12/80 e Windows 12/96. O disco é verificado no destino e em TMPDIR. A checagem não reserva recursos nem mede a pressão instantânea de RAM. Nenhuma imagem é excluída para abrir espaço.
