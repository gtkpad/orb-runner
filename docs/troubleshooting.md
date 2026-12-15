# Diagnóstico

1. Execute `runnerbay doctor`. Confira arquitetura, capacidade, ferramentas e conta. `install --os SISTEMA` pode instalar dependências via Homebrew e pedir autorização no navegador do Mac.
2. Execute `runnerbay status`. Máquina, serviço, conexão no GitHub e job são sinais independentes. Com a máquina parada o serviço fica desconhecido. `job=true` bloqueia parada e reinício. Se houver erro de acesso, confira `gh auth status` e a administração do repositório.
3. Use `runnerbay logs linux dono/projeto`, substituindo o sistema quando necessário. Logs de jobs podem conter dados privados. Revise antes de compartilhar.
4. Se o inventário estiver vazio, repita o registro original com o mesmo modo. Em conflito, compare o ID no GitHub, a VM e a entrada JSON. Não apague o inventário para forçar substituição. Para unidade desconhecida numa máquina compartilhada, registre novamente cada projeto legítimo antes de parar.
5. Para falha do Docker, confira a rede, o Docker Hub e a versão do OrbStack. Para Tart ou UTM, confirme espaço livre, versão, agente e ausência de outra VM RunnerBay não Linux ativa. Consulte os guias específicos.
6. Se a instalação falhar por SHA-256, baixe os dois arquivos da mesma revisão confiável. Depois de mudanças nas fontes, execute `bash build.sh` e `bash tests/smoke.sh`.
