# SPDX-License-Identifier: GPL-3.0-or-later
# Packages the already-built tree that tools/build-rpm.sh stages.
# Built on Fedora, installed on Sailfish OS: keep the payload and metadata
# plain enough for the phone's RPM (4.19).

%global debug_package %{nil}
# No %changelog here (CHANGELOG.md is the record), so no date to take.
%global source_date_epoch_from_changelog 0
%define _build_id_links none
%define _binary_payload w6.xzdio
# The binaries arrive stripped and built for the phone; leave them alone.
%global __os_install_post %{nil}

Name:       skald
Version:    %{skald_version}
Release:    1
Summary:    Navidrome / Subsonic music player for Sailfish OS
License:    GPL-3.0-or-later
URL:        https://git.mackechnie.net/morgan/skald
BuildArch:  aarch64

# Loaded at run time, so not found by the automatic dependency scan.
Requires:   libsailfishapp
Requires:   sailfishsilica-qt5
Requires:   amber-qml-plugin-mpris
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   nemo-qml-plugin-policy-qt5
Requires:   libkeepalive
Requires:   gstreamer1.0-plugins-base
Requires:   gstreamer1.0-plugins-good
Requires:   glib-networking

%description
Skald plays music from a Navidrome or other Subsonic server on Sailfish OS,
and is built around the Commodore Callback 8020's keys. Gapless playback,
offline albums on the phone or a memory card, Opus transcoding for mobile
data, lock-screen controls, and sign-in with a revocable API key.

%install
cp -a %{_sourcedir}/. %{buildroot}/

%files
%defattr(-,root,root,-)
%license /usr/share/licenses/skald/LICENSE
/usr/bin/skald
/usr/share/skald
/usr/share/applications/skald.desktop
