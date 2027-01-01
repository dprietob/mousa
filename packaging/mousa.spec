Name:           mousa
Version:        0.1.0
Release:        1%{?dist}
Summary:        Configure Logitech mice and keyboards

License:        GPL-3.0-or-later
URL:            https://github.com/dprietob/mousa
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson >= 0.62
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  python3
BuildRequires:  desktop-file-utils
BuildRequires:  appstream
BuildRequires:  systemd-rpm-macros
BuildRequires:  pkgconfig(gtk4) >= 4.12
BuildRequires:  pkgconfig(libadwaita-1) >= 1.7
BuildRequires:  pkgconfig(json-glib-1.0)
Requires:       hicolor-icon-theme
Recommends:     gnome-shell

%description
Mousa configures the buttons, gestures and settings of Logitech mice and
keyboards from a picture of the device, with profiles that can change with the
application in use. It is an independent project, not affiliated with Logitech.

%prep
%autosetup

%build
%meson
%meson_build

%install
%meson_install
%find_lang %{name}

%check
%meson_test

%post
%systemd_user_post mousa.service
# Para no tener que reiniciar tras instalarlo.
modprobe uinput &>/dev/null || :
udevadm control --reload &>/dev/null || :
udevadm trigger --subsystem-match=hidraw --subsystem-match=misc &>/dev/null || :

%preun
%systemd_user_preun mousa.service

%postun
%systemd_user_postun_with_restart mousa.service

%files -f %{name}.lang
%license LICENSE
%doc README.md
%{_bindir}/mousa
%{_bindir}/mousa-daemon
%{_bindir}/mousa-probe
%{_userunitdir}/mousa.service
%{_udevrulesdir}/70-mousa.rules
%{_modulesloaddir}/mousa-uinput.conf
%{_datadir}/applications/io.github.dprietob.mousa.desktop
%{_datadir}/glib-2.0/schemas/io.github.dprietob.mousa.gschema.xml
%{_datadir}/icons/hicolor/scalable/apps/io.github.dprietob.mousa.svg
%{_metainfodir}/io.github.dprietob.mousa.metainfo.xml
%{_datadir}/gnome-shell/extensions/mousa@io.github.dprietob.mousa/

%changelog
* Sat Jan 02 2027 Daniel Prieto <dprietob@protonmail.com> - 0.1.0-1
- First development version
