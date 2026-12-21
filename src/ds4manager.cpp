// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later
#include "ds4manager.h"

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QSaveFile>
#include <QSocketNotifier>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>
#include <KNotification>
#include <KSharedConfig>

#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <unistd.h>

namespace {

const char s_domain[] = "plasma_applet_org.dan2.ds4control";

// KNotification reads its event/sound definitions from the user's
// knotifications6 directory. Keep the file inside the plugin and install it
// on startup so store/KPackage installs do not need a separate install step.
void ensureNotifyrcInstalled()
{
    QFile source(QStringLiteral(":/org/dan2/ds4control/ds4control.notifyrc"));
    if (!source.open(QIODevice::ReadOnly)) {
        qWarning() << "Missing embedded notification configuration" << source.fileName();
        return;
    }
    const QByteArray contents = source.readAll();

    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
        + QStringLiteral("/knotifications6");
    const QString dest = dir + QStringLiteral("/ds4control.notifyrc");

    QFile existing(dest);
    if (existing.open(QIODevice::ReadOnly) && existing.readAll() == contents) {
        return;
    }

    if (!QDir().mkpath(dir)) {
        qWarning() << "Failed to create notification configuration directory" << dir;
        return;
    }
    QSaveFile out(dest);
    if (!out.open(QIODevice::WriteOnly) || out.write(contents) != contents.size() || !out.commit()) {
        qWarning() << "Failed to install notification configuration" << dest << out.errorString();
    }
}

// Translate the kernel power_supply status strings for the UI.
QString batteryStatusLabel(const QString &status)
{
    if (status == QLatin1String("Full")) {
        return i18nd(s_domain, "Full");
    }
    if (status == QLatin1String("Discharging")) {
        return i18nd(s_domain, "Discharging");
    }
    if (status == QLatin1String("Charging")) {
        return i18nd(s_domain, "Charging");
    }
    return i18nd(s_domain, "Unknown");
}

// Some clones stay at "100% charging" forever and never send the "full" code.
// After this long at 100%, treat the battery as full for display/notification.
constexpr qint64 s_inferredFullDelayMs = 10 * 60 * 1000;

// sysfs directories whose changes mean a controller was added or removed.
const QStringList s_watchedDirs = {
    QStringLiteral("/sys/class/hidraw"),
    QStringLiteral("/sys/class/power_supply"),
    QStringLiteral("/sys/class/leds"),
};

// Sysfs attributes are plain text files; these helpers hide the QFile boilerplate.
QString readText(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return QString();
    }
    return QString::fromLocal8Bit(f.readAll()).trimmed();
}

int readInt(const QString &path, bool *ok = nullptr)
{
    bool parsed = false;
    const int value = readText(path).toInt(&parsed);
    if (ok) {
        *ok = parsed;
    }
    return value;
}

// KConfig group names cannot contain ':' or '/', so encode the device id.
QString configGroupFor(const QString &id)
{
    QString g = id;
    g.replace(QLatin1Char(':'), QLatin1Char('-'));
    g.replace(QLatin1Char('/'), QLatin1Char('_'));
    return g;
}

// Linux kernel crc32_le() (reflected polynomial 0xEDB88320, no pre/post inversion).
// Used for the DS4 Bluetooth report CRCs (input seed 0xA1, output seed 0xA2).
quint32 crc32Le(quint32 crc, const char *data, int len)
{
    static quint32 table[256];
    static bool tableReady = false;
    if (!tableReady) {
        for (quint32 i = 0; i < 256; ++i) {
            quint32 c = i;
            for (int k = 0; k < 8; ++k) {
                c = (c & 1) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
            }
            table[i] = c;
        }
        tableReady = true;
    }
    for (int i = 0; i < len; ++i) {
        crc = table[(crc ^ static_cast<unsigned char>(data[i])) & 0xFFu] ^ (crc >> 8);
    }
    return crc;
}

} // namespace

Ds4Manager::Ds4Manager(QObject *parent)
    : QAbstractListModel(parent)
{
    ensureNotifyrcInstalled();

    // inotify gives immediate hotplug events; the poll timer below also refreshes
    // battery values and catches events inotify misses.
    m_watcher = new QFileSystemWatcher(this);
    for (const QString &dir : s_watchedDirs) {
        if (QDir(dir).exists()) {
            m_watcher->addPath(dir);
        }
    }
    connect(m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        m_rescanTimer->start();
    });

    m_rescanTimer = new QTimer(this);
    m_rescanTimer->setSingleShot(true);
    m_rescanTimer->setInterval(200);
    connect(m_rescanTimer, &QTimer::timeout, this, &Ds4Manager::rescan);

    m_pollTimer = new QTimer(this);
    m_pollTimer->setInterval(2000);
    connect(m_pollTimer, &QTimer::timeout, this, &Ds4Manager::rescan);
    m_pollTimer->start();

    connect(this, &QAbstractItemModel::dataChanged, this, &Ds4Manager::summaryChanged);
    connect(this, &Ds4Manager::countChanged, this, &Ds4Manager::summaryChanged);

    rescan();
    m_initialScanDone = true;
}

