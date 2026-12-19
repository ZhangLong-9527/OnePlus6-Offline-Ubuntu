$ErrorActionPreference='Stop'
Write-Host '仅适用于系统分卷已全部写完、卡在兼容修复的一加 6。'
Write-Host '不清空或重新刷写 userdata。手机必须处于 FASTBOOT；若无法读取请先拔插 USB。'
$model=Read-Host '请核对型号，输入 A6000 或 A6003；其他输入退出'
if($model -cnotin @('A6000','A6003')){throw '没有确认支持的真实型号，已退出。'}
& (Join-Path $PSScriptRoot 'Install.ps1') -Action RepairBoot -ConfirmedModel $model
Write-Host '启动修复完成。请在手机 FASTBOOT 菜单选择 START，进入 Ubuntu 后再确认。'
