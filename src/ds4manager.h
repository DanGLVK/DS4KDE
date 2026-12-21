// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QAbstractListModel>
#include <QColor>
#include <QElapsedTimer>
#include <QVector>

class QFileSystemWatcher;
class QSocketNotifier;
class QTimer;

/**
 * List model of connected DualShock 4 controllers, exposed to QML as the
 * Ds4Manager singleton.
 *
 * One row is created per controller hidraw node. Rows carry identity, battery
 * and lightbar state; lightbar settings are persisted per controller in
 * ~/.config/ds4controlrc and re-applied when a controller reconnects.
 */
class Ds4Manager : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QString summaryText READ summaryText NOTIFY summaryChanged)

public:
    // Roles exposed to QML; keep in sync with roleNames().
    enum Roles {
        IdRole = Qt::UserRole + 1,
        MacRole,
        NameRole,
        VendorIdRole,
        ProductIdRole,
        TransportRole,
        HidrawNameRole,
        BatteryPercentRole,
        BatteryStatusRole,
        ChargingRole,
        BatteryKnownRole,
        KernelDriverRole,
        LightbarSupportedRole,
        ColorRole,
        BrightnessRole,
        LightbarEnabledRole,
        MinimalOffRole,
        LastErrorRole
    };
    Q_ENUM(Roles)

    explicit Ds4Manager(QObject *parent = nullptr);
    ~Ds4Manager() override;

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return m_devices.size(); }
    QString summaryText() const;

    // Lightbar setters update the model, persist to ds4controlrc and write the device.
    Q_INVOKABLE void setLightbarColor(const QString &id, const QColor &color);
    Q_INVOKABLE void setLightbarBrightness(const QString &id, int brightness);
    Q_INVOKABLE void setLightbarEnabled(const QString &id, bool enabled);
    Q_INVOKABLE void setMinimalOff(const QString &id, bool enabled);
    // Replays a notification sound for testing without a battery transition.
    Q_INVOKABLE void previewNotification(const QString &kind);
    // Forces an immediate sysfs rescan (usually runs every 2 s).
    Q_INVOKABLE void refresh();

    // Builds a DS4 output report (USB 0x05 / Bluetooth 0x11 + CRC32) for the given bus.
    static QByteArray buildOutputReport(quint8 bus, int red, int green, int blue);

signals:
    void countChanged();
    void summaryChanged();

private:
    // Runtime state for one connected controller.
    struct Device {
        QString id;
        QString mac;
        QString name;
        QString hidrawName;
        QString hidrawPath;
        quint16 vendorId = 0;
        quint16 productId = 0;
        quint8 bus = 0;
        bool kernelDriver = false;
        bool kernelBattery = false;
        QString powerSupplyPath;
        QString ledRedPath;
        QString ledGreenPath;
        QString ledBluePath;
        QString ledGlobalPath;
        int batteryPercent = -1;
        QString batteryStatus = QStringLiteral("Unknown");
        bool charging = false;
        bool batteryKnown = false;
        QColor color = QColor(0, 0, 255);
        int brightness = 255;
        bool enabled = true;
        bool minimalOff = false;
        int rawFd = -1; // input-report fallback when there is no kernel battery
        QSocketNotifier *rawNotifier = nullptr;
        bool rawBatteryValid = false;
        QElapsedTimer fullTimer; // time spent at 100% while charging
        bool inferredFull = false;
        bool fullNotified = false;
        QString lastError;
    };

    static QVector<Device> scanDevices();
    static QString transportName(quint8 bus);
    static bool showsFull(const Device &d);

    int indexOfId(const QString &id) const;
    void rescan();
    void refreshBattery();
    void initFromKernelLeds(Device &d);
    bool loadConfig(Device &d);
    void saveConfig(const Device &d) const;
    void applyLightbar(int row);
    void reapplyLightbarLater(const QString &id, int delayMs, int remainingRetries);
    void openRaw(Device &d);
    void closeRaw(Device &d, bool deferred);
    void onRawReadable(const QString &id);
    void parseRawReport(int row, const unsigned char *data, int len);
    void applyBatteryState(int row, int pct, const QString &status, bool charging, bool known);
    void updateInferredFull(int row);
    void notify(const QString &eventId, const QString &title, const QString &text);
    // Suppresses connect notifications for devices present at startup.
    bool m_initialScanDone = false;

    QVector<Device> m_devices;
    QFileSystemWatcher *m_watcher = nullptr;
    QTimer *m_rescanTimer = nullptr;
    QTimer *m_pollTimer = nullptr;
};
