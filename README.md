# DS4 Battery & Lightbar — KDE Plasma 6 applet

A Plasma 6 applet to monitor and control Sony DualShock 4 controllers
(including clones that report Sony USB/Bluetooth IDs).

Source: <https://github.com/DanGLVK/DS4KDE> — report bugs at
<https://github.com/DanGLVK/DS4KDE/issues>.

## Features

- **Battery level and charging state** — read from the kernel
  `hid-playstation` driver (`/sys/class/power_supply/ps-controller-battery-*`),
  with a raw HID input-report fallback for clones not bound to the kernel driver.
- **Connection info** — Bluetooth vs USB transport, controller MAC address,
  model detection (DualShock 4 / v2 / USB dongle), hotplug detection via
  inotify on `/sys/class/hidraw`.
- **Lightbar control** — preset swatches, custom color dialog, brightness
  slider and on/off switch. Colors are written directly to `/dev/hidrawN`
  using the native DS4 output reports:
  - USB: report `0x05`, 32 bytes
  - Bluetooth: report `0x11`, 78 bytes with seed-`0xA2` CRC32 (matching
    the Linux kernel driver)
  No root or helper daemon is required: the `uaccess` udev rules already
  grant the logged-in user access to the controller's hidraw node.
- **Persistence** — per-controller lightbar color, brightness and enabled
  state are stored in `~/.config/ds4controlrc` and re-applied when the
  controller reconnects.
- **System tray / notification area** — registers as a `X-Plasma-NotificationArea`
  applet (`X-Plasma-NotificationAreaCategory: Hardware`), so it can be shown
  in the system tray: right-click the tray → *Configure System Tray…* →
  *Entries* → set **DS4 Battery & Lightbar** to *Shown* / *Always shown*. The compact
  icon draws a battery bar under the gamepad icon and pulses while charging.
- **Translations** — English source strings plus Brazilian Portuguese
  (`po/pt_BR.po`, compiled by `scripts/translate.sh` into
  `package/contents/locale/pt_BR/LC_MESSAGES/plasma_applet_org.dan2.ds4control.mo`).
- **KDE notifications & sounds** — connection, disconnection, charging started
  and fully charged events are sent through `KNotification`, so they appear in
  Plasma's notification popup and history. Event definitions live in
  `ds4control.notifyrc`; the plugin embeds it and writes it automatically to
  `~/.local/share/knotifications6/ds4control.notifyrc` on startup (so it also
  works when installed through Get New Widgets).
  Notification audio is **not bundled**: supply your own sound files named
  `~/.local/share/sounds/ds4control-connected.wav`,
  `~/.local/share/sounds/ds4control-charging.wav` and
  `~/.local/share/sounds/ds4control-charged.wav` (or pick other sounds in
  System Settings → Notifications). Without those files the events stay silent.
  No low-battery notification is emitted (Plasma's own power management handles
  that). Test charging/charged with `ds4ctl preview charging` /
  `ds4ctl preview full`. The applet tooltip also shows a live summary.

## Clone workarounds

Cheap DualShock 4 clones report Sony IDs but deviate from the real hardware in
several ways. The applet handles these quirks so clones remain usable:

- **Stay dim instead of off** — some clones treat RGB `(0,0,0)` as "reset to
  defaults" and jump to full brightness. Enable **Clone: stay dim instead of
  off** in the controller card (persisted as `minimalOff=true` in
  `~/.config/ds4controlrc`); the applet then sends RGB `(0,0,1)`, which those
  firmwares render as an almost-dark glow. CLI: `ds4ctl minimaloff <id> true`.
  With the option disabled, turning the lightbar off sends a real `(0,0,0)`.
- **Bluetooth poll interval (`hw_control`)** — clone output reports must keep
  the `0xC4` control byte (`HWCTL_HID | HWCTL_CRC32` plus the 4 ms poll
  interval). Sending zero there makes some clones fall back to 10-byte
  minimal `0x01` input reports, which carry no battery data and leave the
  battery reading frozen.
- **Inferred full charge** — some clones stay at "100% charging" forever and
  never send the full-charge code. After 10 minutes at 100% while charging the
  applet promotes the state to **Full** (and shows Full at 100% while
  discharging). The gauge is a coarse 4-bit level, so percentages move in
  roughly 10% steps.
