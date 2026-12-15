# Linux ARM64 em container

Experimental para jobs simples. O Docker do OrbStack roda na VM Linux compartilhada. O RunnerBay usa o socket local do OrbStack, independentemente do contexto Docker ativo. O diagnóstico exige que o OrbStack esteja iniciado.

```bash
runnerbay install --os linux --mode container
runnerbay doctor --os linux --mode container
runnerbay register dono/projeto --os linux --mode container
runnerbay status linux dono/projeto --mode container
runnerbay logs linux dono/projeto --mode container
runnerbay stop linux dono/projeto --mode container
runnerbay start linux dono/projeto --mode container
```

Use `runs-on: runnerbay-linux-container-arm64`. A [imagem oficial do runner](https://github.com/actions/runner/pkgs/container/actions-runner) é mínima. Instale ferramentas do projeto sem depender de root. Encaminhe Docker Actions, Compose, builds de imagens, `services:` e `container:` ao runner `orbstack`.

O manifesto ARM64 da versão 2.339.0 está fixado por digest no provedor. Cada projeto recebe um container persistente com UID/GID 1001, sem capacidades adicionais, com elevação bloqueada, sem volumes ou socket Docker. Os limites iniciais são 2 CPUs, 4 GiB e 512 processos. A rede bridge permite tráfego de saída e pode alcançar serviços da rede local.

O container aguarda a confirmação do registro antes de executar o listener. A política `unless-stopped` respeita a parada manual. Antes de cada job o hook limpa o workspace padrão do projeto. Outros diretórios, caches e as credenciais do runner persistem na camada gravável. A imagem inicial fixada não congela as atualizações automáticas do agente.

Não remova nem recrie o container para atualizar a CLI. Se o ID, digest ou configuração divergir, confira o inventário e o registro remoto. Em caso de falha antes de salvar o inventário, a CLI recusa adotar automaticamente um container de mesmo nome.
