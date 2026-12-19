# 离线安装包制作记录

## 2026-11-20：准备与预装

目标：制作一个可复制到离线 Windows x64 电脑的完整文件夹，为另一台 OnePlus 6（enchilada，A6000/A6003）安装原生 Ubuntu 和 GNOME。当前阶段只制作文件，不向已连接设备刷写。

1. 核对已有发布清单，保留已经启动成功的原始 Ubuntu boot。没有使用工作目录根部的 Android boot.img，也没有使用曾出现 crashdump 的实验 host boot。
2. 复制 Android platform-tools r36.0.2、完整便携 PowerShell 运行时和本机已用的 fastboot 驱动；驱动通过 `pnputil /export-driver oem96.inf` 导出，未修改签名文件。
3. 在 WSL Ubuntu 安装构建工具 qemu-user、qemu-user-binfmt、android-sdk-libsparse-utils。将原发布的十个 sparse 分段合成为 WSL 临时目录中的 ext4 raw，执行文件系统检查，扩展到 12 GiB 供安装使用。构建临时 raw 不属于交付包。
4. 通过 ARM64 chroot 预装 GNOME、终端、中文字体、蓝牙和诊断工具。安装前模拟依赖，拒绝删除包或替换已适配的内核/引导栈。最终包必须包含预装结果；不能把需要用户联网运行 apt 的安装脚本当作离线交付。
5. 添加默认只校验的 Windows 入口、逐文件 SHA-256 校验、单设备检查、型号人工核对、解锁状态检查和清空数据确认。另设可选的 DTBO/AVB 启动修复，不默认擦除其他分区。

构建尚在进行，最终清单生成前脚本拒绝刷写。原手机目前不方便连接，不继续请求接线；USB host 模块优先从已有源码和锁定的内核构建。尚未声称新包完成真实新机刷写验证。

## 2026-11-20：桌面及修复离线固化

ARM64 chroot 预装结束，dpkg --audit 无报告，完整版本表为 packages.tsv，安装计划为 apt-plan.txt。配置阶段已经成功执行：GNOME 默认图形目标、dconf 屏幕键盘/缩放/禁用自动挂起、GDM 触摸解除 inhibited、X11 临时目录权限、USB RNDIS 描述符、蓝牙 PTY/MGMT 等待 helper、RTC 后恢复时钟及 Chrony。保留原发布首次启动扩容、SSH 主机密钥生成服务。

移除制镜临时策略、旧 SSH 密钥、machine-id、网络凭据、蓝牙身份和配对数据库；首启由新设备生成。未复制原手机私密数据。新增安装教程及驱动说明，记录已验证范围和失败恢复路线。Windows 驱动 catalog 本机验证为 Valid。刷写前新增 userdata 容量检查、sparse 结构校验、每次执行的 transcript。下一阶段准备匹配 USB host 模块、分段镜像和模拟刷写回归。

## 2026-11-20：USB host 离线模块与刷写回归

从原始 boot 的 gzip 内核中提取 IKCONFIG，锁定 85f1df2a4ec71d7a91dd95a7a49f889d1595ffa8，安装 Ubuntu clang/LLVM/lld 21.1.8，取得该提交的外部模块构建所需头文件与源文件。完整源码 archive 下载很慢，改为并发取得锁定提交的目录 archive；失败/未完成下载不作为交付文件。

保留 boot 中准确配置，生成等价 auto.conf/autoconf.h；不执行会读取缺失驱动 Kconfig 的 olddefconfig，不改成通用配置。CONFIG_MODVERSIONS 关闭、Rust 未启用。完成 modules_prepare 及模块编译；无 Module.symvers 的警告通过独立解析原内核 PREL32 导出表逐项核对解决，12 个依赖全部存在、命名空间为空。模块 vermagic 与原镜像 cdc_acm 完全一致。构建日志和 module-symbols.json 保存实际证据。该新二进制没有实机加载，默认不启用 host 服务。

ARM64 chroot 的系统配置、服务启用、固件、初始登录认证、身份清理和内核保护检查全部通过，结果见 image-checks.txt。11 项 Windows 模拟刷写回归全部通过，结果见 installer-tests.txt；仅使用独立目录内编译的模拟 fastboot，未调用真实手机。测试同时修正了 PowerShell 对 sparse magic 十六进制常量的有符号解析问题。

