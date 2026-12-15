# Publicação de releases

O RunnerBay usa [SemVer 2.0.0](https://semver.org/lang/pt-BR/). `VERSION` guarda `MAJOR.MINOR.PATCH` e a tag correspondente recebe o prefixo `v`. O workflow publica versões sem sufixo.

Durante a série `0.x`, incremente PATCH para correções compatíveis e MINOR para funcionalidades ou mudanças incompatíveis. Destaque incompatibilidades nas notas e inclua instruções de atualização quando necessárias. A versão `1.0.0` estabelece o contrato estável da CLI, da instalação e do inventário. A partir dela, incremente MAJOR para mudanças incompatíveis, MINOR para funcionalidades compatíveis e PATCH para correções compatíveis.

1. Atualize `VERSION` e adicione a seção `## vMAJOR.MINOR.PATCH` no início de [CHANGELOG.md](../CHANGELOG.md), abaixo do título. O texto da seção vira as notas da release.
2. Execute `bash build.sh` e as quatro suítes em [AGENTS.md](../AGENTS.md#testes). Inclua `runnerbay.sh` e `install.sh` regenerados no commit e publique-o em `main`.
3. Na aba Actions, acione **Publicar release** em `main` e preencha a versão sem o prefixo `v`. Para a primeira release, execute `gh workflow run release.yml --ref main -f version=0.1.0`.
4. Acompanhe a execução até concluir. Confira se a tag aponta para o SHA validado e se os dois arquivos da release coincidem com os do commit. Instale o par publicado em um `HOME` temporário e confira `runnerbay --version`.

Se a publicação falhar, confira a execução e o estado da tag e da release. Se ambas estiverem ausentes, corrija a causa e acione novamente a partir do commit pretendido. Se o upload deixar um rascunho, confira se ele corresponde ao SHA validado, complete os arquivos faltantes com os do mesmo commit, compare os dois e publique o rascunho. Se houver uma tag divergente ou uma release publicada que precise de correção, prepare a próxima versão. Preserve as tags publicadas.

Para voltar a uma versão anterior da CLI, instale o par de arquivos da release desejada, seguindo as instruções de compatibilidade no changelog.

O workflow testa os provedores com comandos simulados, inclusive as leituras de memória e disco usadas para validar requisitos de capacidade.
