#!/bin/bash

set -ouex pipefail

# Copy the contents of system_files/ of the git repo to /
cp -avf "/ctx/system_files"/. /

### Remove packages
dnf -y remove \
    firefox \
    krfb \
    kde-connect \

### Install packages
dnf -y install \
    distrobox \
    tuned tuned-ppd

### Cleanuup
dnf -y autoremove
dnf -y clean all

#### Enable System Unit Files
systemctl disable power-profiles-daemon
systemctl enable \
    podman.socket \
    tuned tuned-ppd