文件系统检查后缩小到 680900 个 4096 字节块，首启由原发布扩容服务扩展到新手机 userdata 大小。开始制作 sparse 分段，要求重组后 raw 的 SHA-256 和大小完全一致并再次通过只读 e2fsck。

## 2026-11-20：最终镜像与驱动核对

在最小文件系统基础上增加 512 MiB 首启余量，最终逻辑大小 3325837312 字节，811972 个 4 KiB 块。生成 7 个 Android sparse 分段，重组成 raw 后 SHA-256 为 845e2578dfae0e73b6d0d0d8b31a1b290aae043a367699333fe80e37528961c9，与源 raw 完全一致；只读 e2fsck 通过。最终分段详见 images/rootfs-segments.json。

再次读取本机历史 FASTBOOT PnP 属性，确认实际为 oem96.inf / androidusb / 1.0.10.0。更正文档：这个旧驱动的友好名称是 Android Sooner Single ADB Interface，并非 Android Bootloader Interface。另取得 Google 官方 r13 原版作为可选维护材料，两份 catalog 验证 Valid；其 INF 没有 D00D 自动匹配，不把它描述为已实测自动绑定方案。未改变当前电脑驱动绑定。

模拟器及未完成的整份内核 archive 移到项目 evidence 目录保存，不混入交付包。目录内只保留实际需要的运行时、驱动、镜像、修复、来源清单和制作/验证记录。制作日志完整保留失败原因与验证边界。最终还需逐文件全量校验后提交清单。

## 2026-11-20：交付校验完成

已用包内便携 PowerShell 执行 build/finalize.ps1，再运行 Install.ps1 -Action Verify，734 个文件逐一通过大小和 SHA-256 校验，7 个 sparse 文件头/块/长度结构检查通过，总计约 2.77 GiB。最终校验 transcript 在本地 logs 目录。bundle-manifest.json、SHA256SUMS.txt 和分段清单纳入 Git，镜像/工具/驱动保存在完整本地文件夹。

制作时对 WSL 的软件源临时改用 HTTPS 镜像，完成后已恢复原 ubuntu.sources。构建工具留在 WSL，不属于离线刷写的运行依赖。原手机没有接入，没有刷写、重启或改变其当前配置。交付边界见 VALIDATION.md，后续真实新手机启动验收仍需实际设备；没有将未做的测试写成已通过。

## 2026-11-20：改为双击启动的安装向导（需求与准备）

用户指出默认仅校验不符合预期：双击 Start.cmd 后应检测 USB 调试状态，逐步提示手机/电脑操作，并串起安装。本阶段将默认入口改为中文向导，覆盖 ADB 正常、等待授权、离线、未检测到、FASTBOOT 和 bootloader 未解锁；固定设备身份，遇多设备或错误机型停止。获得清空确认后自动完成刷写、历史 A 槽兼容修复及重启，并引导确认手机实际画面。保留显式 Verify/Inspect/Flash 等维护命令。

当前只制作和测试向导，不对真实手机解锁、刷写或重启。验证必须覆盖实际默认入口、检测和提示分支、完整模拟安装及失败停止，不能仅凭旧版命令行刷写测试认定向导完成。

## 2026-11-20：中文向导实现与模拟验收

Start.cmd 默认启动 Install.ps1 的 Wizard 动作；新增 Wizard.ps1 中文五步流程和 scripts/windows/Phone-Tools.ps1 共享传输。先校验整个包，再检测 ADB/FASTBOOT，区分无设备、待授权、离线、Android、Recovery/刷机模式；Android 自动核对型号/代号并引导转入 FASTBOOT。未解锁时提示开启 OEM 解锁、明确 UNLOCK 序列号确认、由手机实体键完成解锁，再重新检查。驱动安装通过菜单 D 请求 Windows 管理员授权，独立日志，不改系统签名策略。

最终 ERASE 序列号确认前列出全部写入范围。标准向导连续刷 boot_a、仅擦 userdata 一次、全部 rootfs 分段、擦 dtbo_a/写 vbmeta_a、激活 A 并自动重启；每条传输前重新核对单台设备和序列号。维护 Flash 默认不增加兼容修复，提供 ApplyBootRepair 参数。命令有界超时，掉线/失败停止，不自动清空重试。安装结束需用户确认 GNOME 画面；未观察到桌面、CrashDump 或选择稍后测试不报启动成功。

