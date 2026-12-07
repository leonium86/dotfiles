VERSION := 0.1.0
PKG_NAME := thinkpad-x220-fancontrol

PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
DATADIR ?= $(PREFIX)/share
DOCDIR ?= $(DATADIR)/doc/$(PKG_NAME)
SYSCONFDIR ?= /etc
UNITDIR ?= /etc/systemd/system
POLKITDIR ?= /usr/share/polkit-1/actions
MODPROBEDIR ?= /etc/modprobe.d
DBUSSYSDIR ?= /etc/dbus-1/system.d
PYTHON ?= python3
PYTHON_SITELIB ?= $(shell $(PYTHON) -c 'import sysconfig; print(sysconfig.get_path("purelib", vars={"base": "$(PREFIX)", "platbase": "$(PREFIX)"}))')
QT6_QMLDIR ?= $(shell qtpaths6 --query QT_INSTALL_QML 2>/dev/null || echo /usr/lib64/qt6/qml)
PLASMOIDS_SYSDIR ?= $(DATADIR)/plasma/plasmoids
WITH_PLASMA ?= 1

.PHONY: all test qml-plugin install dist rpm clean

all: qml-plugin

test:
	$(PYTHON) -m unittest discover -s tests -v

qml-plugin:
	cmake -S plasma/qml_plugin -B plasma/qml_plugin/build
	cmake --build plasma/qml_plugin/build -j$$(nproc)

install: qml-plugin
	install -d "$(DESTDIR)$(PYTHON_SITELIB)/thinkpad_fancontrol"
	cp -r thinkpad_fancontrol/. "$(DESTDIR)$(PYTHON_SITELIB)/thinkpad_fancontrol/"

	install -d "$(DESTDIR)$(BINDIR)"
	printf '#!/usr/bin/python3\nfrom thinkpad_fancontrol.daemon import main\nraise SystemExit(main())\n' > "$(DESTDIR)$(BINDIR)/thinkpad-fand"
	chmod 0755 "$(DESTDIR)$(BINDIR)/thinkpad-fand"
	printf '#!/usr/bin/python3\nfrom thinkpad_fancontrol.cli import main\nraise SystemExit(main())\n' > "$(DESTDIR)$(BINDIR)/thinkpad-fanctl"
	chmod 0755 "$(DESTDIR)$(BINDIR)/thinkpad-fanctl"

	install -D -m 0644 system/modprobe.d/thinkpad_acpi.conf "$(DESTDIR)$(MODPROBEDIR)/thinkpad_acpi.conf"
	install -D -m 0644 system/config/config.json "$(DESTDIR)$(SYSCONFDIR)/thinkpad-fancontrol/config.json"
	install -D -m 0644 system/dbus-1/system.d/org.thinkpad.FanControl.conf "$(DESTDIR)$(DBUSSYSDIR)/org.thinkpad.FanControl.conf"
	install -D -m 0644 system/polkit-1/actions/org.thinkpad.FanControl.policy "$(DESTDIR)$(POLKITDIR)/org.thinkpad.FanControl.policy"

	install -d "$(DESTDIR)$(UNITDIR)"
	sed -e 's|/usr/local/bin/thinkpad-fand|$(BINDIR)/thinkpad-fand|g' \
	    -e 's|file:///usr/local/share/doc/thinkpad-x220-fancontrol/README.md|file://$(DOCDIR)/README.md|g' \
	    system/systemd/thinkpad-fancontrol.service > "$(DESTDIR)$(UNITDIR)/thinkpad-fancontrol.service"
	chmod 0644 "$(DESTDIR)$(UNITDIR)/thinkpad-fancontrol.service"

	install -D -m 0644 README.md "$(DESTDIR)$(DOCDIR)/README.md"

ifeq ($(WITH_PLASMA),1)
	install -d "$(DESTDIR)$(QT6_QMLDIR)/org/thinkpad/fancontrol"
	DESTDIR="$(DESTDIR)" cmake --install plasma/qml_plugin/build --prefix "$(QT6_QMLDIR)"
	install -d "$(DESTDIR)$(PLASMOIDS_SYSDIR)"
	for pkg in org.thinkpad.plasma.batteryfan org.thinkpad.plasma.fancompanion; do \
	  rm -rf "$(DESTDIR)$(PLASMOIDS_SYSDIR)/$$pkg"; \
	  cp -rL "plasma/$$pkg" "$(DESTDIR)$(PLASMOIDS_SYSDIR)/$$pkg"; \
	done
endif

dist:
	mkdir -p dist
	tar --exclude='plasma/qml_plugin/build' \
	    --exclude='**/__pycache__' \
	    --exclude='.pytest_cache' \
	    --exclude='dist' \
	    --transform='s,^,$(PKG_NAME)-$(VERSION)/,' \
	    -czf "dist/$(PKG_NAME)-$(VERSION).tar.gz" \
	    Makefile README.md packaging system thinkpad_fancontrol plasma scripts tests

rpm: dist
	@command -v rpmbuild >/dev/null 2>&1 || { echo "Error: rpmbuild not installed (sudo dnf install rpm-build)"; exit 1; }
	rpmbuild -ta "dist/$(PKG_NAME)-$(VERSION).tar.gz"

clean:
	rm -rf plasma/qml_plugin/build dist