Ds4Manager::~Ds4Manager()
{
    for (Device &d : m_devices) {
        if (d.rawNotifier) {
            d.rawNotifier->setEnabled(false);
            delete d.rawNotifier;
            d.rawNotifier = nullptr;
        }
        if (d.rawFd >= 0) {
            ::close(d.rawFd);
            d.rawFd = -1;
        }
    }
}

int Ds4Manager::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_devices.size();
}

// USB and Bluetooth are the only buses a DS4 uses.
QString Ds4Manager::transportName(quint8 bus)
{
    switch (bus) {
    case 3:
        return QStringLiteral("usb");
    case 5:
        return QStringLiteral("bluetooth");
    default:
        return QStringLiteral("unknown");
    }
}

// True when the UI should present the battery as full: an inferred full charge
// while charging, or 100% while discharging (the gauge has no higher state).
bool Ds4Manager::showsFull(const Device &d)
{
    return d.batteryKnown && d.batteryPercent >= 100
        && (!d.charging || d.inferredFull);
}

QVariant Ds4Manager::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_devices.size()) {
        return QVariant();
    }
    const Device &d = m_devices.at(index.row());
    switch (role) {
    case IdRole:
        return d.id;
    case MacRole:
        return d.mac;
    case NameRole:
        return d.name;
    case VendorIdRole:
        return d.vendorId;
    case ProductIdRole:
        return d.productId;
    case TransportRole:
        return transportName(d.bus);
    case HidrawNameRole:
        return d.hidrawName;
    case BatteryPercentRole:
        return d.batteryPercent;
    case BatteryStatusRole:
        return showsFull(d) ? QStringLiteral("Full") : d.batteryStatus;
    case ChargingRole:
        return d.inferredFull ? false : d.charging;
    case BatteryKnownRole:
        return d.batteryKnown;
    case KernelDriverRole:
        return d.kernelDriver;
    case LightbarSupportedRole:
        return !d.hidrawPath.isEmpty();
    case ColorRole:
        return d.color;
    case BrightnessRole:
        return d.brightness;
    case LightbarEnabledRole:
        return d.enabled;
    case MinimalOffRole:
        return d.minimalOff;
    case LastErrorRole:
        return d.lastError;
    default:
        return QVariant();
    }
}

QHash<int, QByteArray> Ds4Manager::roleNames() const
{
    return {
        {IdRole, "deviceId"},
        {MacRole, "mac"},
        {NameRole, "deviceName"},
        {VendorIdRole, "vendorId"},
        {ProductIdRole, "productId"},
        {TransportRole, "transport"},
        {HidrawNameRole, "hidrawName"},
        {BatteryPercentRole, "batteryPercent"},
        {BatteryStatusRole, "batteryStatus"},
        {ChargingRole, "charging"},
        {BatteryKnownRole, "batteryKnown"},
        {KernelDriverRole, "kernelDriver"},
        {LightbarSupportedRole, "lightbarSupported"},
        {ColorRole, "lightbarColor"},
        {BrightnessRole, "lightbarBrightness"},
        {LightbarEnabledRole, "lightbarEnabled"},
        {MinimalOffRole, "minimalOff"},
        {LastErrorRole, "lastError"},
    };
}

int Ds4Manager::indexOfId(const QString &id) const
{
    for (int i = 0; i < m_devices.size(); ++i) {
        if (m_devices.at(i).id == id) {
            return i;
        }
    }
    return -1;
}

