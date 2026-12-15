# Repository Guidelines

## Estrutura

O RunnerBay gerencia runners privados do GitHub Actions pelo macOS. Comece por `src/cli.sh` para argumentos e despacho. Mantenha a resolução de sistema e modo em `src/inventory.sh`, o ciclo de vida em `src/runners.sh` e a autenticação e reconciliação remota em `src/github.sh`.

Em `src/providers/`, o modo padrão `vm` usa OrbStack, Tart ou UTM. Os modos `container` (Linux) e `native` (macOS) usam `docker.sh` e `native.sh`. Altere `src/workflows.py` para ajustar YAML. Consulte [arquitetura](docs/architecture.md) e os guias de cada plataforma.

## Desenvolvimento

Execute na raiz do repositório.

- `bash build.sh` gera `runnerbay.sh`, verifica a sintaxe e atualiza o SHA-256 em `install.sh`. Após editar fontes, inclua os dois artefatos no mesmo commit.
- `VERSION` define a versão exibida por `runnerbay --version`. Para lançar uma versão, atualize o [changelog](CHANGELOG.md) e siga o [procedimento de publicação](docs/releases.md).
- `bash runnerbay.sh --help` apresenta a CLI. Sem argumentos ela pode registrar um runner.
- `bash runnerbay.sh skill` exibe o guia offline. Mantenha a ativação em `src/SKILL.md`, o guia em `src/guide.md` e as operações de instalação em `src/skill.sh`. Preserve o despacho antes da autenticação e do acesso ao inventário.
- `bash install.sh` instala a CLI em `~/.local/bin` e configura o PATH.

Mantenha compatibilidade com Bash 3.2 e Python 3.8+. Use dois espaços no Bash, quatro no Python e funções em `snake_case`. Coloque expansões entre aspas, reutilize `fail` e `log` e escreva diagnósticos e documentação em português.

## Testes

Após o build, execute as quatro suítes.

- `bash tests/smoke.sh` cobre reprodução do build, instalação, CLI, proteção das skills e compatibilidade do inventário. Teste a descoberta pelos agentes com HOME e repositório temporários, sem enviar prompts a modelos.
- `bash tests/workflows.sh` verifica edições e preservação de YAML em Git temporário.
- `bash tests/modes.sh` simula Docker, coexistência e rejeição de configurações inseguras.
- `bash tests/native.sh` testa controles simulados, plist, regras de sudo e limpeza do workspace.

Estenda as suítes relevantes com casos positivos e negativos. Para workflows, inclua arquivos com edições locais. Preserve a compatibilidade dos registros antigos. Ao mudar a base do container, valide a imagem final local com Trivy e rode um job com as ferramentas do projeto. Cubra mudança de visibilidade, todos os projetos inventariados da máquina compartilhada e falhas de carga do serviço. Bloqueie operações ambíguas antes de alterar recursos.

## Segurança e entrega

Execute a CLI sem sudo. Mantenha tokens fora de argumentos, inventário e logs. Use um repositório privado autorizado para jobs reais. A preparação administrativa nativa exige autorização específica. Consulte [diagnóstico](docs/troubleshooting.md) antes de testar em máquinas reais.

Use commits atômicos em português, como `fix(cli): validar modo antes do registro`. No PR, explique a mudança, vincule issues relevantes e identifique sistema, arquitetura, testes simulados e jobs reais separadamente.
