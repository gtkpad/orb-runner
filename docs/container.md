# Linux ARM64 em container

Validado para jobs simples de linha de comando em ARM64. O Docker do OrbStack roda na VM Linux compartilhada. O RunnerBay usa o socket local do OrbStack, independentemente do contexto Docker ativo. O diagnóstico exige que o OrbStack esteja iniciado.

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

## Validação em Apple Silicon

Em 15/12/2026, a revisão `3671680` executou três jobs manuais em um repositório privado com macOS 27.0.1 ARM64, OrbStack 2.2.5 e Actions Runner 2.339.0. O workflow usou `permissions: {}`, uma única etiqueta e comandos Bash sem actions externas.

| Execução | Operação | Resultado |
| --- | --- | --- |
| 1 | Registro inicial e tentativa de parada com job ocupado | Parada recusada. Job concluído com sucesso. |
| 2 | Novo registro e `restart` | Mesmo ID, sem duplicação. Job concluído com sucesso. |
| 3 | `stop`, confirmação offline e `start` | Mesmo ID. Job concluído com sucesso. |

Cada job exigiu que o marcador do job anterior estivesse ausente e criou um novo marcador no checkout. O primeiro marcador foi confirmado no disco entre execuções. O runner operou como UID e GID 1001, com capacidades efetivas zeradas, `NoNewPrivs=1`, sem socket Docker e sem elevação via sudo. Os limites observados nos cgroups coincidiram com os configurados.

O registro inicial levou 18,5 s com a imagem já disponível. Uma amostra em repouso indicou 58,62 MiB no `docker stats`. Esses valores excluem o custo total da VM compartilhada. Um quarto job foi concluído em paralelo com o runner macOS nativo. A validação não mediu ganho sobre o Ubuntu tradicional, reinício do Mac ou recuperação após reinício do daemon Docker.

## Auditoria da imagem

Em 15/12/2026, o Trivy 0.76.2 verificou o manifesto Linux ARM64 fixado no provedor. A base de vulnerabilidades de 13/12 apontou 40 ocorrências altas, correspondentes a 32 identificadores distintos, e nenhuma crítica. Foram 22 em componentes Node.js, 16 em binários Go de ferramentas de container e duas no Ubuntu. Duas ocorrências não tinham versão corrigida indicada.

O resultado identifica componentes presentes. A análise não determinou quais falhas podem ser acionadas por um job. O bloqueio do socket Docker e da elevação de privilégios limita o acesso ao hospedeiro. A imagem continua exigindo código confiável. Na atualização do runner, confira novamente o manifesto ARM64, repita a varredura e valide o novo digest em um projeto de teste antes da adoção. Não substitua o digest de uma instalação existente sem planejar a transição do registro.