QVector<Ds4Manager::Device> Ds4Manager::scanDevices()
{
    static const QSet<quint16> ds4Products = {0x05C4, 0x09CC, 0x0BA0};
    static const QSet<quint16> ps5Products = {0x0CE6, 0x0DF2};

    QVector<Device> result;

    // Every DS4 (real or clone) appears as a hidraw node; collect the ones that
    // look like a controller and expose battery/lightbar data.
    const QDir hidrawClass(QStringLiteral("/sys/class/hidraw"));
    const QStringList entries = hidrawClass.entryList(
        QStringList() << QStringLiteral("hidraw*"),
        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::System);

    for (const QString &hname : entries) {
        const QString sysPath = QStringLiteral("/sys/class/hidraw/") + hname;
        const QString deviceDir = QFileInfo(sysPath + QStringLiteral("/device")).canonicalFilePath();
        if (deviceDir.isEmpty()) {
            continue;
        }

        QMap<QString, QString> uevent;
        QFile uf(deviceDir + QStringLiteral("/uevent"));
        if (!uf.open(QIODevice::ReadOnly | QIODevice::Text)) {
            continue;
        }
        // Read all at once: QFile::atEnd() can misbehave on sysfs attributes
        // that report a synthetic size of 4096 and return 0 bytes at EOF.
        const QByteArray ueventData = uf.readAll();
        for (const QByteArray &rawLine : ueventData.split('\n')) {
            const QString line = QString::fromLocal8Bit(rawLine).trimmed();
            const int eq = line.indexOf(QLatin1Char('='));
            if (eq > 0) {
                uevent.insert(line.left(eq), line.mid(eq + 1));
            }
        }

        const QStringList idParts = uevent.value(QStringLiteral("HID_ID")).split(QLatin1Char(':'));
        if (idParts.size() != 3) {
            continue;
        }
        bool okBus = false, okVid = false, okPid = false;
        const quint32 bus = idParts.at(0).toUInt(&okBus, 16);
        const quint32 vid = idParts.at(1).toUInt(&okVid, 16);
        const quint32 pid = idParts.at(2).toUInt(&okPid, 16);
        if (!okBus || !okVid || !okPid) {
            continue;
        }

        // DRIVER is only present for bound devices; fall back to the sysfs symlink.
        QString driver = uevent.value(QStringLiteral("DRIVER"));
        if (driver.isEmpty()) {
            driver = QFileInfo(deviceDir + QStringLiteral("/driver")).symLinkTarget().section(QLatin1Char('/'), -1);
        }
        const bool kernelDriver = (driver == QLatin1String("playstation"));

        // Power supply (provided by hid-playstation)
        QString psName;
        const QDir psDir(deviceDir + QStringLiteral("/power_supply"));
        for (const QString &n : psDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (n.startsWith(QLatin1String("ps-controller-battery-"))) {
                psName = n;
                break;
            }
        }

        // Lightbar LEDs (provided by hid-playstation)
        Device d;
        const QDir ledsDir(deviceDir + QStringLiteral("/leds"));
        for (const QString &n : ledsDir.entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::System)) {
            const QString attr = QStringLiteral("/sys/class/leds/") + n + QStringLiteral("/brightness");
            if (n.endsWith(QLatin1String(":red"))) {
                d.ledRedPath = attr;
            } else if (n.endsWith(QLatin1String(":green"))) {
                d.ledGreenPath = attr;
            } else if (n.endsWith(QLatin1String(":blue"))) {
                d.ledBluePath = attr;
            } else if (n.endsWith(QLatin1String(":global"))) {
                d.ledGlobalPath = attr;
            }
        }

        // Accept known Sony IDs, plus clones that hid-playstation bound and gave
        // a battery and lightbar.
        const bool isKnownDs4 = (vid == 0x054C && ds4Products.contains(static_cast<quint16>(pid)));
        const bool isKernelDs4 = kernelDriver
            && !ps5Products.contains(static_cast<quint16>(pid))
            && !psName.isEmpty()
            && !d.ledRedPath.isEmpty();
        if (!isKnownDs4 && !isKernelDs4) {
            continue;
        }

        d.hidrawName = hname;
        d.hidrawPath = QStringLiteral("/dev/") + hname;
        d.vendorId = static_cast<quint16>(vid);
        d.productId = static_cast<quint16>(pid);
        d.bus = static_cast<quint8>(bus);
        d.kernelDriver = kernelDriver;

        switch (d.productId) {
        case 0x05C4:
            d.name = QStringLiteral("DualShock 4");
            break;
        case 0x09CC:
            d.name = QStringLiteral("DualShock 4 v2");
            break;
        case 0x0BA0:
            d.name = QStringLiteral("DualShock 4 (USB dongle)");
            break;
        default:
            d.name = uevent.value(QStringLiteral("HID_NAME"), QStringLiteral("DualShock 4"));
            break;
        }

        // HID_UNIQ holds the controller MAC for Bluetooth; the power_supply name
        // is a fallback for devices that do not expose it.
        QString mac = uevent.value(QStringLiteral("HID_UNIQ")).toLower();
        if (mac.isEmpty() && !psName.isEmpty()) {
            mac = psName.mid(QStringLiteral("ps-controller-battery-").size());
        }
        d.mac = mac;
        d.id = mac.isEmpty() ? d.hidrawName : mac;

        if (!psName.isEmpty()) {
            d.kernelBattery = true;
            d.powerSupplyPath = QStringLiteral("/sys/class/power_supply/") + psName;
        }

        result.append(d);
    }

    return result;
}

