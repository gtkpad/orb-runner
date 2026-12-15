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

Validado com jobs de diagnóstico em Apple Silicon. A validação inclui um executável Swift e a compilação de aplicativos SwiftUI. A execução gráfica ainda precisa de validação no projeto de destino. O runner executa no Mac físico. Use somente repositórios privados com workflows, dependências e contribuições revisados. Não conceda acesso total ao disco, privilégios administrativos nem acesso ao Keychain pessoal.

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

O serviço começa desabilitado. O registro verifica a distribuição oficial por SHA-256, configura o runner em `data/runner` e habilita o LaunchDaemon. A parada manual desabilita a carga no boot mesmo quando o serviço já está descarregado. Se a carga falhar após habilitar o serviço, a CLI tenta desfazer a habilitação e informa erros. O log fica em `data/service.log`. O hook limpa a pasta padrão do checkout antes de cada job. Caches e outros arquivos persistem. O ambiente usa ferramentas do sistema sem carregar o perfil de shell pessoal. Não conte com sessão gráfica, execução em simulador ou assinatura de distribuição nesse ambiente.

O isolamento por conta ainda permite acesso à rede e a arquivos legíveis por outros usuários. Verifique as permissões dos seus diretórios. Antes de excluir contas ou reutilizar UIDs, pare o serviço, remova o registro no GitHub e solicite a remoção administrativa das regras, do plist e dos controles após preservar os dados necessários. A remoção da CLI deixa esses recursos instalados.

### Validação em Apple Silicon

Em 15/12/2026, no macOS 27.0.1 ARM64, o diagnóstico nativo passou e a verificação de conta recusou um usuário inexistente. O arquivo oficial `osx-arm64` 2.339.0 passou na conferência SHA-256 e o listener respondeu a `--version` em diretório temporário.

A suíte local validou exemplos de plist e sudoers com `plutil` e `visudo` e testou a limpeza com links simbólicos. Na validação real, o macOS autorizou a preparação administrativa pela janela do sistema. A conta de teste era local, padrão, sem login interativo. O teste aplicou o bloco de instalação com verificação do UID do operador adaptada à autenticação gráfica. A CLI verificou a instalação existente e registrou o runner. Na segunda instalação, em outro repositório privado, a conta padrão foi criada antes da execução e o comando original `bash runnerbay.sh install dono/projeto --os macos --mode native` foi executado no Terminal com autenticação local via sudo. A instalação terminou com código zero. Os controles e o plist pertenciam ao root, os dados tinham modo 0700 e o registro no GitHub foi confirmado. O listener e o worker rodaram com o UID da nova conta. O build de Python, TypeScript, .NET e Swift passou na conta nova. O registro repetido e o reinício do serviço mantiveram o mesmo ID remoto. A primeira conta permaneceu separada.

O LaunchDaemon executou o listener e o worker com o UID dedicado. O workflow manual confirmou Darwin ARM64, ausência de associação ao grupo administrador, recusa de `sudo -n true`, controles sem permissão de escrita e impossibilidade de ler ou alterar um arquivo de teste do operador com modo 0600 em `/Users/Shared`. A consulta `xcodebuild -version` retornou Xcode 27.2. Esse teste cobre um arquivo privado e um comando de diagnóstico. Não garante sigilo de arquivos compartilhados, assinatura ou isolamento de rede. Uma rodada posterior compilou e executou um programa Swift com `swiftc -O`.

O GitHub confirmou o mesmo ID após novo registro, `restart` e um ciclo de `stop` seguido de `start`. A tentativa de parada com job ocupado foi recusada. Cada job verificou a ausência do marcador deixado pelo anterior e criou o próximo marcador. O teste de partida após parada revelou uma consulta remota ausente, corrigida em `be1f3b6` e retestada no Mac. Reiniciar o serviço e reiniciar o computador são testes distintos. A recuperação após o boot do Mac continua pendente.

O runner compilou um aplicativo SwiftUI ARM64 para macOS e para o SDK do simulador iOS. Ambos os bundles passaram em `codesign --verify --strict` após assinatura ad hoc. A máquina não tinha runtime de simulador instalado. O teste não abriu janelas, não executou o aplicativo em simulador e não usou certificado de distribuição.
