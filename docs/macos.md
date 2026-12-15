# macOS ARM64

Use `--mode vm` para executar em uma VM Tart ou [`--mode native`](#macos-nativo) para usar uma conta dedicada no Mac físico. O registro sem modo seleciona Tart.

## Tart

Experimental. Requer Apple Silicon, macOS 14+, Tart 2.43 com `exec -i`, 12 GiB de RAM e 80 GiB livres. O manifesto conferido da [imagem base Cirrus Labs](https://github.com/cirruslabs/macos-image-templates) declara 50 GB de disco descompactado e cerca de 25,5 GB de camadas. O digest está fixado em `src/providers/tart.sh`. A clonagem desativa a limpeza automática do Tart.

```bash
runnerbay doctor
runnerbay install --os macos
runnerbay register dono/projeto --os macos
runnerbay restart macos dono/projeto
runnerbay status macos
runnerbay logs macos dono/projeto
```

A CLI testa o Guest Agent e a sessão gráfica do usuário sem abrir login manual. O runner oficial osx-arm64 é verificado por SHA-256 e instalado pelo `svc.sh` como LaunchAgent. A imagem base não inclui Xcode completo. Jobs que o exigem precisam de ambiente próprio. A imagem utiliza login automático e pode trazer credenciais padrão. Use somente em rede confiável e com jobs revisados.

A etiqueta é `runnerbay-macos-arm64`. Pare Windows antes de iniciar. Após o primeiro registro confirme um job real, reinicie, repita o registro e confira o mesmo ID. O processo `tart run` grava diagnóstico no arquivo da máquina em `~/.config/runnerbay`. Reiniciar o Mac hospedeiro pode exigir `runnerbay start macos`.

## macOS nativo

Experimental em Apple Silicon para builds de linha de comando. O runner executa no Mac físico. Use somente repositórios privados com workflows, dependências e contribuições revisados. Não conceda acesso total ao disco, privilégios administrativos nem acesso ao Keychain pessoal.

1. Obtenha o ID numérico com `gh api repos/dono/projeto --jq .id`. Para o ID 22, crie uma conta local **Padrão** chamada `rb22` em Ajustes do Sistema → Usuários e Grupos. Reserve uma conta nova por projeto, sem regras próprias de sudo ou credenciais pessoais.
2. Na sua conta habitual, execute a sequência abaixo. O comando `install` precisa de autorização administrativa inicial. Revise a origem do bundle antes de autorizá-lo.
3. Configure o workflow com `runs-on: runnerbay-macos-native-arm64`. Comece por um job manual que imprima `id`, `uname -m` e, se instalado, `xcodebuild -version`.

```bash
runnerbay doctor --os macos --mode native
runnerbay install dono/projeto --os macos --mode native
runnerbay register dono/projeto --os macos --mode native
runnerbay status macos dono/projeto --mode native
runnerbay logs macos dono/projeto --mode native
runnerbay stop macos dono/projeto --mode native
runnerbay start macos dono/projeto --mode native
```

A preparação grava controles do root em `/Library/RunnerBay/ID`, um serviço `/Library/LaunchDaemons/org.runnerbay.ID.plist` e regras em `/private/etc/sudoers.d/runnerbay-ID`. O UID do operador pode configurar, consultar a identidade e ler logs como a conta dedicada, além de habilitar, carregar, desabilitar e descarregar exclusivamente esse serviço como root. A CLI continua sem sudo. A conta de execução precisa permanecer padrão.

O serviço começa desabilitado. O registro verifica a distribuição oficial por SHA-256, configura o runner em `data/runner` e habilita o LaunchDaemon. A parada manual desabilita a carga no boot. O log fica em `data/service.log`. O hook limpa a pasta padrão do checkout antes de cada job. Caches e outros arquivos persistem. O ambiente usa ferramentas do sistema sem carregar o perfil de shell pessoal. Sessão gráfica, simuladores e assinatura não foram qualificados.

O isolamento por conta ainda permite acesso à rede e a arquivos legíveis por outros usuários. Verifique as permissões dos seus diretórios. Antes de excluir contas ou reutilizar UIDs, pare o serviço, remova o registro no GitHub e solicite a remoção administrativa das regras, do plist e dos controles após preservar os dados necessários. A remoção da CLI deixa esses recursos instalados.

### Validação sem privilégios administrativos

Em 15/12/2026, no macOS 27.0.1 ARM64, o diagnóstico nativo passou e a verificação de conta recusou um usuário inexistente. O arquivo oficial `osx-arm64` 2.339.0 passou na conferência SHA-256 e o listener respondeu a `--version` em diretório temporário.

A suíte local validou exemplos gerados de plist e sudoers com `plutil` e `visudo`, testou a limpeza com links simbólicos e simulou o ciclo de controle. Permanecem pendentes a instalação administrativa, a aplicação das permissões entre contas, um job real e a recuperação após reiniciar o Mac.