void Ds4Manager::rescan()
{
    // Reconcile the model with sysfs: drop vanished devices, update existing
    // rows in place, insert new ones.
    for (const QString &dir : s_watchedDirs) {
        if (QDir(dir).exists() && !m_watcher->directories().contains(dir)) {
            m_watcher->addPath(dir);
        }
    }

    const QVector<Device> scanned = scanDevices();
    QStringList scannedIds;
    for (const Device &s : scanned) {
        scannedIds << s.id;
    }

    // Drop devices that disappeared
    for (int i = m_devices.size() - 1; i >= 0; --i) {
        if (!scannedIds.contains(m_devices.at(i).id)) {
            const QString removedName = m_devices.at(i).name;
            closeRaw(m_devices[i], false);
            beginRemoveRows(QModelIndex(), i, i);
            m_devices.removeAt(i);
            endRemoveRows();
            emit countChanged();
            if (m_initialScanDone) {
                notify(QStringLiteral("ds4-disconnected"),
                       i18nd(s_domain, "Controller disconnected"),
                       i18nd(s_domain, "%1 disconnected", removedName));
            }
        }
    }

    for (const Device &s : scanned) {
        const int existing = indexOfId(s.id);
        if (existing >= 0) {
            Device &d = m_devices[existing];
            const bool hadKernelBattery = d.kernelBattery;
            const bool hidrawChanged = d.hidrawPath != s.hidrawPath || d.hidrawName != s.hidrawName;
            bool changed = false;
            // Assign only when the value changed, so dataChanged is emitted once
            // per real change.
            auto update = [&changed](auto &field, const auto &value) {
                if (field != value) {
                    field = value;
                    changed = true;
                }
            };
            update(d.name, s.name);
            update(d.hidrawName, s.hidrawName);
            update(d.hidrawPath, s.hidrawPath);
            update(d.bus, s.bus);
            update(d.kernelDriver, s.kernelDriver);
            update(d.powerSupplyPath, s.powerSupplyPath);
            update(d.kernelBattery, s.kernelBattery);
            update(d.ledRedPath, s.ledRedPath);
            update(d.ledGreenPath, s.ledGreenPath);
            update(d.ledBluePath, s.ledBluePath);
            update(d.ledGlobalPath, s.ledGlobalPath);

            if (hidrawChanged) {
                closeRaw(d, true);
                d.rawBatteryValid = false;
            }
            if (d.kernelBattery) {
                closeRaw(d, true);
                d.rawBatteryValid = false;
            } else if ((!hadKernelBattery || hidrawChanged) && d.rawFd < 0) {
                openRaw(d);
            }
            if (!d.kernelBattery && d.rawFd < 0) {
                openRaw(d);
            }
            if (changed) {
                emit dataChanged(index(existing), index(existing));
            }
            if (hidrawChanged) {
                // The hidraw node was replaced (e.g. fast reconnect). Re-apply
                // the saved lightbar state to the new node, including a delayed
                // pass in case the controller was not ready yet.
                applyLightbar(existing);
                reapplyLightbarLater(d.id, 700, 2);
                reapplyLightbarLater(d.id, 2000, 2);
            }
            continue;
        }

        // New device: load saved settings (or seed from the kernel LEDs) before
        // exposing the row.
        Device nd = s;
        const bool hadConfig = loadConfig(nd);
        if (!hadConfig) {
            initFromKernelLeds(nd);
        }

        beginInsertRows(QModelIndex(), m_devices.size(), m_devices.size());
        m_devices.append(nd);
        endInsertRows();
        emit countChanged();

        const int row = m_devices.size() - 1;
        if (!m_devices[row].kernelBattery) {
            openRaw(m_devices[row]);
        }
        if (hadConfig) {
            applyLightbar(row);
            // The kernel driver may send its own default lightbar report while
            // probing/initializing the controller, which can overwrite our
            // first write. Re-apply once on the next event loop turn. If the
            // write fails (e.g. the HID connection is still settling), retry
            // with a short backoff as well.
            reapplyLightbarLater(m_devices[row].id, 700, 2);
            reapplyLightbarLater(m_devices[row].id, 2000, 2);
        } else if (!m_devices[row].lastError.isEmpty()) {
            emit dataChanged(index(row), index(row), {LastErrorRole});
        }
        if (m_initialScanDone) {
            const Device &added = m_devices.at(row);
            notify(QStringLiteral("ds4-connected"),
                   i18nd(s_domain, "Controller connected"),
                   i18nd(s_domain, "%1 connected via %2", added.name,
                         added.bus == 5 ? QStringLiteral("Bluetooth") : QStringLiteral("USB")));
        }
    }

    refreshBattery();

    // Clones may never report the full code; promote a sustained 100% charge.
    for (int i = 0; i < m_devices.size(); ++i) {
        updateInferredFull(i);
    }
}

// Read the kernel power_supply values for every controller.
void Ds4Manager::refreshBattery()
{
    for (int i = 0; i < m_devices.size(); ++i) {
        Device &d = m_devices[i];
        if (!d.kernelBattery || d.powerSupplyPath.isEmpty()) {
            continue;
        }
        bool okCap = false;
        const int pct = readInt(d.powerSupplyPath + QStringLiteral("/capacity"), &okCap);
        const QString status = readText(d.powerSupplyPath + QStringLiteral("/status"));
        const bool charging = (status.compare(QLatin1String("Charging"), Qt::CaseInsensitive) == 0);
        const bool known = okCap && pct >= 0;
        applyBatteryState(i, okCap ? pct : -1,
                          status.isEmpty() ? QStringLiteral("Unknown") : status,
                          charging, known);
    }
}

