# Generate integrity manifests after every delivered file is finalized.
$ErrorActionPreference='Stop'
$bundle=Split-Path $PSScriptRoot
if(!(Test-Path "$bundle/images/rootfs-segments.json")){throw 'Root image not complete.'}
$parts=Get-Content "$bundle/images/rootfs-segments.json" -Raw | ConvertFrom-Json
$apps=Get-Content "$bundle/appinstall/packages.json" -Raw | ConvertFrom-Json
$files=@(Get-ChildItem $bundle -Recurse -File | Where-Object {
    $rel=[IO.Path]::GetRelativePath($bundle,$_.FullName).Replace('\','/')
    $rel -notmatch '^(\.git/|\.github/|\.gitignore$|\.gitattributes$|\.env(\.|$)|\.idea/|\.vscode/|dist/|logs/|build/test-work/|build/boot-.*-live|build/.*\.log$|.*__pycache__/)' -and $rel -notin @('bundle-manifest.json','SHA256SUMS.txt')
} | Sort-Object FullName | ForEach-Object {
    @{path=[IO.Path]::GetRelativePath($bundle,$_.FullName).Replace('\','/');bytes=$_.Length;sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}
})
if(@($files | Where-Object {$_.path -match '\.(part|tmp)$|linux-source.tar.gz'}).Count){throw 'Incomplete download in package.'}
$manifest=[ordered]@{
    schema_version=1;status='ready';device='oneplus,enchilada';models=@('A6000','A6003')
    created_utc=(Get-Date).ToUniversalTime().ToString('o')
    os='Ubuntu 26.04.1 LTS ARM64';desktop='GNOME';kernel='7.1.0-rc1-sdm845'
    default_entry='Chinese guided USB ADB / FASTBOOT installation wizard'
    guided_flow='Detect, authorize, identify, guide unlock, confirm erase, flash, repair A-slot DTBO/AVB, reboot, request phone-screen confirmation'
    partition_check='Classified capacity errors; same-invocation identity-bound Android sysfs evidence for unsupported stock fastboot queries; interactive return-to-Android guide; actual capacity and image length gates retained'
    dtbo_compatibility='Full 8 MiB raw zero DTBO flash, capacity gated; no erase dtbo_a, retry, or userdata replay; Repair-Startup.cmd for completed rootfs installs; command/elapsed/partial timeout diagnostics'
    dtbo_live_validation='2026-12-04 A6000: zero DTBO and vbmeta_a flash succeeded, slot A activated, reboot succeeded; user confirmed Ubuntu UI. Existing 15 rootfs segments preserved; no userdata rewrite during repair.'
    rootfs_logical_bytes=$parts.logical_bytes;rootfs_raw_sha256=$parts.raw_sha256
    validation='ARM64 chroot, ext4 check, byte-for-byte sparse reconstruction, simulated flashing, file hashes. Rebuilt host module loaded and reboot-tested with powered WCH-Link on 2026-11-21; volume hiding verified live and after reboot. Latest repacked rootfs not reflashed.'
    default_usb='peripheral / RNDIS';host_module='exact boot config; symbol exports and vermagic checked; powered WCH-Link enumeration and serial reception reboot-tested; disabled by default in image; UGREEN dock still not enumerated'
    internal_volumes='UDisks ignore rule scoped to physical UFS controller 1d84000.ufshc; root/home accessible; external USB storage does not match this rule'
    preinstalled_apps=@($apps.packages | ForEach-Object {@{package=$_.Package;version=$_.Version;architecture=$_.Architecture}})
    default_editor='Vim; installed in rootfs, usable without downloading packages after flashing'
    offline_install=$true;minimum_host='Windows 10/11 x64';files=$files
}
$manifest|ConvertTo-Json -Depth 8|Set-Content "$bundle/bundle-manifest.json" -Encoding utf8
$lines=@($files | ForEach-Object {"$($_.sha256)  $($_.path)"})
$lines+="$( (Get-FileHash "$bundle/bundle-manifest.json").Hash.ToLowerInvariant())  bundle-manifest.json"
$lines|Set-Content "$bundle/SHA256SUMS.txt" -Encoding utf8
Write-Host "Finalized $($files.Count) files, $([math]::Round(($files|Measure-Object bytes -Sum).Sum/1GB,2)) GiB."
