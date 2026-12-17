# SPDX-License-Identifier: GPL-3.0-or-later
# rpmbuild for packaging Skald (aarch64). Only packages files built earlier.
FROM registry.fedoraproject.org/fedora:42
RUN dnf -y install --setopt=install_weak_deps=False rpm-build && dnf clean all