// No saved config: mirror the kernel's current LED state so the UI starts in sync.
void Ds4Manager::initFromKernelLeds(Device &d)
{
    bool okR = false, okG = false, okB = false;
    const int r = readInt(d.ledRedPath, &okR);
    const int g = readInt(d.ledGreenPath, &okG);
    const int b = readInt(d.ledBluePath, &okB);
    if (okR && okG && okB) {
        d.color = QColor(qBound(0, r, 255), qBound(0, g, 255), qBound(0, b, 255));
    }
    bool okGlobal = false;
    const int global = readInt(d.ledGlobalPath, &okGlobal);
    if (okGlobal) {
        d.enabled = global > 0;
    }
    d.brightness = 255;
}

// Per-controller settings live under [Devices][<id with ':' and '/'>].
bool Ds4Manager::loadConfig(Device &d)
{
    KSharedConfigPtr cfg = KSharedConfig::openConfig(QStringLiteral("ds4controlrc"));
    KConfigGroup devices(cfg, QStringLiteral("Devices"));
    KConfigGroup g = devices.group(configGroupFor(d.id));
    if (!g.hasKey(QStringLiteral("color"))) {
        return false;
    }
    const QColor c = QColor(g.readEntry(QStringLiteral("color"), QStringLiteral("#0000ff")));
    if (c.isValid()) {
        d.color = c;
    }
    d.brightness = qBound(0, g.readEntry(QStringLiteral("brightness"), 255), 255);
    d.enabled = g.readEntry(QStringLiteral("enabled"), true);
    d.minimalOff = g.readEntry(QStringLiteral("minimalOff"), false);
    return true;
}

// Persist immediately: the controller can disconnect at any moment.
void Ds4Manager::saveConfig(const Device &d) const
{
    KSharedConfigPtr cfg = KSharedConfig::openConfig(QStringLiteral("ds4controlrc"));
    KConfigGroup devices(cfg, QStringLiteral("Devices"));
    KConfigGroup g = devices.group(configGroupFor(d.id));
    g.writeEntry(QStringLiteral("color"), d.color.name(QColor::HexRgb));
    g.writeEntry(QStringLiteral("brightness"), d.brightness);
    g.writeEntry(QStringLiteral("enabled"), d.enabled);
    g.writeEntry(QStringLiteral("minimalOff"), d.minimalOff);
    cfg->syncNow();
}

// Re-apply the lightbar after delays: the pad may still be settling after
// connect and ignore early writes.
void Ds4Manager::reapplyLightbarLater(const QString &id, int delayMs, int remainingRetries)
{
    QTimer::singleShot(delayMs, this, [this, id, remainingRetries]() {
        const int row = indexOfId(id);
        // The device may have disappeared before the retry.
        if (row < 0) {
            return;
        }
        applyLightbar(row);
        // Retry only when the write failed, e.g. the device was not ready yet.
        if (!m_devices.at(row).lastError.isEmpty() && remainingRetries > 0) {
            reapplyLightbarLater(id, 500, remainingRetries - 1);
        }
    });
}

// Scale the configured color by brightness and send it as an output report.
void Ds4Manager::applyLightbar(int row)
{
    if (row < 0 || row >= m_devices.size()) {
        return;
    }
    Device &d = m_devices[row];
    if (d.hidrawPath.isEmpty()) {
        d.lastError = QStringLiteral("No hidraw device available");
        emit dataChanged(index(row), index(row), {LastErrorRole});
        return;
    }

    int r = d.enabled ? qRound(d.color.red() * d.brightness / 255.0) : 0;
    int g = d.enabled ? qRound(d.color.green() * d.brightness / 255.0) : 0;
    int b = d.enabled ? qRound(d.color.blue() * d.brightness / 255.0) : 0;
    // Some clone firmwares treat RGB(0,0,0) as "reset to default" and jump to
    // maximum brightness. When the user enables the clone workaround, send a
    // single blue step instead, which these pads render as an almost-dark glow.
    if (d.minimalOff && r == 0 && g == 0 && b == 0) {
        b = 1;
    }
    const QByteArray report = buildOutputReport(d.bus, r, g, b);

    // One-shot fd: an output report is a single write.
    const QByteArray path = QFile::encodeName(d.hidrawPath);
    const int fd = ::open(path.constData(), O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        d.lastError = QStringLiteral("Cannot open %1: %2")
                          .arg(d.hidrawPath, QString::fromLocal8Bit(std::strerror(errno)));
        emit dataChanged(index(row), index(row), {ColorRole, BrightnessRole, LightbarEnabledRole, MinimalOffRole, LastErrorRole});
        return;
    }
    ssize_t written = 0;
    do {
        written = ::write(fd, report.constData(), static_cast<size_t>(report.size()));
    } while (written < 0 && errno == EINTR);
    const int err = (written < 0) ? errno : 0;
    ::close(fd);

    if (written != report.size()) {
        d.lastError = QStringLiteral("Failed to write lightbar report: %1")
                          .arg(err ? QString::fromLocal8Bit(std::strerror(err)) : QStringLiteral("short write"));
    } else {
        d.lastError.clear();
    }
    emit dataChanged(index(row), index(row), {ColorRole, BrightnessRole, LightbarEnabledRole, MinimalOffRole, LastErrorRole});
}