旧维护命令 11 项回归全部通过。新模拟器分别充当 adb.exe / fastboot.exe，真实启动 Start.cmd，无需传参数；26 项流程逐条核对结果文案、退出码和实际变更顺序，全部通过。路径包含中文和空格，验证入口与参数引用。首版测试模拟器曾错误覆盖切换后的模式而导致授权用例超时，已修正模拟器并完整重跑。另 3 项检查覆盖驱动提权启动参数、子进程超时终止和延迟模式切换，均通过；驱动断言同时修正 Windows 路径分隔符比较。测试没有真实解锁/刷写或安装系统驱动。

使用实际打包的 adb/fastboot 做一次只读检测，当前电脑结果为未检测到设备，两个工具无错误；未据此要求原手机重新接入。教程已改为逐屏操作流程，不再要求新用户手工敲命令。下一步清理测试材料、重建全量清单并验证实际默认入口可安全退出。

## 2026-11-20：新版默认入口实测与交付

测试材料已整体移到 evidence/offline-wizard-tests-20261120，不混入交付文件夹。更新后的离线包共 741 个受保护文件，体积仍约 2.77 GiB。实际运行交付目录中的 Start.cmd（无参数），通过全量校验后显示中文向导、调用真实 adb/fastboot 检测，正确报告当前未检测到手机；预先输入的 Q 在第一个交互处退出，进程返回 0。没有解锁、刷写或重启手机，没有安装系统驱动。原始记录在 logs/default-entry-smoke.txt。

默认入口、26 项模拟完整向导、11 项维护命令与 3 项辅助检查均有实际结果，覆盖本次要求的“检测 USB 调试 → 引导对应操作 → 自动安装重启”。实机无新手机刷写条件，所以不宣称新组合镜像已经实机开机；最后的手机画面确认仍由向导明确要求用户完成。更新文档后重新生成摘要并全量校验。

## 2026-11-20：最终范围审查补查 7 卷完整安装

原 26 场景使用一个最小模拟分段验证状态和失败分支；为直接覆盖交付包的 7 卷数量，增加独立 seven-segments 用例，从默认 Start.cmd 的 Android 检测开始，核对全部 001–007 文件名传输顺序、仅一次 userdata 清空、7/7 进度、随后 DTBO/AVB 和重启，结果通过。新增测试参数支持只跑指定场景。修正测试辅助中与参数 Name 同名的临时变量后重跑，最终结果明确为 seven-segments PASS。真实镜像的内容正确性由已有重组 SHA-256 / ext4 检查独立证明。

追加测试结果后交付清单为 742 个文件，总体积仍约 2.77 GiB。测试临时目录移到 evidence/offline-wizard-seven-segments-20261120。生产向导代码不变，最终更新摘要并全量校验后提交。

## 2026-11-21：隐藏内部系统分区与继续 USB host（准备）

用户反馈刷机后侧栏出现很多盘，并提供新手机 IP 192.168.1.67，明确继续解决 USB host 外接设备。用户确认刚用离线系统重新刷过，初始账户可用；新 SSH 身份与旧机不同，确认后按新地址记录，没有覆盖旧地址记录。

只读确认：Ubuntu 内核 7.1.0-rc1-sdm845，128 GB UFS，根 sda17；boot_a 有效区摘要与原始发布一致。GIO 确实列出 dsp、odm、persist、system/vendor 等 Android 系统分区，UFS 控制器 sysfs 为 1d84000.ufshc。USB 当前 peripheral，gadget/network active，host inactive；重建模块摘要与交付文件一致。

计划仅通过 UDisks UI 提示隐藏这个物理 UFS 控制器下的内部盘，不按 sdX/所有 ext4 一刀切，不改 GPT、不删除/卸载分区；加入离线镜像并在现机验证 GIO/HintIgnore。USB host 先以可自动恢复的临时测试验证重建模块及真实外设，未枚举不能算解决，不直接把实验写进 boot。

## 2026-11-21：实机验证及镜像定向更新

现机隐藏规则语法检查通过，触发仅限 UFS 的 change 后，GIO 从 16 个内部 Volume 变为 0；sda2 HintIgnore=true，根 sda17 继续正常使用。实际重启后再次确认规则有效，GDM active。

