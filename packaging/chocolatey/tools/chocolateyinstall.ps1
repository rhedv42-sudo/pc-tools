$ErrorActionPreference = 'Stop'
$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v16.1.0/PC-Tools-Setup-16.1.0.exe'
  checksum64     = '25A0DA7C803616E67C726D48F6AF289841CC4316D2EE9329056B79A4180FD72C'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}
Install-ChocolateyPackage @packageArgs
