$ErrorActionPreference = 'Stop'
$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v14.9.0/PC-Tools-Setup-14.9.0.exe'
  checksum64     = 'C1DAFFB3846F9CCFD16C602C0235E6798623DD2CCBFACC43892D7FA8F3656625'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}
Install-ChocolateyPackage @packageArgs
