# Explicit optional Windows driver installation; never change unrelated drivers.
$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw '驱动安装需要管理员授权。请双击 Start.cmd 并在检测步骤选择 D。'}
$logDir=Join-Path $PSScriptRoot 'logs'
New-Item -Type Directory -Force $logDir | Out-Null
Start-Transcript -Path (Join-Path $logDir ((Get-Date -Format 'yyyyMMdd-HHmmss-fff')+'-Driver.log')) | Out-Null
try {
& (Join-Path $PSScriptRoot 'Verify.ps1')
$inf=@(Get-ChildItem (Join-Path $PSScriptRoot 'drivers') -Recurse -Filter android_usb.inf)
if($inf.Count -ne 1){throw 'Expected one bundled Android driver.'}
& pnputil /add-driver $inf[0].FullName /install
if($LASTEXITCODE -eq 3010){Write-Host '驱动已安装，需要重启电脑再继续。'; exit 3010}
elseif($LASTEXITCODE -ne 0){throw '驱动安装失败。请查看设备管理器及 docs/DRIVERS.md。'}
} finally {Stop-Transcript | Out-Null}
