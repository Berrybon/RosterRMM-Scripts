#!/bin/bash
# === ROSTER-META START (automatisch von GitHub Actions gepflegt, nicht manuell bearbeiten) ===
# Skript:  proxmox-debian-update-reboot.sh
# Version: 7cf5064-dirty
# Stand:   2026-12-03
# Quelle:  https://github.com/Berrybon/RosterRMM-Scripts
# === ROSTER-META END ===
# Universelles Update-Skript für Proxmox VE (inkl. laufender LXC-Container)
# und reines Debian/Ubuntu. Rebootet nur, wenn REBOOT=YES gesetzt ist UND
# tatsächlich ein neuerer Kernel installiert wurde (PVE) bzw. ein Neustart
# vom System selbst als nötig gemeldet wird (Debian/Ubuntu).
#
# Roster-Tasks/-Checks können keine Umgebungsvariablen mitgeben (kein `env`
# in TaskSpec/CheckSpec) - REBOOT/AUTOREMOVE werden daher hier fest gesetzt.
# Das Skript entscheidet trotzdem selbst, ob ein Reboot tatsächlich nötig
# und sicher ist (siehe run_pve_update: Kernel-Vergleich, dpkg --audit,
# proxmox-boot-tool status) - REBOOT=YES erlaubt den Reboot nur in diesem Fall.
#
# Exit 0: ok, kein Reboot nötig oder erfolgreich ausgeführt.
# Exit 1: Update ok, aber Reboot nötig und REBOOT != YES.
# Exit 2: Fehler beim Update/Upgrade, kein Reboot.
# Exit 3: unbekanntes System (weder PVE noch Debian/Ubuntu).
# Exit 100: Update läuft bereits (Lockfile vorhanden).

REBOOT=YES
AUTOREMOVE=YES

if [[ $(id -u) -ne 0 ]]; then
  echo "Dieses Skript muss als Root ausgeführt werden."
  exit 1
fi

detect_system_type() {
  if [[ -x /usr/bin/pveversion ]] && uname -r | grep -qi "pve"; then
    echo "pve"
  elif grep -qi "ubuntu" /etc/os-release 2>/dev/null || lsb_release -i 2>/dev/null | grep -qi "ubuntu"; then
    echo "ubuntu"
  elif grep -qi "debian" /etc/os-release 2>/dev/null || lsb_release -i 2>/dev/null | grep -qi "debian"; then
    echo "debian"
  else
    echo "unknown"
  fi
}

