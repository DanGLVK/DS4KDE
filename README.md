# DS4 Battery & Lightbar — KDE Plasma 6 applet

A Plasma 6 applet to monitor and control Sony DualShock 4 controllers,
including clones that report Sony USB/Bluetooth IDs.

Source and bug reports: <https://github.com/DanGLVK/DS4KDE>

## Features

- **Battery and charging status** — read from the kernel `hid-playstation`
  driver, with a raw HID fallback for clones without a `power_supply` node.
- **Connection details** — Bluetooth or USB, controller MAC address, model
  detection and automatic hotplug handling.
- **Lightbar control** — preset colors, custom color, brightness and on/off.
  Writes DS4 reports directly to `/dev/hidrawN` without root or a daemon.
- **Persistence** — per-controller color, brightness and enabled state are
  saved in `~/.config/ds4controlrc` and restored on reconnect.
- **Panel and system tray** — compact icon with battery bar and charging
  pulse, plus an adaptive controller popup. To show it in the tray, use
  *Configure System Tray… → Entries*.
- **KDE notifications** — connect, disconnect, charging and fully charged
  events. Event definitions are installed automatically.
- **Translations** — English and Brazilian Portuguese.

Notification sounds are not bundled. To enable them, provide:

- `~/.local/share/sounds/ds4control-connected.wav`
- `~/.local/share/sounds/ds4control-charging.wav`
- `~/.local/share/sounds/ds4control-charged.wav`

You can also choose different sounds in *System Settings → Notifications*.
Test charging and charged notifications with `ds4ctl preview charging` and
`ds4ctl preview full`.

## Clone controller support

Clones that report Sony IDs can behave differently. The applet handles the
common quirks:

- **Stay dim instead of off** — optional mode that sends RGB `(0,0,1)`
  instead of `(0,0,0)` for clones that reset to full brightness on black.
- **Bluetooth poll interval** — keeps the `0xC4` control byte clones need
  for full battery reports.
- **Inferred full charge** — after 10 minutes at 100% while charging, promotes
  the state to **Full** for clones that never report it.
- **Raw HID fallback** — reads battery data from raw input reports when no
  kernel battery node exists.
- **CRC checking and retries** — filters corrupt Bluetooth reports and
  re-applies saved lightbar state on reconnect.

If a clone connects but stalls or drops input reports, disabling Bluetooth
ERTM often helps. Add this to `/etc/modprobe.d/bluetooth-ertm.conf` and
reload Bluetooth or reboot:

```
options bluetooth disable_ertm=1
```

This is a system-level workaround and is not installed by the applet.

## Build and install

The easiest way is from Plasma: *Add Widgets… → Get New Widgets → Download
New Plasma Widgets* and search for **DS4 Battery & Lightbar**.

To build and install locally:

```bash
git clone https://github.com/DanGLVK/DS4KDE.git
cd DS4KDE
./scripts/build.sh        # builds package and .plasmoid archive
./scripts/install.sh      # installs for the current user (no root)
plasmoidviewer -a org.dan2.ds4control
```

The native QML plugin is bundled inside the package. The prebuilt plugin is
architecture-specific and tied to its Qt 6/KF6 build; rebuild it if your
distribution has substantially different Qt/KF6 versions.

To install the built archive manually:

```bash
kpackagetool6 --type Plasma/Applet --install build/org.dan2.ds4control-0.1.0.plasmoid
```

Then add **DS4 Battery & Lightbar** from *Add Widgets…*.

### CLI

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

This removes the user widget, its settings and notification definitions, while
leaving your notification WAV files untouched.

## License

GPL-2.0-or-later — see [LICENSE](LICENSE).
