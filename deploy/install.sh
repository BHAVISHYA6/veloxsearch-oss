#!/bin/sh
# Copyright (C) 2026 Tornis Desenvolvimento
# SPDX-License-Identifier: AGPL-3.0-only
#
# get.veloxsearch.ai/install.sh — fetch + verify the `velox` operator CLI.
#
#   curl -fsSL https://get.veloxsearch.ai/install.sh | sh
#
# Downloads the velox binary, verifies it against the published SHA-256, marks
# it executable, and (if it can) installs it onto your PATH. POSIX sh, no bashisms.
#
# velox is currently published for linux-amd64 only; macOS / arm64 are a future
# follow-up. This script detects an unsupported platform and bows out cleanly
# rather than handing you a binary that won't run.
#
# Before downloading it also runs a storage pre-flight for the Longhorn host
# prerequisites (open-iscsi, iscsi_tcp, dm_thin_pool) with per-distro
# remediation hints. Opt out with VELOX_SKIP_PREFLIGHT=1 (no CLI args — this
# must survive `curl ... | sh`).
set -eu

BASE_URL="https://get.veloxsearch.ai"
BIN="velox"
INSTALL_DIR="/usr/local/bin"

say()  { printf '%s\n' "$*"; }
err()  { printf 'install: %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }

# ── Platform gate: linux-amd64 only, for now ─────────────────────────────────
os="$(uname -s 2>/dev/null || echo unknown)"
arch="$(uname -m 2>/dev/null || echo unknown)"
case "$os" in
    Linux) ;;
    *) die "velox ships a linux-amd64 binary only for now (detected OS: $os).
        Run it from a Linux amd64 machine pointed at your cluster, or use the
        zero-dependency manifest instead:
          kubectl apply -f $BASE_URL/install.yml" ;;
esac
case "$arch" in
    x86_64|amd64) ;;
    *) die "velox ships a linux-amd64 binary only for now (detected arch: $arch).
        On a non-amd64 host, use the zero-dependency manifest instead:
          kubectl apply -f $BASE_URL/install.yml" ;;
esac

# ── Pre-flight: Longhorn host prerequisites ──────────────────────────────────
# Longhorn — the durable storage `velox init` installs — needs open-iscsi with
# the iscsi_tcp module, dm_thin_pool, and the NFS client packages on every
# Kubernetes node. Checking the host here, before anything is downloaded,
# turns the classic week-one "PVC stuck attaching" mystery into a one-line
# package install. Best-effort on the operator's workstation; a hard stop on
# a machine that is itself a Kubernetes node.
preflight_storage() {
    if [ "${VELOX_SKIP_PREFLIGHT:-0}" = "1" ]; then
        say "Skipping Longhorn storage pre-flight (VELOX_SKIP_PREFLIGHT=1)."
        return 0
    fi

    if ! grep -q systemd /proc/1/comm 2>/dev/null \
       && [ ! -d /run/systemd/system ]; then
        say "note: not a systemd host; skipping the Longhorn storage pre-flight."
        return 0
    fi

    missing=""

    # iscsi daemon: active service, or socket-activated
    if ! systemctl is-active iscsid >/dev/null 2>&1 \
       && ! systemctl is-active iscsid.socket >/dev/null 2>&1; then
        missing="$missing iscsid"
    fi

    # kernel modules: loaded now, or at least available on disk
    mod_ok() {
        grep -q "$1" /proc/modules 2>/dev/null \
            || { command -v modinfo >/dev/null 2>&1 \
                 && modinfo -q "$1" >/dev/null 2>&1; }
    }
    if ! mod_ok iscsi_tcp;    then missing="$missing iscsi_tcp";    fi
    if ! mod_ok dm_thin_pool; then missing="$missing dm_thin_pool"; fi

    if [ -n "$missing" ]; then
        # per-distro remediation, by package manager
        if command -v apt-get >/dev/null 2>&1; then
            fix="apt-get install -y open-iscsi nfs-common && systemctl enable --now iscsid"
        elif command -v dnf >/dev/null 2>&1; then
            fix="dnf install -y iscsi-initiator-utils nfs-utils && systemctl enable --now iscsid"
        elif command -v yum >/dev/null 2>&1; then
            fix="yum install -y iscsi-initiator-utils nfs-utils && systemctl enable --now iscsid"
        elif command -v pacman >/dev/null 2>&1; then
            fix="pacman -S open-iscsi nfs-utils && systemctl enable --now iscsid"
        else
            fix="install open-iscsi + the NFS client packages, then: systemctl enable --now iscsid"
        fi

        # is THIS host itself a Kubernetes node?
        node=0
        if systemctl is-active k3s >/dev/null 2>&1 \
           || systemctl is-active kubelet >/dev/null 2>&1; then
            node=1
        fi

        say ""
        say "════════════════════════════════════════════════════════════════════════"
        say " Longhorn storage pre-flight: missing on this host:$missing"
        say ""
        say " Longhorn (the durable storage velox installs) needs, on every node of"
        say " the Kubernetes cluster: iscsid running, the iscsi_tcp and dm_thin_pool"
        say " kernel modules available, and the NFS client packages installed."
        say ""
        say " Remediation for this host:"
        say "   $fix"
        if [ "$node" = "1" ]; then
            say ""
            say " THIS MACHINE IS A KUBERNETES NODE — Longhorn cannot attach volumes"
            say " here until the packages above are installed."
            say "════════════════════════════════════════════════════════════════════════"
            err "aborting: install the packages above and re-run, or skip with VELOX_SKIP_PREFLIGHT=1."
            exit 1
        fi
        say ""
        say " Advisory only — this looks like a workstation, so continuing."
        say " Remember: EVERY Kubernetes cluster node needs these packages for"
        say " Longhorn durable storage."
        say "════════════════════════════════════════════════════════════════════════"
        say ""
        return 0
    fi

    say "Storage pre-flight OK: iscsid, iscsi_tcp and dm_thin_pool all present."
}
preflight_storage

