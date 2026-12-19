# End-to-end default Start.cmd tests against fake adb/fastboot only.
param([string[]]$Only=@())
$ErrorActionPreference='Stop'
$bundle=Split-Path $PSScriptRoot
$packageImage=Get-Content (Join-Path $bundle 'images/rootfs-segments.json') -Raw | ConvertFrom-Json
$packageSegmentCount=@($packageImage.segments).Count
$packageLogicalBytes=[int64]$packageImage.logical_bytes
$testRoot=Join-Path $PSScriptRoot ('test-work/wizard-'+[guid]::NewGuid().ToString('N'))
New-Item -Type Directory -Force $testRoot | Out-Null
$mock=Join-Path $testRoot 'mock.exe'
$simulatorSource=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot 'wizard-device-simulator.cs')).Path
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/out:$mock" $simulatorSource
if($LASTEXITCODE){throw 'Simulator compile failed.'}
$results=@()
function Run-Case([string]$Name,[string]$Initial,[bool]$Unlocked,[string[]]$Answers,[bool]$Success,[string]$ExpectedText,[string[]]$Mutations){
    if($Only.Count -and $Name -notin $Only){return}
    # A space and Chinese characters exercise quoted paths in the real launcher.
    $fixture=Join-Path $testRoot ("离线 测试 "+$Name)
    $runtime=Join-Path $testRoot ($Name+'-state')
    New-Item -Type Directory -Force $fixture,$runtime,"$fixture/tools/platform-tools","$fixture/scripts/windows","$fixture/images" | Out-Null
    Copy-Item "$bundle/Repair-Startup.ps1","$bundle/Repair-Startup.cmd","$bundle/Start.cmd","$bundle/Install.ps1","$bundle/Wizard.ps1","$bundle/Verify.ps1","$bundle/Install-Driver.ps1" $fixture
    Copy-Item "$bundle/scripts/windows/Phone-Tools.ps1" "$fixture/scripts/windows"
    Copy-Item $mock "$fixture/tools/platform-tools/fastboot.exe"
    Copy-Item $mock "$fixture/tools/platform-tools/adb.exe"
    # Shared runtime only. Device tools are always the isolated simulators above.
    New-Item -Type Junction -Path "$fixture/tools/powershell" -Target "$bundle/tools/powershell" | Out-Null
    Set-Content "$fixture/images/boot.img" 'test boot'
    Set-Content "$fixture/images/vbmeta-disabled.img" 'test vbmeta'
    $logicalBytes=if($Name -eq 'package-segments'){$packageLogicalBytes}else{1GB}
    $logicalBlocks=[uint32]($logicalBytes/4096)
    $w=[IO.BinaryWriter]::new([IO.File]::Create("$fixture/images/rootfs-001.img"))
    $w.Write([uint32]3978755898);$w.Write([uint16]1);$w.Write([uint16]0);$w.Write([uint16]28);$w.Write([uint16]12)
    $w.Write([uint32]4096);$w.Write($logicalBlocks);$w.Write([uint32]1);$w.Write([uint32]0)
    $w.Write([uint16]0xcac2);$w.Write([uint16]0);$w.Write($logicalBlocks);$w.Write([uint32]16);$w.Write([uint32]0);$w.Dispose()
    $segmentCount=if($Name -eq 'seven-segments'){7}elseif($Name -eq 'package-segments'){$packageSegmentCount}else{1}
    $segments=@(foreach($index in 1..$segmentCount){
        $segmentName='rootfs-{0:000}.img' -f $index
        if($index -gt 1){Copy-Item "$fixture/images/rootfs-001.img" "$fixture/images/$segmentName"}
        @{file=$segmentName}
    })
    @{device='oneplus,enchilada';block_size=4096;logical_bytes=$logicalBytes;segments=$segments}|ConvertTo-Json -Depth 5|Set-Content "$fixture/images/rootfs-segments.json"
    $entries=@(Get-ChildItem $fixture -Recurse -File)
    $entries+=Get-Item "$fixture/tools/powershell/pwsh.exe"
    $files=@($entries|ForEach-Object {@{path=[IO.Path]::GetRelativePath($fixture,$_.FullName).Replace('\','/');bytes=$_.Length;sha256=(Get-FileHash $_.FullName).Hash.ToLowerInvariant()}})
    @{status='ready';device='oneplus,enchilada';files=$files}|ConvertTo-Json -Depth 6|Set-Content "$fixture/bundle-manifest.json"
    if($Name -eq 'checksum'){Add-Content "$fixture/images/boot.img" 'corrupt'}
    Set-Content "$runtime/state.txt" @($Initial,$Unlocked.ToString().ToLowerInvariant(),'0')
    Set-Content "$runtime/calls.txt" ''
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=$env:ComSpec
    $info.ArgumentList.Add('/d');$info.ArgumentList.Add('/c');$info.ArgumentList.Add($(if($Name -eq 'repair-entry'){'Repair-Startup.cmd'}else{'Start.cmd'}))
    $info.WorkingDirectory=$fixture
    $info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardInput=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $info.StandardOutputEncoding=[Text.Encoding]::UTF8;$info.StandardErrorEncoding=[Text.Encoding]::UTF8
    $info.Environment['OP6_WIZARD_CASE']=$Name
    $info.Environment['OP6_WIZARD_STATE']="$runtime/state.txt"
    $info.Environment['OP6_WIZARD_CALLS']="$runtime/calls.txt"
    $process=[Diagnostics.Process]::new();$process.StartInfo=$info
    $null=$process.Start()
    $out=$process.StandardOutput.ReadToEndAsync();$err=$process.StandardError.ReadToEndAsync()
    foreach($answer in $Answers){$process.StandardInput.WriteLine($answer)}
    $process.StandardInput.Close()
    if(!$process.WaitForExit(90000)){$process.Kill($true);throw "Wizard case timed out: $Name"}
    $text=$out.GetAwaiter().GetResult()+$err.GetAwaiter().GetResult()
    Set-Content "$runtime/output.txt" $text
    $calls=Get-Content "$runtime/calls.txt"
    $actual=@($calls|Where-Object {$_ -match '^fastboot -s TEST123 (flash |erase |--set-active|reboot|oem unlock)'}|ForEach-Object {
        ($_ -replace '^fastboot -s TEST123 ','') -replace '^(flash \S+) .+$','$1'
    })
    if(($process.ExitCode -eq 0) -ne $Success -or $text -notmatch [regex]::Escape($ExpectedText) -or ($actual -join '|') -cne ($Mutations -join '|')){
        throw "FAILED $Name code=$($process.ExitCode) expected=$Success`nMutations: $($actual -join '|')`nOutput: $text`nFixture: $runtime"
    }
    if($Name -in @('seven-segments','package-segments')){
        $written=@($calls|Where-Object {$_ -like 'fastboot -s TEST123 flash userdata *'}|ForEach-Object {[IO.Path]::GetFileName(($_ -replace '^fastboot -s TEST123 flash userdata ',''))})
        $expected=@(1..$segmentCount|ForEach-Object {'rootfs-{0:000}.img' -f $_})
        if(($written -join '|') -cne ($expected -join '|')){throw 'Package segment order mismatch'}
        if($text -notmatch [regex]::Escape("[刷写 $segmentCount/$segmentCount]")){throw 'Final progress missing'}
    }
    $process.Dispose()
    $script:results+="$Name PASS"
    Write-Host "$Name PASS"
}
Run-Case 'repair-entry' 'fastboot' $true @('A6000','REPAIR A','') $true '刷写完成' @('flash dtbo_a','flash vbmeta_a','--set-active=a')
$install=@('flash boot_a','erase userdata','flash userdata','flash dtbo_a','flash vbmeta_a','--set-active=a','reboot')
Run-Case 'android' 'adb' $true @('','ERASE TEST123','1','') $true '安装向导完成' $install
Run-Case 'fastboot' 'fastboot' $true @('A6003','ERASE TEST123','1','') $true '安装向导完成' $install
Run-Case 'unauthorized' 'unauthorized' $true @('','','ERASE TEST123','1','') $true '手机尚未授权' $install
Run-Case 'offline' 'offline' $true @('','','ERASE TEST123','1','') $true 'USB 调试显示离线' $install
Run-Case 'recover-missing' 'missing' $true @('','','ERASE TEST123','1','') $true '尚未检测到手机' $install
Run-Case 'recovery' 'recovery' $true @('F','A6003','ERASE TEST123','1','') $true '当前手机处于 recovery' $install
Run-Case 'locked' 'fastboot' $false @('A6003','U','UNLOCK TEST123','','ERASE TEST123','1','') $true '手机 Bootloader 尚未解锁' (@('oem unlock')+$install)
Run-Case 'missing' 'missing' $true @('Q','') $true '开启 USB 调试' @()
Run-Case 'reject-auth' 'unauthorized' $true @('Q','') $true '手机尚未授权' @()
Run-Case 'locked-cancel' 'fastboot' $false @('A6003','Q','') $true '尚未解锁' @()
Run-Case 'cancel' 'fastboot' $true @('A6003','NO','') $true '未开始系统刷写' @()
Run-Case 'wrong-model' 'adb' $true @('Q','') $false '不能用于 6T' @()
Run-Case 'invalid-model' 'fastboot' $true @('A6013','') $false '没有确认支持的真实型号' @()
Run-Case 'multiple' 'multiple' $true @('Q','') $false '检测到多台手机' @()
Run-Case 'serial-change' 'adb' $true @('','') $false '不同序列号' @()
Run-Case 'network' 'network' $true @('Q','') $true '网络/无线 ADB' @()
Run-Case 'capacity' 'fastboot' $true @('A6003','Q','') $true '存储空间小于镜像大小' @()
Run-Case 'platform' 'fastboot' $true @('A6003','') $false '平台不匹配' @()
Run-Case 'dtbo-wrong-size' 'fastboot' $true @('A6003','Q','') $true '预期 8388608' @()
Run-Case 'bad-repair-partition' 'fastboot' $true @('A6003','Q','') $true 'dtbo_a 返回的容量无效' @()
Run-Case 'flash-failure' 'fastboot' $true @('A6003','ERASE TEST123','') $false 'FAILED simulated rootfs' @('flash boot_a','erase userdata','flash userdata')
Run-Case 'repair-failure' 'fastboot' $true @('A6003','ERASE TEST123','') $false 'FAILED simulated vbmeta' @('flash boot_a','erase userdata','flash userdata','flash dtbo_a','flash vbmeta_a')
Run-Case 'dtbo-erase-broken' 'fastboot' $true @('A6003','ERASE TEST123','1','') $true '安装向导完成' $install
Run-Case 'dtbo-write-failure' 'fastboot' $true @('A6003','ERASE TEST123','') $false 'FAILED simulated dtbo' @('flash boot_a','erase userdata','flash userdata','flash dtbo_a')
Run-Case 'disconnect' 'fastboot' $true @('A6003','ERASE TEST123','') $false '手机断开' @('flash boot_a')
Run-Case 'boot-returns-fastboot' 'fastboot' $true @('A6003','ERASE TEST123','2','R','1','') $true '标准流程已经处理' ($install+@('--set-active=a','reboot'))
Run-Case 'boot-failure' 'fastboot' $true @('A6003','ERASE TEST123','3','') $false '手机启动异常' $install
Run-Case 'defer' 'fastboot' $true @('A6003','ERASE TEST123','Q','') $true '启动画面尚未确认' $install
Run-Case 'checksum' 'adb' $true @('Q','') $false 'Size mismatch' @()
$sevenInstall=@('flash boot_a','erase userdata')+@(1..7|ForEach-Object {'flash userdata'})+@('flash dtbo_a','flash vbmeta_a','--set-active=a','reboot')
Run-Case 'seven-segments' 'adb' $true @('','ERASE TEST123','1','') $true '安装向导完成' $sevenInstall
$packageInstall=@('flash boot_a','erase userdata')+@(1..$packageSegmentCount|ForEach-Object {'flash userdata'})+@('flash dtbo_a','flash vbmeta_a','--set-active=a','reboot')
Run-Case 'package-segments' 'adb' $true @('','ERASE TEST123','1','') $true '安装向导完成' $packageInstall
Run-Case 'unsupported-android' 'adb' $true @('','ERASE TEST123','1','') $true '使用本轮已核实同一手机的 Android 只读记录' $install
Run-Case 'unsupported-fastboot' 'fastboot' $true @('A6003','R','','','ERASE TEST123','1','') $true '已正常重启回 Android' (@('reboot')+$install)
Run-Case 'unsupported-fastboot-cancel' 'fastboot' $true @('A6003','Q','') $true '这不表示分区已损坏' @()
Run-Case 'unsupported-android-denied' 'adb' $true @('','Q','') $true 'Android 未能读取完整分区容量' @()
Run-Case 'unsupported-cache-bad-size' 'adb' $true @('','Q','') $true 'boot_a 实际容量为 16777216 字节' @()
Run-Case 'boot-decimal' 'fastboot' $true @('A6003','ERASE TEST123','1','') $true '安装向导完成' $install
Run-Case 'boot-padded' 'fastboot' $true @('A6003','ERASE TEST123','1','') $true '安装向导完成' $install
Run-Case 'boot-small' 'fastboot' $true @('A6003','Q','') $true 'boot_a 实际容量为 16777216 字节' @()
Run-Case 'boot-zero' 'adb' $true @('','Q','') $true 'boot_a 返回的容量无效' @()
Run-Case 'boot-malformed' 'adb' $true @('','Q','') $true '容量格式缺失或不明确' @()
Run-Case 'boot-overflow' 'adb' $true @('','Q','') $true 'boot_a 返回的容量无效' @()
Run-Case 'boot-duplicate' 'adb' $true @('','Q','') $true '容量格式缺失或不明确' @()
Run-Case 'boot-query-failed-zero' 'adb' $true @('','Q','') $true 'boot_a 查询失败' @()
Run-Case 'vbmeta-small' 'fastboot' $true @('A6003','Q','') $true 'vbmeta_a 分区大小异常' @()
Run-Case 'android-evidence-serial-change' 'adb' $true @('') $false '读取分区后手机状态或序列号变化' @()
Run-Case 'zero-exit-flash-failure' 'fastboot' $true @('A6003','ERASE TEST123','') $false 'FAILED' @('flash boot_a')
$report=if($Only -contains 'package-segments'){'wizard-package-tests.txt'}elseif($Only.Count){'wizard-additional-tests.txt'}else{'wizard-tests.txt'}
$results|Set-Content (Join-Path $PSScriptRoot $report)
Write-Host "Passed $($results.Count) real-launcher simulator cases; no physical phone was accessed."
