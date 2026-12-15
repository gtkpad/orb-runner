# Diagnóstico

1. Execute `runnerbay doctor`. Confira arquitetura, capacidade, ferramentas e conta. `install --os SISTEMA` pode instalar dependências via Homebrew e pedir autorização no navegador do Mac.
2. Execute `runnerbay status`. Máquina, serviço, conexão no GitHub e job são sinais independentes. Com a máquina parada o serviço fica desconhecido. `job=true` bloqueia parada e reinício. Se houver erro de acesso, confira `gh auth status` e a administração do repositório.
3. Use `runnerbay logs linux dono/projeto`, substituindo o sistema quando necessário. Logs de jobs podem conter dados privados. Revise antes de compartilhar.
4. Se o inventário estiver vazio, confira primeiro se o recurso já existe. No Ubuntu tradicional, repita o registro original com o mesmo modo. Para container ou serviço nativo existente sem inventário, preserve a configuração e investigue a divergência antes de tentar registrar novamente. Em conflito, compare o ID no GitHub, a VM e a entrada JSON. Não apague o inventário para forçar substituição. Para unidade desconhecida numa máquina compartilhada, registre novamente cada projeto legítimo antes de parar.
5. Para falha do Docker, confira a rede, o Docker Hub e a versão do OrbStack. Para Tart ou UTM, confirme espaço livre, versão, agente e ausência de outra VM RunnerBay não Linux ativa. Consulte os guias específicos.
6. Se a instalação falhar por SHA-256, baixe os dois arquivos da mesma revisão confiável. Depois de mudanças nas fontes, execute `bash build.sh` e `bash tests/smoke.sh`.

## Skill para agentes

- Confira `command -v runnerbay` e `runnerbay --help` no ambiente do agente. Se a ajuda não listar `skill`, atualize a CLI antes de prosseguir. Versões antigas podem tratar um subcomando desconhecido como projeto para registro.
- Execute `runnerbay skill --status` no clone. O comando consulta os arquivos nos dois escopos. Fora do Git, só o global fica disponível.
- Se a cópia estiver desatualizada, repita `runnerbay skill --install --global` ou `runnerbay skill --install --local`. Se houver conflito, revise o caminho indicado e preserve as edições antes de mover o arquivo por conta própria. Links simbólicos, inclusive nas pastas de destino, bloqueiam a escrita. Use `--target agents` ou `--target claude` para atuar só no destino escolhido.
- Se a skill instalada não aparecer ou aparecer em duplicidade, confira a confiança no projeto, as regras de descoberta da ferramenta e as cópias nos dois escopos. Reabra a sessão. Para remover uma cópia íntegra, use `--uninstall` com o mesmo escopo e destino, antes de remover a CLI.