重建 host 模块在当前新刷系统实机加载成功。外接供电的绿联扩展坞双方向重插均没有被枚举；自动 180 秒恢复 device 成功。用户换上单独供电的原 WCH-Link 板后，再次临时 host 立即识别 1a86:8011、cdc_acm、ttyACM0 与 usbhid。安装 python3-serial 并加入 dialout 后，115200 8N1 收到 468 字节板端日志。取消临时恢复计时器，在此现机启用 host、禁用 gadget/network 开机项，再正常重启；host/GDM active、WCH-Link/ttyACM0 自动出现，普通 orbital 用户再次收到数据。保留原 boot。这只验证 WCH-Link 独立供电场景，不证明扩展坞键鼠或手机 VBUS 已修好。

离线镜像保持默认 gadget/network 启用、host 禁用。通过 update-storage-and-serial.sh 定向加入 UFS 规则、dialout 权限和 python3-serial 3.5-2build1；包由当前手机通过签名软件源取得，SHA-256 81def9a464776c50d88a270c709adb7b136195a62fcca4b962d3355c92c5097f。完整重建的 install-packages/configure-image 同步更新。ARM64 chroot 全部旧检查及新增 picocom、串口权限、Python serial、精确控制器规则、udevadm verify 均通过。更新 packages.tsv；下一步重新封装 sparse 并核对逐字节重组、文件系统与交付清单。

## 2026-11-21：镜像重新封装完成

完成 7 个 sparse 分段，源 raw 和重组 raw 大小均为 3325837312 字节，SHA-256 均为 2e3dca659afa456e59cc66717c4327b0702376157abd4395b196845aecf413c9。重组文件只读 e2fsck 五阶段通过；见 pack-image.log、image-integrity.json 和 images/rootfs-segments.json。最新镜像未再次刷写到手机，现机同规则及 host 实测结果已单独记录。

同步更新 README、驱动说明、验证边界和制作清单生成器，移除新模块“尚未加载”的过期现状描述，历史制作记录原样保留。下一步重新生成全部文件摘要并执行交付包 Verify。

交付全量校验完成：包内便携 PowerShell 执行 finalize.ps1 后，Install.ps1 -Action Verify 返回 0，744 个受保护文件全部通过摘要、大小和 sparse 结构检查，约 2.77 GiB。详细教程在项目 docs/USB-HOST-20261121.md，离线包 README 和 DRIVERS 中包含日常切换说明；本次没有修改向导流程，因此没有重复运行与本次改动无关的模拟刷机测试。

## 2026-11-21：用户默认软件安装需求（准备）

用户要求确认已有 bug 修复进入一键包，并默认安装新建 appinstall 中软件和 Vim。核对此前镜像已含内部盘隐藏、串口权限、触摸/登录、蓝牙/时钟/RNDIS 等配置，GPU 驱动及 Mesa 原本就在镜像；host 模块附带但默认不启用，扩展坞未解决不再继续试验。

发现四个用户提供的 ARM64 DEB：chatgpt 26.1117.31558、clash-verge 2.5.10、google-chrome-stable 158.0.8127.36-1、wowtype 0.6.0-1~ubuntu26.04。读取包信息及维护脚本，记录精确 SHA-256 到 appinstall/packages.json；四包声明安装大小共约 2412 MiB，原镜像空闲不足。计划保留构建 raw 备份、扩大逻辑文件系统至 8 GiB，在 ARM64 chroot 中检查安装计划后安装四包与 Vim；安装时禁止服务启动，不对当前手机刷机或安装这些软件。依赖安装、入口/可执行文件和原修复回归通过后重做分卷、重组与交付校验。

## 2026-11-21：默认软件首轮安装与修复

保留 raw 备份并扩容至 8 GiB。APT 模拟安装无删除、无内核/引导栈替换；32 个新增包、0 升级，依赖共约 47 MB，含 Fcitx5 5.1.19、Mesa Vulkan 驱动等。除 Chrome 配置外，其余包均正常配置。Chrome 原版 postinst 在注册更新源时，因原精简系统没有 /etc/apt/sources.list.d 而失败；保留完整首轮日志 extra-app-build-first-attempt.log，没有把失败当作完成。

