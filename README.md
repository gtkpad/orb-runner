# orb-runner

Execute jobs do GitHub Actions no Mac usando máquinas Ubuntu do OrbStack. A instalação e o gerenciamento inicial acontecem pelo Terminal do macOS, sem abrir uma sessão no Linux.

Em contas pessoais, cada repositório recebe seu próprio runner. Você pode usar uma máquina por projeto ou compartilhar uma entre projetos de confiança do mesmo proprietário.

## Instalação

Use um Mac Intel ou Apple Silicon com Bash e curl. Para instalar pela internet, substitua `SEU_USUARIO/orb-runner` pelo nome completo do repositório público que contém este projeto.

```bash
repo="SEU_USUARIO/orb-runner"
curl -fsSL "https://raw.githubusercontent.com/$repo/main/install.sh" | bash -s -- "$repo"
export PATH="$HOME/.local/bin:$PATH"
orb-runner --help
```

O instalador copia a ferramenta para `~/.local/bin/orb-runner` sem `sudo`. Se o diretório estiver fora do `PATH`, ele acrescenta um bloco ao `.zshrc` do zsh ou ao perfil de login do Bash. A linha `export` ativa o comando na sessão atual. Em outros shells, inclua o diretório no arquivo de inicialização correspondente.

**Instalar a CLI não cria máquinas, não registra runners e não altera workflows.** Antes de executar código remoto, confira o repositório de origem. Para fixar uma versão, troque `main` pelo SHA do commit na URL e passe o mesmo SHA como segundo argumento de `bash -s -- "$repo" "$sha"`.

### Instalação a partir de um clone ou ZIP

Abra a pasta que contém `install.sh` e `orb-runner.sh` e execute os comandos abaixo. Esse método funciona também com um clone privado.

```bash
bash install.sh
export PATH="$HOME/.local/bin:$PATH"
orb-runner --help
```

## Primeira execução

