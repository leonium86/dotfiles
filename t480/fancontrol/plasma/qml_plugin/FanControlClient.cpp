#include "FanControlClient.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <algorithm>

namespace {
constexpr auto kServiceName = "org.thinkpad.FanControl";
constexpr auto kObjectPath = "/org/thinkpad/FanControl";
constexpr auto kInterfaceName = "org.thinkpad.FanControl";

QString readTrimmedFile(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    return QString::fromUtf8(f.readAll()).trimmed();
}

double readHwmonTempC(const QString &path)
{
    const QString raw = readTrimmedFile(path);
    bool ok = false;
    const double milli = raw.toDouble(&ok);
    if (!ok) {
        return -1.0;
    }
    return milli / 1000.0;
}

QVariantMap extractStatusMap(const QDBusMessage &message)
{
    if (message.arguments().isEmpty()) {
        return {};
    }
    const QVariant &arg0 = message.arguments().at(0);
    if (arg0.canConvert<QDBusArgument>()) {
        QVariantMap map;
        const auto dbusArg = arg0.value<QDBusArgument>();
        dbusArg >> map;
        return map;
    }
    return arg0.toMap();
}
} // namespace

FanControlClient::FanControlClient(QObject *parent)
    : QObject(parent)
    , m_serviceWatcher(
          QString::fromLatin1(kServiceName),
          QDBusConnection::systemBus(),
          QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
          this)
{
    m_pollTimer.setSingleShot(false);
    connect(&m_pollTimer, &QTimer::timeout, this, &FanControlClient::refresh);

    connect(&m_serviceWatcher, &QDBusServiceWatcher::serviceRegistered,
            this, &FanControlClient::onServiceRegistered);
    connect(&m_serviceWatcher, &QDBusServiceWatcher::serviceUnregistered,
            this, &FanControlClient::onServiceUnregistered);

    QDBusConnection::systemBus().connect(
        QString::fromLatin1(kServiceName),
        QString::fromLatin1(kObjectPath),
        QString::fromLatin1(kInterfaceName),
        QStringLiteral("StatusChanged"),
        this,
        SLOT(onDbusStatusChanged(QDBusMessage)));

    refresh();
}

void FanControlClient::setActivePolling(bool enabled)
{
    if (m_activePolling == enabled) {
        return;
    }
    m_activePolling = enabled;
    Q_EMIT activePollingChanged();
    syncPollTimer();
    if (enabled) {
        refresh();
    }
}

void FanControlClient::setFastIntervalMs(int ms)
{
    const int clamped = std::max(500, ms);
    if (m_fastIntervalMs == clamped) {
        return;
    }
    m_fastIntervalMs = clamped;
    Q_EMIT fastIntervalMsChanged();
    syncPollTimer();
}

void FanControlClient::syncPollTimer()
{
    if (m_activePolling) {
        m_pollTimer.start(m_fastIntervalMs);
    } else {
        m_pollTimer.stop();
    }
}

void FanControlClient::refresh()
{
    if (m_refreshInFlight) {
        return;
    }
    m_refreshInFlight = true;

    QDBusMessage call = QDBusMessage::createMethodCall(
        QString::fromLatin1(kServiceName),
        QString::fromLatin1(kObjectPath),
        QString::fromLatin1(kInterfaceName),
        QStringLiteral("GetStatus"));

    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(call, 2500);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        m_refreshInFlight = false;

        const QDBusMessage reply = w->reply();
        if (reply.type() == QDBusMessage::ReplyMessage) {
            const QVariantMap map = extractStatusMap(reply);
            if (!map.isEmpty()) {
                applyStatusMap(map);
                setDaemonRunning(true);
                return;
            }
        }

        const QString errName = reply.errorName();
        if (errName == QLatin1String("org.freedesktop.DBus.Error.ServiceUnknown")
            || errName == QLatin1String("org.freedesktop.DBus.Error.NameHasNoOwner")) {
            readOfflineFallback();
        } else {
            readOfflineFallback(reply.errorMessage().isEmpty() ? errName : reply.errorMessage());
        }
    });
}

void FanControlClient::setMode(const QString &newMode)
{
    const QString clean = newMode.trimmed();
    if (clean.isEmpty() || m_busy) {
        return;
    }
    invokeAction(QStringLiteral("SetMode"), {clean});
}

