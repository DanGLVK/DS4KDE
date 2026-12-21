// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later
#include "ds4manager.h"

#include <QJSEngine>
#include <QQmlEngine>
#include <QtQml/qqmlextensionplugin.h>

// QML extension plugin: exposes Ds4Manager as a singleton in the
// org.dan2.ds4control import.
class Ds4ControlPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override
    {
        // One manager instance per QML engine; QML accesses it as Ds4Manager.
        qmlRegisterSingletonType<Ds4Manager>(
            uri, 1, 0, "Ds4Manager",
            [](QQmlEngine *, QJSEngine *) -> QObject * { return new Ds4Manager(); });
    }
};

#include "ds4plugin.moc"
