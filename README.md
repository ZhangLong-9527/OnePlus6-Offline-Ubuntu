# 一加 6 Ubuntu / GNOME 离线安装向导

**[从 GitHub Releases 下载完整离线包](https://github.com/ZhangLong-9527/OnePlus6-Offline-Ubuntu/releases/latest)**

将同一版本的全部 `.7z.001`、`.7z.002` 等分卷保存到同一个文件夹，保留原文件名。用 [7-Zip](https://www.7-zip.org/) 打开 `.001` 分卷，一次解压整个项目。可使用发布页的 `SHA256SUMS.txt` 校验下载的分卷。GitHub 自动提供的 Source code 压缩包缺少系统镜像和运行工具。

**直接双击 `Start.cmd`，按窗口中的中文提示操作。** 不需要手工敲刷机命令。向导会检查文件、检测手机的 USB 调试/FASTBOOT 状态、引导授权和解锁，确认清空后自动刷写、处理启动兼容问题并重启。

适用 Windows 10/11 x64，手机必须是 **OnePlus 6 A6000/A6003（enchilada）**。不能用于 6T。**刷机前，手机系统必须处于 Android 10。** 镜像已经预装 GNOME、所需软件及修复；安装期间不需要另行下载、联网运行 apt、安装 Python 或 WSL。

English installation guide: [docs/TUTORIAL.md](docs/TUTORIAL.md)。

默认软件现已包含 **ChatGPT、Clash Verge、Google Chrome、Wowtype 和 Vim**，直接预装在镜像中；刷机后从应用菜单或终端使用。版本、已有修复和后续添加软件的方法见 [默认软件说明](docs/APPS.md)。

## 先准备

1. **确认系统为 Android 10。** 打开手机“设置 → 关于手机”，核对 Android 版本为 10。当前若是 Android 9、Android 11 或其他版本，先把系统恢复到 Android 10，再开始本向导。本包不提供系统降级或升级步骤。
2. **备份手机所有资料。** 解锁和刷机都会清空应用、照片与内部存储。
3. 建议电量高于 60%，使用可传数据的 USB 线直连电脑，暂时不接扩展坞。
4. 完整复制整个文件夹，包括 tools、drivers、images、scripts；不要只复制 Git 克隆或只拿 Start.cmd。镜像、驱动和运行工具随离线包发布。

## 双击后的操作过程

### 第一步：检查离线文件

双击 Start.cmd，窗口先显示“[1/5] 正在检查离线文件完整性”。等待大小、SHA-256 和分段结构检查完成。文件不完整或损坏会停止，不会开始刷机。

### 第二步：检测手机 USB 状态

手机通过数据线连接后，窗口会显示实际检测结果：

| 窗口提示 | 在手机/电脑上怎么操作 |
|---|---|
| 尚未检测到手机 | 在 Android“关于手机”连续点击版本号 7 次，进入开发者选项开启 USB 调试；解锁屏幕、重新插线，再回车检测。 |
| USB 调试尚未授权 | 手机上点“允许 USB 调试”，勾选“始终允许这台计算机”，然后回车。没有弹窗时关闭再打开 USB 调试或重新插线。 |
| USB 调试显示离线 | 解锁手机、重新插线；必要时在手机撤销 USB 调试授权后重新允许，回车检测。 |
| USB 调试已开启并授权 | 向导读取并核对 Android 型号/代号。保存手机上未完成的操作，回车，自动进入 FASTBOOT。 |
| 已检测到 FASTBOOT | 直接继续。若没能从 Android 读取型号，按提示手工输入 A6000 或 A6003；先核对机身/原系统型号。 |
| 手机屏幕已显示 FASTBOOT，但电脑没检测到 | 输入 D，用包内驱动安装；Windows 弹出管理员授权时确认，完成后拔插数据线并回车。安装日志在 logs。仍不识别时看 [驱动说明](docs/DRIVERS.md)。 |
| Recovery / sideload | 按提示选择 F 尝试转入 FASTBOOT，或在手机菜单选择 Reboot to bootloader，再回车检测。 |

任何提示处输入 Q 可退出。多台设备、型号不符或模式切换时序列号变化会停止，不能自动换到另一台手机。无线 ADB 不用于本向导，需关闭无线调试并使用 USB。CrashDump/9008 需要先恢复到 Android/FASTBOOT，向导不会向 9008 写入。

无法使用 Android USB 调试时，也可以关机后按住音量上 + 电源进入 FASTBOOT，再按向导安装电脑驱动并继续。正常运行的 Ubuntu 不提供 Android ADB 调试，重新刷写前同样先进入 FASTBOOT。

### 第三步：需要时引导解锁

已经解锁的手机直接进入检查。未解锁时，向导会明确提示：

1. 在 Android 开发者选项开启 **OEM 解锁**。如果尚未开启，按 R 返回 Android，完成设置和 USB 授权。
2. 按 U 开始解锁，按提示输入 `UNLOCK 手机序列号`，表示已备份并允许清空。
3. **看手机屏幕**，用音量键选解锁/Yes，再按电源键确认。电脑无法代替这个物理确认。
4. 如手机恢复出厂进入 Android，完成初始设置、重新开启 USB 调试并允许电脑；也可回到 FASTBOOT。电脑窗口回车重新检查。

向导会重新读取解锁状态，不会仅凭点击 U 就假设已解锁。OEM 解锁被系统限制或命令失败时，会停下提示，不继续刷写。

**如果曾在这里遇到“boot_a 分区大小异常”**：部分原厂 FASTBOOT 不支持分区容量查询，并不代表分区已损坏。新版会先从 Android 只读取得容量；直接在 FASTBOOT 启动时，按向导提示选择 **R 返回 Android 读取**，允许 USB 调试后继续。真实容量不符仍会停止。完整说明见 [分区检查与处理](docs/PARTITION-CHECK.md)。

### 第四步：确认后自动刷机

通过机型、解锁、分区容量检查后，会显示手机型号、序列号和写入范围。输入 `ERASE 手机序列号` 进行最终清空确认，随后无需再输入刷机命令：

1. 写入 Ubuntu 的 boot_a。
2. 清空 userdata 一次，依序传输全部系统分段，窗口显示分段进度。
3. 写入完整空 dtbo_a、写入 vbmeta_a，纳入此前原机启动所需的兼容处理。
4. 激活 A 槽，自动重启手机。

此标准向导会处理 DTBO/AVB；这一行为在最终清空确认前明确告知。底层维护命令仍保留不加兼容修复的选择。向导不修改 persist、modem 或 B 槽，不重锁 bootloader。任何命令失败或手机掉线会停止，不自动从头再次清空。

### 第五步：确认真正进入 Ubuntu

首次启动会扩展文件系统、生成每台设备独立的 SSH 密钥，可能需要几分钟。看到 GNOME 登录界面后，选择 **orbital**，初始密码 **123456**；登录后在终端用 `passwd` 修改密码。

电脑会继续提示选择手机画面：1 已进入登录/桌面；2 仍在 FASTBOOT；3 CrashDump/异常；4 再检测连接；Q 稍后测试。**只有用户选择 1，才显示向导完成。** 写入成功和重启命令成功不代表系统已经启动成功。

如果仍在 FASTBOOT，向导会核对原手机，允许仅激活 A 槽并重启，不重刷 userdata。若仍失败或出现 CrashDump，请退出并保留 logs 和手机画面。Ubuntu 正常启动后没有 ADB 设备属于预期，不应据此重复刷机。

## 全部分卷成功，但兼容修复超时

不要重新执行完整安装。确认日志中所有系统分卷均已写入 OKAY 后：

1. 手机保持 FASTBOOT，拔插一次 USB 线，使电脑恢复通信；能列出序列号不代表 getvar 可正常响应。
2. 双击 `Repair-Startup.cmd`，核对输入 A6000 或 A6003，再输入 `REPAIR A` 确认。
3. 此入口只写入完整 8 MiB 空 DTBO、禁用验证的 vbmeta_a 并激活 A 槽，不修改 boot_a、userdata 或 B 槽。
4. 修复成功后在手机 FASTBOOT 菜单选择 START，或运行下方 Reboot 维护命令；看到 Ubuntu 登录/桌面才算启动通过。

新安装默认也使用完整空 DTBO 覆盖，不再调用部分固件可能卡住的 `erase dtbo_a`。容量必须核实为 8 MiB，否则停止。任何写入失败/超时均不自动重试或回退擦除，日志保留实际命令、耗时和超时前输出；操作结果未知时先恢复连接再判断。

## 安装后的使用

屏幕键盘、两倍缩放、触摸解除 inhibited、X11 登录权限、蓝牙启动时序、RTC 后恢复时钟、USB RNDIS 描述符修复均已预装。GNOME 不自动登录，AC/电池自动挂起关闭。

文件管理器侧栏默认隐藏手机内部的 Android 系统分区，不再列出 system、vendor、dsp、persist 等多个“盘”。规则只作用于内置 UFS 控制器，根目录与主目录照常使用；外接 U 盘不匹配此规则。串口工具 picocom、Python serial 和 orbital 的 dialout 权限也已预装。

默认 USB 为电脑网卡模式。Windows 正常识别后，可用电脑 SSH 连接 `orbital@172.16.42.1`；或在 GNOME 连接 Wi-Fi 后使用手机的 Wi-Fi 地址。新镜像初始密码与原手机后来更改的密码无关。

蓝牙从 GNOME 设置配对。每台安装生成自己的固定测试身份，没有复制原手机的 Wi-Fi 凭据、蓝牙地址或配对数据库。USB host 模块附带但默认关闭；2026-11-21 已实机验证独立供电的 WCH-Link 枚举、串口接收及重启自动恢复，绿联扩展坞键鼠仍未识别，手机对外供电仍未通过验收；见 [驱动说明](docs/DRIVERS.md)。相机、完整通话等没有完成适配验收。曹操 EEG 为独立迁移包，不默认安装。

## 维护人员的独立命令

普通用户双击即可。需要单独校验或排查时，在本目录打开终端：

```powershell
.\Start.cmd -Action Verify
.\Start.cmd -Action Inspect
# 仅刷写，不自动修复/重启；仍需确认清空
.\Start.cmd -Action Flash -ConfirmedModel A6003
# 同时纳入 DTBO/AVB 修复
.\Start.cmd -Action Flash -ConfirmedModel A6003 -ApplyBootRepair
# 已刷 A 槽后单独修复，不清空 userdata
.\Start.cmd -Action RepairBoot -ConfirmedModel A6003
.\Start.cmd -Action Reboot -ConfirmedModel A6003
```

详细实际操作、版本/摘要、模拟测试与验证边界见 [制作日志](build/BUILD-LOG.md)、[验证说明](build/VALIDATION.md)、bundle-manifest.json。仅构建维护工具可能联网，不属于离线安装步骤。最新重新封装的镜像尚未再次刷写，实机安装相同规则及 host 模块的结果与镜像检查分别记录。

# 鸣谢

本项目在一加 6（OnePlus 6 / enchilada）上部署原生 Ubuntu、GNOME 桌面及曹操 EEG 软件，离不开以下作者和开源社区的贡献。

## 主要鸣谢

特别感谢 **[Alan-mx](https://github.com/Alan-mx)** 开源的 **[oneplus6-ubuntu-image](https://github.com/Alan-mx/oneplus6-ubuntu-image)** 项目。

本项目实际使用了该项目发布的 **[v1 版本](https://github.com/Alan-mx/oneplus6-ubuntu-image/releases/tag/v1)** 中的 `oneplus6-v1-segmented-flash.zip` 镜像与刷机包，为一加 6 原生 Ubuntu 的安装和运行提供了基础。在此基础上，我们完成了 GNOME 桌面配置、蓝牙初始化修复，以及曹操 EEG 软件的运行环境、全屏启动和开机自启动配置。

同时感谢 Alan-mx 的 **[Orbital](https://github.com/Alan-mx/Orbital)** 项目，其作为上述镜像的组成部分提供了初始仪表盘环境。

## 上游项目与社区

- **[sdm845-mainline](https://gitlab.com/sdm845-mainline/linux)**：提供骁龙 845 平台的 Linux 内核与设备适配基础，本次镜像使用了该项目的内核。
- **[postmarketOS / pmaports](https://gitlab.postmarketos.org/postmarketOS/pmaports)**：为移动设备 Linux 生态提供设备适配与构建资源，本次镜像构建清单包含该项目。
- **[linux-msm](https://github.com/linux-msm)**：提供镜像所使用的 `qrtr`、`tqftpserv`、`pd-mapper` 和 `rmtfs` 等高通平台组件。
- **[Linux](https://kernel.org/)、[Ubuntu](https://ubuntu.com/) 与 [GNOME](https://www.gnome.org/)**：提供操作系统、桌面环境及相关开源基础设施。

感谢上述作者、维护者及社区贡献者的持续投入。各上游项目的著作权与许可证归属保持不变。

## 来源记录

中文安装过程见本页教程，英文说明见 [安装教程](docs/TUTORIAL.md)。具体上游版本和提交见 [镜像构建清单](ubuntu-native/oneplus6-v1-build-manifest.json)。
