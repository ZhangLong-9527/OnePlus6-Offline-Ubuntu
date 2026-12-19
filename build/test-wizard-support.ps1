# Unit checks for driver launch, bounded transport timeout, and delayed mode entry.
$ErrorActionPreference='Stop'
$bundle=Split-Path $PSScriptRoot
. "$bundle/Wizard.ps1"
. "$bundle/scripts/windows/Phone-Tools.ps1"
$results=@()
function Start-Process {
    param($FilePath,$Verb,$WindowStyle,[switch]$PassThru,$ArgumentList)
    $script:driverRequest=@{FilePath=$FilePath;Verb=$Verb;WindowStyle=$WindowStyle;ArgumentList=$ArgumentList}
    $stub=[pscustomobject]@{ExitCode=0}
    $stub|Add-Member -MemberType ScriptMethod -Name WaitForExit -Value {param($timeout) return $true}
    return $stub
}
Install-WizardDriver -BundleRoot $bundle
if($driverRequest.Verb -ne 'RunAs' -or $driverRequest.WindowStyle -ne 'Hidden' -or [IO.Path]::GetFullPath($driverRequest.FilePath) -ne [IO.Path]::GetFullPath("$bundle/tools/powershell/pwsh.exe") -or [IO.Path]::GetFullPath($driverRequest.ArgumentList[-1].Trim('"')) -ne [IO.Path]::GetFullPath("$bundle/Install-Driver.ps1")){throw 'Driver launcher contract failed'}
$results+='driver-elevation-request PASS (mocked; no system driver installation)'
Remove-Item Function:Start-Process

$work=Join-Path $PSScriptRoot ('test-work/support-'+[guid]::NewGuid().ToString('N'))
New-Item -Type Directory -Force "$work/tools/platform-tools" | Out-Null
$source=(Resolve-Path "$PSScriptRoot/wizard-device-simulator.cs").Path
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/out:$work/tools/platform-tools/adb.exe" $source
if($LASTEXITCODE){throw 'Simulator compile failed'}
Set-Content "$work/state.txt" @('missing','true','0')
Set-Content "$work/calls.txt" ''
$env:OP6_WIZARD_CASE='timeout';$env:OP6_WIZARD_STATE="$work/state.txt";$env:OP6_WIZARD_CALLS="$work/calls.txt"
$watch=[Diagnostics.Stopwatch]::StartNew()
$timedOut=$false
try { $null=Invoke-PhoneTool -BundleRoot $work -Tool adb -Arguments @('devices') -TimeoutSeconds 1 }
catch {if($_.Exception.Message -notlike '*响应超时*' -or $_.Exception.Message -notlike '*devices*' -or $_.Exception.Data['PhoneToolOutput'] -notlike '*partial-output-before-timeout*'){throw};$timedOut=$true}
if(!$timedOut -or $watch.Elapsed.TotalSeconds -gt 7){throw 'Transport timeout not bounded'}
$results+='transport-timeout PASS (simulator killed, no physical device access)'
Remove-Item Env:OP6_WIZARD_CASE,Env:OP6_WIZARD_STATE,Env:OP6_WIZARD_CALLS

# Polling a transition must not re-send reboot or start flashing.
$script:poll=0
function Get-PhoneSnapshot {param($BundleRoot);$script:poll++;return [pscustomobject]@{Serial=if($script:poll -lt 3){''}else{'TEST123'};State=if($script:poll -lt 3){'missing'}else{'fastboot'}}}
function Start-Sleep {param($Seconds)}
Wait-WizardFastboot $bundle 'TEST123'
if($poll -ne 3){throw 'Delayed fastboot wait failed'}
$results+='delayed-fastboot-transition PASS (three snapshots, no mutation)'
Remove-Item Function:Get-PhoneSnapshot,Function:Start-Sleep
$results|Tee-Object -FilePath "$PSScriptRoot/wizard-support-tests.txt"