QByteArray Ds4Manager::buildOutputReport(quint8 bus, int red, int green, int blue)
{
    const char r = static_cast<char>(qBound(0, red, 255));
    const char g = static_cast<char>(qBound(0, green, 255));
    const char b = static_cast<char>(qBound(0, blue, 255));

    if (bus == 5) { // Bluetooth
        QByteArray report(78, '\0');
        report[0] = static_cast<char>(0x11); // DS4_OUTPUT_REPORT_BT
        // HWCTL_HID | HWCTL_CRC32 | poll interval 4ms (matches hid-playstation's
        // DS4_BT_DEFAULT_POLL_INTERVAL_MS). Sending 0 here makes some clones
        // fall back to the 10-byte minimal 0x01 report, which carries no
        // battery data and leaves the kernel's battery status frozen.
        report[1] = static_cast<char>(0x80 | 0x40 | 0x04);
        report[2] = static_cast<char>(0x00); // audio_control
        report[3] = static_cast<char>(0x03); // valid_flag0: MOTOR | LED
        report[4] = static_cast<char>(0x00);
        report[5] = static_cast<char>(0x00);
        report[6] = static_cast<char>(0x00); // motor_right
        report[7] = static_cast<char>(0x00); // motor_left
        report[8] = r;
        report[9] = g;
        report[10] = b;
        report[11] = static_cast<char>(0x00); // blink_on
        report[12] = static_cast<char>(0x00); // blink_off
        const char seed = static_cast<char>(0xA2); // PS_OUTPUT_CRC32_SEED
        quint32 crc = crc32Le(0xFFFFFFFFu, &seed, 1);
        crc = crc32Le(crc, report.constData(), 74);
        crc = ~crc;
        report[74] = static_cast<char>(crc & 0xFF);
        report[75] = static_cast<char>((crc >> 8) & 0xFF);
        report[76] = static_cast<char>((crc >> 16) & 0xFF);
        report[77] = static_cast<char>((crc >> 24) & 0xFF);
        return report;
    }

    // USB
    QByteArray report(32, '\0');
    report[0] = static_cast<char>(0x05); // DS4_OUTPUT_REPORT_USB
    report[1] = static_cast<char>(0x03); // valid_flag0: MOTOR | LED
    report[2] = static_cast<char>(0x00);
    report[3] = static_cast<char>(0x00);
    report[4] = static_cast<char>(0x00); // motor_right
    report[5] = static_cast<char>(0x00); // motor_left
    report[6] = r;
    report[7] = g;
    report[8] = b;
    report[9] = static_cast<char>(0x00);
    report[10] = static_cast<char>(0x00);
    return report;
}

// Each setter updates the row, persists it and re-writes the lightbar.
void Ds4Manager::setLightbarColor(const QString &id, const QColor &color)
{
    const int row = indexOfId(id);
    if (row < 0 || !color.isValid()) {
        return;
    }
    m_devices[row].color = color;
    saveConfig(m_devices.at(row));
    applyLightbar(row);
}

void Ds4Manager::setLightbarBrightness(const QString &id, int brightness)
{
    const int row = indexOfId(id);
    if (row < 0) {
        return;
    }
    m_devices[row].brightness = qBound(0, brightness, 255);
    saveConfig(m_devices.at(row));
    applyLightbar(row);
}

void Ds4Manager::setLightbarEnabled(const QString &id, bool enabled)
{
    const int row = indexOfId(id);
    if (row < 0) {
        return;
    }
    m_devices[row].enabled = enabled;
    saveConfig(m_devices.at(row));
    applyLightbar(row);
}

void Ds4Manager::setMinimalOff(const QString &id, bool enabled)
{
    const int row = indexOfId(id);
    if (row < 0) {
        return;
    }
    m_devices[row].minimalOff = enabled;
    saveConfig(m_devices.at(row));
    applyLightbar(row);
}

// Entry point for ds4ctl and QML to force a rescan.
void Ds4Manager::refresh()
{
    rescan();
}

