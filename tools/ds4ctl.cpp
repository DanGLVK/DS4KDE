// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later
// Small CLI around Ds4Manager for testing the applet without Plasma.
// Commands: list (default), watch, color, brightness, enabled, minimaloff,
// preview and selftest.
#include "../src/ds4manager.h"

#include <QColor>
#include <QCoreApplication>
#include <QTextStream>
#include <QTimer>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const QStringList args = app.arguments();
    QTextStream out(stdout);

    // Verify the output-report builders without touching a device.
    if (args.size() >= 2 && args[1] == QLatin1String("selftest")) {
        const QByteArray bt = Ds4Manager::buildOutputReport(5, 10, 20, 30);
        const QByteArray usb = Ds4Manager::buildOutputReport(3, 10, 20, 30);
        out << "bt " << bt.toHex() << "\n";
        out << "usb " << usb.toHex() << "\n";
        return 0;
    }

    Ds4Manager mgr;

    // One line per connected controller, matching the model roles the applet uses.
    auto dump = [&]() {
        for (int i = 0; i < mgr.rowCount(); ++i) {
            const QModelIndex idx = mgr.index(i);
            out << mgr.data(idx, Ds4Manager::IdRole).toString()
                << " | " << mgr.data(idx, Ds4Manager::NameRole).toString()
                << " | " << mgr.data(idx, Ds4Manager::TransportRole).toString()
                << " | batt=" << mgr.data(idx, Ds4Manager::BatteryPercentRole).toInt()
                << " (" << mgr.data(idx, Ds4Manager::BatteryStatusRole).toString() << ")"
                << " | color=" << mgr.data(idx, Ds4Manager::ColorRole).value<QColor>().name()
                << " brightness=" << mgr.data(idx, Ds4Manager::BrightnessRole).toInt()
                << " enabled=" << mgr.data(idx, Ds4Manager::LightbarEnabledRole).toBool()
                << " minimalOff=" << mgr.data(idx, Ds4Manager::MinimalOffRole).toBool()
                << " | hidraw=" << mgr.data(idx, Ds4Manager::HidrawNameRole).toString()
                << " | err=" << mgr.data(idx, Ds4Manager::LastErrorRole).toString()
                << "\n";
        }
        out.flush();
    };

    // Let the initial rescan settle before running the requested command.
    QTimer::singleShot(500, &app, [&]() {
        if (args.size() >= 3 && args[1] == QLatin1String("preview")) {
            mgr.previewNotification(args[2]);
            QTimer::singleShot(1800, &app, [&]() { app.quit(); });
            return;
        }
        if (args.size() >= 4 && args[1] == QLatin1String("color")) {
            const QColor c(args[3]);
            if (!c.isValid()) {
                out << "invalid color: " << args[3] << "\n";
                app.exit(2);
                return;
            }
            mgr.setLightbarColor(args[2], c);
        } else if (args.size() >= 4 && args[1] == QLatin1String("brightness")) {
            mgr.setLightbarBrightness(args[2], args[3].toInt());
        } else if (args.size() >= 4 && args[1] == QLatin1String("enabled")) {
            mgr.setLightbarEnabled(args[2], args[3] != QLatin1String("false") && args[3] != QLatin1String("0"));
        } else if (args.size() >= 4 && args[1] == QLatin1String("minimaloff")) {
            mgr.setMinimalOff(args[2], args[3] != QLatin1String("false") && args[3] != QLatin1String("0"));
        }
        // Keep printing state every 2 s until interrupted.
        if (args.size() >= 2 && args[1] == QLatin1String("watch")) {
            QTimer *t = new QTimer(&app);
            QObject::connect(t, &QTimer::timeout, &app, [&]() {
                out << "---\n";
                dump();
            });
            t->start(2000);
            return;
        }
        QTimer::singleShot(150, &app, [&]() {
            dump();
            app.quit();
        });
    });

    return app.exec();
}
