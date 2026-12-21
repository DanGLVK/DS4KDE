# DS4 Controller — KDE Plasma 6 applet

A Plasma 6 applet to monitor and control Sony DualShock 4 controllers
(including clones that report Sony USB/Bluetooth IDs).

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
  *Entries* → set **DS4 Controller** to *Shown* / *Always shown*. The compact
  icon draws a battery bar under the gamepad icon and pulses while charging.
- **Translations** — English source strings plus Brazilian Portuguese
  (`po/pt_BR.po`, compiled by `scripts/translate.sh` into
  `package/contents/locale/pt_BR/LC_MESSAGES/plasma_applet_org.dan2.ds4control.mo`).\n- **KDE notifications & sounds** — connection, disconnection, charging started
  and fully charged events are sent through `KNotification`, so they appear in
  Plasma's notification popup and history. Connected, charging and fully-charged
  events play custom chimes through KDE's own notification audio (libcanberra):
  `sounds/connected.wav` (derived from "bose connecting sound" by Skardale,
  Freesound #624736, CC0), `sounds/charging.wav`, and `sounds/charged.wav`.
  Event definitions live in `ds4control.notifyrc` (installed to
  `~/.local/share/knotifications6/`); the WAVs are installed to
  `~/.local/share/sounds/ds4control-*.wav` so they can also be picked in
  System Settings → Notifications. No low-battery notification is emitted
  (Plasma's own power management handles that). Test charging/charged with
  `ds4ctl preview charging` / `ds4ctl preview full`. The applet tooltip also
  shows a live summary.

## Clone lightbar workaround

Some cheap DualShock 4 clones treat an all-zero RGB command as "reset" and jump
to maximum brightness instead of turning off. Enable **Clone: stay dim instead
of off** in the controller card (persisted per controller as `minimalOff=true`
in `~/.config/ds4controlrc`); the applet then emits RGB `(0,0,1)`, which those
firmwares render as an almost-dark glow. CLI: `ds4ctl minimaloff <id> true`.

## Architecture

| File | Purpose |
|---|---|
| `src/ds4manager.{h,cpp}` | `QAbstractListModel` singleton `Ds4Manager`: sysfs discovery, battery polling, raw HID fallback, hidraw output reports, KConfig persistence |
| `src/ds4plugin.cpp` | QML extension plugin registering `Ds4Manager` under `org.dan2.ds4control 1.0` |
| `package/` | Plasma applet package (`main.qml`, compact/full representations, device card) |
| `tools/ds4ctl.cpp` | Small CLI for inspecting/controlling controllers without the desktop shell |

## Build and install

```bash
./scripts/build.sh        # configure + build into build/
./scripts/install.sh      # installs QML plugin (pkexec) and user plasmoid
```

Then add the **DS4 Controller** applet from *Add Widgets…*, or preview it with:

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

## License

GPL-2.0-or-later — see [LICENSE](LICENSE). Source files carry SPDX
identifiers; the bundled notification sounds keep their original source
terms (see the features section above).