Em 15/12/2026, no macOS ARM64, a verificação usou uma pasta pessoal temporária, um repositório descartável e acesso externo bloqueado nos agentes. A tabela registra descoberta, sem executar prompts, jobs ou operações em runners reais. Consulte também os [caminhos documentados](../README.md#agentes-de-ia).

| Ferramenta | Evidência observada |
| --- | --- |
| Codex CLI 0.177.4 | `skills/list` retornou `runnerbay` habilitada nos escopos de usuário e repositório. |
| Claude Code 2.1.327 | A lista de comandos na inicialização incluiu `runnerbay` em testes separados de cada escopo. |
| OpenCode 1.18.35 | `opencode debug skill` listou a skill em cada escopo. Com os dois destinos, o caminho selecionado pode variar. |
| GitHub Copilot CLI 1.0.63 | O menu sugeriu `/runnerbay` nos dois escopos, testados separadamente. |
| Kimi Code 2.10.0 | O menu exibiu `skill:runnerbay` como global e, em outro teste, como local após confiar no projeto temporário. |
| Antigravity CLI 1.5.31 | A sessão exigiu login antes da consulta. Descoberta pendente. |
| Gemini CLI | Executável indisponível no PATH. |
| Cursor | O comando `agent` disponível era o Grok 1.0.92. Seu `inspect --json` listou a cópia global. A descoberta no editor Cursor segue sem confirmação. |

## Falhas de partida e recuperação

- Se o GitHub indicar mudança de proprietário, visibilidade ou estado, confira todos os projetos da máquina antes de ligar. Não edite IDs no inventário para contornar a recusa.
- Se o Ubuntu estiver ligado com serviço inativo e registro offline, confirme a ausência de jobs e repita `runnerbay register dono/projeto --os linux --mode vm` com a mesma opção de compartilhamento da instalação original. Confira se o ID foi preservado. O registro atual habilita recuperação automática. Em falhas repetidas, confira `runnerbay logs linux dono/projeto --mode vm` e corrija a causa antes de repetir o registro. O systemd limita as tentativas para evitar reinícios contínuos.
- Se a máquina macOS estiver sem serviço carregado após falha do launchd, use `runnerbay stop macos dono/projeto --mode native` para assegurar a desativação no boot antes de investigar o plist e as permissões.
- Se o build for interrompido, repita `bash build.sh` e confira os dois arquivos gerados antes de distribuir.

## Mais de um modo

- **Seleção ambígua** — Consulte `runnerbay status` e repita a operação com `--mode vm`, `--mode container` ou `--mode native`. O filtro de sistema vem imediatamente após o comando.
- **Container desconhecido** — Compare `docker --context orbstack ps -a --no-trunc` com o campo `instance` de `~/.config/runnerbay/linux-container-ID.json`. Confirme a origem da imagem, a conta, o registro remoto e as montagens antes de intervir. O nome sozinho não comprova propriedade.
- **Conta ou serviço divergente** — Confira `id rbID`, `launchctl print system/org.runnerbay.ID` e os caminhos do [guia nativo](macos.md#macos-nativo), substituindo ID pelo número do repositório. Não execute a CLI com sudo. Se a instalação foi interrompida, preserve os arquivos para revisão administrativa.
- **Job em fila** — Confira a etiqueta exata em Settings → Actions → Runners. Os novos modos não recebem etiquetas automáticas. Com o serviço parado ou offline, use o modo correto em `start`. Para jobs ajustados, `USE_GITHUB_RUNNER=true` permite retornar ao GitHub em novas execuções.
- **Diagnóstico dos modos novos** — `doctor --os linux --mode container` valida o Docker local do OrbStack e a capacidade. `doctor --os macos --mode native` verifica ferramentas e capacidade. O código de saída zero indica sucesso dessas verificações. A conta dedicada é conferida durante a instalação e operação.

## Validação antes de adotar

Na raiz do checkout, execute os comandos abaixo.

```bash
bash build.sh
bash tests/smoke.sh
bash tests/workflows.sh
bash tests/modes.sh
bash tests/native.sh
```

A suíte smoke também chama a de workflows. É possível executar esta última separadamente para diagnosticar problemas no YAML. As suítes usam ambientes temporários e simulações. A suíte nativa valida também o plist, a sintaxe das regras do sudo e a limpeza do checkout.

Em um projeto privado de teste, registre os modos escolhidos e dispare um job manual por etiqueta. Confira o usuário, a arquitetura e a ausência de acesso a um arquivo de teste privado do operador. No container confirme a ausência de `/var/run/docker.sock`. Teste a recusa de parada com job ocupado, o mesmo ID após novo registro, parada manual, reinício do Mac e convivência com as VMs. Suspenda novos disparos antes de qualquer parada planejada.

Para comparar desempenho, mantenha o mesmo commit, dependências e carga. Registre modelo do Mac, versão do sistema, tempo até ficar online, duração do job, CPU, RAM em repouso e sob carga, espaço em disco e concorrência. Separe execuções com cache frio e quente. Meça também o consumo total do Mac para incluir os recursos compartilhados do OrbStack.

## Validação do serviço nativo

Se uma versão anterior encerrar `start` com `remote: unbound variable`, atualize a CLI para uma revisão que inclua `be1f3b6`. Confira o registro com `runnerbay status macos dono/projeto --mode native` e repita `runnerbay start macos dono/projeto --mode native`. A correção preserva a conta, o serviço e o ID do runner.

Para repetir o teste de isolamento, crie um arquivo vazio com `mktemp /Users/Shared/runnerbay-check.XXXXXXXX` na conta do operador e confirme o modo 0600. No job, verifique que o arquivo existe e que o usuário dedicado não consegue ler nem escrever nele. Use somente esse arquivo descartável. Remova-o pela conta do operador após os testes.
