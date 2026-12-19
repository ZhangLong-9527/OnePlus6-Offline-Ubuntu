# 一加6 USB host 持久化

适用于当前 `7.1.0-rc1-sdm845` 内核。`oneplus6-usb-host.service` 每次开机在控制器解绑后加载已验证的 live-DT 模块，将 `dr_mode` 改为 `host`，再绑定控制器。原始 boot 镜像不变。

模块安装在 `/usr/local/lib/oneplus6-usb-host/7.1.0-rc1-sdm845/`，控制脚本在 `/usr/local/sbin/oneplus6-usb-mode`。升级内核后需要针对新内核重新编译和验证模块，脚本会拒绝不匹配的内核。

## 查看串口

```sh
systemctl status oneplus6-usb-host.service
lsusb
picocom -b 115200 -f n --noreset /dev/ttyACM0
```

先按 Ctrl+A，松开后按 Ctrl+X 退出 picocom。当前板载 WCH-Link `1a86:8011` 使用 `cdc_acm`，不是独立 CH343 驱动。板子需要保留已验证的外接供电方式；本方案不实现或证明手机对外 VBUS 供电、自动 Type-C 角色协商。

## 恢复原来的 USB 网卡设备模式

通过 Wi-Fi SSH 执行（USB host 与 RNDIS 设备模式不能同时使用）：

```sh
sudo systemctl disable --now oneplus6-usb-host.service
sudo systemctl enable --now orbital-usb-gadget.service orbital-usb-network.service
```

恢复开机 host：

```sh
sudo systemctl disable --now orbital-usb-network.service orbital-usb-gadget.service
sudo systemctl enable --now oneplus6-usb-host.service
```

只暂停 host、不改变开机默认值：`sudo systemctl stop oneplus6-usb-host.service`；再次启动使用 `sudo systemctl start oneplus6-usb-host.service`。

## 构建

源码提交由 `oneplus6-v1-build-manifest.json` 锁定，使用运行内核 `/proc/config.gz` 与匹配 clang 做 `modules_prepare`。然后在模块目录运行：

```sh
make -C /home/orbital/ch343-work/linux-source LLVM=1 \
  M="$PWD" KERNELRELEASE=7.1.0-rc1-sdm845 KBUILD_MODPOST_WARN=1 modules
```

本次没有发布包的 `Module.symvers`，已确认 `CONFIG_MODVERSIONS` 关闭并逐个核对模块依赖符号由运行内核导出；不能把该构建方法直接套用到其他内核。不要将 DT 模块加入 modules-load：改变 DT 前必须先解绑控制器。
