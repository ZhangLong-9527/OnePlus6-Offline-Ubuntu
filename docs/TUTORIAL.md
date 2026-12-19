# OnePlus 6 Ubuntu / GNOME Offline Installation Guide

**[Download the complete offline installer from GitHub Releases](https://github.com/ZhangLong-9527/OnePlus6-Offline-Ubuntu/releases/latest)**

Save all volumes from one release, including `.7z.001` and `.7z.002`, in the same folder. Keep their original names. Open the `.001` volume in [7-Zip](https://www.7-zip.org/) and extract the entire folder. Use the release's `SHA256SUMS.txt` to check the downloads. GitHub's Source code archives omit the images and bundled tools.

**Double-click `Start.cmd` and follow the on-screen prompts.** You do not need to type flashing commands yourself. The wizard checks the package files, detects USB debugging / FASTBOOT, guides authorization and unlocking, then after erase confirmation it flashes the image, applies the boot compatibility repair, and reboots the phone.

The wizard window is in Chinese. This English guide explains the same steps, including what each prompt means.

This package is for Windows 10/11 x64. The phone must be a **OnePlus 6 A6000/A6003 (`enchilada`)**. It cannot be used on a OnePlus 6T. **Before flashing, the phone must be running Android 10.** The image already includes GNOME, the required software, and the existing fixes. During installation you do not need to download extra files, run `apt` online, or install Python or WSL.

The default image currently includes **ChatGPT, Clash Verge, Google Chrome, Wowtype, and Vim**. After flashing, open them from the app menu or a terminal. Versions, existing fixes, and how to add software later are in [Default apps](APPS.md).

Chinese guide: [README.md](../README.md).

## Before you start

1. **Confirm the phone is on Android 10.** Open **Settings → About phone** and check that the Android version is 10. If the phone is on Android 9, Android 11, or any other version, restore Android 10 first, then start this wizard. This package does not include downgrade or upgrade steps.
2. **Back up all phone data.** Unlocking and flashing both erase apps, photos, and internal storage.
3. Keep the battery above 60% if possible. Use a data-capable USB cable and connect the phone directly to the computer. Do not use a dock for this step.
4. Copy the entire folder, including `tools`, `drivers`, `images`, and `scripts`. Do not copy only a Git clone or only `Start.cmd`. The offline package includes the images, drivers, and runtime tools.

## What happens after you double-click

### Step 1: Check the offline files

After you double-click `Start.cmd`, the window first shows `[1/5] 正在检查离线文件完整性` (“Checking offline file integrity”). Wait until the size, SHA-256, and sparse-segment checks finish. If a file is incomplete or damaged, the wizard stops and does not start flashing.

### Step 2: Detect the phone USB state

After the phone is connected with a data cable, the window shows the actual detection result:

| Window prompt | What to do on the phone / computer |
|---|---|
| 尚未检测到手机 (Phone not detected) | In Android, open **About phone** and tap the build number 7 times to enable Developer options, then turn on USB debugging. Unlock the screen, reconnect the cable, and press Enter to detect again. |
| USB 调试尚未授权 (USB debugging not authorized) | On the phone, tap **Allow USB debugging** and check **Always allow from this computer**, then press Enter. If no popup appears, turn USB debugging off and on, or reconnect the cable. |
| USB 调试显示离线 (USB debugging offline) | Unlock the phone and reconnect the cable. If needed, revoke USB debugging authorizations on the phone and allow this computer again, then press Enter. |
| USB 调试已开启并授权 (USB debugging enabled and authorized) | The wizard reads and checks the Android model / codename. Save unfinished work on the phone, press Enter, and the phone reboots into FASTBOOT. |
| 已检测到 FASTBOOT (FASTBOOT detected) | Continue. If the model could not be read from Android, type `A6000` or `A6003` when asked. First confirm the model on the phone body or in the original system. |
| Phone screen shows FASTBOOT, but the computer does not detect it | Type `D` to install the drivers from this package. Confirm the Windows administrator prompt, then unplug and reconnect the cable and press Enter. The install log is in `logs`. If the phone is still not recognized, see [Driver notes](DRIVERS.md). |
| Recovery / sideload | Type `F` to try switching to FASTBOOT, or choose **Reboot to bootloader** on the phone menu, then press Enter to detect again. |

Type `Q` at any prompt to quit. The wizard stops if more than one device is connected, the model does not match, or the serial number changes during a mode switch. It will not switch to another phone automatically. Wireless ADB is not used; turn off wireless debugging and use USB. CrashDump / 9008 must first be recovered to Android / FASTBOOT. The wizard does not write to 9008.

If Android USB debugging cannot be used, power the phone off, hold **Volume Up + Power** to enter FASTBOOT, then follow the wizard to install the computer driver and continue. A normally running Ubuntu system does not provide Android ADB debugging. Before flashing again, enter FASTBOOT first.

### Step 3: Unlock if needed

If the phone is already unlocked, the wizard continues to the checks. If it is locked, the wizard states this clearly:

1. Enable **OEM unlocking** in Android Developer options. If it is not enabled yet, type `R` to return to Android, finish the setting, and allow USB debugging.
2. Type `U` to start unlocking, then type `UNLOCK` followed by the phone serial number. This confirms that you have backed up the data and allow the erase.
3. **Watch the phone screen.** Use the volume keys to choose unlock / Yes, then press the power key to confirm. The computer cannot complete this physical confirmation for you.
4. If the phone factory-resets into Android, finish the initial setup, turn USB debugging back on, and allow this computer. You can also return to FASTBOOT. Press Enter in the computer window to check again.

The wizard reads the unlock state again. It does not assume the phone is unlocked just because `U` was typed. If OEM unlocking is blocked by the system, or the command fails, the wizard stops and does not continue flashing.

**If you previously saw “boot_a 分区大小异常” (boot_a partition size abnormal):** some stock FASTBOOT firmware cannot query partition capacity. That does not mean the partition is damaged. The current wizard first reads the capacity from Android without writing anything. If the phone started in FASTBOOT, follow the prompt and choose **R to return to Android and read the capacity**, allow USB debugging, then continue. A real capacity mismatch still stops the wizard. Full details: [Partition check and handling](PARTITION-CHECK.md).

### Step 4: Confirm, then flash automatically

After the model, unlock state, and partition capacity checks pass, the wizard shows the phone model, serial number, and write scope. Type `ERASE` followed by the phone serial number for the final erase confirmation. After that, you do not need to type flashing commands:

1. Write the Ubuntu `boot_a` image.
2. Erase `userdata` once, then transfer every system segment in order. The window shows segment progress.
3. Write a complete empty `dtbo_a` and write `vbmeta_a`, including the compatibility handling previously required for this phone to boot.
4. Activate slot A and reboot the phone automatically.

This standard wizard handles DTBO / AVB. That behavior is stated before the final erase confirmation. The lower-level maintenance commands still keep the option to flash without the compatibility repair. The wizard does not modify `persist`, `modem`, or slot B, and it does not relock the bootloader. If any command fails or the phone disconnects, the wizard stops and does not automatically erase from the beginning again.

### Step 5: Confirm that Ubuntu actually started

The first boot expands the filesystem and generates SSH keys unique to this device. This can take several minutes. When the GNOME login screen appears, choose **orbital**. The initial password is **123456**. After login, change the password in a terminal with `passwd`.

The computer continues to ask what is on the phone screen: `1` login / desktop; `2` still in FASTBOOT; `3` CrashDump / abnormal; `4` detect the connection again; `Q` test later. **The wizard reports completion only after you choose 1.** A successful write and a successful reboot command do not mean the system has booted.

If the phone is still in FASTBOOT, the wizard checks that it is the same phone and can activate slot A and reboot without reflashing `userdata`. If it still fails, or CrashDump appears, quit and keep the `logs` folder and a photo of the phone screen. After Ubuntu starts normally, the absence of an ADB device is expected. Do not flash again for that reason.

## All segments succeeded, but the compatibility repair timed out

Do not run the full installation again. After confirming that the log shows OKAY for every system segment:

1. Keep the phone in FASTBOOT. Unplug and reconnect the USB cable so the computer can talk to the phone again. Seeing a serial number does not mean `getvar` is responding normally.
2. Double-click `Repair-Startup.cmd`, confirm `A6000` or `A6003`, then type `REPAIR A`.
3. This entry writes a complete 8 MiB empty DTBO, writes verification-disabled `vbmeta_a`, and activates slot A. It does not modify `boot_a`, `userdata`, or slot B.
4. After a successful repair, choose **START** in the phone FASTBOOT menu, or run the Reboot maintenance command below. Startup counts as passed only after the Ubuntu login screen or desktop appears.

New installs also overwrite DTBO with a complete empty image. They no longer call `erase dtbo_a`, which can hang on some firmware. Capacity must be confirmed as 8 MiB, otherwise the wizard stops. Any write failure or timeout is not retried automatically and does not fall back to erase. The log keeps the actual command, elapsed time, and output before the timeout. If the result is unknown, restore the connection first, then decide the next step.

## After installation

The on-screen keyboard, 2× scaling, touch un-inhibit, X11 login permissions, Bluetooth startup timing, clock restore after RTC, and USB RNDIS descriptor fix are already installed. GNOME does not auto-login. Automatic suspend on AC / battery is turned off.

The file manager sidebar hides the phone’s internal Android system partitions by default, so `system`, `vendor`, `dsp`, `persist`, and similar volumes no longer appear as extra disks. The rule applies only to the built-in UFS controller. The root directory and home directory remain usable. External USB drives do not match this rule. The serial tools `picocom` and Python serial, plus `dialout` permission for `orbital`, are also preinstalled.

The default USB mode is a computer network adapter. After Windows recognizes it, you can SSH from the computer to `orbital@172.16.42.1`. You can also connect Wi-Fi in GNOME and use the phone’s Wi-Fi address. The new image’s initial password is unrelated to any password later changed on the original phone.

Pair Bluetooth from GNOME Settings. Each installation generates its own test identity. The original phone’s Wi-Fi credentials, Bluetooth address, and pairing database are not copied. The USB host module is included but turned off by default. On 2026-11-21, a self-powered WCH-Link was verified on hardware for enumeration, serial receive, and automatic recovery after reboot. A UGREEN dock keyboard / mouse is still not recognized, and phone-side power output has not passed acceptance. See [Driver notes](DRIVERS.md). Camera, full calling, and similar items have not completed adaptation acceptance. CaoCao EEG is a separate migration package and is not installed by default.

## Separate commands for maintainers

Ordinary users can double-click. To verify or diagnose separately, open a terminal in this folder:

```powershell
.\Start.cmd -Action Verify
.\Start.cmd -Action Inspect
# Flash only; no automatic repair / reboot. Erase confirmation is still required.
.\Start.cmd -Action Flash -ConfirmedModel A6003
# Include the DTBO / AVB repair
.\Start.cmd -Action Flash -ConfirmedModel A6003 -ApplyBootRepair
# Repair only after slot A has already been flashed; userdata is not erased
.\Start.cmd -Action RepairBoot -ConfirmedModel A6003
.\Start.cmd -Action Reboot -ConfirmedModel A6003
```

Detailed operations, versions / hashes, simulated tests, and validation limits are in the [build log](../build/BUILD-LOG.md), [validation notes](../build/VALIDATION.md), and `bundle-manifest.json`. Only the build / maintenance tools may need a network connection. That is not part of the offline installation steps. The latest repacked image has not been flashed again. Hardware results for the same rules and host module are recorded separately from the image checks.

# Acknowledgments

This project’s work to deploy native Ubuntu, the GNOME desktop, and CaoCao EEG software on the OnePlus 6 (`enchilada`) depends on the following authors and open-source communities.

## Primary thanks

Special thanks to **[Alan-mx](https://github.com/Alan-mx)** for the open-source **[oneplus6-ubuntu-image](https://github.com/Alan-mx/oneplus6-ubuntu-image)** project.

This project used the `oneplus6-v1-segmented-flash.zip` image and flashing package from that project’s **[v1 release](https://github.com/Alan-mx/oneplus6-ubuntu-image/releases/tag/v1)**. That release provided the base for installing and running native Ubuntu on the OnePlus 6. On top of it, this project completed GNOME desktop configuration, the Bluetooth initialization fix, and the CaoCao EEG runtime, fullscreen launch, and boot-autostart setup.

Thanks also to Alan-mx’s **[Orbital](https://github.com/Alan-mx/Orbital)** project, which provided the initial dashboard environment as part of the image above.

## Upstream projects and community

- **[sdm845-mainline](https://gitlab.com/sdm845-mainline/linux)**: provides the Linux kernel and device adaptation base for the Snapdragon 845 platform. This image uses that project’s kernel.
- **[postmarketOS / pmaports](https://gitlab.postmarketos.org/postmarketOS/pmaports)**: provides device adaptation and build resources for mobile Linux. This image’s build manifest includes that project.
- **[linux-msm](https://github.com/linux-msm)**: provides the Qualcomm platform components used by the image, including `qrtr`, `tqftpserv`, `pd-mapper`, and `rmtfs`.
- **[Linux](https://kernel.org/), [Ubuntu](https://ubuntu.com/), and [GNOME](https://www.gnome.org/)**: provide the operating system, desktop environment, and related open-source infrastructure.

Thanks to the authors, maintainers, and community contributors for their continued work. Copyright and license ownership of each upstream project remain unchanged.

## Source records

The Chinese installation steps are in [README.md](../README.md). This page is the English guide. Exact upstream versions and commits are in the [image build manifest](../ubuntu-native/oneplus6-v1-build-manifest.json).
