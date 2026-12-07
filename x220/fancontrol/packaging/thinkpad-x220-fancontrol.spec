Name:           thinkpad-x220-fancontrol
Version:        0.1.0
Release:        1%{?dist}
Summary:        Safe ThinkPad X220 fan control daemon and KDE Plasma 6 tray integration

License:        MIT
URL:            https://localhost/thinkpad-x220-fancontrol
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  python3-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  systemd-rpm-macros

Requires:       dbus-common
Requires:       polkit
Requires:       python3-dbus
Requires:       python3-gobject
Requires:       python3-systemd
Requires:       qt6-qtbase
Requires:       qt6-qtdeclarative

%description
Lightweight systemd/D-Bus fan control daemon (thinkpad-fand), CLI
(thinkpad-fanctl), and KDE Plasma 6 System Tray integration for the Lenovo
ThinkPad X220. Tracks KDE/tuned-ppd PowerProfiles, enforces an emergency
high-temperature EC auto fallback, handles suspend/resume EC resets via
logind PrepareForSleep, and provides signal-driven QML D-Bus telemetry.

%prep
%autosetup -n %{name}-%{version}

%build
%make_build qml-plugin

%install
rm -rf %{buildroot}
%make_install \
    PREFIX=%{_prefix} \
    BINDIR=%{_bindir} \
    DATADIR=%{_datadir} \
    DOCDIR=%{_docdir}/%{name} \
    SYSCONFDIR=%{_sysconfdir} \
    UNITDIR=%{_unitdir} \
    POLKITDIR=%{_datadir}/polkit-1/actions \
    MODPROBEDIR=%{_modprobe_d} \
    DBUSSYSDIR=%{_sysconfdir}/dbus-1/system.d \
    PYTHON=%{__python3} \
    PYTHON_SITELIB=%{python3_sitelib} \
    QT6_QMLDIR=%{_libdir}/qt6/qml \
    PLASMOIDS_SYSDIR=%{_datadir}/plasma/plasmoids \
    WITH_PLASMA=1

install -d -m 0755 %{buildroot}%{_sharedstatedir}/thinkpad-fancontrol

%check
%{__python3} -m unittest discover -s tests -v

%post
%systemd_post thinkpad-fancontrol.service
systemctl reload dbus-broker.service >/dev/null 2>&1 || systemctl reload dbus.service >/dev/null 2>&1 || true

%preun
%systemd_preun thinkpad-fancontrol.service

%postun
%systemd_postun_with_restart thinkpad-fancontrol.service

%files
%doc README.md
%{_bindir}/thinkpad-fand
%{_bindir}/thinkpad-fanctl
%{python3_sitelib}/thinkpad_fancontrol/
%config(noreplace) %{_sysconfdir}/thinkpad-fancontrol/config.json
%{_sysconfdir}/dbus-1/system.d/org.thinkpad.FanControl.conf
%{_modprobe_d}/thinkpad_acpi.conf
%{_datadir}/polkit-1/actions/org.thinkpad.FanControl.policy
%{_unitdir}/thinkpad-fancontrol.service
%dir %{_sharedstatedir}/thinkpad-fancontrol
%{_libdir}/qt6/qml/org/thinkpad/fancontrol/
%{_datadir}/plasma/plasmoids/org.thinkpad.plasma.batteryfan/
%{_datadir}/plasma/plasmoids/org.thinkpad.plasma.fancompanion/

%changelog
* Tue Dec 08 2026 leo <leo@leoniumfeds> - 0.1.0-1
- Initial Fedora RPM package for ThinkPad X220 fan control and Plasma 6 widgets