run_pve_update() {
  LXC_LOGFILE="/var/log/lxc_update.log"
  LOGFILE="/var/log/proxmox_update.log"
  REBOOT=${REBOOT:-NO}
  AUTOREMOVE=${AUTOREMOVE:-NO}
  TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
  ZFS_DATASETS=("rpool/ROOT" "rpool/pveconf")
  SNAPSHOT_TAG="pve-update-via-rmm"
  MAX_SNAPSHOTS=5

  echo "--- LXC Container Update Log - $(date) ---" > "$LXC_LOGFILE"

  if command -v lxc-ls >/dev/null 2>&1; then
    container_ids=$(lxc-ls --active 2>/dev/null)
  else
    container_ids=""
  fi

  if [[ -z "$container_ids" ]]; then
    echo "Keine aktiven LXC-Container gefunden." | tee -a "$LXC_LOGFILE"
  else
    for id in $container_ids; do
      hostname_ct=$(lxc-attach -n "$id" -- hostname 2>/dev/null || echo "unknown")

      update_output=$(lxc-attach -n "$id" -- env DEBIAN_FRONTEND=noninteractive apt-get update 2>&1)
      if echo "$update_output" | grep -qE "GPG-Fehler|GPG error|Fehlschlag beim Holen|Failed to fetch|Einige Indexdateien konnten nicht heruntergeladen werden"; then
        echo "FEHLER beim Aktualisieren der Paketlisten in Container $id ($hostname_ct)!" | tee -a "$LXC_LOGFILE"
        echo "$update_output" | tee -a "$LXC_LOGFILE"
        continue
      fi

      upgradable=$(lxc-attach -n "$id" -- apt list --upgradable 2>/dev/null | grep -c "upgradable")
      if [[ "$upgradable" -eq 0 ]]; then
        echo "OK: Keine neuen Updates für Container $id ($hostname_ct)." | tee -a "$LXC_LOGFILE"
        continue
      fi

      if lxc-attach -n "$id" -- env DEBIAN_FRONTEND=noninteractive apt-get dist-upgrade -y >> "$LXC_LOGFILE" 2>&1; then
        echo "OK: Container $id ($hostname_ct) wurde aktualisiert." | tee -a "$LXC_LOGFILE"
      else
        echo "FEHLER beim Update von Container $id ($hostname_ct)." | tee -a "$LXC_LOGFILE"
      fi
    done
  fi

  echo "--- Proxmox Host Update Log - $(date) ---" > "$LOGFILE"

  update_output=$(apt-get update 2>&1)
  echo "$update_output" | tee -a "$LOGFILE"

  if echo "$update_output" | grep -qE "GPG-Fehler|GPG error|Fehlschlag beim Holen|Failed to fetch|Einige Indexdateien konnten nicht heruntergeladen werden"; then
    echo "FEHLER beim Aktualisieren der Paketlisten auf dem PVE-Host!" | tee -a "$LOGFILE"
    exit 2
  fi

  UPGRADE_COUNT=$(apt list --upgradable 2>/dev/null | grep -c "upgradable")

  if [[ "$UPGRADE_COUNT" -eq 0 ]]; then
    echo "OK: Keine neuen Updates für den Proxmox-Host verfügbar." | tee -a "$LOGFILE"
  else
    declare -A SNAPSHOT_NAMES

    for dataset in "${ZFS_DATASETS[@]}"; do
      if zfs list "$dataset" >/dev/null 2>&1; then
        SNAPSHOT_NAMES[$dataset]="${dataset}@${SNAPSHOT_TAG}-$TIMESTAMP"

        SNAPSHOTS_TO_DELETE=$(zfs list -H -t snapshot -o name 2>/dev/null \
          | grep "^${dataset}@${SNAPSHOT_TAG}-" \
          | sort \
          | head -n -$MAX_SNAPSHOTS)

        if [[ -n "$SNAPSHOTS_TO_DELETE" ]]; then
          echo "$SNAPSHOTS_TO_DELETE" | xargs -r -n1 zfs destroy -r
        fi

        zfs snapshot "${SNAPSHOT_NAMES[$dataset]}"
        echo "Snapshot erstellt: ${SNAPSHOT_NAMES[$dataset]}" | tee -a "$LOGFILE"
      else
        echo "Dataset nicht vorhanden, Snapshot übersprungen: $dataset" | tee -a "$LOGFILE"
      fi
    done

    upgrade_output=$(DEBIAN_FRONTEND=noninteractive apt-get dist-upgrade -y 2>&1)
    apt_rc=$?
    echo "$upgrade_output" | tee -a "$LOGFILE"

    if [[ "$apt_rc" -ne 0 ]]; then
      echo "WARNUNG: apt-get dist-upgrade lieferte Exitcode $apt_rc. Prüfe Systemzustand." | tee -a "$LOGFILE"
    fi
  fi

  DPKG_AUDIT=$(dpkg --audit 2>&1)
  if [[ -n "$DPKG_AUDIT" ]]; then
    echo "FEHLER: dpkg --audit meldet Probleme - kein Reboot und kein autoremove!" | tee -a "$LOGFILE"
    echo "$DPKG_AUDIT" | tee -a "$LOGFILE"
    exit 2
  fi

  BOOT_STATUS=$(proxmox-boot-tool status 2>&1)
  echo "$BOOT_STATUS" | tee -a "$LOGFILE"

  if echo "$BOOT_STATUS" | grep -qiE '^WARN:|^E:|does not exist|skipping|failed|cannot|error'; then
    echo "FEHLER: proxmox-boot-tool nicht sauber - Auto-Reboot blockiert!" | tee -a "$LOGFILE"
    exit 2
  fi

  if [[ "$AUTOREMOVE" == "YES" ]]; then
    echo "Führe apt autoremove aus..." | tee -a "$LOGFILE"
    apt-get autoremove -y 2>&1 | tee -a "$LOGFILE"

    DPKG_AUDIT_AFTER_AUTOREMOVE=$(dpkg --audit 2>&1)
    if [[ -n "$DPKG_AUDIT_AFTER_AUTOREMOVE" ]]; then
      echo "FEHLER: dpkg --audit meldet nach autoremove Probleme - kein Reboot!" | tee -a "$LOGFILE"
      echo "$DPKG_AUDIT_AFTER_AUTOREMOVE" | tee -a "$LOGFILE"
      exit 2
    fi
  fi

  CURRENT_KERNEL=$(uname -r)
  LATEST_KERNEL=$(ls -1 /boot/vmlinuz-*-pve 2>/dev/null \
    | sed 's#/boot/vmlinuz-##' \
    | sort -V \
    | tail -n1)

  if [[ -z "$LATEST_KERNEL" ]]; then
    echo "FEHLER: Kein installierter PVE-Kernel in /boot gefunden - kein Reboot!" | tee -a "$LOGFILE"
    exit 2
  fi

  echo "Aktueller Kernel: $CURRENT_KERNEL" | tee -a "$LOGFILE"
  echo "Neuester Kernel:  $LATEST_KERNEL" | tee -a "$LOGFILE"

  if [[ "$CURRENT_KERNEL" == "$LATEST_KERNEL" ]]; then
    echo "OK: Aktueller Kernel ist bereits gebootet - kein Reboot erforderlich." | tee -a "$LOGFILE"
    exit 0
  fi

  if [[ "$REBOOT" == "YES" ]]; then
    echo "Auto-Reboot freigegeben: neuer Kernel vorhanden, dpkg sauber, proxmox-boot-tool sauber." | tee -a "$LOGFILE"

    if pvesh create /nodes/$(hostname)/status --command reboot; then
      exit 0
    else
      echo "FEHLER: Reboot konnte nicht ausgelöst werden." | tee -a "$LOGFILE"
      exit 2
    fi
  else
    echo "WARNUNG: Neuer Kernel vorhanden, Reboot erforderlich, aber REBOOT != YES." | tee -a "$LOGFILE"
    exit 1
  fi
}

