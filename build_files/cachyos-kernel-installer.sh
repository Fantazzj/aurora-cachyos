#!/bin/bash

set -euo pipefail

# Useful functions
log() { printf '[custom-kernel] %s\n' "$*"; }
err() { printf '[custom-kernel] ERROR: %s\n' "$*" >&2; }

disable_kernel_install_hooks() {
    for _f in \
          /usr/lib/kernel/install.d/05-rpmostree.install \
          /usr/lib/kernel/install.d/50-dracut.install
    do
        [[ -f "$_f" ]] || continue
        mv "$_f" "$_f.bak"
        printf '#!/bin/sh\nexit 0\n' >"$_f"
        chmod +x "$_f"
    done
}

restore_kernel_install_hooks() {
    for _f in \
        /usr/lib/kernel/install.d/05-rpmostree.install \
        /usr/lib/kernel/install.d/50-dracut.install
    do
      [[ -f "$_f.bak" ]] && mv -f "$_f.bak" "$_f"
    done
}

regenerate_initramfs() {
    local kver="$1" dir="/usr/lib/modules/$1" osr=/usr/lib/os-release epoch saved rc=0
    command -v zstd >/dev/null || { err "zstd missing: dracut would silently gzip the initramfs"; return 1; }
    epoch=$(rpm -qf --qf '%{BUILDTIME}\n' "$dir/vmlinuz" | head -n1)
    [[ "$epoch" =~ ^[0-9]+$ ]] || { err "no build time for the package owning $dir/vmlinuz"; return 1; }
    saved=$(mktemp)
    cp -p "$osr" "$saved"
    sed -i -E 's/^(PRETTY_NAME=".*) \([0-9]{8}\)"$/\1"/' "$osr"
    DRACUT_NO_XATTR=1 SOURCE_DATE_EPOCH="$epoch" dracut --force --zstd --reproducible \
        --no-hostonly --no-hostonly-cmdline --add ostree --kver "$kver" \
        "$dir/initramfs.img" || rc=$?
    cp -p "$saved" "$osr"
    rm -f "$saved"
    return "$rc"
}

regenerate_initramfs_all() {
    for kver_dir in /usr/lib/modules/*/; do
        kver=$(basename "$kver_dir")
        regenerate_initramfs "$kver" || { err "dracut failed for $kver"; exit 1; }
        log "Wrote ${kver_dir}initramfs.img ($(du -h "${kver_dir}initramfs.img" | cut -f1))"
    done
}

# Remove old kernel
dnf -y remove \
    kernel \
    kernel-core \
    kernel-modules \
    kernel-modules-core \
    kernel-modules-extra \
    kernel-devel \
    kernel-devel-matched

rm -rf /usr/lib/modules/*

# Install the new kernel
disable_kernel_install_hooks

dnf -y copr enable bieszczaders/kernel-cachyos

dnf -y clean packages metadata

dnf -y install \
    kernel-cachyos \
    kernel-cachyos-core \
    kernel-cachyos-modules \
    kernel-cachyos-devel-matched

restore_kernel_install_hooks

# Regenerate initramfs
regenerate_initramfs_all