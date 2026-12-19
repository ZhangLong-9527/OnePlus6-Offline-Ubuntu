[CmdletBinding()]
param([string]$Serial='')
$ErrorActionPreference='Stop'

function Read-WizardAnswer([string]$Prompt){
    if([Console]::IsInputRedirected){
        Write-Host ($Prompt+': ') -NoNewline
        $answer=[Console]::ReadLine()
        if($null -ne $answer){Write-Host $answer}
    } else {$answer=Read-Host $Prompt}
    if($null -eq $answer){throw [OperationCanceledException]::new('输入结束，已安全退出。')}
    $answer=$answer.Trim()
    if($answer -ieq 'Q'){throw [OperationCanceledException]::new('已退出安装向导。')}
    return $answer
}

function Show-ConnectionHelp {
    Write-Host ''
    Write-Host '请用可传数据的 USB 线直连电脑，暂时不要使用扩展坞。'
    Write-Host 'Android 开机：设置 → 关于手机，连续点击版本号 7 次；开发者选项中开启 USB 调试。'
    Write-Host '解锁屏幕后，若弹出“允许 USB 调试”，勾选“始终允许这台计算机”并点允许。'
    Write-Host '如果准备解锁新手机，也请在开发者选项开启 OEM 解锁。'
    Write-Host '如果手机已经显示 FASTBOOT，可能只是电脑缺少刷机驱动，可按 D 安装本包驱动。'
    Write-Host '也可关机后按住音量上 + 电源进入 FASTBOOT，再按提示检查电脑驱动。'
    Write-Host '如果显示 CrashDump 或 Qualcomm 9008，请先退出该状态回到正常 Android/FASTBOOT；向导不会向 9008 写入。'
    Write-Host '换线/换电脑端口，或把手机端 USB-C 插头翻转后，可以回车重新检测。'
}

function Install-WizardDriver([string]$BundleRoot){
    Write-Host '接下来只安装本包 Windows USB 驱动。电脑可能弹出管理员授权，请确认。'
    $exe=Join-Path $BundleRoot 'tools/powershell/pwsh.exe'
    $script=Join-Path $BundleRoot 'Install-Driver.ps1'
    try {
        $process=Start-Process -FilePath $exe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$script+'"'))
        while(!$process.WaitForExit(1000)){}
        if($process.ExitCode -eq 3010){Write-Host '驱动已安装，但 Windows 要求重启电脑。请退出向导，重启后再次双击 Start.cmd。' -ForegroundColor Yellow}
        elseif($process.ExitCode -ne 0){Write-Host '驱动安装未成功，请查看 logs 中 Driver 日志和 docs/DRIVERS.md。' -ForegroundColor Yellow}
        else {Write-Host '驱动安装步骤已结束。请拔插手机，再回车重新检测；如提示需要重启电脑，请先重启。'}
    } catch {Write-Host "驱动安装未启动或授权已取消：$($_.Exception.Message)" -ForegroundColor Yellow}
}

function Wait-WizardFastboot([string]$BundleRoot,[string]$TargetSerial){
    Write-Host '正在等待手机进入 FASTBOOT，请保持数据线连接……'
    $deadline=[DateTime]::UtcNow.AddSeconds(90)
    while([DateTime]::UtcNow -lt $deadline){
        $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
        if($state.Serial -and $state.Serial -cne $TargetSerial){throw '切换模式后出现了不同序列号的设备，已停止，不能自动换机。'}
        if($state.State -eq 'fastboot'){return}
        Start-Sleep -Seconds 2
    }
    Write-Host '暂时未识别到 FASTBOOT。如果手机屏幕已显示 FASTBOOT，请安装驱动。'
    Show-ConnectionHelp
    $choice=Read-WizardAnswer '回车继续检测；D 安装驱动；Q 退出'
    if($choice -ieq 'D'){Install-WizardDriver $BundleRoot}
}

