# Diagnóstico

1. Execute `runnerbay doctor`. Confira arquitetura, capacidade, ferramentas e conta. `install --os SISTEMA` pode instalar dependências via Homebrew e pedir autorização no navegador do Mac.
2. Execute `runnerbay status`. Máquina, serviço, conexão no GitHub e job são sinais independentes. Com a máquina parada o serviço fica desconhecido. `job=true` bloqueia parada e reinício. Se houver erro de acesso, confira `gh auth status` e a administração do repositório.
3. Use `runnerbay logs linux dono/projeto`, substituindo o sistema quando necessário. Logs de jobs podem conter dados privados. Revise antes de compartilhar.
4. Se o inventário estiver vazio, confira primeiro se o recurso já existe. No Ubuntu tradicional, repita o registro original com o mesmo modo. Para container ou serviço nativo existente sem inventário, preserve a configuração e investigue a divergência antes de tentar registrar novamente. Em conflito, compare o ID no GitHub, a VM e a entrada JSON. Não apague o inventário para forçar substituição. Para unidade desconhecida numa máquina compartilhada, registre novamente cada projeto legítimo antes de parar.
5. Para falha do Docker, confira a rede, o Docker Hub e a versão do OrbStack. Para Tart ou UTM, confirme espaço livre, versão, agente e ausência de outra VM RunnerBay não Linux ativa. Consulte os guias específicos.
6. Se a instalação falhar por SHA-256, baixe os dois arquivos da mesma revisão confiável. Depois de mudanças nas fontes, execute `bash build.sh` e `bash tests/smoke.sh`.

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