void FanControlClient::setManualLevel(const QString &newLevel)
{
    const QString clean = newLevel.trimmed();
    if (clean.isEmpty() || m_busy) {
        return;
    }
    invokeAction(QStringLiteral("SetManualLevel"), {clean});
}

void FanControlClient::restoreAuto()
{
    if (m_busy) {
        return;
    }
    invokeAction(QStringLiteral("RestoreAuto"));
}

void FanControlClient::invokeAction(const QString &method, const QVariantList &args)
{
    setCommandError(QString());
    setBusy(true);

    QDBusMessage call = QDBusMessage::createMethodCall(
        QString::fromLatin1(kServiceName),
        QString::fromLatin1(kObjectPath),
        QString::fromLatin1(kInterfaceName),
        method);
    if (!args.isEmpty()) {
        call.setArguments(args);
    }

    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(call, 30000);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        setBusy(false);

        QDBusReply<bool> reply = *w;
        if (!reply.isValid()) {
            const QDBusError err = reply.error();
            setCommandError(err.message().isEmpty() ? err.name() : err.message());
        } else {
            setCommandError(QString());
        }
        refresh();
    });
}

void FanControlClient::onDbusStatusChanged(const QDBusMessage &message)
{
    const QVariantMap map = extractStatusMap(message);
    if (!map.isEmpty()) {
        applyStatusMap(map);
        setDaemonRunning(true);
    }
}

void FanControlClient::onServiceRegistered(const QString &serviceName)
{
    Q_UNUSED(serviceName);
    m_lastError.clear();
    refresh();
}

void FanControlClient::onServiceUnregistered(const QString &serviceName)
{
    Q_UNUSED(serviceName);
    readOfflineFallback();
}

void FanControlClient::applyStatusMap(const QVariantMap &map)
{
    m_mode = map.value(QStringLiteral("Mode"), QStringLiteral("auto")).toString();
    m_effectiveCurve = map.value(QStringLiteral("EffectiveCurve")).toString();
    m_fanControlEnabled = map.value(QStringLiteral("FanControlEnabled"), false).toBool();
    m_fanStatus = map.value(QStringLiteral("FanStatus"), QStringLiteral("unknown")).toString();
    m_fanLevel = map.value(QStringLiteral("FanLevel"), QStringLiteral("unknown")).toString();
    m_targetLevel = map.value(QStringLiteral("TargetLevel"), QStringLiteral("auto")).toString();
    m_manualLevel = map.value(QStringLiteral("ManualLevel"), QStringLiteral("auto")).toString();
    m_fanRpm = map.value(QStringLiteral("FanRpm"), 0).toInt();
    m_cpuTempC = map.value(QStringLiteral("CpuTempC"), -1.0).toDouble();
    m_packageTempC = map.value(QStringLiteral("PackageTempC"), -1.0).toDouble();
    m_pchTempC = map.value(QStringLiteral("PchTempC"), -1.0).toDouble();
    m_acpiTempC = map.value(QStringLiteral("AcpiTempC"), -1.0).toDouble();
    m_wifiTempC = map.value(QStringLiteral("WifiTempC"), -1.0).toDouble();
    m_emergencyActive = map.value(QStringLiteral("EmergencyActive"), false).toBool();
    m_statusMessage = map.value(QStringLiteral("StatusMessage")).toString();
    m_lastError = map.value(QStringLiteral("LastError")).toString();

    QVariantList cores;
    const QVariant rawCores = map.value(QStringLiteral("CoreTempsC"));
    if (rawCores.canConvert<QDBusArgument>()) {
        const auto list = qdbus_cast<QList<double>>(rawCores.value<QDBusArgument>());
        for (double v : list) {
            cores.append(v);
        }
    } else if (rawCores.canConvert<QVariantList>()) {
        cores = rawCores.toList();
    }
    m_coreTempsC = cores;

    Q_EMIT statusChanged();
}

void FanControlClient::setDaemonRunning(bool running)
{
    if (m_daemonRunning == running) {
        return;
    }
    m_daemonRunning = running;
    Q_EMIT daemonRunningChanged();
}

