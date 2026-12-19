[CmdletBinding()]
param(
    [ValidateSet('Wizard','Verify','Inspect','Flash','RepairBoot','Reboot')][string]$Action='Wizard',
    [string]$Serial,
    [ValidateSet('','A6000','A6003')][string]$ConfirmedModel='',
    [string]$EraseConfirmation='',
    [switch]$ApplyBootRepair,
    [object]$PartitionEvidence
)
$ErrorActionPreference='Stop'
if($Action -eq 'Wizard'){
    & (Join-Path $PSScriptRoot 'Wizard.ps1') -Serial $Serial
    return
}
$logDir=Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
Start-Transcript -Path (Join-Path $logDir ((Get-Date -Format 'yyyyMMdd-HHmmss-fff')+'-'+$Action+'.log')) | Out-Null
try {
    & (Join-Path $PSScriptRoot 'Verify.ps1')
    if($Action -eq 'Verify'){return}
    . (Join-Path $PSScriptRoot 'scripts/windows/Phone-Tools.ps1')
    $snapshot=Get-PhoneSnapshot -BundleRoot $PSScriptRoot
    if($snapshot.State -ne 'fastboot'){throw '请只连接一台进入 FASTBOOT 的一加 6；双击 Start.cmd 可获得逐步指引。'}
    if($Serial -and $Serial -cne $snapshot.Serial){throw '设备序列号不匹配。'}
    $Serial=$snapshot.Serial
    $preflight=Get-FastbootPreflight -BundleRoot $PSScriptRoot -Serial $Serial
    if($Action -eq 'Inspect'){
        Write-Host "设备 $Serial，已解锁：$($preflight.Unlocked)。sdm845 不能区分 6/6T，刷写前必须核对 A6000/A6003。"
        return
    }
    if($ConfirmedModel -notin @('A6000','A6003')){throw '必须确认真实型号 A6000 或 A6003；一加 6T 不支持。'}
    if(!$preflight.Unlocked){throw 'Bootloader 尚未解锁。双击 Start.cmd 可按提示完成手机上的解锁操作。'}
    function Write-Phone([string[]]$Arguments,[int]$TimeoutSeconds=180){
        $result=Invoke-PinnedFastboot -BundleRoot $PSScriptRoot -Serial $Serial -Arguments $Arguments -TimeoutSeconds $TimeoutSeconds
        Write-Host $result.Text
    }
    if($Action -eq 'Reboot'){Write-Phone @('reboot'); return}
    $repair=$ApplyBootRepair -or $Action -eq 'RepairBoot'
    $null=Get-FastbootPreflight -BundleRoot $PSScriptRoot -Serial $Serial -CheckPartitions -ApplyBootRepair:$repair -PartitionEvidence $PartitionEvidence
    if($Action -eq 'RepairBoot'){
        if((Read-Host '将写入空 dtbo_a、写入 vbmeta_a、激活 A 槽；不清空 userdata；输入 REPAIR A 确认') -cne 'REPAIR A'){throw '已取消。'}
    } else {
        if(!$EraseConfirmation){$EraseConfirmation=Read-Host "将清空 $Serial ($ConfirmedModel) 的全部资料。输入 ERASE $Serial 确认"}
        if($EraseConfirmation -cne "ERASE $Serial"){throw '已取消，尚未修改分区。'}
        $segments=Get-Content (Join-Path $PSScriptRoot 'images/rootfs-segments.json') -Raw | ConvertFrom-Json
        Write-Host '[刷写] 正在写入 Ubuntu 启动镜像……'
        Write-Phone @('flash','boot_a',(Join-Path $PSScriptRoot 'images/boot.img'))
        Write-Host '[刷写] 正在清空用户数据；本次安装仅清空一次……'
        Write-Phone @('erase','userdata')
        $index=0
        foreach($segment in $segments.segments){
            $index++
            Write-Host "[刷写 $index/$($segments.segments.Count)] 正在传输系统，请保持数据线连接……"
            Write-Phone @('flash','userdata',(Join-Path $PSScriptRoot "images/$($segment.file)")) 900
        }
    }
    if($repair){
        Write-Host '[兼容修复] 正在处理 A 槽 DTBO / AVB……'
        Invoke-ABootCompatibilityRepair -BundleRoot $PSScriptRoot -Serial $Serial -PartitionEvidence $PartitionEvidence
    }
    Write-Phone @('--set-active=a')
    Write-Host '刷写完成。维护命令不会自行重启；安装向导会自动继续。'
} finally { Stop-Transcript | Out-Null }