run_debian_like_update() {
  if [[ "$system_type" == "ubuntu" ]]; then
    LOGFILE="/var/log/ubuntu_update.log"
  else
    LOGFILE="/var/log/debian_update.log"
  fi

  REBOOT=${REBOOT:-NO}
  AUTOREMOVE=${AUTOREMOVE:-NO}

  echo "--- Debian/Ubuntu Update Log - $(date) ---" > "$LOGFILE"

  update_output=$(apt-get update 2>&1)
  echo "$update_output" | tee -a "$LOGFILE"

  if echo "$update_output" | grep -qE "GPG-Fehler|GPG error|Fehlschlag beim Holen|Failed to fetch"; then
    echo "FEHLER bei apt update!" | tee -a "$LOGFILE"
    exit 2
  fi

  upgrade_output=$(DEBIAN_FRONTEND=noninteractive apt-get dist-upgrade -y 2>&1)
  apt_rc=$?
  echo "$upgrade_output" | tee -a "$LOGFILE"

  if [[ "$apt_rc" -ne 0 ]]; then
    echo "FEHLER bei apt dist-upgrade!" | tee -a "$LOGFILE"
    exit 2
  fi

  DPKG_AUDIT=$(dpkg --audit 2>&1)
  if [[ -n "$DPKG_AUDIT" ]]; then
    echo "FEHLER: dpkg --audit meldet Probleme!" | tee -a "$LOGFILE"
    echo "$DPKG_AUDIT" | tee -a "$LOGFILE"
    exit 2
  fi

  if [[ "$AUTOREMOVE" == "YES" ]]; then
    apt-get autoremove -y 2>&1 | tee -a "$LOGFILE"
  fi

  if [[ -f /var/run/reboot-required ]]; then
    echo "WARNUNG: Neustart empfohlen." | tee -a "$LOGFILE"
    if [[ "$REBOOT" == "YES" ]]; then
      reboot
      exit 0
    fi
    exit 1
  fi

  echo "OK: System erfolgreich aktualisiert." | tee -a "$LOGFILE"
  exit 0
}

LOCKFILE="/var/run/universal_update.lock"

if [[ -e "$LOCKFILE" ]]; then
  echo "WARNUNG: Update läuft bereits (Lockfile: $LOCKFILE). Abbruch."
  exit 100
fi

trap "rm -f $LOCKFILE" EXIT
touch "$LOCKFILE"

system_type=$(detect_system_type)

case "$system_type" in
  pve)
    run_pve_update
    ;;
  debian|ubuntu)
    run_debian_like_update
    ;;
  *)
    echo "FEHLER: Unbekanntes System. Kein Update möglich."
    exit 3
    ;;
esac