void FanControlClient::readOfflineFallback(const QString &errorMsg)
{
    m_mode = QStringLiteral("auto");
    m_effectiveCurve.clear();
    m_targetLevel = QStringLiteral("auto");
    m_manualLevel = QStringLiteral("auto");
    m_emergencyActive = false;

    const QString param = readTrimmedFile(QStringLiteral("/sys/module/thinkpad_acpi/parameters/fan_control")).toUpper();
    m_fanControlEnabled = (param == QLatin1String("Y") || param == QLatin1String("1"));

    m_fanStatus = QStringLiteral("unknown");
    m_fanLevel = QStringLiteral("unknown");
    m_fanRpm = 0;

    QFile fanFile(QStringLiteral("/proc/acpi/ibm/fan"));
    if (fanFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString content = QString::fromUtf8(fanFile.readAll());
        const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        for (const QString &line : lines) {
            if (line.startsWith(QLatin1String("status:"))) {
                m_fanStatus = line.section(QLatin1Char(':'), 1).trimmed();
            } else if (line.startsWith(QLatin1String("speed:"))) {
                bool ok = false;
                const int rpm = line.section(QLatin1Char(':'), 1).trimmed().toInt(&ok);
                if (ok) {
                    m_fanRpm = rpm;
                }
            } else if (line.startsWith(QLatin1String("level:"))) {
                m_fanLevel = line.section(QLatin1Char(':'), 1).trimmed();
            }
        }
    }

    double pkgTemp = -1.0;
    double pchTemp = -1.0;
    double acpiTemp = -1.0;
    double wifiTemp = -1.0;
    QVariantList coreTemps;

    const QDir hwmonRoot(QStringLiteral("/sys/class/hwmon"));
    const QStringList entries = hwmonRoot.entryList(QStringList() << QStringLiteral("hwmon*"), QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        const QString dirPath = hwmonRoot.filePath(entry);
        const QString name = readTrimmedFile(dirPath + QStringLiteral("/name")).toLower();
        if (name == QLatin1String("coretemp")) {
            const QDir devDir(dirPath);
            const QStringList inputs = devDir.entryList(QStringList() << QStringLiteral("temp*_input"), QDir::Files);
            for (const QString &input : inputs) {
                const QString prefix = input.section(QLatin1Char('_'), 0, 0);
                const QString label = readTrimmedFile(dirPath + QLatin1Char('/') + prefix + QStringLiteral("_label"));
                const double t = readHwmonTempC(dirPath + QLatin1Char('/') + input);
                if (t < 0.0) {
                    continue;
                }
                if (label.startsWith(QLatin1String("Package"))) {
                    pkgTemp = t;
                } else if (label.startsWith(QLatin1String("Core"))) {
                    coreTemps.append(t);
                }
            }
        } else if (name.startsWith(QLatin1String("pch_")) && pchTemp < 0.0) {
            pchTemp = readHwmonTempC(dirPath + QStringLiteral("/temp1_input"));
        } else if (name == QLatin1String("acpitz") && acpiTemp < 0.0) {
            acpiTemp = readHwmonTempC(dirPath + QStringLiteral("/temp1_input"));
        } else if (name.startsWith(QLatin1String("iwlwifi")) && wifiTemp < 0.0) {
            wifiTemp = readHwmonTempC(dirPath + QStringLiteral("/temp1_input"));
        }
    }

    m_packageTempC = pkgTemp;
    m_coreTempsC = coreTemps;
    m_pchTempC = pchTemp;
    m_acpiTempC = acpiTemp;
    m_wifiTempC = wifiTemp;

    double maxCpu = pkgTemp;
    for (const QVariant &v : coreTemps) {
        maxCpu = std::max(maxCpu, v.toDouble());
    }
    m_cpuTempC = maxCpu;
    m_lastError = errorMsg;
    m_statusMessage = m_fanControlEnabled
        ? QStringLiteral("Daemon inactive (monitoring only)")
        : QStringLiteral("Daemon inactive; thinkpad_acpi fan_control=1 disabled");

    Q_EMIT statusChanged();
    setDaemonRunning(false);
}

void FanControlClient::setBusy(bool busy)
{
    if (m_busy == busy) {
        return;
    }
    m_busy = busy;
    Q_EMIT busyChanged();
}

void FanControlClient::setCommandError(const QString &error)
{
    if (m_commandError == error) {
        return;
    }
    m_commandError = error;
    Q_EMIT commandErrorChanged();
}