- **Raw HID fallback** — clones not bound to `hid-playstation` have no
  `power_supply` battery node; the applet reads battery bits directly from
  their raw input reports instead.
- **Corrupt Bluetooth report filtering** — clone Bluetooth input reports are
  CRC32-checked (seed `0xA1`) before decoding, so corrupted status bytes do not
  cause bogus battery jumps.
- **Lightbar re-apply on reconnect** — clones may ignore writes sent while
  still settling or overwrite them during initialisation. The applet re-applies
  the saved lightbar state on connect and retries with short delays if a write
  fails.
- **Kernel-bound clone discovery** — in addition to Sony USB/Bluetooth IDs, a
  controller bound by `hid-playstation` that exposes a battery and lightbar
  LEDs is accepted even if its IDs differ from a retail DualShock 4.

Host-side Bluetooth note: if a clone connects but then stalls or drops input
reports, disabling Bluetooth ERTM often helps. Create
`/etc/modprobe.d/bluetooth-ertm.conf` containing:

```
options bluetooth disable_ertm=1
```

Then reload Bluetooth or reboot. This is a system-level workaround, not
installed by the applet; some clones may still require a retry on the first
connection attempt.

## Architecture

| File | Purpose |
|---|---|
| `src/ds4manager.{h,cpp}` | `QAbstractListModel` singleton `Ds4Manager`: sysfs discovery, battery polling, raw HID fallback, hidraw output reports, KConfig persistence |
| `src/ds4plugin.cpp` | QML extension plugin registering `Ds4Manager` under `org.dan2.ds4control 1.0` |
| `qml/qmldir` | QML plugin descriptor, bundled into the package at `contents/plugin/` |
| `package/` | Plasma applet package (`main.qml`, compact/full representations, device card) |
| `tools/ds4ctl.cpp` | Small CLI for inspecting/controlling controllers without the desktop shell |

## Build and install

From Plasma, the widget can be installed through *Add Widgets… → Get New
Widgets → Download New Plasma Widgets* (search for **DS4 Battery & Lightbar**).
To build from source or install the local checkout:

```bash
git clone https://github.com/DanGLVK/DS4KDE.git
cd DS4KDE
./scripts/build.sh        # configure + build; stages build/package and .plasmoid archive
./scripts/install.sh      # installs the self-contained user plasmoid (no root)
```

`scripts/build.sh` compiles the QML plugin and places it inside the widget
package at `contents/plugin/`, so `kpackagetool6` and Get New Widgets install
everything under the user's Plasma data directory without system-wide files or
root privileges. The same run produces
`build/org.dan2.ds4control-0.1.0.plasmoid` for manual installation or store
submission:

```bash
kpackagetool6 --type Plasma/Applet --install build/org.dan2.ds4control-0.1.0.plasmoid
```

The plugin is a compiled native library. A prebuilt package is therefore tied
to the target system's CPU architecture and compatible Qt 6/KF6 ABI; rebuild it
on distributions whose Qt/KF6 versions differ substantially from the build
host. Installing the package does not grant root: the applet runs as the
logged-in user and uses the normal `uaccess` permissions for `/dev/hidraw*`.

Then add the **DS4 Battery & Lightbar** applet from *Add Widgets…*, or preview it with:

```bash
plasmoidviewer -a org.dan2.ds4control
```

CLI usage:

```bash
./build/ds4ctl list
./build/ds4ctl color <deviceId> '#1a6bff'
./build/ds4ctl brightness <deviceId> 200
./build/ds4ctl enabled <deviceId> true
./build/ds4ctl watch
```

`deviceId` is the controller MAC address shown by `ds4ctl list`.

## Uninstall

```bash
./scripts/uninstall.sh
```

This removes the user widget, settings and notification event definitions; it
leaves user-supplied notification WAVs untouched. If an older version of this
project was installed system-wide under
`/usr/lib64/qt6/qml/org/dan2/ds4control`, that stale copy is no longer used by
the package and can be removed separately with administrator rights.

## License

GPL-2.0-or-later — see [LICENSE](LICENSE). Source files carry SPDX
identifiers.
