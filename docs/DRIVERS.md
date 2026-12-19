# 驱动修复与可验证范围

新版安装向导中可直接选择 D 安装驱动并处理管理员授权；普通用户无需先运行下面的维护命令。安装完拔插手机并回车，向导会重新检测实际连接结果。

## Windows fastboot

`drivers/` 来自本电脑已用于一加 6 的 oem96.inf，导出命令为 `pnputil /export-driver oem96.inf <目录>`。目录中的 android_usb.inf、androidusb.sys、androidusba64.cat、WDF coinstaller 保持原样。制作时 Windows 对 catalog 的验证结果为 Valid，签发主体 BBK Electronic Corp. Ltd.。这说明本机验证成功，不保证其他 Windows 版本的驱动策略也接受该旧版包。

找不到设备时，在管理员终端、本文件夹内执行：

```powershell
.\tools\powershell\pwsh.exe -NoProfile -File .\Install-Driver.ps1
.\tools\platform-tools\fastboot.exe devices
```

如果设备仍未匹配，在设备管理器中找到当前 FASTBOOT 对应设备，通过“更新驱动程序/浏览我的电脑/让我从列表选取/从磁盘安装”选择本包 drivers/android_usb.inf 中匹配 VID_18D1/PID_D00D 的条目。**这个历史驱动的名称是 Android Sooner Single ADB Interface**；名称不代表当前手机实际运行 ADB，是否能刷写以 `fastboot devices` 列出序列号为准。制作时再次核对本电脑缓存的 FASTBOOT 设备，驱动确为 oem96.inf / androidusb / 1.0.10.0。

另附 Google 官方 usb_driver_r13-windows.zip 解出的原始驱动到 drivers/google-r13/usb_driver，两个 catalog 本机签名验证均 Valid，作为旧驱动被目标 Windows 策略拒绝时的可选维护材料。它原始 INF 没有 VID_18D1/PID_D00D 的自动匹配项，不能声称 pnputil 会自动绑定；需要设备管理器人工选择 Android Bootloader Interface，且尚未在本机此接口替换验证。保留原签名，不编辑 INF 强加硬件 ID。只处理目标手机，不替换电脑其他设备驱动，不关闭签名检查。

## Ubuntu 的 USB 电脑连接

原镜像使用 Android VID/PID，Windows 曾错误绑定成 ADB。新镜像使用 Linux gadget 开发 VID/PID 1d6b:0104 与 Microsoft RNDIS OS 描述符；历史原机已验证 Windows 自动绑定内置 RNDIS、获得地址并成功 SSH。Linux 的此修复已预装，不需要下载额外 Windows 网卡包。

电脑默认由手机 DHCP 分配 172.16.42.x，手机地址 172.16.42.1。若网络未出现，在设备管理器确认当前枚举的设备。无枚举时先换数据线、方向和电脑端口；不要给 Android Bootloader 接口强绑 RNDIS。

## USB 外设 host

已验证的方法是保留原始 boot，通过与内核匹配的 live-DT 模块切换 DWC3。原机曾在外接供电条件下识别 WCH-Link 1a86:8011，cdc_acm 创建 ttyACM0，持久化服务和重启验证通过。早期普通 OTG 鼠标和绿联键鼠扩展坞测试失败，因此不能据此保证任意扩展坞键鼠可用，也没有证明手机可对外输出 VBUS 或支持完整自动 Type-C 协商。

交付包默认设备模式，保留 USB 恢复入口。本包的模块由准确 boot 配置、锁定源码及同版 clang 重新编译，版本标识匹配，12 个依赖均核对为原内核真实导出符号。2026-11-21 在当前新刷系统实机加载、枚举独立供电 WCH-Link、115200 8N1 接收日志，并在开启开机 host 后正常重启复验通过。当前有电绿联扩展坞两方向均未枚举，不能由串口板成功推定扩展坞键鼠可用。请先连接 Wi-Fi 并保持外设独立供电，切换会断开 USB 网卡。

```sh
sudo systemctl disable --now orbital-usb-network.service orbital-usb-gadget.service
sudo systemctl enable --now oneplus6-usb-host.service
lsusb
picocom -b 115200 -f n --noreset /dev/ttyACM0
```

恢复设备模式：

```sh
sudo systemctl disable --now oneplus6-usb-host.service
sudo systemctl enable --now orbital-usb-gadget.service orbital-usb-network.service
```

先按 Ctrl+A，松开再按 Ctrl+X 退出 picocom。镜像已预装串口工具并给 orbital 添加 dialout 权限；现有系统修改组权限后需重新登录。这里只验证了接收，未验收向单片机发送数据。

不要使用 boot-host 实验镜像，不要写 PMIC 充电/升压寄存器，不要安装通用 PC 内核。升级内核后必须重新制作并实机验证模块。新制模块的静态检查和实际验收记录在 VALIDATION.md。

## 蓝牙、触摸和时钟

蓝牙包含原发布固件和已通过原机重启验证的 PTY/MGMT 等待修复；每台安装独立生成身份。配对通过 GNOME 操作。触摸通过 GDM 启动前按设备名称解除 inhibited，屏幕键盘同时为登录界面和桌面启用。时钟在 rtc0 初始化后恢复保存时间，联网后由 Chrony 校准；离线时不能保证实际当前时间，尤其跨设备长期保存后的首次启动。