# ── Pick a downloader ────────────────────────────────────────────────────────
if command -v curl >/dev/null 2>&1; then
    dl() { curl -fsSL "$1" -o "$2"; }
elif command -v wget >/dev/null 2>&1; then
    dl() { wget -qO "$2" "$1"; }
else
    die "need curl or wget to download $BIN."
fi

# ── Work in a temp dir, clean up on exit ─────────────────────────────────────
tmp="$(mktemp -d 2>/dev/null || mktemp -d -t velox)"
trap 'rm -rf "$tmp"' EXIT INT TERM

say "Downloading velox (linux-amd64) from $BASE_URL …"
dl "$BASE_URL/$BIN"          "$tmp/$BIN"        || die "failed to download $BIN."
dl "$BASE_URL/$BIN.sha256"   "$tmp/$BIN.sha256" || die "failed to download $BIN.sha256."

# ── Verify the checksum ──────────────────────────────────────────────────────
say "Verifying checksum …"
# The checksum source is a redirect to the release's SHA256SUMS, a MULTI-entry
# file listing every release asset under its release filename
# (install.yaml, velox-linux-amd64). `sha256sum -c` cannot be used here: it
# checks the filenames inside the file, and we download under a different
# local name — the bundle-era single-entry sidecar also worked only by
# coincidence of names. Comparing digests directly works for both shapes and
# fails closed when no entry names the binary.
want="$(awk '$2 ~ /^velox/ {print $1}' "$tmp/$BIN.sha256" | head -1)"
[ -n "$want" ] \
    || die "no checksum entry for the velox binary in $BIN.sha256 — refusing to install."
if command -v sha256sum >/dev/null 2>&1; then
    got="$(sha256sum "$tmp/$BIN" | awk '{print $1}')"
elif command -v shasum >/dev/null 2>&1; then
    got="$(shasum -a 256 "$tmp/$BIN" | awk '{print $1}')"
else
    die "need sha256sum or shasum to verify the download; install one and retry."
fi
[ "$want" = "$got" ] \
    || die "checksum verification FAILED (want $want, got $got) — refusing to install."
say "Checksum OK."

chmod +x "$tmp/$BIN"

# ── Install onto PATH (or fall back to the current directory) ────────────────
if [ -w "$INSTALL_DIR" ]; then
    mv "$tmp/$BIN" "$INSTALL_DIR/$BIN"
    say "Installed velox to $INSTALL_DIR/$BIN"
    dest="$INSTALL_DIR/$BIN"
elif command -v sudo >/dev/null 2>&1; then
    say "Installing to $INSTALL_DIR needs sudo …"
    if sudo mv "$tmp/$BIN" "$INSTALL_DIR/$BIN"; then
        sudo chmod +x "$INSTALL_DIR/$BIN"
        say "Installed velox to $INSTALL_DIR/$BIN"
        dest="$INSTALL_DIR/$BIN"
    else
        mv "$tmp/$BIN" "./$BIN"
        say "Could not write $INSTALL_DIR; left velox in the current directory."
        dest="./$BIN"
    fi
else
    mv "$tmp/$BIN" "./$BIN"
    say "Left velox in the current directory ($INSTALL_DIR not writable, no sudo)."
    say "Move it onto your PATH when ready, e.g.:  sudo mv ./$BIN $INSTALL_DIR/"
    dest="./$BIN"
fi

say ""
say "Done. Next step — install VeloxSearch onto your current kubeconfig context:"
say "    $dest init"
