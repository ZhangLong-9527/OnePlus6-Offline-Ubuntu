# Shared transport operations. No download, global adb reset, or device mutation on import.
function Invoke-PhoneTool {
    param([string]$BundleRoot,[ValidateSet('adb','fastboot')][string]$Tool,
          [string[]]$Arguments,[int]$TimeoutSeconds=15,[switch]$AllowFailure)
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=Join-Path $BundleRoot "tools/platform-tools/$Tool.exe"
    $info.UseShellExecute=$false
    $info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true
    $info.RedirectStandardError=$true
    foreach($argument in $Arguments){$info.ArgumentList.Add($argument)}
    $process=[Diagnostics.Process]::new()
    $process.StartInfo=$info
    try {
        $clock=[Diagnostics.Stopwatch]::StartNew()
        Write-Host ("[命令] {0} {1}（限时 {2} 秒）" -f $Tool,($Arguments -join ' '),$TimeoutSeconds)
        if(!$process.Start()){throw "无法启动 $Tool，请重新校验文件夹。"}
        $stdout=$process.StandardOutput.ReadToEndAsync()
        $stderr=$process.StandardError.ReadToEndAsync()
        if(!$process.WaitForExit($TimeoutSeconds*1000)){
            $process.Kill($true)
            $null=$process.WaitForExit(3000)
            $partial=@()
            foreach($task in @($stdout,$stderr)){
                if($task.Wait(3000)){$partial+=$task.Result}
            }
            $detail=($partial -join "`n").Trim()
            if($detail){Write-Host $detail}
            $failure=[TimeoutException]::new("$Tool 响应超时：$($Arguments -join ' ')（$TimeoutSeconds 秒）。操作结果未知，已停止；请检查手机画面并重新插拔连接，不要反复清空数据。`n$detail")
            $failure.Data['PhoneToolArguments']=$Arguments -join ' '
            $failure.Data['PhoneToolOutput']=$detail
            throw $failure
        }
        if(!$stdout.Wait(3000) -or !$stderr.Wait(3000)){throw "$Tool 输出未正常结束，操作已停止。"}
        $text=($stdout.Result+"`n"+$stderr.Result).Trim()
        Write-Host ("[返回] {0}，退出码 {1}，耗时 {2:N2} 秒" -f $Tool,$process.ExitCode,$clock.Elapsed.TotalSeconds)
        # Some stock fastboot implementations report remote FAILED with exit code 0.
        $protocolFailed=$Tool -eq 'fastboot' -and $text -match '(?im)^.*\bFAILED(?:\s|\(|$)|^\s*(?:fastboot:\s*)?error:'
        $result=[pscustomobject]@{Code=$process.ExitCode;Text=$text;Succeeded=($process.ExitCode -eq 0 -and !$protocolFailed)}
        if(!$result.Succeeded -and !$AllowFailure){throw "$Tool 操作失败：$($Arguments -join ' ')`n$($result.Text)"}
        return $result
    } finally {$process.Dispose()}
}

function Get-PhoneSnapshot {
    param([string]$BundleRoot)
    $adb=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('devices','-l') -AllowFailure
    $fastboot=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool fastboot -Arguments @('devices') -AllowFailure
    $android=@(foreach($line in ($adb.Text -split '\r?\n')){
        if($line -match '^(\S+)\s+(device|unauthorized|offline|recovery|sideload|rescue|bootloader|no permissions)(?:\s|$)'){
            [pscustomobject]@{Serial=$Matches[1];State=$Matches[2]}
        }
    })
    $boot=@(foreach($line in ($fastboot.Text -split '\r?\n')){
        if($line -match '^(\S+)\s+fastboot\s*$'){$Matches[1]}
    })
    $identities=@(@($android | ForEach-Object {$_.Serial}) + $boot | Sort-Object -Unique)
    if($identities.Count -gt 1){throw '检测到多台手机或多个不同设备。请只保留要刷机的一加 6，重新运行向导。'}
    if($android.Count -and $boot.Count){throw '同一设备同时报告 ADB 和 FASTBOOT，状态不明确。请重新插拔后再运行。'}
    $serial=if($identities.Count){$identities[0]}else{''}
    $state=if($boot.Count){'fastboot'}elseif($android.Count){$android[0].State}else{'missing'}
    return [pscustomobject]@{Serial=$serial;State=$state;AdbError=if($adb.Code){$adb.Text}else{''};FastbootError=if($fastboot.Code){$fastboot.Text}else{''}}
}

