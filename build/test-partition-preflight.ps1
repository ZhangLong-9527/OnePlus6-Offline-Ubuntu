# Mocked read-only protocol responses. Never launches adb/fastboot or touches a phone.
$ErrorActionPreference='Stop'
$bundle=Split-Path $PSScriptRoot
. "$bundle/scripts/windows/Phone-Tools.ps1"
$script:reply=$null
$script:queries=@()
function Invoke-PinnedFastboot {
    param($BundleRoot,$Serial,$Arguments,$TimeoutSeconds,[switch]$AllowFailure)
    if($Arguments[0] -notin @('getvar','oem')){throw 'Test attempted a mutation'}
    $script:queries+=($Arguments -join ' ')
    switch($Arguments -join ' '){
        'getvar product' {return [pscustomobject]@{Code=0;Succeeded=$true;Text='product: sdm845'}}
        'oem device-info' {return [pscustomobject]@{Code=0;Succeeded=$true;Text='Device unlocked: true'}}
        'getvar current-slot' {return [pscustomobject]@{Code=0;Succeeded=$true;Text='current-slot: a'}}
        default {return $script:reply}
    }
}
function Evidence([string]$Serial='TEST123',[string]$Device='OnePlus6',[object]$Bytes=67108864){
    return [pscustomobject]@{Source='android-sysfs-v1';Serial=$Serial;Device=$Device;Partitions=@{boot_a=$Bytes}}
}
$results=@()
function Check-Reply([string]$Name,[string]$Text,[bool]$Succeeded,[object]$Evidence,[string]$ExpectedKind=''){
    $script:reply=[pscustomobject]@{Code=0;Text=$Text;Succeeded=$Succeeded}
    $failure=$null;$bytes=$null
    try {$bytes=Get-FastbootPartitionSize -BundleRoot $bundle -Serial TEST123 -Partition boot_a -PartitionEvidence $Evidence}
    catch {$failure=$_.Exception}
    if($ExpectedKind){
        if(!$failure -or $failure.Data['PartitionFailureKind'] -ne $ExpectedKind){throw "Wrong failure classification in $Name : $failure"}
    } elseif($failure -or $bytes -ne 67108864){throw "Incorrect capacity in $Name : $bytes / $failure"}
    $script:results+="$Name PASS"
}
$unsupported="getvar:partition-size:boot_a FAILED (remote: 'GetVar Variable Not found')"
Check-Reply 'hex' 'partition-size:boot_a: 0x4000000' $true $null
Check-Reply 'decimal' 'partition-size:boot_a: 67108864' $true $null
Check-Reply 'bootloader-prefix-uppercase-padded' '(bootloader) partition-size:boot_a: 0X0000000004000000' $true $null
Check-Reply 'unsupported-same-phone' $unsupported $false (Evidence)
Check-Reply 'unsupported-no-evidence' $unsupported $false $null Unsupported
Check-Reply 'unsupported-wrong-serial' $unsupported $false (Evidence OTHER) Unsupported
Check-Reply 'unsupported-wrong-device' $unsupported $false (Evidence TEST123 fajita) Unsupported
$foreignSource=Evidence;$foreignSource.Source='saved-file'
Check-Reply 'unsupported-wrong-source' $unsupported $false $foreignSource Unsupported
Check-Reply 'unsupported-zero-evidence' $unsupported $false (Evidence TEST123 OnePlus6 0) Invalid
Check-Reply 'unsupported-overflow-evidence' $unsupported $false (Evidence TEST123 OnePlus6 '99999999999999999999999') Invalid
Check-Reply 'permission-failure-never-uses-evidence' "FAILED (remote: 'permission denied')" $false (Evidence) QueryFailed
Check-Reply 'missing-format-never-uses-evidence' 'Finished. Total time: 0.001s' $true (Evidence) Invalid
Check-Reply 'malformed-never-uses-evidence' 'partition-size:boot_a: 0x4000000garbage' $true (Evidence) Invalid
Check-Reply 'duplicate-capacity' "partition-size:boot_a: 0x4000000`npartition-size:boot_a: 0x4000000" $true (Evidence) Invalid
Check-Reply 'zero-capacity' 'partition-size:boot_a: 0x0' $true (Evidence) Invalid
Check-Reply 'overflow-capacity' 'partition-size:boot_a: 0x10000000000000000' $true (Evidence) Invalid
Check-Reply 'negative-capacity' 'partition-size:boot_a: -1' $true (Evidence) Invalid
# An image too large for a valid boot_a must stop before userdata is considered.
$work=Join-Path $PSScriptRoot ('test-work/partition-'+[guid]::NewGuid().ToString('N'))
New-Item -Type Directory -Force "$work/images" | Out-Null
$file=[IO.File]::Create("$work/images/boot.img")
try {$file.SetLength(64MB+1)} finally {$file.Dispose()}
$script:reply=[pscustomobject]@{Code=0;Succeeded=$true;Text='partition-size:boot_a: 0x4000000'}
$rejected=$false
try {$null=Get-FastbootPreflight -BundleRoot $work -Serial TEST123 -CheckPartitions}
catch {if($_.Exception.Data['PartitionFailureKind'] -ne 'SizeMismatch'){throw};$rejected=$true}
if(!$rejected){throw 'Oversized boot image was accepted'}
$results+='oversized-boot-image PASS'
if($script:queries -match '^(flash|erase|reboot|--set-active)'){throw 'Mutation issued'}
$results|Tee-Object -FilePath "$PSScriptRoot/partition-preflight-tests.txt"
Write-Host 'All partition checks used in-memory mocked responses, never a physical phone.'
