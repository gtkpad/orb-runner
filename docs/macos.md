# macOS ARM64 com Tart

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