Use o OrbStack atualizado e o [GitHub CLI](https://cli.github.com/). Se algum dos dois estiver ausente, a CLI tenta instalá-lo com [Homebrew](https://brew.sh/). Na primeira execução, o macOS pode solicitar a abertura inicial do OrbStack e o GitHub pode pedir autorização pelo navegador.

Use uma conta que possa administrar os runners dos repositórios privados escolhidos. Confira a conta ativa com `gh auth status` se tiver mais de uma.

Para começar com um único projeto, execute dentro do clone com `origin` apontando para o GitHub.

```bash
orb-runner
```

Ou informe um repositório diretamente, a partir de qualquer pasta.

```bash
orb-runner SEU_USUARIO/minha-api
```

A ferramenta cria uma máquina isolada do OrbStack com Ubuntu 24.04, instala o Docker e as ferramentas básicas, testa um container e baixa o runner oficial para a arquitetura Linux detectada. Ela verifica o SHA-256, solicita um token de registro temporário via `gh`, inicia o serviço com systemd e consulta o GitHub até confirmar o estado `online`.

## Vários repositórios

| Comando | Resultado |
| --- | --- |
| `orb-runner --compartilhar SEU_USUARIO/api SEU_USUARIO/web` | Dois serviços em uma máquina do mesmo proprietário |
| `orb-runner --todos --compartilhar` | Um runner por repositório pessoal privado ativo e acessível, na mesma máquina |
| `orb-runner --todos` | Uma máquina por repositório pessoal privado ativo e acessível |
| `orb-runner --compartilhar --ajustar` | Configura o projeto da pasta atual na máquina compartilhada e ajusta os workflows compatíveis |
| `orb-runner --help` | Exibe todas as opções |

Execute novamente o mesmo comando para incluir novos projetos. Mantenha a escolha de `--compartilhar` ao repetir a instalação. Alternar o modo não migra registros existentes e pode gerar conflito de nomes. O modo `--todos` não inclui projetos de organizações nem acompanha automaticamente repositórios futuros.

### Dependências e isolamento

O Ubuntu, o Docker Engine, o Compose, o Buildx, o Git, o Python 3 e os compiladores são instalados por máquina. Cada runner tem usuário, serviço e diretório de trabalho próprios. Mantenha no workflow os passos de instalação da aplicação, como `actions/setup-node`, `npm ci` ou `pip install` em um ambiente virtual. A máquina persiste entre jobs e as ferramentas disponíveis podem diferir das imagens do GitHub.

**Compartilhe apenas entre projetos de confiança.** O acesso ao grupo Docker dá aos jobs controle sobre a máquina Linux compartilhada. Eles podem acessar recursos dos outros projetos, disputar portas, memória e CPU. Evite executar código de terceiros sem revisão. O [modo isolado do OrbStack](https://docs.orbstack.dev/machines/isolated) desativa a integração padrão com os arquivos do Mac, mas as máquinas compartilham o kernel Linux.

## Direcionar os jobs ao Mac

Um job com `runs-on: ubuntu-latest` fixo continua selecionando o ambiente do GitHub. Para usar o runner local, altere o campo no job desejado.

```yaml
runs-on: [self-hosted, linux, orbstack]
```

Para automatizar a troca no clone atual, rode o comando correspondente ao modo escolhido na instalação do runner.

```bash
# Máquina compartilhada
orb-runner --compartilhar --ajustar
```

```bash
# Ou, para uma máquina exclusiva do projeto
orb-runner --ajustar
```

A opção `--ajustar` requer Python 3.8+ no Mac. Ela procura campos `runs-on` simples com `ubuntu-latest` ou `ubuntu-24.04` em arquivos versionados e sem alterações locais em `.github/workflows/`. Ela preserva matrizes, outros sistemas e seleções dinâmicas. Revise os jobs que ficaram de fora. Esse recurso funciona em um clone por vez.

Um job que usava `ubuntu-latest` fica assim.

```yaml
runs-on: ${{ vars.USE_GITHUB_RUNNER == 'true' && 'ubuntu-latest' || 'orbstack' }}
```

Confira `git diff -- .github/workflows` e faça commit e push para ativar a mudança. A ferramenta não publica alterações. Depois disso, a variável de repositório `USE_GITHUB_RUNNER` permite alternar os jobs ajustados sem outra edição no YAML.

```bash
# Voltar aos runners do GitHub no repositório atual
gh variable set USE_GITHUB_RUNNER --body true
```

```bash
# Usar o Mac de novo
gh variable set USE_GITHUB_RUNNER --body false
```

## Operação e diagnóstico

O Mac precisa estar acordado e a máquina deve estar em execução para receber jobs. A CLI exibe o nome da máquina, o link para os runners e o comando de logs ao concluir o registro.

```bash
orb list
# Para iniciar, use orb start NOME_DA_MAQUINA
# Para parar, use orb stop NOME_DA_MAQUINA
```

- **Comando não encontrado** — Abra outra janela do Terminal ou execute `export PATH="$HOME/.local/bin:$PATH"`.
- **GitHub retorna 403 ou 404** — Confirme o proprietário, a conta em `gh auth status` e a permissão para administrar runners.
- **Runner online, mas o job não inicia** — Confira se o workflow atualizado chegou ao GitHub, se a variável de retorno está desativada e se as etiquetas do job correspondem às do runner.
- **O Docker falha no teste** — Atualize o OrbStack e confira o acesso ao Docker Hub. Verifique também se as imagens do projeto são compatíveis com ARM64 em Macs Apple Silicon.

## Atualização e remoção

Repita a instalação para atualizar a CLI. O instalador baixa ou copia o arquivo para um temporário, verifica sua estrutura e sintaxe e só então substitui o comando existente.

O comando abaixo remove a CLI local.

```bash
rm -f "$HOME/.local/bin/orb-runner"
```

Se desejar, remova o bloco entre `# >>> orb-runner PATH >>>` e `# <<< orb-runner PATH <<<` do perfil do shell. Mantenha-o se outras ferramentas usarem esse diretório.

A remoção da CLI mantém as máquinas e os serviços em execução. Para desativar um runner, abra **Settings → Actions → Runners** no repositório e siga as [instruções de remoção do GitHub](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/remove-runners). Antes de parar ou excluir uma máquina compartilhada, verifique os outros projetos que dependem dela.
