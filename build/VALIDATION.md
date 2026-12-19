# 交付前检查

## 已完成

- Windows x64 便携 PowerShell 7.6.9 和 Android platform-tools r36.0.2 均在文件夹内；刷写路径不调用下载器、在线包管理器或 Python。
- Ubuntu 26.04.1 ARM64 的 GNOME 桌面已实际预装到 ext4 镜像；完整包版本见 packages.tsv。
- 目标 ARM64 chroot 中 dpkg --audit、GNOME/蓝牙工具存在、启用服务、初始密码认证、固件、无旧身份/凭据、模块 vermagic 检查通过。见 image-checks.txt。
- Windows 驱动 catalog 本机签名验证通过。真实原机历史上已经通过此电脑 fastboot 驱动和修改后的 RNDIS USB 网络。
- 11 项底层维护命令回归通过：显式 Verify、多设备、错误平台、锁定、未确认型号、序列号不符、取消、容量不足、刷写失败立即停止、成功仅擦除一次、摘要损坏。默认入口现为安装向导，Verify 需显式选择。
- 26 项真实 Start.cmd 默认入口的模拟手机测试通过，包含授权、离线/无设备恢复、Android 自动转 FASTBOOT、Recovery、引导解锁、取消、多设备、6T 拒绝、序列号变化、容量/分区异常、完整刷写与自动重启、刷写失败、掉线、启动返回 FASTBOOT、启动异常和暂缓验证。每项逐条核对实际变更命令及顺序，含清空次数；在带中文和空格的路径运行。见 wizard-tests.txt。
- 补充 1 项与交付包分段数量相同的完整安装测试：真实默认入口从 Android 模拟状态开始，逐一核对 rootfs-001 至 007 的传输顺序、仅一次清空、7/7 进度、兼容处理与自动重启。通过，见 wizard-additional-tests.txt；合计 27 项向导场景。
- 3 项向导辅助检查通过：驱动管理员启动参数（模拟，不安装驱动）、真实模拟进程超时终止、延迟进入 FASTBOOT 时的轮询。见 wizard-support-tests.txt。测试模拟器及运行时引用均保存在独立测试目录，刷机工具始终为假的 adb/fastboot，没有访问真实手机。
- 交付目录的真实默认 Start.cmd 无参数启动检查通过：显示中文向导，全量校验 741 个文件，实际 adb/fastboot 均可运行，当前报告未检测到设备，输入 Q 正常退出。该次只读检查不执行刷写，记录在本地 logs/default-entry-smoke.txt。
- ext4 在封装前后分别检查；sparse 分段重组成 raw 后逐字节对应的 SHA-256 和大小一致。结果见 image-integrity.json。
- boot 是已经实际成功启动的发布 boot，未修改内核代码或启动 DT。没有交付曾发生 crashdump 的实验 host boot。
- USB host 模块由准确内核配置、相同源码提交及 clang 21.1.8 重新构建。无 MODVERSIONS，12 个依赖均找到原 boot 内核真实 PREL32 导出项，vermagic 匹配原 cdc_acm；见 module-symbols.json。默认禁用 host。
- 2026-11-21 当前新刷手机实机加载上述重建模块，独立供电 WCH-Link 1a86:8011 枚举并产生 ttyACM0，115200 8N1 收到板端日志；启用 host 后正常重启再次枚举并由普通用户读取。现机默认 host，离线镜像仍默认设备模式。绿联扩展坞双方向仍无枚举。
- 内部 UFS 隐藏规则实机验证：16 个 Android 遗留 Volume 从 GIO 列表消失，根 sda17 正常，重启后仍有效。镜像规则精确匹配物理控制器，udevadm verify 和 ARM64 chroot 新增规则/串口权限/接收工具检查通过。
- 已将用户 appinstall 中 ChatGPT、Clash Verge、Chrome、Wowtype 和 Ubuntu Vim 实际预装进 ARM64 rootfs。精确版本、依赖完整性、菜单入口/执行文件、普通 orbital 用户 Vim 执行通过；见 extra-app-checks.txt、packages.tsv 和 appinstall/packages.json。原有服务/规则/身份清理检查全部保持通过。
- 含软件的新镜像为 8 GiB 逻辑文件系统、15 个 sparse 分卷，重组 raw 与源 SHA-256 完全一致，只读 e2fsck 通过。新增 package-segments 模拟从真实默认入口开始，采用当前 8 GiB 容量与15卷数量，逐一核对文件顺序、15/15 进度、仅一次清空及后续兼容处理/重启，结果 PASS。未调用真实设备工具，未重刷手机；见 wizard-package-tests.txt。
- 2026-11-21 分区兼容更新后，完整44项默认Start.cmd模拟重新通过：含原始流程、7卷/当前15卷、原厂不支持查询、回Android采集再继续、取消/权限不足/换机、十进制/补零及坏容量，还有退出码0但FAILED时停止写入。18项专门检查覆盖记录来源/同机绑定、溢出/重复/无效读数、真实查询失败不使用替代记录及boot镜像过大。11项维护和3项辅助检查也重新通过。
- 当前真实A6000原厂FASTBOOT不支持boot/dtbo/vbmeta容量查询；从已授权Android公开sysfs实际取得64MiB/8MiB/64KiB，回FASTBOOT后用本轮同机记录通过完整刷前检查，userdata仍由FASTBOOT确认。只发送只读查询与正常模式重启，没有flash/erase；见boot-preflight-live-check.txt。
- 更新包后实际运行真实Start.cmd：777文件首次全量校验通过，连接当前原厂FASTBOOT后正确显示“不支持boot_a查询”及R返回Android菜单，输入Q正常退出、未进入第4步。原始输出保存在本地logs/partition-help-live-smoke.txt，摘要见boot-wizard-live-smoke.txt；纳入该摘要后再次封装校验清单。

