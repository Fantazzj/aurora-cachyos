#!/bin/bash

set -ouex pipefail

# Copy the contents of system_files/ of the git repo to /
cp -avf "/ctx/system_files"/. /

### Remove packages
dnf -y remove \
    firefox \
    krfb \
    kde-connect \
    kwrite

### Install packages
dnf -y install \
    distrobox \
    tuned tuned-ppd \
    kcalc kate\
    ckb-next

### Cleanuup
dnf -y autoremove
dnf -y clean all

#### Enable System Unit Files
systemctl enable \
    podman.socket \
    tuned tuned-ppd
