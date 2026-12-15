# Windows ARM64 com UTM

O Windows usa `--mode vm` por padrão. A CLI rejeita `--mode native` e `--mode container` para esse sistema.

Experimental. Requer Apple Silicon, UTM com AppleScript e `utmctl exec --input`, 12 GiB de RAM e 96 GiB livres. Use [Windows 11 ARM64 oficial](https://www.microsoft.com/software-download/windows11arm64) em inglês com edição Pro, licença válida e o executável `utm-guest-tools.exe` da mídia oficial do UTM. Confira previamente a procedência e os hashes. O aceite é explícito e não ativa o Windows. Não informe uma chave na linha de comando.

```bash
export RUNNERBAY_WINDOWS_ISO=/caminho/Windows11_ARM64.iso
export RUNNERBAY_WINDOWS_SHA256=hash_oficial_da_iso
export RUNNERBAY_WINDOWS_TOOLS=/caminho/utm-guest-tools.exe
export RUNNERBAY_TOOLS_SHA256=hash_verificado_do_instalador
# Somente após aceitar a licença da edição escolhida
export RUNNERBAY_WINDOWS_LICENSE_ACCEPTED=yes
runnerbay doctor
runnerbay install --os windows
runnerbay register dono/projeto --os windows
runnerbay restart windows dono/projeto
runnerbay status windows
```

A criação usa a [interface de automação do UTM](https://github.com/utmapp/UTM/blob/v5.0.9-2/Scripting/UTM.sdef) com QEMU aarch64, UEFI, TPM, NVMe novo de 64 GiB e duas mídias USB. O Mac pode solicitar permissão de automação. O arquivo de respostas usa [RunSynchronous](https://learn.microsoft.com/windows-hardware/customize/desktop/unattend/microsoft-windows-deployment-runsynchronous) para criar uma conta local com senha aleatória descartada e executar Guest Tools em modo silencioso. A mídia auxiliar permanece em `~/.config/runnerbay` enquanto anexada à VM. Não contém tokens nem chave de produto.

O agente QEMU deve responder ao PowerShell antes de configurar o runner win-arm64 como serviço automático. A etiqueta é `runnerbay-windows-arm64`. Boot pela ISO, seleção da edição, OOBE, instalação silenciosa, rede e persistência não foram confirmados. Se houver prompt no convidado ou ausência do agente, a automação não está qualificada. A CLI interrompe a espera em vez de assumir sucesso. Preserve a VM para diagnóstico. Não reutilize discos de outro projeto.
