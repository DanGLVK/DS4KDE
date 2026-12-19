#include "ds4manager.h"

#include <QJSEngine>
#include <QQmlEngine>
#include <QtQml/qqmlextensionplugin.h>

class Ds4ControlPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterSingletonType<Ds4Manager>(
            uri, 1, 0, "Ds4Manager",
            [](QQmlEngine *, QJSEngine *) -> QObject * { return new Ds4Manager(); });
    }
};

#include "ds4plugin.moc"
