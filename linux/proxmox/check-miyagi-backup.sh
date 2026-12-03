#!/bin/bash
# === ROSTER-META START (automatisch von GitHub Actions gepflegt, nicht manuell bearbeiten) ===
# Skript:  check-miyagi-backup.sh
# Version: 7cf5064-dirty
# Stand:   2026-12-03
# Quelle:  https://github.com/Berrybon/RosterRMM-Scripts
# === ROSTER-META END ===
# Prüft den Miyagi-Backup-Status (ZFS-Replikation + PBS-Backup) über die
# bereits vorhandenen CheckMK-Spool-Dateien auf dem PVE-Host. Funktioniert
# auch während der PBS-Host die meiste Zeit ausgeschaltet ist, da Miyagi
# die Ergebnisse nach jedem Lauf lokal auf dem PVE-Host ablegt.
#
# Exit 0: alles ok. Exit 1: mindestens ein Check fehlgeschlagen/veraltet.
set -u

SPOOL_DIR="/var/lib/check_mk_agent/spool"
PBS_FILE_PATTERN="checkpbs"
ZSYNC_FILE_PATTERN="bashclub:zsync"

fail_count=0
messages=()

check_spool_file() {
    local filepath="$1"
    local filename
    filename=$(basename "$filepath")
    local max_age="${filename%%_*}"

    if ! [[ "$max_age" =~ ^[0-9]+$ ]]; then
        messages+=("UNBEKANNT: $filename hat kein gültiges Alterspräfix")
        fail_count=$((fail_count + 1))
        return
    fi

    local file_mtime now file_age
    file_mtime=$(stat -c %Y "$filepath")
    now=$(date +%s)
    file_age=$((now - file_mtime))

    if [ "$file_age" -gt "$max_age" ]; then
        messages+=("VERALTET: $filename ist $((file_age / 3600))h alt (max. $((max_age / 3600))h)")
        fail_count=$((fail_count + 1))
        return
    fi

    # Items können mehrfach vorkommen (Datei wird pro Lauf ergänzt statt
    # überschrieben) – es zählt nur der jeweils letzte Eintrag pro Item.
    local -A last_status=()
    local -A last_message=()
    local -a item_order=()

    while IFS= read -r line; do
        [[ "$line" == '<<<local>>>'* ]] && continue
        [ -z "$line" ] && continue

        local status item message
        status=$(awk '{print $1}' <<< "$line")
        item=$(awk '{print $2}' <<< "$line")
        message=$(sed -n 's/.* - //p' <<< "$line")

        [[ -v last_status[$item] ]] || item_order+=("$item")
        last_status[$item]="$status"
        last_message[$item]="$message"
    done < "$filepath"

    local item
    for item in "${item_order[@]}"; do
        local status="${last_status[$item]}"
        case "$status" in
            0) ;;
            1|2|3)
                messages+=("FEHLER: $item - ${last_message[$item]:-kein Replikat/Backup gefunden}")
                fail_count=$((fail_count + 1))
                ;;
            *)
                messages+=("UNBEKANNT: $item - Status '$status' nicht erkannt")
                fail_count=$((fail_count + 1))
                ;;
        esac
    done
}

if [ ! -d "$SPOOL_DIR" ]; then
    echo "FEHLER: Spool-Verzeichnis $SPOOL_DIR nicht gefunden (check_mk_agent installiert?)"
    exit 1
fi

pbs_files=("$SPOOL_DIR"/*"$PBS_FILE_PATTERN"*)
zsync_files=("$SPOOL_DIR"/*"$ZSYNC_FILE_PATTERN"*)

if [ ! -e "${pbs_files[0]}" ]; then
    messages+=("FEHLER: keine PBS-Backup-Spool-Datei gefunden (Muster '*${PBS_FILE_PATTERN}*')")
    fail_count=$((fail_count + 1))
else
    for f in "${pbs_files[@]}"; do
        check_spool_file "$f"
    done
fi

if [ ! -e "${zsync_files[0]}" ]; then
    messages+=("FEHLER: keine ZFS-Replikations-Spool-Datei gefunden (Muster '*${ZSYNC_FILE_PATTERN}*')")
    fail_count=$((fail_count + 1))
else
    for f in "${zsync_files[@]}"; do
        check_spool_file "$f"
    done
fi

if [ "$fail_count" -eq 0 ]; then
    echo "OK: PBS-Backup und ZFS-Replikation (Miyagi) aktuell. Fehlgeschlagene Checks: 0"
    exit 0
fi

printf '%s\n' "${messages[@]}"
echo "Fehlgeschlagene Checks: $fail_count"
exit 1
