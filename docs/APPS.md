# 默认软件与已有修复

本目录的一键向导刷写的是已经安装好软件、配置好系统的镜像。新手机不需要开机后再联网安装这些包；双击 Start.cmd 的操作方式不变。

## 本轮预装软件

| 软件 | 已安装版本 | 来源与入口 |
| --- | --- | --- |
| ChatGPT | 26.1117.31558 | 用户提供 chatgpt_arm64.deb，应用菜单 ChatGPT |
| Clash Verge | 2.5.10 | 用户提供 Clash.Verge_2.5.10_arm64 (1).deb，应用菜单 Clash Verge |
| Google Chrome | 158.0.8127.36-1 | 用户提供 google-chrome-stable_current_arm64.deb，应用菜单 Google Chrome |
| Wowtype | 0.6.0-1~ubuntu26.04 | 用户提供 wowtype_0.6.0_ubuntu26.04_arm64.deb，应用菜单 WowType 设置；Fcitx5 依赖已安装 |
| Vim | 2:9.1.2141-1ubuntu4.10 | Ubuntu 软件源 ARM64 包，终端运行 vim |

四份原始 DEB 保留在 appinstall，精确架构、版本、文件大小及 SHA-256 记录在 appinstall/packages.json。制作阶段已经安装其所需依赖，输入包不作修改。Git 保存清单与脚本，原始 DEB 和刷机镜像随完整离线包在 GitHub Releases 发布。

软件预装不包含账号登录、Clash 订阅/代理配置或个人浏览器资料。Wowtype 的输入法选择和首次设置需在手机桌面完成；这次没有替换 GNOME 默认输入法或关闭屏幕键盘。Chrome 和 ChatGPT 的标准安装脚本会注册各自更新源，实际使用联网功能仍需要网络。

## 刷机后确认安装

在应用菜单寻找上述四个应用。在终端检查：

```sh
dpkg-query -W chatgpt clash-verge google-chrome-stable wowtype vim
vim --version
```

Vim 使用示例：`vim 文件名`，按 i 输入内容，按 Esc 后输入 `:wq` 保存退出；输入 `:q!` 放弃编辑退出。

## 已纳入一键镜像的修复

| 项目 | 镜像中的默认行为 |
| --- | --- |
| 内部多盘显示 | 按内置 UFS 控制器隐藏 Android 遗留系统卷，根目录、主目录可正常访问 |
| 触摸与登录 | GDM 启动前解除触摸 inhibited，登录屏幕键盘与 X11 目录权限修复已配置 |
| GNOME 显示 | 桌面两倍缩放，保留 Freedreno/Mesa 图形驱动及原始适配内核 |
| 蓝牙 | 保留固件、初始化时序修复，每台新安装生成自己的适配身份 |
| 时间 | RTC 初始化后恢复保存时间，联网后由 Chrony 校时 |
| USB 电脑连接 | 默认 gadget/RNDIS 设备模式，保留电脑管理入口 |
| USB host 和串口 | 附带匹配模块、picocom、Python serial 和 dialout 权限；host 需手动选择，WCH-Link 自供电场景已实机重启验证 |

绿联扩展坞键鼠并未适配成功，用户已决定停止继续排查，本次没有增加未经验证的扩展坞修复。摄像头、完整通话等未验收功能也没有因此改变结论。

## 以后向 appinstall 添加软件

**仅复制新的 DEB，不会改变已经生成的系统镜像。** 要让下一次刷机自动带上新增软件，需要重新制作、验证并封装镜像。只保留 ARM64 或架构为 all 的 DEB，每个软件保留一个版本；不要放 x86_64/amd64 包。

本轮制作步骤如下，适用于这台电脑已有的 WSL 构建环境，普通刷机用户无需执行：

1. 在 WSL root shell 中设 `bundle=/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu`。
2. 运行 `python3 "$bundle/build/index-appinstall.py"`，重新索引输入包；人工核对版本、依赖与维护脚本。
3. 运行 `bash <(tr -d '\r' < "$bundle/build/run-extra-apps.sh")`。它备份原 raw、准备 8 GiB 构建文件系统、只读挂载输入目录，检查 APT 计划，拒绝删除软件或替换引导栈，再安装软件及 Vim。默认更新软件索引；`OP6_SKIP_APT_UPDATE=1` 仅用于已有本次有效索引时恢复安装，不是默认制作方式。
4. 运行 `bash <(tr -d '\r' < "$bundle/build/run-configure.sh")`，重装既有配置、清除设备身份和凭据，执行 ARM64 系统及应用检查。失败时先修复，不能直接封装交付。
5. 确认 raw 未挂载后，运行 `python3 "$bundle/build/pack-image.py"`，生成新分卷、逐字节重组核对和只读文件系统检查。
6. 在 Windows 用包内 PowerShell 执行 build/finalize.ps1，运行 Install.ps1 -Action Verify；并运行 build/test-wizard.ps1 -Only package-segments，核对本次实际镜像大小与卷数。
7. 更新制作日志、教程、版本清单及 Git 提交。完整文件夹可离线使用；重建时补依赖仍可能联网。

镜像的初始逻辑文件系统扩大为 8 GiB；首次启动仍由原服务扩展到手机 userdata 的实际容量，不会把手机存储固定限制为 8 GiB。向导从分卷清单读取容量及数量，不依赖此前固定的 7 卷。

## 验证范围

ARM64 chroot 已验证精确包版本、依赖完整、菜单入口及其执行文件存在，普通 orbital 用户可运行 Vim；全部原镜像静态检查保持通过。该检查不能模拟手机图形界面、应用登录、实际代理联网或中文输入。最新组合镜像不为验收而覆盖当前手机；应用首次实际交互仍需刷机后在手机测试。