// Clones the kernel driver did not handle have no power_supply, so read their
// input reports directly.
void Ds4Manager::openRaw(Device &d)
{
    if (d.rawFd >= 0 || d.kernelBattery || d.hidrawPath.isEmpty()) {
        return;
    }
    const int fd = ::open(QFile::encodeName(d.hidrawPath).constData(), O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        d.lastError = QStringLiteral("Cannot open %1 for reading: %2")
                          .arg(d.hidrawPath, QString::fromLocal8Bit(std::strerror(errno)));
        return;
    }
    d.rawFd = fd;
    d.rawNotifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
    const QString id = d.id;
    connect(d.rawNotifier, &QSocketNotifier::activated, this,
            [this, id](QSocketDescriptor, QSocketNotifier::Type) { onRawReadable(id); });
}

// Stop watching before closing the fd.
void Ds4Manager::closeRaw(Device &d, bool deferred)
{
    if (d.rawNotifier) {
        d.rawNotifier->setEnabled(false);
        if (deferred) {
            d.rawNotifier->deleteLater();
        } else {
            delete d.rawNotifier;
        }
        d.rawNotifier = nullptr;
    }
    if (d.rawFd >= 0) {
        ::close(d.rawFd);
        d.rawFd = -1;
    }
}

// Drain non-blocking reads; an error means the device is gone.
void Ds4Manager::onRawReadable(const QString &id)
{
    const int row = indexOfId(id);
    if (row < 0) {
        return;
    }
    Device &d = m_devices[row];
    if (d.rawFd < 0) {
        return;
    }
    for (;;) {
        unsigned char buf[128];
        const ssize_t n = ::read(d.rawFd, buf, sizeof(buf));
        if (n > 0) {
            parseRawReport(row, buf, static_cast<int>(n));
        } else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            break;
        } else if (n < 0 && errno == EINTR) {
            continue;
        } else {
            closeRaw(d, true);
            break;
        }
    }
}

// Decode battery bits from a raw DS4 input report. Offsets match the kernel:
// USB 0x01 has status[0] at byte 30, Bluetooth 0x11 at byte 32.
void Ds4Manager::parseRawReport(int row, const unsigned char *data, int len)
{
    if (len < 1) {
        return;
    }
    const quint8 reportId = data[0];
    int offset = -1;
    if (reportId == 0x01 && len >= 32) {
        offset = 30; // USB full report (report id + 3 bytes status at common offset 29)
    } else if (reportId == 0x11 && len >= 34) {
        // Bluetooth reports end with a CRC32 (seed 0xA1) over the rest of the
        // report. Clones occasionally emit corrupted reports; without this
        // check a corrupted status byte can look like a huge battery jump.
        if (len >= 8) {
            const quint32 expected = quint32(data[len - 4])
                | (quint32(data[len - 3]) << 8)
                | (quint32(data[len - 2]) << 16)
                | (quint32(data[len - 1]) << 24);
            const char seed = static_cast<char>(0xA1); // PS_INPUT_CRC32_SEED
            quint32 crc = crc32Le(0xFFFFFFFFu, &seed, 1);
            crc = crc32Le(crc, reinterpret_cast<const char *>(data), len - 4);
            if (~crc != expected) {
                return;
            }
        }
        offset = 32; // Bluetooth full report (3 byte header + common offset 29)
    }
    if (offset < 0) {
        return;
    }

    // Bit 4 is cable/charging; the low nibble is the controller's 4-bit level.
    const quint8 status0 = data[offset];
    const bool cable = (status0 & 0x10) != 0;
    const int level = status0 & 0x0F;
    int pct = 0;
    bool charging = false;
    QString status;
    if (cable) {
        if (level < 10) {
            pct = level * 10 + 5;
            charging = true;
            status = QStringLiteral("Charging");
        } else if (level == 10) {
            pct = 100;
            charging = true;
            status = QStringLiteral("Charging");
        } else if (level == 11) {
            pct = 100;
            status = QStringLiteral("Full");
        } else {
            pct = 0;
            status = QStringLiteral("Unknown");
        }
    } else {
        pct = (level < 10) ? level * 10 + 5 : 100;
        status = QStringLiteral("Discharging");
    }

    Device &d = m_devices[row];
    if (d.rawBatteryValid && d.batteryPercent == pct && d.charging == charging
        && d.batteryStatus == status && d.batteryKnown) {
        return;
    }
    d.rawBatteryValid = true;
    const bool hadError = !d.lastError.isEmpty();
    d.lastError.clear();
    applyBatteryState(row, pct, status, charging, true);
    if (hadError) {
        emit dataChanged(index(row), index(row), {LastErrorRole});
    }
}

