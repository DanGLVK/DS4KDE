# KDE Store listing copy

## Name

DS4 Battery & Lightbar

## Short summary

Monitor and control DualShock 4 battery, connection status and lightbar directly from your Plasma 6 panel.

## Description

DS4 Battery & Lightbar is a native Plasma 6 applet for Sony DualShock 4 controllers, including clones that report Sony USB or Bluetooth IDs. It keeps battery, charging and connection status visible in your panel or system tray and puts lightbar controls one click away — without root, a background daemon or a separate plugin installation.

The controller card adapts to the space available. On shorter or narrower popups it progressively hides secondary controls, keeping the most important information and controls visible down to a compact status header. The empty state scales its icon and text to fit short popups as well.

### Features

- Battery percentage and charging state from the kernel hid-playstation driver, with a raw HID fallback for clones that are not bound to that driver.
- Connection details: Bluetooth or USB, controller MAC address, model detection and hotplug updates.
- Lightbar control: preset swatches, custom color picker, brightness slider and on/off switch, written directly with native DualShock 4 USB and Bluetooth output reports.
- Per-controller persistence: color, brightness and enabled state are saved and restored when the controller reconnects.
- Compact panel/system-tray icon with a battery bar and charging pulse, plus a detailed popup card.
- Adaptive popup layout: controls collapse progressively on smaller sizes, with no clipped cards or placeholder text.
- Desktop notifications for controller connected, disconnected, charging and fully charged events.
- English and Brazilian Portuguese translations.

### Clone controller support

Cheap DualShock 4 clones report Sony IDs but often behave differently. The applet includes workarounds for the common cases:

- Optional **Clone: stay dim instead of off** mode for clones that reset to full brightness on RGB (0, 0, 0); it sends RGB (0, 0, 1) instead.
- Keeps the Bluetooth hw_control poll interval (0xC4) that some clones need for full battery reports.
- Infers "Full" after 10 minutes at 100% charging when a clone never reports the full-charge state.
- Reads battery bits directly from raw HID reports when no power_supply node is present.
- CRC-checks Bluetooth input reports and re-applies failed lightbar writes.

If a clone connects but then stalls or drops input reports, disabling Bluetooth ERTM on the host often helps. That is a system-level workaround and is not installed by the applet.

### Installation

Install directly from Plasma: right-click the panel or desktop, choose **Add Widgets**, then **Get New Widgets > Download New Plasma Widgets**, search for **DS4 Battery & Lightbar** and click **Install**. Afterward add the widget from the widget chooser; it can also be enabled in **System Settings > System Tray**.

The widget package is self-contained. The native QML plugin is bundled inside the package, so no separate plugin installation, root password, pkexec prompt or install script is needed.

### Requirements and notes

- Plasma 6 and a DualShock 4 controller supported by the Linux kernel (hid-playstation for full battery/lightbar support, with a raw HID fallback for clones).
- The prebuilt x86_64 plugin in this package was built against Qt 6.12 and KF6 6.33. On distributions with older Qt/KF6 libraries or a different CPU architecture, rebuild from the linked source repository before installing.
- Notification sounds are not bundled. Supply your own WAV files at ~/.local/share/sounds/ds4control-connected.wav, ~/.local/share/sounds/ds4control-charging.wav and ~/.local/share/sounds/ds4control-charged.wav, or choose other sounds in **System Settings > Notifications**. Notification event definitions are registered automatically by the applet.
- No root access or helper daemon is required. The applet runs as your user and uses the normal uaccess permissions for /dev/hidraw*.

### Source and license

Source code and bug reports: https://github.com/DanGLVK/DS4KDE

License: GPL-2.0-or-later

## Changelog

### 0.1.1

- Keep the open applet popup in place when arrow keys are pressed; arrow keys no longer shift it offscreen from the panel or system tray.
- Simplify the README and add masked screenshots for the store listing.

### 0.1.0

- Initial public release.
- Battery, charging and connection status for DualShock 4 controllers and clones.
- Full lightbar control with presets, custom color, brightness and on/off.
- Per-controller persistence and automatic re-apply on reconnect.
- Compact tray icon with battery bar and charging pulse.
- Adaptive controller card that progressively collapses controls at smaller popup sizes.
- Responsive empty-state placeholder that fits short and narrow popups without clipping.
- Clone workarounds for dim-off behavior, Bluetooth poll interval, inferred full charge, raw HID fallback and corrupted reports.
- KDE notifications for connection, disconnection and charging events.
- English and Brazilian Portuguese translations.

## Screenshot files

- `assets/screenshots/01-full.png` — full controller card with all lightbar controls (1000×410).
- `assets/screenshots/02-adaptive.png` — smaller popup with secondary controls collapsed (1000×322).
- `assets/screenshots/03-tiny.png` — compact status header with direct lightbar toggle (1000×178).