function Show-WizardPartitionHelp([string]$BundleRoot,[string]$TargetSerial,[object]$Failure){
    $kind=$Failure.Data['PartitionFailureKind']
    Write-Host ''
    Write-Host "分区检查暂未通过：$($Failure.Message)" -ForegroundColor Yellow
    Write-Host '本次尚未写入镜像或清空 userdata。原始查询输出已记录在 logs；此前若执行了解锁，解锁本身可能已经清空资料。'
    if($kind -eq 'Unsupported'){
        Write-Host '部分一加原厂 FASTBOOT 不能查询 boot_a/dtbo_a/vbmeta_a，旧版向导会误报“大小异常”。'
        Write-Host '解决方法：返回可正常启动的 Android，解锁屏幕并允许 USB 调试；向导读取真实分区容量后，自动返回 FASTBOOT 继续检查。'
        Write-Host '不会下载 Recovery、修改分区表或跳过容量校验。如果 Android 无法启动或无法授权，请退出保留日志，先恢复可读取分区信息的系统。'
        $choice=Read-WizardAnswer 'R 正常重启回 Android 读取容量；回车仅重新查询；D 安装驱动；Q 退出'
        if($choice -ieq 'R'){
            $null=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $TargetSerial -Arguments @('reboot')
            Write-Host '已正常重启回 Android。请等待开机、解锁屏幕并允许 USB 调试，再回车检测。'
            $null=Read-WizardAnswer 'Android 准备好后回车继续；Q 退出'
        } elseif($choice -ieq 'D'){Install-WizardDriver $BundleRoot}
    } elseif($kind -eq 'SizeMismatch' -or $kind -eq 'Invalid'){
        Write-Host '这次是明确的容量不符或读数无效，不能按“不支持查询”放行。请核对 A6000/A6003 机型、完整离线文件和手机分区布局；不要改分区表或反复清空。'
        $null=Read-WizardAnswer '核对后回车重新检查；Q 退出保留日志'
    } else {
        Write-Host '暂时无法读取可靠容量。请换数据线/电脑 USB 口、翻转手机插头并确认手机仍在 FASTBOOT。'
        $choice=Read-WizardAnswer '回车重新检查；D 安装驱动；Q 退出'
        if($choice -ieq 'D'){Install-WizardDriver $BundleRoot}
    }
}

function Confirm-WizardBoot([string]$BundleRoot,[string]$TargetSerial,[string]$Model){
    Write-Host ''
    Write-Host '[5/5] 镜像刷写和重启命令已完成，正在等待首次启动。' -ForegroundColor Green
    Write-Host '手机会扩展文件系统和生成密钥，首次启动可能需要几分钟，请保持供电。'
    Write-Host '看到 GNOME 登录界面后，选择 orbital，初始密码 123456，登录后请修改密码。'
    while($true){
        Write-Host ''
        $choice=Read-WizardAnswer '请看手机：1 已进入登录界面/桌面；2 仍在 FASTBOOT；3 CrashDump/异常；4 再检测连接；Q 稍后自行测试'
        switch($choice){
            '1' {
                Write-Host '安装向导完成：你已确认看到 Ubuntu 登录界面或桌面。' -ForegroundColor Green
                Write-Host '后续在 GNOME 设置中连接 Wi-Fi、蓝牙键盘；默认 USB 网卡模式可用于连接电脑。'
                return
            }
            '2' {
                $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
                if($state.State -ne 'fastboot' -or $state.Serial -cne $TargetSerial){
                    Write-Host '电脑没有检测到原手机的 FASTBOOT。请检查驱动、数据线和插头方向；本次不会再清空数据。'
                    $next=Read-WizardAnswer 'D 安装驱动；回车返回；Q 退出'
                    if($next -ieq 'D'){Install-WizardDriver $BundleRoot}
                    continue
                }
                Write-Host '已确认手机回到 FASTBOOT。标准流程已经处理 A 槽 DTBO/AVB，不要重复清空 userdata。'
                $next=Read-WizardAnswer 'R 仅重新激活 A 槽并重启一次；回车返回；Q 退出保留日志'
                if($next -ieq 'R'){
                    $null=Get-FastbootPreflight -BundleRoot $BundleRoot -Serial $TargetSerial
                    $null=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $TargetSerial -Arguments @('--set-active=a')
                    $null=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $TargetSerial -Arguments @('reboot')
                    Write-Host '已重新发送启动命令。若再次返回 FASTBOOT，请退出并保留日志。'
                }
            }
            '3' {throw '手机启动异常。请断开扩展坞，保留 logs 和手机画面，停止重复刷写；向导不把刷写成功当作启动成功。'}
            '4' {
                $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
                if($state.Serial -and $state.Serial -cne $TargetSerial){throw '检测到不同手机，停止后续操作。'}
                if($state.State -eq 'fastboot'){Write-Host '检测到原手机仍在 FASTBOOT，请选择 2。'}
                elseif($state.State -ne 'missing'){Write-Host "当前为 $($state.State)，尚不能证明 Ubuntu 已启动，请核对手机画面。"}
                else {Write-Host '当前没有 ADB/FASTBOOT。Ubuntu 正常启动后本来就不会显示为 Android USB 调试设备，请看手机画面确认。'}
            }
            default {Write-Host '请输入 1、2、3、4 或 Q。'}
        }
    }
}