function Assert-OnlyFastboot {
    param([string]$BundleRoot,[string]$Serial)
    $result=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool fastboot -Arguments @('devices')
    $found=@(foreach($line in ($result.Text -split '\r?\n')){if($line -match '^(\S+)\s+fastboot\s*$'){$Matches[1]}})
    if($found.Count -ne 1 -or $found[0] -cne $Serial){throw '手机断开、序列号改变或连接了其他手机，已停止。请保留当前画面和日志。'}
}

function Invoke-PinnedFastboot {
    param([string]$BundleRoot,[string]$Serial,[string[]]$Arguments,[int]$TimeoutSeconds=30,[switch]$AllowFailure)
    Assert-OnlyFastboot -BundleRoot $BundleRoot -Serial $Serial
    return Invoke-PhoneTool -BundleRoot $BundleRoot -Tool fastboot -Arguments (@('-s',$Serial)+$Arguments) -TimeoutSeconds $TimeoutSeconds -AllowFailure:$AllowFailure
}

function New-PartitionCheckError([string]$Kind,[string]$Partition,[string]$Message){
    $partitionError=[InvalidOperationException]::new($Message)
    $partitionError.Data['PartitionFailureKind']=$Kind
    $partitionError.Data['PartitionName']=$Partition
    return $partitionError
}

