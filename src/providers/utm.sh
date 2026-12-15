windows_install() {
  if ! command -v utmctl >/dev/null; then need_brew; brew install --cask utm; fi
  utmctl exec --help | grep -q -- '--input' || fail 'UTM sem suporte a stdin.'
}

windows_power() {
  power=$(utmctl list | awk -v m="$machine" '
    NR==1 && $1=="UUID" && $2=="Status" {header=1; next}
    $3==m && NF==3 {state=$2; count++}
    END {if(!header || count>1) exit 1; print (count==0?"absent":(state=="started"?"running":state))}')
}

windows_seed() {
  cat > "$1/Autounattend.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-International-Core-WinPE" processorArchitecture="arm64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <SetupUILanguage><UILanguage>en-US</UILanguage></SetupUILanguage>
      <InputLocale>en-US</InputLocale><SystemLocale>en-US</SystemLocale><UILanguage>en-US</UILanguage><UserLocale>en-US</UserLocale>
    </component>
    <component name="Microsoft-Windows-Setup" processorArchitecture="arm64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <DiskConfiguration>
        <Disk wcm:action="add">
          <DiskID>0</DiskID><WillWipeDisk>false</WillWipeDisk>
          <CreatePartitions>
            <CreatePartition wcm:action="add"><Order>1</Order><Type>EFI</Type><Size>260</Size></CreatePartition>
            <CreatePartition wcm:action="add"><Order>2</Order><Type>MSR</Type><Size>16</Size></CreatePartition>
            <CreatePartition wcm:action="add"><Order>3</Order><Type>Primary</Type><Extend>true</Extend></CreatePartition>
          </CreatePartitions>
          <ModifyPartitions>
            <ModifyPartition wcm:action="add"><Order>1</Order><PartitionID>1</PartitionID><Format>FAT32</Format></ModifyPartition>
            <ModifyPartition wcm:action="add"><Order>2</Order><PartitionID>3</PartitionID><Format>NTFS</Format><Letter>C</Letter></ModifyPartition>
          </ModifyPartitions>
        </Disk>
      </DiskConfiguration>
      <ImageInstall><OSImage>
        <InstallFrom><MetaData wcm:action="add"><Key>/IMAGE/NAME</Key><Value>Windows 11 Pro</Value></MetaData></InstallFrom>
        <InstallTo><DiskID>0</DiskID><PartitionID>3</PartitionID></InstallTo>
      </OSImage></ImageInstall>
      <UserData><AcceptEula>true</AcceptEula><ProductKey><Key></Key><WillShowUI>OnError</WillShowUI></ProductKey></UserData>
    </component>
  </settings>
  <settings pass="specialize">
    <component name="Microsoft-Windows-Deployment" processorArchitecture="arm64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>cmd /c for %D in (D E F G H) do if exist %D:\runnerbay.cmd call %D:\runnerbay.cmd</Path></RunSynchronousCommand>
      </RunSynchronous>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="arm64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <OOBE><HideEULAPage>true</HideEULAPage><HideOnlineAccountScreens>true</HideOnlineAccountScreens><HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE><ProtectYourPC>3</ProtectYourPC></OOBE>
    </component>
  </settings>
</unattend>
XML
  cat > "$1/runnerbay.cmd" <<'CMD'
@echo off
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $pw=ConvertTo-SecureString ([guid]::NewGuid().ToString()+'Aa1!') -AsPlainText -Force; New-LocalUser -Name RunnerBay -Password $pw; Add-LocalGroupMember -Group Administrators -Member RunnerBay"
if errorlevel 1 exit /b 1
copy "%~dp0owner.txt" C:\runnerbay-owner
start /wait "" "%~dp0utm-guest-tools.exe" /S
CMD
  printf '%s\r\n' "$scope" > "$1/owner.txt"
}

windows_create() {
  local iso=${RUNNERBAY_WINDOWS_ISO:-} tools=${RUNNERBAY_WINDOWS_TOOLS:-} seed
  [ "${RUNNERBAY_WINDOWS_LICENSE_ACCEPTED:-}" = yes ] || fail 'Confirme a licença do Windows. Veja docs/windows.md.'
  [[ "$iso" = /*.iso && "$tools" = /*.exe && -f "$iso" && -f "$tools" ]] || fail 'Informe ISO ARM64 e Guest Tools. Veja docs/windows.md.'
  [ "$(shasum -a 256 < "$iso" | cut -d' ' -f1)" = "${RUNNERBAY_WINDOWS_SHA256:-}" ] &&
    [ "$(shasum -a 256 < "$tools" | cut -d' ' -f1)" = "${RUNNERBAY_TOOLS_SHA256:-}" ] || fail 'SHA-256 da mídia não confere.'
  seed=$(mktemp -d "$root/$machine.XXXXXXXX")
  mkdir "$seed/files"
  windows_seed "$seed/files"
  cp "$tools" "$seed/files/utm-guest-tools.exe"
  hdiutil makehybrid -iso -joliet -o "$seed/setup.iso" "$seed/files"
  osascript - "$machine" "$iso" "$seed/setup.iso" <<'APPLESCRIPT'
on run argv
  set vmName to item 1 of argv
  set installMedia to POSIX file (item 2 of argv)
  set answerMedia to POSIX file (item 3 of argv)
  tell application "UTM"
    if exists (virtual machine named vmName) then error "Nome em uso"
    set disks to {{interface:NVMe, guest size:65536}, {interface:USB, removable:true, source:installMedia}, {interface:USB, removable:true, source:answerMedia}}
    set cfg to {name:vmName, architecture:"aarch64", machine:"virt", memory:6144, cpu cores:4, hypervisor:true, uefi:true, tpm:true, drives:disks, network interfaces:{{hardware:"virtio-net-pci", mode:shared, isolate from host:true}}}
    make new virtual machine with properties {backend:qemu, configuration:cfg}
  end tell
end run
APPLESCRIPT
}

win() {
  local script=$1
  shift
  utmctl exec "$machine" "$@" --cmd 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -NoProfile -NonInteractive -Command \
    "\$ErrorActionPreference='Stop'; $script" | tr -d '\r'
}

windows_verify() {
  [ "$(win 'if ($env:PROCESSOR_ARCHITECTURE -ne "ARM64") {exit 1}; Get-Content C:\runnerbay-owner')" = "$scope" ] || fail 'VM UTM incompatível.'
}
windows_start() {
  local i
  utmctl start "$machine"
  for ((i=0;i<360;i++)); do
    if [ "$(win 'if ((Get-ItemProperty HKLM:\SYSTEM\Setup).SystemSetupInProgress -eq 0) {Get-Content C:\runnerbay-owner}' 2>/dev/null)" = "$scope" ]; then return; fi
    sleep 5
  done
  fail 'UTM experimental: instalação ou Guest Tools não confirmados.'
}
windows_stop() {
  local i
  utmctl stop "$machine" --request
  for ((i=0;i<60;i++)); do
    windows_power
    if [ "$power" = stopped ]; then return 0; fi
    sleep 2
  done
  fail 'Windows não desligou.'
}
windows_prepare() {
  if [ "$power" = absent ]; then windows_create; fi
  if [ "$power" != running ]; then windows_start; fi
  windows_verify
}

windows_identity() {
  local record
  record=$(win 'Get-Content C:\actions-runner\.runner -Raw')
  runner_id=$(jq -er --arg n "$runner_name" --arg u "https://github.com/$repo" \
    'select(.agentName==$n and .gitHubUrl==$u)|.agentId' <<<"$record")
}

windows_register() {
  local state
  state=$(win 'Test-Path C:\actions-runner\.runner')
  if [ "$state" = False ]; then
    [ -z "$remote$saved" ] || fail 'Registro Windows órfão.'
    win 'if (Get-Service "actions.runner.*" -ErrorAction SilentlyContinue) {exit 1}'
    release_for win arm64 zip
    win "New-Item -Type Directory C:\actions-runner | Out-Null
      cd C:\actions-runner
      Invoke-WebRequest -UseBasicParsing 'https://github.com/actions/runner/releases/download/$version/actions-runner-win-arm64-${version#v}.zip' -OutFile runner.zip
      if ((Get-FileHash runner.zip).Hash -ne '${sha#sha256:}') {exit 1}
      Expand-Archive runner.zip -DestinationPath .
      Remove-Item runner.zip"
    token | win "cd C:\actions-runner
      \$env:ACTIONS_RUNNER_INPUT_TOKEN=[Console]::ReadLine()
      if (!\$env:ACTIONS_RUNNER_INPUT_TOKEN) {exit 1}
      .\config.cmd --unattended --url https://github.com/$repo --name $runner_name --labels $label --runasservice --work _work
      exit \$LASTEXITCODE" --input
  fi
  windows_identity
  if [ "$state" != False ]; then reconcile; fi
  confirm_remote
  save
  win '$s=Get-Content C:\actions-runner\.service; if ($s -notmatch "^actions\.runner\.[\w.-]+$") {exit 1}; Set-Service $s -StartupType Automatic; Start-Service $s'
}
windows_service() {
  unit=$(win 'Get-Content C:\actions-runner\.service')
  [[ "$unit" =~ ^actions\.runner\.[a-zA-Z0-9_.-]+$ ]] || fail 'Serviço Windows inválido.'
  service=$(win "if ((Get-Service '$unit').Status -eq 'Running') {'active'} else {'inactive'}")
}
windows_logs() { win 'Get-WinEvent -FilterHashtable @{LogName="Application"; ProviderName="ActionsRunnerService"} -MaxEvents 40 | Format-List TimeCreated,Message'; }
