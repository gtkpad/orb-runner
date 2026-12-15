# Histórico de versões

## v0.1.0

- Primeira distribuição versionada da CLI RunnerBay para macOS. O instalador verifica o SHA-256 da CLI e instala em `~/.local/bin`. Consulte a versão instalada com `runnerbay --version`.
- Gerencia o registro e o ciclo de vida de runners de repositórios privados no GitHub Actions. A CLI ajusta workflows compatíveis e oferece um guia offline e instalação opcional da skill para agentes.
- Ubuntu ARM64 em VM no OrbStack, Linux ARM64 em container e macOS ARM64 nativo já executaram jobs reais nas validações documentadas. Tart e Windows com UTM são experimentais. Consulte os [resultados por provedor](https://github.com/gtkpad/runnerbay/blob/v0.1.0/docs/architecture.md#validação-dos-provedores).
