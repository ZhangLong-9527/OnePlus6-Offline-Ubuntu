# No phone access: this compiles a fake fastboot into an isolated fixture.
$ErrorActionPreference='Stop'
$bundle=Split-Path $PSScriptRoot
$pwsh=Join-Path $bundle 'tools/powershell/pwsh.exe'
$fixture=Join-Path $PSScriptRoot ('test-work/'+[guid]::NewGuid().ToString('N'))
New-Item -Type Directory -Force "$fixture/tools/platform-tools","$fixture/tools/powershell","$fixture/images","$fixture/scripts/windows" | Out-Null
Copy-Item "$bundle/Install.ps1","$bundle/Verify.ps1","$bundle/Wizard.ps1","$bundle/Start.cmd","$bundle/Install-Driver.ps1" $fixture
Copy-Item "$bundle/scripts/windows/Phone-Tools.ps1" "$fixture/scripts/windows"
$code=@'
using System;
using System.IO;
class MockFastboot {
 static int Main(string[] a) {
  if(System.Diagnostics.Process.GetCurrentProcess().MainModule.FileName.EndsWith("adb.exe")) {Console.WriteLine("List of devices attached"); return 0;}
  string scenario=Environment.GetEnvironmentVariable("OP6_TEST_CASE");
  File.AppendAllText(Environment.GetEnvironmentVariable("OP6_TEST_LOG"),String.Join(" ",a)+"\n");
  if(a.Length==1 && a[0]=="devices") {Console.WriteLine("TEST123\tfastboot"); if(scenario=="multiple") Console.WriteLine("OTHER\tfastboot"); return 0;}
  string cmd=String.Join(" ",a,2,a.Length-2);
  if(cmd=="getvar product") Console.Error.WriteLine("product: "+(scenario=="platform"?"wrong":"sdm845"));
  else if(cmd=="oem device-info") Console.Error.WriteLine("Device unlocked: "+(scenario=="locked"?"false":"true"));
  else if(cmd=="getvar current-slot") Console.Error.WriteLine("current-slot: a");
  else if(cmd=="getvar partition-size:boot_a") Console.Error.WriteLine("partition-size:boot_a: 0x4000000");
  else if(cmd=="getvar partition-size:userdata") Console.Error.WriteLine("partition-size:userdata: "+(scenario=="small"?"0x100000":"0x200000000"));
  else if(cmd=="getvar partition-size:dtbo_a") Console.Error.WriteLine("partition-size:dtbo_a: 0x800000");
  else if(cmd=="getvar partition-size:vbmeta_a") Console.Error.WriteLine("partition-size:vbmeta_a: 0x10000");
  else if(cmd.StartsWith("flash ") && scenario=="transfer") {Console.Error.WriteLine("FAILED simulated transfer"); return 1;}
  return 0;
 }
}
'@
$cs=Join-Path $fixture 'mock.cs'
Set-Content $cs $code
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo /out:"$fixture/tools/platform-tools/fastboot.exe" $cs
if($LASTEXITCODE){throw 'Cannot compile simulator.'}
Copy-Item "$fixture/tools/platform-tools/fastboot.exe" "$fixture/tools/platform-tools/adb.exe"
Set-Content "$fixture/tools/powershell/pwsh.exe" 'fixture'
Set-Content "$fixture/images/boot.img" 'fixture'
Set-Content "$fixture/images/vbmeta-disabled.img" 'fixture'
$stream=[IO.File]::Create("$fixture/images/rootfs-001.img")
$w=[IO.BinaryWriter]::new($stream)
$w.Write([uint32]3978755898); $w.Write([uint16]1); $w.Write([uint16]0)
$w.Write([uint16]28); $w.Write([uint16]12); $w.Write([uint32]4096)
$w.Write([uint32]262144); $w.Write([uint32]1); $w.Write([uint32]0)
$w.Write([uint16]0xcac2); $w.Write([uint16]0); $w.Write([uint32]262144); $w.Write([uint32]16); $w.Write([uint32]0); $w.Dispose()
@{device='oneplus,enchilada';block_size=4096;logical_bytes=1GB;segments=@(@{file='rootfs-001.img'})}|ConvertTo-Json -Depth 5|Set-Content "$fixture/images/rootfs-segments.json"
function Manifest {
 $files=@(Get-ChildItem $fixture -Recurse -File | Where-Object {$_.Name -notin @('bundle-manifest.json','calls.log','output.txt')} | ForEach-Object {@{path=[IO.Path]::GetRelativePath($fixture,$_.FullName).Replace('\','/');bytes=$_.Length;sha256=(Get-FileHash $_.FullName).Hash.ToLowerInvariant()}})
 @{status='ready';device='oneplus,enchilada';files=$files}|ConvertTo-Json -Depth 6|Set-Content "$fixture/bundle-manifest.json"
}
Manifest
$env:OP6_TEST_LOG="$fixture/calls.log"
$results=@()
function Case([string]$Name,[string[]]$Extra,[bool]$Success,[bool]$Mutates){
 $env:OP6_TEST_CASE=$Name
 Set-Content "$fixture/calls.log" ''
 'REPAIR A' | & $pwsh -NoProfile -File "$fixture/Install.ps1" @Extra *> "$fixture/output.txt"
 $ok=$LASTEXITCODE -eq 0
 $calls=Get-Content "$fixture/calls.log" -Raw
 $changed=$calls -match '(?m)^-s TEST123 (flash |erase |--set-active|reboot)'
 if($ok -ne $Success -or $changed -ne $Mutates){throw "Case $Name failed. Expected success=$Success changed=$Mutates. Output: $(Get-Content "$fixture/output.txt" -Raw) Calls: $calls"}
 if($Name -eq 'success' -and @($calls -split "`n" | Where-Object {$_ -eq '-s TEST123 erase userdata'}).Count -ne 1){throw 'Expected exactly one userdata erase.'}
 if($Name -eq 'repair-only' -and ($calls -match '(erase |flash userdata|flash boot_a)' -or $calls -notmatch 'flash dtbo_a' -or $calls -notmatch 'flash vbmeta_a' -or $calls -notmatch '--set-active=a')){throw 'Repair must preserve boot/rootfs and finish A-slot compatibility.'}
 if($Name -eq 'transfer' -and $calls -match 'erase userdata'){throw 'Continued after failed boot flash.'}
 $script:results+="$Name PASS"
}
$flash=@('-Action','Flash','-ConfirmedModel','A6003','-EraseConfirmation','ERASE TEST123')
Case 'verify' @('-Action','Verify') $true $false
Case 'multiple' $flash $false $false
Case 'platform' $flash $false $false
Case 'locked' $flash $false $false
Case 'model' @('-Action','Flash','-EraseConfirmation','ERASE TEST123') $false $false
Case 'serial' ($flash+@('-Serial','OTHER')) $false $false
Case 'cancel' @('-Action','Flash','-ConfirmedModel','A6003','-EraseConfirmation','NO') $false $false
Case 'small' $flash $false $false
Case 'transfer' $flash $false $true
Case 'success' $flash $true $true
Case 'repair-only' @('-Action','RepairBoot','-ConfirmedModel','A6000') $true $true
Add-Content "$fixture/images/boot.img" 'corrupt'
Case 'checksum' $flash $false $false
$results | Tee-Object -FilePath (Join-Path $PSScriptRoot 'installer-tests.txt')
Remove-Item Env:OP6_TEST_CASE,Env:OP6_TEST_LOG
Write-Host 'All cases used the simulator, never a connected phone.'
