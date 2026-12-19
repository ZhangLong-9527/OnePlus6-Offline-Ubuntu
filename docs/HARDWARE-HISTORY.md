# 硬件适配验收

当前已通过 Wi-Fi SSH 读取 Ubuntu，用户确认已进入 GNOME。下表区分实测功能和仅有设备节点的项目。

| 项目 | 当前状态 | 后续验证 |
| --- | --- | --- |
| 型号和 bootloader | 已在 Android / fastboot 核对 | A6003 / OnePlus6，已解锁，A 槽 |
| 原生 Ubuntu 与根分区扩容 | 已验证启动与扩容 | Ubuntu 26.04.1、7.1.0-rc1-sdm845，/dev/sda17 ext4 226G，无失败单元 |
| GNOME 桌面 | 已安装，用户确认进入桌面 | GNOME 50.1，Wayland/FD630 已验证；回退原始 boot 后两次正常重启 GDM active，最终屏幕确认待回复 |
| 屏幕和背光 | 桌面显示已由用户确认，调光待验证 | DSI-1 1080x2280@60；亮度实际变化待测 |
| 触摸与屏幕键盘 | 触摸已由用户确认，已配置 OSK | 已解除 Synaptics S3706B inhibited；GNOME 登录成功 |
| GPU | 已验证硬件加速 | GBM/Wayland FD630，OpenGL 4.6、ES 3.2，Mesa 26.0.8 |
| Wi-Fi | 已验证连接和 SSH | wlan0 联网，电脑可通过 SSH 执行命令；尚未测试休眠恢复 |
| USB 网络和 SSH | 历史设备模式复验通过；目前默认 host | 原 Windows RNDIS/USB SSH 已验证；当前持久 host 与 RNDIS 互斥，管理走 Wi-Fi，可按 usb-host-runtime 文档恢复设备模式 |
| 板载 WCH-Link USB 串口 | 外接供电下枚举、接收及开机持久化通过 | 1a86:8011 / cdc_acm / ttyACM0，115200 8N1 日志清晰；已实机重启后复验，picocom 可用；板端没有接收处理，未验收发送到 MCU；手机 VBUS 输出未测 |
| USB 扩展坞键鼠 | 未通过，已结束临时试验 | 固定 host 单次启动后普通 OTG 鼠标不亮、有电绿联坞双方向无枚举；正常重启返回 peripheral，USB SSH 再次通过；后续需适配 VBUS/Type-C 链路 |
| 电池和充电 | 已观察充电，完整管理待验证 | 本轮 62%、Charging、约 1.55A 电池电流，扩展坞供电在线；不代表充放电曲线已验收 |
| 按键、重启与关机 | 原始 boot 正常重启两次通过，其他待验证 | Wi-Fi/GDM/触摸驱动恢复；冷启动、关机、按键实际行为待测 |
| 扬声器、耳机、麦克风 | 待验证 | ALSA、PipeWire、实际录放音 |
| 蓝牙控制器与扫描 | 运行时已验证 | WCN3990 QCA 固件下载、测试地址配置、BlueZ 上电和 BR/EDR/LE 扫描成功 |
| 蓝牙键盘 | 已配对，用户确认实体输入成功；开机地址服务与重连待自行验证 | R98RGB5.0 Connected/Bonded、battery 95%，kernel UHID 建立 keyboard、mouse、event6/7/8，位于 GNOME seat0；地址服务已启用但本次重复运行失败，后续状态未经复查 |
| 相机 | 待验证 | media/V4L2、libcamera、实际取景 |
| 蜂窝、SIM 与通话 | 待验证 | ModemManager、固件、实际网络与音频链路 |
| 传感器、GPS、指纹、NFC | 待验证 | 逐项识别设备和用户态支持 |
| RTC、休眠与续航 | 启动日期恢复和联网校时通过，其他未通过 | 用户态在 RTC 就绪后加载保存时间，Chrony 开机 NTS 同步；未修复 PMIC RTC 写回，完全断电/休眠/续航仍待测 |

“驱动已加载”“服务 active”“桌面安装成功”均不等于功能实测通过。无法通过的项目需写明证据与剩余工作。
