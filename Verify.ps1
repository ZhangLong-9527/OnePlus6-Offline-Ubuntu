[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$manifestPath=Join-Path $PSScriptRoot 'bundle-manifest.json'
if (!(Test-Path -LiteralPath $manifestPath)) { throw 'Package is not finalized: manifest missing.' }
$manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.status -ne 'ready' -or $manifest.device -ne 'oneplus,enchilada') { throw 'Package build is incomplete.' }
if(@($manifest.files).Count -lt 10){throw 'Incomplete file list.'}
$root=[IO.Path]::GetFullPath($PSScriptRoot)+[IO.Path]::DirectorySeparatorChar
foreach($entry in $manifest.files) {
    $path=[IO.Path]::GetFullPath((Join-Path $root $entry.path))
    if (!$path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe manifest path.' }
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing: $($entry.path)" }
    if ((Get-Item -LiteralPath $path).Length -ne $entry.bytes) { throw "Size mismatch: $($entry.path)" }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $entry.sha256) { throw "SHA256 mismatch: $($entry.path)" }
}
$listed=@($manifest.files | ForEach-Object {$_.path.Replace('\','/')})
foreach($required in @('Install.ps1','Wizard.ps1','Start.cmd','Install-Driver.ps1','scripts/windows/Phone-Tools.ps1','images/boot.img','images/vbmeta-disabled.img','images/rootfs-segments.json','tools/platform-tools/fastboot.exe','tools/platform-tools/adb.exe','tools/powershell/pwsh.exe')){
    if($required -notin $listed){throw "Required file is not protected by manifest: $required"}
}
$segments=Get-Content (Join-Path $root 'images/rootfs-segments.json') -Raw | ConvertFrom-Json
if($segments.device -ne 'oneplus,enchilada' -or $segments.block_size -ne 4096 -or $segments.logical_bytes -lt 1GB -or @($segments.segments).Count -lt 1){throw 'Invalid root image metadata.'}
$names=@()
foreach($segment in $segments.segments){
    if($segment.file -notmatch '^rootfs-[0-9]{3}\.img$' -or $segment.file -in $names){throw 'Unsafe or duplicate segment name.'}
    $names+=$segment.file
    if("images/$($segment.file)" -notin $listed){throw 'Unprotected rootfs segment.'}
    $stream=[IO.File]::OpenRead((Join-Path $root "images/$($segment.file)"))
    $reader=[IO.BinaryReader]::new($stream)
    try {
        if($reader.ReadUInt32() -ne 3978755898 -or $reader.ReadUInt16() -ne 1){throw 'Invalid Android sparse header.'}
        $null=$reader.ReadUInt16()
        $header=$reader.ReadUInt16(); $chunkHeader=$reader.ReadUInt16()
        $block=$reader.ReadUInt32(); $total=$reader.ReadUInt32(); $chunks=$reader.ReadUInt32(); $null=$reader.ReadUInt32()
        if($header -ne 28 -or $chunkHeader -ne 12 -or $block -ne 4096 -or ([int64]$total*$block) -ne $segments.logical_bytes){throw 'Sparse size mismatch.'}
        [int64]$count=0
        for($i=0;$i -lt $chunks;$i++){
            $type=$reader.ReadUInt16(); $null=$reader.ReadUInt16(); $n=$reader.ReadUInt32(); $size=$reader.ReadUInt32()
            [int64]$payload=$size-12
            switch($type){
                0xcac1 {if($payload -ne ([int64]$n*$block)){throw 'Invalid RAW chunk.'}}
                0xcac2 {if($payload -ne 4){throw 'Invalid FILL chunk.'}}
                0xcac3 {if($payload -ne 0){throw 'Invalid DONT_CARE chunk.'}}
                0xcac4 {if($payload -ne 4 -or $n -ne 0){throw 'Invalid CRC chunk.'}}
                default {throw 'Unknown sparse chunk.'}
            }
            if($payload -lt 0 -or $stream.Position+$payload -gt $stream.Length){throw 'Truncated sparse payload.'}
            $null=$stream.Seek($payload,[IO.SeekOrigin]::Current)
            $count+=$n
        }
        if($count -ne $total -or $stream.Position -ne $stream.Length){throw 'Sparse block count or length mismatch.'}
    } finally {$reader.Dispose()}
}
Write-Host "Verified $($manifest.files.Count) package files. No download needed."