function Get-AndroidPartitionEvidence {
    param([string]$BundleRoot,[string]$Serial)
    $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
    if($state.State -ne 'device' -or $state.Serial -cne $Serial){throw '读取分区前手机状态或序列号变化，已停止。'}
    $identity=Get-AndroidIdentity -BundleRoot $BundleRoot -Serial $Serial
    # Read only public sysfs sector counts, following fixed by-name links. No root,
    # block-device reads, downloaded recovery, or saved evidence file is required.
    $command=@'
for part in boot_a dtbo_a vbmeta_a; do
  path=/dev/block/bootdevice/by-name/$part
  [ -e "$path" ] || path=/dev/block/by-name/$part
  node=$(readlink -f "$path") || exit 1
  name=${node##*/}
  sectors=$(cat /sys/class/block/$name/size) || exit 1
  printf 'OP6_PARTITION %s %s %s\n' "$part" "$sectors" "$name"
done
'@
    $result=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('-s',$Serial,'shell',$command.Replace("`r",'')) -AllowFailure
    $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
    if($state.State -ne 'device' -or $state.Serial -cne $Serial){throw '读取分区后手机状态或序列号变化，已停止。'}
    $sizes=@{}
    foreach($line in ($result.Text -split '\r?\n')){
        if($line -match '^OP6_PARTITION (boot_a|dtbo_a|vbmeta_a) ([1-9][0-9]*) ([a-zA-Z0-9._-]+)$'){
            $partition=$Matches[1]; $sectors=0L
            if($sizes.ContainsKey($partition) -or ![long]::TryParse($Matches[2],[ref]$sectors) -or $sectors -gt ([long]::MaxValue/512)){
                throw (New-PartitionCheckError 'Invalid' $partition 'Android 分区读数重复或超出范围，已停止。')
            }
            $sizes[$partition]=[long]($sectors*512)
        }
    }
    if($result.Code -ne 0 -or $sizes.Count -ne 3){
        Write-Host 'Android 未能读取完整分区容量；后续先尝试 FASTBOOT 查询，若固件也不支持会显示排查指引。' -ForegroundColor Yellow
        Write-Host $result.Text
        return $null
    }
    Write-Host ('已只读取得本机分区容量：boot_a={0}，dtbo_a={1}，vbmeta_a={2} 字节。' -f $sizes.boot_a,$sizes.dtbo_a,$sizes.vbmeta_a)
    return [pscustomobject]@{Source='android-sysfs-v1';Serial=$Serial;Device=$identity.Device;Model=$identity.Model;Partitions=$sizes}
}

function Get-FastbootPartitionSize {
    param([string]$BundleRoot,[string]$Serial,[string]$Partition,[object]$PartitionEvidence)
    $query="partition-size:$Partition"
    $result=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('getvar',$query) -AllowFailure
    Write-Host "[分区查询] $query"
    Write-Host $result.Text
    $unsupported=$result.Text -match '(?i)(GetVar Variable Not found|unknown variable|variable not found|unknown command|not supported|not implemented)'
    if(!$result.Succeeded){
        if($unsupported){
            if($PartitionEvidence -and $PartitionEvidence.Source -eq 'android-sysfs-v1' -and
               $PartitionEvidence.Serial -ceq $Serial -and $PartitionEvidence.Device -match '^(OnePlus6|enchilada)$' -and
               $PartitionEvidence.Partitions -is [Collections.IDictionary] -and $PartitionEvidence.Partitions.Contains($Partition)){
                $bytes=0L
                if(![long]::TryParse([string]$PartitionEvidence.Partitions[$Partition],[ref]$bytes) -or $bytes -le 0){
                    throw (New-PartitionCheckError 'Invalid' $Partition "Android 的 $Partition 容量记录无效，不能继续。")
                }
                Write-Host "固件不支持 $Partition 容量查询；使用本轮已核实同一手机的 Android 只读记录：$bytes 字节。"
                return $bytes
            }
            throw (New-PartitionCheckError 'Unsupported' $Partition "固件不支持 $Partition 容量查询；这不表示分区已损坏。请通过安装向导返回 Android 读取真实容量。")
        }
        throw (New-PartitionCheckError 'QueryFailed' $Partition "$Partition 查询失败，无法确认容量；请检查连接并保留日志。")
    }
    $pattern='(?im)^(?:\(bootloader\)\s*)?'+[regex]::Escape($query)+':\s*(0x[0-9a-f]+|[0-9]+)\s*$'
    $values=[regex]::Matches($result.Text,$pattern)
    if($values.Count -ne 1){throw (New-PartitionCheckError 'Invalid' $Partition "$Partition 返回的容量格式缺失或不明确，已停止。")}
    $number=$values[0].Groups[1].Value
    try {
        $bytes=if($number -imatch '^0x') {[Convert]::ToInt64($number.Substring(2),16)}else{[long]::Parse($number,[Globalization.CultureInfo]::InvariantCulture)}
        if($bytes -le 0){throw 'Non-positive capacity'}
    } catch {throw (New-PartitionCheckError 'Invalid' $Partition "$Partition 返回的容量无效，已停止。")}
    return [long]$bytes
}

function Get-FastbootPreflight {
    param([string]$BundleRoot,[string]$Serial,[switch]$CheckPartitions,[switch]$ApplyBootRepair,[object]$PartitionEvidence)
    $product=(Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('getvar','product')).Text
    if($product -notmatch 'product:\s*sdm845\b'){throw '平台不匹配，本包只支持一加 6，不能继续。'}
    $info=(Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('oem','device-info')).Text
    if($info -notmatch 'Device unlocked:\s*(true|false)\b'){throw '无法确认手机是否解锁，已停止。'}
    $unlocked=$Matches[1] -ieq 'true'
    $slot=(Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('getvar','current-slot')).Text
    if($CheckPartitions){
        $boot=Get-FastbootPartitionSize -BundleRoot $BundleRoot -Serial $Serial -Partition boot_a -PartitionEvidence $PartitionEvidence
        $bootImage=(Get-Item -LiteralPath (Join-Path $BundleRoot 'images/boot.img')).Length
        if($boot -ne 64MB -or $boot -lt $bootImage){throw (New-PartitionCheckError 'SizeMismatch' 'boot_a' "boot_a 实际容量为 $boot 字节，预期为 67108864 字节，启动镜像为 $bootImage 字节。请核对机型和分区布局，已停止。")}
        $parts=Get-Content (Join-Path $BundleRoot 'images/rootfs-segments.json') -Raw | ConvertFrom-Json
        $userdata=Get-FastbootPartitionSize -BundleRoot $BundleRoot -Serial $Serial -Partition userdata
        if($userdata -lt [int64]$parts.logical_bytes){throw (New-PartitionCheckError 'SizeMismatch' 'userdata' '手机存储空间小于镜像大小，不能刷入。')}
        if($ApplyBootRepair){
            foreach($partition in @('dtbo_a','vbmeta_a')){
                $value=Get-FastbootPartitionSize -BundleRoot $BundleRoot -Serial $Serial -Partition $partition -PartitionEvidence $PartitionEvidence
                if($partition -eq 'dtbo_a' -and $value -ne 8MB){
                    throw (New-PartitionCheckError 'SizeMismatch' $partition "dtbo_a 实际容量为 $value 字节，预期 8388608；不能安全清除覆盖，已停止。")
                }
                $minimum=if($partition -eq 'vbmeta_a'){(Get-Item (Join-Path $BundleRoot 'images/vbmeta-disabled.img')).Length}else{1}
                if($value -lt $minimum){throw (New-PartitionCheckError 'SizeMismatch' $partition "$partition 分区大小异常：$value 字节，小于所需的 $minimum 字节。")}
            }
        }
    }
    return [pscustomobject]@{Unlocked=$unlocked;Slot=$slot}
}

# Clear every DTBO byte without relying on the bootloader's erase implementation.
# No automatic retry or fallback after an uncertain write.
function Invoke-ABootCompatibilityRepair {
    param([string]$BundleRoot,[string]$Serial,[object]$PartitionEvidence)
    $size=Get-FastbootPartitionSize -BundleRoot $BundleRoot -Serial $Serial -Partition dtbo_a -PartitionEvidence $PartitionEvidence
    if($size -ne 8MB){throw 'dtbo_a 容量不是 8388608 字节，已停止兼容修复。'}
    $vbmeta=Join-Path $BundleRoot 'images/vbmeta-disabled.img'
    $capacity=Get-FastbootPartitionSize -BundleRoot $BundleRoot -Serial $Serial -Partition vbmeta_a -PartitionEvidence $PartitionEvidence
    if($capacity -lt (Get-Item -LiteralPath $vbmeta).Length){throw 'vbmeta_a 容量不足，已停止兼容修复。'}
    $directory=Join-Path $BundleRoot 'logs'
    $null=New-Item -ItemType Directory -Force $directory
    $empty=Join-Path $directory ('dtbo-empty-'+[guid]::NewGuid().ToString('N')+'.img')
    try {
        [IO.File]::WriteAllBytes($empty,[byte[]]::new(8MB))
        Write-Host '[兼容修复 1/2] 正在写入完整空 DTBO（避免部分固件 erase 超时）……'
        $result=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('flash','dtbo_a',$empty) -TimeoutSeconds 180
        Write-Host $result.Text
        Write-Host '[兼容修复 2/2] 正在写入禁用验证的 AVB 元数据……'
        $result=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $Serial -Arguments @('flash','vbmeta_a',$vbmeta) -TimeoutSeconds 180
        Write-Host $result.Text
    } finally {
        if(Test-Path -LiteralPath $empty){Remove-Item -LiteralPath $empty}
    }
}

function Get-AndroidIdentity {
    param([string]$BundleRoot,[string]$Serial)
    $model=(Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('-s',$Serial,'shell','getprop','ro.product.model')).Text.Trim()
    $device=(Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('-s',$Serial,'shell','getprop','ro.product.device')).Text.Trim()
    if($device -notmatch '^(OnePlus6|enchilada)$' -or $model -match 'A601[03]|6\s*T|fajita'){
        throw "机型不匹配：型号 $model，代号 $device。只支持一加 6，不能用于 6T。"
    }
    $variant=if($model -match '(?:^|\s)(A600[03])(?:\s|$)'){$Matches[1]}else{''}
    return [pscustomobject]@{Model=$model;Device=$device;Variant=$variant}
}
