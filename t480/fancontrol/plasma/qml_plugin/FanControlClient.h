#pragma once

#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

class QDBusPendingCallWatcher;

class FanControlClient : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool activePolling READ activePolling WRITE setActivePolling NOTIFY activePollingChanged)
    Q_PROPERTY(int fastIntervalMs READ fastIntervalMs WRITE setFastIntervalMs NOTIFY fastIntervalMsChanged)

    Q_PROPERTY(bool daemonRunning READ daemonRunning NOTIFY daemonRunningChanged)
    Q_PROPERTY(bool fanControlEnabled READ fanControlEnabled NOTIFY statusChanged)
    Q_PROPERTY(QString mode READ mode NOTIFY statusChanged)
    Q_PROPERTY(QString effectiveCurve READ effectiveCurve NOTIFY statusChanged)
    Q_PROPERTY(QString fanStatus READ fanStatus NOTIFY statusChanged)
    Q_PROPERTY(QString fanLevel READ fanLevel NOTIFY statusChanged)
    Q_PROPERTY(QString targetLevel READ targetLevel NOTIFY statusChanged)
    Q_PROPERTY(QString manualLevel READ manualLevel NOTIFY statusChanged)
    Q_PROPERTY(int fanRpm READ fanRpm NOTIFY statusChanged)
    Q_PROPERTY(double cpuTempC READ cpuTempC NOTIFY statusChanged)
    Q_PROPERTY(double packageTempC READ packageTempC NOTIFY statusChanged)
    Q_PROPERTY(double pchTempC READ pchTempC NOTIFY statusChanged)
    Q_PROPERTY(double acpiTempC READ acpiTempC NOTIFY statusChanged)
    Q_PROPERTY(double wifiTempC READ wifiTempC NOTIFY statusChanged)
    Q_PROPERTY(QVariantList coreTempsC READ coreTempsC NOTIFY statusChanged)
    Q_PROPERTY(bool emergencyActive READ emergencyActive NOTIFY statusChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY statusChanged)
    Q_PROPERTY(QString commandError READ commandError NOTIFY commandErrorChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    explicit FanControlClient(QObject *parent = nullptr);

    bool activePolling() const { return m_activePolling; }
    void setActivePolling(bool enabled);

    int fastIntervalMs() const { return m_fastIntervalMs; }
    void setFastIntervalMs(int ms);

    bool daemonRunning() const { return m_daemonRunning; }
    bool fanControlEnabled() const { return m_fanControlEnabled; }
    QString mode() const { return m_mode; }
    QString effectiveCurve() const { return m_effectiveCurve; }
    QString fanStatus() const { return m_fanStatus; }
    QString fanLevel() const { return m_fanLevel; }
    QString targetLevel() const { return m_targetLevel; }
    QString manualLevel() const { return m_manualLevel; }
    int fanRpm() const { return m_fanRpm; }
    double cpuTempC() const { return m_cpuTempC; }
    double packageTempC() const { return m_packageTempC; }
    double pchTempC() const { return m_pchTempC; }
    double acpiTempC() const { return m_acpiTempC; }
    double wifiTempC() const { return m_wifiTempC; }
    QVariantList coreTempsC() const { return m_coreTempsC; }
    bool emergencyActive() const { return m_emergencyActive; }
    QString statusMessage() const { return m_statusMessage; }
    QString lastError() const { return m_lastError; }
    QString commandError() const { return m_commandError; }
    bool busy() const { return m_busy; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setMode(const QString &newMode);
    Q_INVOKABLE void setManualLevel(const QString &newLevel);
    Q_INVOKABLE void restoreAuto();

Q_SIGNALS:
    void activePollingChanged();
    void fastIntervalMsChanged();
    void daemonRunningChanged();
    void statusChanged();
    void commandErrorChanged();
    void busyChanged();

private Q_SLOTS:
    void onDbusStatusChanged(const QDBusMessage &message);
    void onServiceRegistered(const QString &serviceName);
    void onServiceUnregistered(const QString &serviceName);

private:
    void syncPollTimer();
    void invokeAction(const QString &method, const QVariantList &args = {});
    void applyStatusMap(const QVariantMap &map);
    void setDaemonRunning(bool running);
    void readOfflineFallback(const QString &errorMsg = QString());
    void setBusy(bool busy);
    void setCommandError(const QString &error);

    bool m_activePolling = false;
    int m_fastIntervalMs = 1500;
    bool m_refreshInFlight = false;

    bool m_daemonRunning = false;
    bool m_fanControlEnabled = false;
    QString m_mode = QStringLiteral("auto");
    QString m_effectiveCurve;
    QString m_fanStatus = QStringLiteral("unknown");
    QString m_fanLevel = QStringLiteral("auto");
    QString m_targetLevel = QStringLiteral("auto");
    QString m_manualLevel = QStringLiteral("auto");
    int m_fanRpm = 0;
    double m_cpuTempC = -1.0;
    double m_packageTempC = -1.0;
    double m_pchTempC = -1.0;
    double m_acpiTempC = -1.0;
    double m_wifiTempC = -1.0;
    QVariantList m_coreTempsC;
    bool m_emergencyActive = false;
    QString m_statusMessage = QStringLiteral("Connecting to ThinkPad T480 fan daemon...");
    QString m_lastError;
    QString m_commandError;
    bool m_busy = false;

    QTimer m_pollTimer;
    QDBusServiceWatcher m_serviceWatcher;
};
