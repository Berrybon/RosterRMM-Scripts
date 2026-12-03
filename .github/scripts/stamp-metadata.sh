#!/usr/bin/env bash
# Schreibt/aktualisiert einen Metadaten-Kopf (Name, Version, Stand, Quelle) in
# jedem Skript unter linux/, windows/, macos/. Wird von der GitHub Action
# stamp-metadata.yml bei jedem Push auf main ausgeführt - nicht manuell starten,
# außer zum lokalen Testen.
set -euo pipefail

VERSION="$(git describe --tags --always --dirty 2>/dev/null || echo "unversioned")"
DATE="$(date -u +%Y-%m-%d)"
REPO_URL="https://github.com/Berrybon/RosterRMM-Scripts"

START="# === ROSTER-META START (automatisch von GitHub Actions gepflegt, nicht manuell bearbeiten) ==="
END="# === ROSTER-META END ==="

while IFS= read -r -d '' file; do
  name="$(basename "$file")"
  tmp="$(mktemp)"

  # Vorhandenen Meta-Block entfernen (zwischen START und END, inkl. Markerzeilen)
  awk -v start="$START" -v end="$END" '
    $0 == start {skip=1; next}
    $0 == end {skip=0; next}
    skip {next}
    {print}
  ' "$file" > "$tmp"

  {
    echo "$START"
    echo "# Skript:  $name"
    echo "# Version: $VERSION"
    echo "# Stand:   $DATE"
    echo "# Quelle:  $REPO_URL"
    echo "$END"
  } > "$file.meta"

  # Block nach Shebang einfügen (falls vorhanden), sonst ganz oben
  if head -n1 "$tmp" | grep -q '^#!'; then
    {
      head -n1 "$tmp"
      cat "$file.meta"
      tail -n +2 "$tmp"
    } > "$file"
  else
    {
      cat "$file.meta"
      cat "$tmp"
    } > "$file"
  fi

  rm -f "$tmp" "$file.meta"
done < <(find linux windows macos -type f \( -name '*.sh' -o -name '*.ps1' \) -print0 2>/dev/null)
