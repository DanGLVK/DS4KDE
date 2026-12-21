# KDE Store listing description

DS4 Battery & Lightbar is a Plasma 6 widget for Sony DualShock 4 controllers,
including clones that report Sony USB/Bluetooth IDs. It shows battery and
connection status in your panel or system tray and lets you control the
controller lightbar directly, without root, a background daemon or an install
script.

## Features

- Battery percentage and charging state from the kernel hid-playstation driver,
  with a raw HID fallback for clones not bound to that driver.
- Connection details: Bluetooth or USB, controller MAC address, model detection
  and hotplug updates.
- Lightbar control: preset swatches, custom color picker, brightness slider and
  on/off switch, written directly with native DualShock 4 USB and Bluetooth
  output reports.
- Per-controller persistence: color, brightness and enabled state are saved and
  restored when the controller reconnects.
- Compact panel/system-tray icon with a battery bar and charging pulse, plus a
  detailed popup card.
- Desktop notifications for controller connected, disconnected, charging and
  fully charged events.
- English and Brazilian Portuguese translations.

## Clone controllers

The applet includes workarounds for common DualShock 4 clone quirks:

- An optional "Clone: stay dim instead of off" mode for clones that reset to
  full brightness on RGB (0, 0, 0); it sends RGB (0, 0, 1) instead.
- Keeps the Bluetooth hw_control poll interval (0xC4) that some clones need to
  keep sending full battery reports.
- Infers "Full" after 10 minutes at 100% charging when a clone never reports the
  full-charge state.
- Reads battery bits directly from raw HID reports when no power_supply node is
  present.
- CRC-checks Bluetooth input reports and re-applies failed lightbar writes.

If a clone connects but then stalls or drops input reports, disabling Bluetooth
ERTM on the host often helps. That is a system-level workaround and is not
installed by the applet.

## Installation

Install directly from Plasma: right-click the panel or desktop, choose Add
Widgets, then Get New Widgets > Download New Plasma Widgets, search for
"DS4 Battery & Lightbar" and click Install. Afterward add the widget from the
widget chooser; it can also be enabled in System Settings > System Tray.

The widget package is self-contained. The native QML plugin is bundled inside
the package, so no separate plugin installation, root password, pkexec prompt
or install.sh script is needed.

## Requirements and notes

- Plasma 6 and a DualShock 4 controller supported by the Linux kernel
  (hid-playstation for full battery/lightbar support, with a raw HID fallback
  for clones).
- The prebuilt x86_64 plugin in this package was built against Qt 6.12 and
  KF6 6.33. On distributions with older Qt/KF6 libraries or a different CPU
  architecture, rebuild from the linked source repository before installing.
- Notification sounds are not bundled. Supply your own WAV files at
  ~/.local/share/sounds/ds4control-connected.wav,
  ~/.local/share/sounds/ds4control-charging.wav and
  ~/.local/share/sounds/ds4control-charged.wav, or choose other sounds in
  System Settings > Notifications. Notification event definitions are
  registered automatically by the applet.
- No root access or helper daemon is required. The applet runs as your user and
  uses the normal uaccess permissions for /dev/hidraw*.

## Source and license

Source code and bug reports: https://github.com/DanGLVK/DS4KDE

License: GPL-2.0-or-later