安装脚本补齐该标准目录，不修改用户 DEB；随后复用已更新的软件索引重试配置，避免为恢复单个包重新访问新添加的第三方源。增加严格应用版本/菜单入口及普通用户 Vim 执行检查；原系统规则/服务验证继续保留。封装采用独立临时分卷目录，避免旧卷数影响新卷数；向导补充跟随当前镜像大小和实际卷数的模拟验收。

## 2026-11-21：默认软件安装与镜像回归通过

重试完成 Chrome 标准 postinst，四个应用均为精确索引版本、install ok installed；Vim 版本 2:9.1.2141-1ubuntu4.10，普通 orbital 用户运行 --version 成功。dpkg --audit 清洁，全部依赖配置完成。逐个读取应用 desktop 入口并核对执行文件存在，每个软件至少一个可见菜单入口；保留检查日志 extra-app-checks.txt 和安装日志 extra-app-build.log。

重新执行配置/清理与 ARM64 检查：原 GNOME/服务/固件/身份清理/登录认证/USB 描述符/host 模块及默认设备模式、串口权限、内部盘规则检查全部通过。新镜像未复制个人账号、代理配置、输入法用户设置，也未强行切换 GNOME 默认输入法。应用图形启动和实际业务使用尚未在手机验收；当前手机没有重刷或安装这批软件。

新增 docs/APPS.md 记录预装清单、已有修复、手机使用入口和未来 appinstall 重建方法。源镜像逻辑 8 GiB，实际占用约 5.6 GiB，首启仍自动扩容。接下来重新封装、逐字节重组验证，并以新镜像实际卷数运行默认入口模拟安装。

## 2026-11-21：15 卷软件镜像与默认入口验收

重新生成15个 sparse 分卷。逻辑大小8589934592字节，源和重组 raw 的 SHA-256 均为 c2a1e5ac97cebabfccc187f4776b3525649f7d2fe74fb42fd52a943f97244458；只读 e2fsck 五阶段全部通过。原7卷已更新为本次新卷，分卷清单随镜像更新。

运行包内便携 PowerShell 执行 test-wizard.ps1 -Only package-segments，从真实 Start.cmd 默认入口开始，模拟手机 Android→FASTBOOT→15卷写入→兼容处理→重启→屏幕确认。采用新镜像8 GiB逻辑容量，逐个核对001–015文件名与顺序、仅一次 userdata 清空、15/15进度以及后续命令，package-segments PASS。模拟文件使用独立假 adb/fastboot，从未访问真实手机；测试材料移出交付包到项目 evidence 目录。最后更新全量摘要并执行 Verify。

交付摘要已更新，预装软件版本也列入 bundle-manifest.json。包内 PowerShell 运行 Install.ps1 -Action Verify 返回0：768个文件的大小、SHA-256及15卷 sparse 结构全部通过。完整目录约6.35 GiB，包含四份原始DEB和已预装的软件镜像。当前手机保持原状态，未作新版刷机或应用GUI实测。各阶段分别提交 Git，未推送远程。

## 2026-11-21：原厂 FASTBOOT 分区查询兼容（调查）

用户在向导第3步遇到“boot_a 分区大小异常”。读取本地真实日志：机型 ONEPLUS A6000、代号 OnePlus6，已解锁；分区检查即停止，没有进入本次镜像写入/清空阶段（此前独立解锁步骤可能已清空数据）。

只读实机查询发现真正原因：原厂 FASTBOOT 对 boot_a/boot_b/dtbo_a/vbmeta_a 的 partition-size（包括不带槽位别名）返回 `FAILED (remote: 'GetVar Variable Not found')`，而进程退出码竟为0。userdata容量、current-slot、product、has-slot:boot与slot-count可读，getvar all同样没有boot/dtbo/vbmeta容量。因此不是已测得boot容量与64MiB不符，而是旧脚本将缺少查询能力混报为分区异常。原始输出记录在 boot-partition-*-live 文件。

计划保留真实容量校验：Android USB调试授权后，读取 by-name 链接及公开 sysfs 扇区数，绑定同一序列号和已核实的OnePlus6身份，在随后FASTBOOT不支持查询时使用本轮只读证据。直接从FASTBOOT进入时，向导提供回Android采集、换线/驱动重检、退出等引导；不跳过容量检查，不改分区表。另修复退出码0但文本FAILED的传输识别，避免后续写入失败被误当作成功。先做当前手机回Android的只读验证，不执行刷写。