// One-line description used by the applet tooltip.
QString Ds4Manager::summaryText() const
{
    if (m_devices.isEmpty()) {
        return i18nd(s_domain, "No controller connected");
    }
    const Device &d = m_devices.first();
    QStringList parts;
    parts << d.name;
    if (d.batteryKnown) {
        parts << QStringLiteral("%1%").arg(d.batteryPercent);
        if (showsFull(d)) {
            parts << batteryStatusLabel(QStringLiteral("Full"));
        } else if (d.charging) {
            parts << i18nd(s_domain, "Charging");
        } else if (!d.batteryStatus.isEmpty() && d.batteryStatus != QLatin1String("Unknown")) {
            parts << batteryStatusLabel(d.batteryStatus);
        }
    } else {
        parts << i18nd(s_domain, "Battery unknown");
    }
    QString text = parts.join(QStringLiteral(" · "));
    if (m_devices.size() > 1) {
        text += QStringLiteral(" (+%1)").arg(m_devices.size() - 1);
    }
    return text;
}

// Promote a stable 100% charging state to "Full" when the controller never
// sends the full code itself. Runs on every rescan, so it also covers raw
// fallback devices whose report values do not change.
void Ds4Manager::updateInferredFull(int row)
{
    if (row < 0 || row >= m_devices.size()) {
        return;
    }
    Device &d = m_devices[row];
    const bool candidate = d.batteryKnown && d.charging && d.batteryPercent >= 100;

    if (!candidate) {
        d.fullTimer.invalidate();
        if (d.inferredFull) {
            d.inferredFull = false;
            emit dataChanged(index(row), index(row), {BatteryStatusRole, ChargingRole});
        }
        return;
    }

    if (!d.fullTimer.isValid()) {
        d.fullTimer.start();
        return;
    }
    if (d.inferredFull || d.fullTimer.elapsed() < s_inferredFullDelayMs) {
        return;
    }

    d.inferredFull = true;
    emit dataChanged(index(row), index(row), {BatteryStatusRole, ChargingRole});
    if (m_initialScanDone && !d.fullNotified) {
        d.fullNotified = true;
        notify(QStringLiteral("ds4-full"),
               i18nd(s_domain, "Controller fully charged"),
               i18nd(s_domain, "%1 battery is full", d.name));
    }
}

// Update the row only when values changed, then emit transition notifications.
void Ds4Manager::applyBatteryState(int row, int pct, const QString &status, bool charging, bool known)
{
    if (row < 0 || row >= m_devices.size()) {
        return;
    }
    Device &d = m_devices[row];
    if (d.batteryPercent == pct && d.batteryStatus == status && d.charging == charging
        && d.batteryKnown == known) {
        return;
    }
    const bool wasKnown = d.batteryKnown;
    const bool wasCharging = d.charging;
    const QString oldStatus = d.batteryStatus;
    d.batteryPercent = pct;
    d.batteryStatus = status;
    d.charging = charging;
    d.batteryKnown = known;
    emit dataChanged(index(row), index(row),
                     {BatteryPercentRole, BatteryStatusRole, ChargingRole, BatteryKnownRole});

    // No notifications for the initial scan or for unknown battery values.
    if (!m_initialScanDone || !wasKnown || !known) {
        return;
    }

    if (charging && !wasCharging) {
        d.fullNotified = false;
        notify(QStringLiteral("ds4-charging"),
               i18nd(s_domain, "Controller charging"),
               i18nd(s_domain, "%1 is now charging (%2%)", d.name, pct));
    }
    if (!charging && status == QLatin1String("Full") && oldStatus != QLatin1String("Full") && !d.fullNotified) {
        d.fullNotified = true;
        notify(QStringLiteral("ds4-full"),
               i18nd(s_domain, "Controller fully charged"),
               i18nd(s_domain, "%1 battery is full", d.name));
    }
    if (!charging && status != QLatin1String("Full")) {
        d.fullNotified = false;
    }
}

// Let Plasma own popups, history and sounds via KNotification.
void Ds4Manager::notify(const QString &eventId, const QString &title, const QString &text)
{
    KNotification::event(eventId, title, text, QStringLiteral("input-gaming"),
                         KNotification::CloseOnTimeout, QStringLiteral("ds4control"));
}

// Test helper for the ds4ctl preview command; uses the first controller when available.
void Ds4Manager::previewNotification(const QString &kind)
{
    const QString name = m_devices.isEmpty() ? QStringLiteral("DualShock 4 v2") : m_devices.first().name;
    const int pct = (!m_devices.isEmpty() && m_devices.first().batteryKnown) ? m_devices.first().batteryPercent : 85;
    if (kind == QLatin1String("charging")) {
        notify(QStringLiteral("ds4-charging"),
               i18nd(s_domain, "Controller charging"),
               i18nd(s_domain, "%1 is now charging (%2%)", name, pct));
    } else if (kind == QLatin1String("full") || kind == QLatin1String("charged")) {
        notify(QStringLiteral("ds4-full"),
               i18nd(s_domain, "Controller fully charged"),
               i18nd(s_domain, "%1 battery is full", name));
    }
}