## 验证限制

用户确认当前手机已重新刷过此前的离线系统，Wi-Fi SSH、GNOME 服务与重建 host 模块的上述验收已在当前系统完成。最新加入内部盘规则和串口工具的重新封装镜像尚未再次刷写；采用同一规则/权限的现机安装及重启、ARM64 chroot 和 sparse 重组检查分别验证对应部分，不能把这些写成“最新全部镜像已重新刷机验收”。

最新默认软件组合也未刷到手机；应用的图形启动、账号登录、实际代理网络及 Wowtype 输入设置未作手机交互验收。预装和 chroot 检查证明包与依赖完整，不替代这些运行场景。原始包保持厂商正常安装行为，没有预置个人数据或为了模拟器而关闭应用沙箱。

Windows 的 RNDIS 自动绑定结果也取决于目标电脑的实际枚举和驱动策略。一般 OTG 键鼠/扩展坞、手机对外 VBUS、自动 Type-C 协商、相机和完整通话没有完成兼容性验收。本包修复已定位的系统配置及蓝牙启动问题，并包含可选 host 模块，不宣称解决所有硬件适配。

默认账号 orbital 的 123456 仅为新镜像初始密码，首次登录后需修改。每台新安装生成 SSH 密钥和蓝牙身份。镜像中没有原手机登录密码、Wi-Fi 配置或蓝牙配对。

## 离线使用与离线重建的区别

完整文件夹可离线刷写、启动桌面和使用所附修复。build 目录记录联网制作过程；从源代码重新制镜可能需要下载编译工具或已锁定版本的软件包，不属于新手机刷机所需步骤。Git 不保存镜像/运行时等大文件，因此仅克隆仓库不能构成完整离线包。

## 2026-12-04：兼容修复超时修复及实机验收

失败日志显示15个系统分卷均写入成功，随后A槽兼容修复超时。首次读取当前A6000（型号已由用户在向导中确认）时getvar连续返回no link，尽管devices列出序列号且手机FASTBOOT菜单仍可操作；用户拔插后恢复。原日志缺少具体子命令和部分输出，因此不能声称已经证明固件内部擦除死锁或排除所有USB问题。

实现改为容量严格核对后的完整8MiB零DTBO写入，不再调用erase dtbo_a；每次运行即时生成零镜像并在结束后清理。vbmeta_a照常写入，仍激活A槽，保留所有身份/解锁/容量/文件校验。失败停止，无重试或erase回退。增加每条工具命令、限时、耗时、退出码和超时前输出；超时明确提示结果未知。新增Repair-Startup.cmd/ps1仅修复已经完成分卷写入的设备，保留userdata和boot_a。

实机先核对boot和vbmeta镜像原清单摘要及全部分区容量，然后调用与安装器相同的修复函数：dtbo_a发送8192KB、写入OKAY（fastboot总计0.275s），vbmeta_a写入OKAY（0.023s），激活A槽及reboot均成功。电脑172.16.42.1:22可达，用户明确确认正常进入Ubuntu界面。修复期间未erase/flash userdata，也未写boot_a、B槽或modem/persist；未要求重新全量刷机。

原始现场日志本地保存在logs/20261204-dtbo-repair-live.log；这证明本机绕过原失败路径并正常启动，不保证所有固件/线材均无故障，也不代表手机所有硬件功能已验收。

回归结果：完整Start.cmd模拟46项通过（含15分卷、DTBO擦除不支持、DTBO写入FAILED退出码0、AVB写入失败、掉线及旧固件查询）；新增真实Repair-Startup.cmd入口与错误DTBO容量拦截各1项通过；维护12项、分区18项、辅助3项通过，共81项。超时测试校验命令及部分stderr得到保留；模拟器核实DTBO文件严格为8MiB全零。所有模拟测试均使用隔离工具，不接触实机。