function Invoke-InstallWizard([string]$BundleRoot,[string]$ExpectedSerial){
    Write-Host '一加 6 → Ubuntu / GNOME 离线安装向导' -ForegroundColor Cyan
    Write-Host '适用 A6000 / A6003（OnePlus 6 / enchilada），不能用于 6T。任何提示输入 Q 可退出。'
    Write-Host '[1/5] 正在检查离线文件完整性，请稍候……'
    & (Join-Path $BundleRoot 'Verify.ps1')
    . (Join-Path $BundleRoot 'scripts/windows/Phone-Tools.ps1')
    Write-Host '[2/5] 正在检测手机的 USB 调试和刷机模式……'
    $target=$ExpectedSerial
    $model=''
    # Evidence stays in this invocation's memory and is bound to the verified phone.
    $partitionEvidence=$null
    while($true){
        $state=Get-PhoneSnapshot -BundleRoot $BundleRoot
        if($state.Serial -match ':|_adb-tls'){
            Write-Host '检测到网络/无线 ADB。本向导需要 USB 数据线，请关闭无线调试后直连电脑。'
            $null=Read-WizardAnswer '接好 USB 后回车重新检测；Q 退出'
            continue
        }
        if($state.Serial){
            if($target -and $target -cne $state.Serial){throw '检测到的序列号与原目标不同，已停止；不会自动切换到另一台手机。'}
            $target=$state.Serial
        }
        switch($state.State){
            'missing' {
                Write-Host '尚未检测到手机的 USB 调试或 FASTBOOT。' -ForegroundColor Yellow
                if($state.AdbError){Write-Host "USB 调试工具提示：$($state.AdbError)"}
                if($state.FastbootError){Write-Host "刷机工具提示：$($state.FastbootError)"}
                Show-ConnectionHelp
                $choice=Read-WizardAnswer '完成手机操作后回车重新检测；D 安装驱动；Q 退出'
                if($choice -ieq 'D'){Install-WizardDriver $BundleRoot}
                continue
            }
            'unauthorized' {
                Write-Host '已检测到 USB 调试，但手机尚未授权这台电脑。' -ForegroundColor Yellow
                Write-Host '请解锁手机，允许 USB 调试并勾选“始终允许这台计算机”。没有弹窗时关闭再开启 USB 调试，或拔插数据线。'
                $null=Read-WizardAnswer '手机点允许后回车重新检测；Q 退出'
                continue
            }
            'offline' {
                Write-Host '手机 USB 调试显示离线，暂时不能操作。请解锁屏幕，重新插拔数据线；必要时在手机撤销调试授权后重新允许。'
                $null=Read-WizardAnswer '完成后回车重新检测；Q 退出'
                continue
            }
            'device' {
                $identity=Get-AndroidIdentity -BundleRoot $BundleRoot -Serial $target
                $model=$identity.Variant
                Write-Host "USB 调试已开启并授权：$($identity.Model)，$($identity.Device)，序列号 $target。" -ForegroundColor Green
                $partitionEvidence=Get-AndroidPartitionEvidence -BundleRoot $BundleRoot -Serial $target
                Write-Host '下一步会自动重启手机到 FASTBOOT；请先保存 Android 上未完成的操作。'
                $null=Read-WizardAnswer '回车继续进入刷机模式；Q 退出'
                $latest=Get-PhoneSnapshot -BundleRoot $BundleRoot
                if($latest.State -ne 'device' -or $latest.Serial -cne $target){throw '手机状态已经变化，已停止重启操作。'}
                $null=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('-s',$target,'reboot','bootloader')
                Wait-WizardFastboot $BundleRoot $target
                continue
            }
            'fastboot' {
                Write-Host "已检测到 FASTBOOT：$target。" -ForegroundColor Green
            }
            default {
                Write-Host "当前手机处于 $($state.State)，不是正常 Android USB 调试状态。"
                Write-Host '可以选择 F 尝试进入 FASTBOOT；若不支持，请在手机菜单中选择 Reboot to bootloader。'
                $choice=Read-WizardAnswer 'F 进入 FASTBOOT；回车重新检测；Q 退出'
                if($choice -ieq 'F'){
                    $null=Invoke-PhoneTool -BundleRoot $BundleRoot -Tool adb -Arguments @('-s',$target,'reboot','bootloader')
                    Wait-WizardFastboot $BundleRoot $target
                }
                continue
            }
        }
        if($state.State -ne 'fastboot'){continue}
        if(!$model){
            Write-Host 'FASTBOOT 的 sdm845 平台名无法区分一加 6 和 6T。请在机身/原 Android 设置中核对真实型号。'
            $model=(Read-WizardAnswer '确认是一加 6 后输入 A6000 或 A6003；其他型号请 Q 退出').ToUpperInvariant()
            if($model -notin @('A6000','A6003')){throw '没有确认支持的真实型号，已停止。'}
        }
        $preflight=Get-FastbootPreflight -BundleRoot $BundleRoot -Serial $target
        if(!$preflight.Unlocked){
            Write-Host '[3/5] 手机 Bootloader 尚未解锁，不能安装 Ubuntu。' -ForegroundColor Yellow
            Write-Host '解锁会清空全部手机资料。需先在 Android 开发者选项中开启 OEM 解锁。'
            $choice=Read-WizardAnswer 'U 开始解锁；R 返回 Android 开启 OEM 解锁；Q 退出'
            if($choice -ieq 'R'){
                $null=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $target -Arguments @('reboot')
                Show-ConnectionHelp
                $null=Read-WizardAnswer '在手机完成设置并允许 USB 调试后回车；Q 退出'
                continue
            }
            if($choice -ine 'U'){continue}
            if((Read-WizardAnswer "确认已备份且允许解锁清空资料，输入 UNLOCK $target") -cne "UNLOCK $target"){throw [OperationCanceledException]::new('解锁确认不匹配，已取消。')}
            Write-Host '请看手机屏幕，用音量键选择解锁/Yes，再按电源键确认。此步骤必须由你在手机上完成。'
            try {
                $result=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $target -Arguments @('oem','unlock') -TimeoutSeconds 180
                Write-Host $result.Text
            } catch {
                Write-Host '解锁命令未完成。请确认 OEM 解锁已经开启，并查看手机提示；没有进行系统刷写。' -ForegroundColor Yellow
                throw
            }
            Write-Host '若手机恢复出厂并进入 Android，请完成初始设置，重新开启 USB 调试、允许这台电脑；或回到 FASTBOOT。'
            $null=Read-WizardAnswer '完成手机上的解锁操作后回车重新检查；Q 退出'
            continue
        }
        Write-Host '[3/5] 解锁已确认，正在检查分区和可用容量……'
        try {
            $null=Get-FastbootPreflight -BundleRoot $BundleRoot -Serial $target -CheckPartitions -ApplyBootRepair -PartitionEvidence $partitionEvidence
        } catch {
            if(!$_.Exception.Data['PartitionFailureKind']){throw}
            Show-WizardPartitionHelp $BundleRoot $target $_.Exception
            continue
        }
        Write-Host ''
        Write-Host "即将安装：一加 6 $model，设备 $target → Ubuntu / GNOME。" -ForegroundColor Yellow
        Write-Host '会清空全部照片、应用和内部存储，写入 boot_a 和 userdata；并写入完整空 dtbo_a、写入 vbmeta_a，处理 A 槽启动兼容问题。'
        Write-Host '之后会自动激活 A 槽并重启。请保持稳定连接，不要拔线。'
        $confirmation=Read-WizardAnswer "确认已备份并允许安装，输入 ERASE $target；Q 退出"
        if($confirmation -cne "ERASE $target"){throw [OperationCanceledException]::new('清空确认不匹配，已取消；未开始系统刷写。')}
        Write-Host '[4/5] 开始自动刷写，后续无需手工输入命令……'
        & (Join-Path $BundleRoot 'Install.ps1') -Action Flash -Serial $target -ConfirmedModel $model -EraseConfirmation $confirmation -ApplyBootRepair -PartitionEvidence $partitionEvidence
        $script:WizardFlashed=$true
        Write-Host '所有镜像写入成功，正在重启到 Ubuntu……'
        $null=Invoke-PinnedFastboot -BundleRoot $BundleRoot -Serial $target -Arguments @('reboot') -TimeoutSeconds 60
        Confirm-WizardBoot $BundleRoot $target $model
        return
    }
}

# Dot-sourcing exposes functions for maintenance/tests without starting the UI.
if($MyInvocation.InvocationName -eq '.'){return}
$script:WizardFlashed=$false
$logDir=Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
Start-Transcript -Path (Join-Path $logDir ((Get-Date -Format 'yyyyMMdd-HHmmss-fff')+'-Wizard.log')) | Out-Null
try {
    Invoke-InstallWizard -BundleRoot $PSScriptRoot -ExpectedSerial $Serial
} catch [OperationCanceledException] {
    Write-Host $_.Exception.Message -ForegroundColor Yellow
    if($script:WizardFlashed){Write-Host '镜像已刷入，手机启动画面尚未确认；请稍后在手机上检查。'}
} catch {
    Write-Host ''
    Write-Host "安装已停止：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host '没有自动重试或再次清空数据。请保留 logs 目录；修复连接或核对手机画面后再决定下一步。'
    Write-Host '若全部系统分卷均已写入 OKAY，仅在兼容修复阶段失败：恢复 FASTBOOT 连接后运行 Repair-Startup.cmd，仅修复启动，不重新清空数据。'
    throw
} finally {Stop-Transcript | Out-Null}