## 2026-11-21：分区兼容实现与实机/模拟验证

当前Android已授权ADB，公开sysfs实读boot_a 131072扇区、dtbo_a 16384、vbmeta_a 128；按512字节扇区换算为64MiB、8MiB、64KiB。新版自动读取函数验证通过。随后同机正常进入FASTBOOT，重用本轮内存证据通过boot、userdata、dtbo、vbmeta全预检，记录boot-preflight-live-check.txt；没有flash/erase。

实现区分Unsupported/QueryFailed/Invalid/SizeMismatch；只有明确Variable Not found等缺少查询能力才允许同机本轮Android证据。数字解析兼容十六/十进制、前导零、大小写和bootloader前缀；重复/零/溢出/异常容量仍阻止写入。向导在第3步显示恢复菜单，R回Android采集再自动引导FASTBOOT，Q退出；真实坏容量没有跳过选项。底层Flash重新预检时传递同一证据。所有传输同时检查退出码与FAILED文本。

完整44项默认入口模拟全部通过（含原27项和本次实际15卷场景及新增16项兼容/错误场景）；18项分区来源/格式/镜像过大检查、11项维护回归和3项辅助检查全部通过。新教程PARTITION-CHECK.md明确根因、当前操作、无法启动Android时的停止边界、日志及解锁清空与刷写清空的区别。本次没有改rootfs、软件或boot镜像。

更新清单后777文件全量Verify通过。实际连接当前原厂FASTBOOT，从真实Start.cmd启动，确认A6000后成功显示新的“不支持查询”说明与R返回Android处理菜单；输入Q正常退出，未进入第4步。结果摘要boot-wizard-live-smoke.txt、原始输出本地logs/partition-help-live-smoke.txt，复查脚本保存在项目ubuntu-native/smoke-partition-help.ps1（只有型号与Q输入，启动前必须确认目标已在FASTBOOT）。手机当前保留FASTBOOT，等待用户自行重新打开向导并选择R继续。测试临时目录已移至evidence/offline-partition-tests-20261121；最后纳入实测摘要重新生成并核对交付清单。

## 2026-12-04：兼容修复超时修复及实机验收

失败日志显示15个系统分卷均写入成功，随后A槽兼容修复超时。首次读取当前A6000（型号已由用户在向导中确认）时getvar连续返回no link，尽管devices列出序列号且手机FASTBOOT菜单仍可操作；用户拔插后恢复。原日志缺少具体子命令和部分输出，因此不能声称已经证明固件内部擦除死锁或排除所有USB问题。

实现改为容量严格核对后的完整8MiB零DTBO写入，不再调用erase dtbo_a；每次运行即时生成零镜像并在结束后清理。vbmeta_a照常写入，仍激活A槽，保留所有身份/解锁/容量/文件校验。失败停止，无重试或erase回退。增加每条工具命令、限时、耗时、退出码和超时前输出；超时明确提示结果未知。新增Repair-Startup.cmd/ps1仅修复已经完成分卷写入的设备，保留userdata和boot_a。

实机先核对boot和vbmeta镜像原清单摘要及全部分区容量，然后调用与安装器相同的修复函数：dtbo_a发送8192KB、写入OKAY（fastboot总计0.275s），vbmeta_a写入OKAY（0.023s），激活A槽及reboot均成功。电脑172.16.42.1:22可达，用户明确确认正常进入Ubuntu界面。修复期间未erase/flash userdata，也未写boot_a、B槽或modem/persist；未要求重新全量刷机。

原始现场日志本地保存在logs/20261204-dtbo-repair-live.log；这证明本机绕过原失败路径并正常启动，不保证所有固件/线材均无故障，也不代表手机所有硬件功能已验收。

回归结果：完整Start.cmd模拟46项通过（含15分卷、DTBO擦除不支持、DTBO写入FAILED退出码0、AVB写入失败、掉线及旧固件查询）；新增真实Repair-Startup.cmd入口与错误DTBO容量拦截各1项通过；维护12项、分区18项、辅助3项通过，共81项。超时测试校验命令及部分stderr得到保留；模拟器核实DTBO文件严格为8MiB全零。所有模拟测试均使用隔离工具，不接触实机。
