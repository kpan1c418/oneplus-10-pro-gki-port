# OnePlus 10 Pro GKI 5.10.226

Experimental ARM64 kernel port for the OnePlus 10 Pro NE2213 on OxygenOS
NE2213_15.0.0.1302(EX01), Android 15. This repository publishes the port
configuration and small source patch. The kernel source comes from OnePlusOSS.

## Test status

| Feature | Result |
| --- | --- |
| Current build on NE2213 | Android booted via `fastboot boot` and again after flashing `boot_b`. The running config SHA-256 matched the build in both cases. Magisk 31.1 granted root (`UID 0`). |
| Android Wi-Fi, camera, USB and Kali chroot on the earlier build | Stock Wi-Fi connected, camera preview opened, ADB worked over USB, and Kali chroot ran a test command. |
| Internal Qualcomm Wi-Fi | Client Wi-Fi connected on the current build. Passive monitor receive was confirmed using the RX counter on the earlier build. Packet injection remains untested. |
| Kernel ABI | All 7,213 baseline vmlinux exports retained their CRC, export type and namespace. |
| USB SDR, Bluetooth and serial | Modules built and checked for versioned imports. External hardware testing is pending. |
| ALFA AWUS036ACM | The MT7612U module and its dependencies built locally. Installation and hardware verification are pending. |
| USB HID, USB host and mobile service | Device-level tests are pending. |
| Peripheral fragment v2 | The full build completed and applied the fragment. `I2C_MUX` and `CDC_NCM` are built in, and `NL80211_TESTMODE` matches the firmware wireless ABI. |
| Rebuilt Wi-Fi modules | CRCs matched for 207 vendor imports. The running `cfg80211` and `mac80211` Build IDs matched the rebuilt modules both in RAM and after flashing. |

The device test used a 23,007,232-byte boot image with a gzip-compressed
kernel, the ramdisk from the device's existing Magisk 31.1 installation,
and the two rebuilt Wi-Fi modules. The repository contains the source
changes needed to build the kernel and modules. Packaging uses the ramdisk
from the firmware and Magisk version installed on the test device.

## Source inputs

Use the OnePlusOSS branch `oneplus/sm8450_v_15.0.0_oneplus_10_pro` and
these precise revisions.

| Source | Revision |
| --- | --- |
| [GKI common](https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8450) | `e0e7c434bc44681d775bec0dfefa8297e76c0d12` |
| [Qualcomm platform](https://github.com/OnePlusOSS/android_kernel_oneplus_sm8450) | `449760504b3a75728eb60479f5b34dc51cb263ce` |
| [Build scripts, device tree and vendor modules](https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8450) | `877203a7cf9b79973d44a9db716490f95d820110` |

Place the latter repository's `kernel_platform` and `vendor` directories
in the workspace root. Place the two kernel repositories under
`kernel_platform/common` and `kernel_platform/msm-kernel` respectively.
The build uses AOSP Clang `r416183b` and Full LTO. Install Clang under
`kernel_platform/prebuilts-master/clang/host/linux-x86/clang-r416183b`.
If the local host has Python available only as `python3`, put a host
`python` shim to Python 3 on the build PATH.

## Build

The wrapper takes a prepared OnePlus kernel platform and a completed stock
GKI build output. The stock output must contain `common/.config` and
`dist/vmlinux.symvers`. For Debian-family hosts using the host utilities,
create `kernel_platform/build.config.host` with these settings.

```sh
BUILDTOOLS_PREBUILT_BIN=""
LINUX_GCC_CROSS_COMPILE_PREBUILTS_BIN=""
```

To produce the stock output, run `build/build.sh` from the platform directory
with `BUILD_CONFIG=common/build.config.gki.aarch64`,
`BUILD_CONFIG_FRAGMENTS=build.config.host`, `HERMETIC_TOOLCHAIN=0`,
`LTO=full` and an absolute `OUT_DIR` of your choice. Build it from the
unmodified common commit first, then build the port.

```sh
bash build-peripherals.sh /path/to/kernel_platform /path/to/stock_gki
```

The wrapper applies `btusb-ub500.patch` to `common` for the duration of the
build and reverts it on exit, also after a failed build. A patch that is
already applied is left in place. `JOBS` overrides the build script's default
of one job per CPU.

The wrapper creates a fresh output directory and checks the CRC, namespace
and export type of each stock kernel export before distributing artifacts.
It also fails when Kconfig drops an option from `peripherals.fragment`
because its dependencies are unmet. `check-kmi.py` accepts
`--vendor-exports FILE`, a tab-separated list of symbols and the vendor
modules that export them, and fails on an added export that such a module
already provides. The `abi_mt7612u` file retains the existing
`usb_init_urb` export for the ordinary MT7612U USB driver. Building the
separate MT7612U modules requires the matching stock wireless module symbol
tables for this firmware. This repository currently documents their build
status without shipping OEM module binaries or a ready-to-flash image.

`peripherals.fragment` also adds SocketCAN and NFC USB adapters, an IEEE
802.15.4 dongle, USB Wi-Fi dongles with monitor mode (`ath9k_htc`,
`carl9170`, MT76x0U, MT76x2U, `rtl8xxxu`), USB Ethernet adapters and LTE
modem support missing from the stock config, CIFS, USB/IP, an si470x radio
and a virtual Bluetooth HCI. The stock GKI config already builds the CAN,
NFC, 802.15.4, PPP and exFAT cores, WireGuard and the HID, UAC2, UVC, mass
storage and RNDIS gadget functions. It leaves `CFG80211` and `MAC80211`
off, so the fragment builds them as modules; the Wi-Fi drivers import their
symbols, and the wireless modules already on the device must export
matching CRCs. Modules built in this tree keep their vmlinux imports
through `CONFIG_TRIM_UNUSED_KSYMS`, so they need no ABI list entry;
`abi_mt7612u` covers modules built outside the tree.

Keep private partition backups and device logs outside the repository.

## Output

`dist/` in the printed build output directory holds `Image`, `Image.lz4`,
`vmlinux`, `System.map` and every built module as loose files. The port
modules are the `modules.order` entries that the stock output lacks:

```sh
comm -13 <(sort /path/to/stock_gki/common/modules.order) \
         <(sort /path/to/oneplus-port.XXXXXXXX/common/modules.order)
```

The TP-Link UB500 adapter loads `rtl_bt/rtl8761b_fw.bin` and
`rtl_bt/rtl8761b_config.bin` through the firmware loader, so both files must
be on the device.
