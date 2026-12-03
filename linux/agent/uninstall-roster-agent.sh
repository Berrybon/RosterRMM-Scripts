#!/bin/sh
# === ROSTER-META START (automatisch von GitHub Actions gepflegt, nicht manuell bearbeiten) ===
# Skript:  uninstall-roster-agent.sh
# Version: 7cf5064-dirty
# Stand:   2026-12-03
# Quelle:  https://github.com/Berrybon/RosterRMM-Scripts
# === ROSTER-META END ===
set -eu

# Entkoppelt ausführen, damit der Agent sich nicht vor der Bereinigung selbst beendet
nohup sh -c '
  sleep 2
  if [ -x /usr/local/bin/roster-agent ] && [ -f /etc/roster/agent.yaml ]; then
    /usr/local/bin/roster-agent -config /etc/roster/agent.yaml stop >/dev/null 2>&1 || true
    /usr/local/bin/roster-agent -config /etc/roster/agent.yaml uninstall >/dev/null 2>&1 || true
  fi
  rm -f /usr/local/bin/roster-agent
  rm -rf /etc/roster /var/lib/roster
  if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload >/dev/null 2>&1 || true
  fi
' >/dev/null 2>&1 &

echo "Deinstallation des Roster Agents wurde im Hintergrund gestartet."
exit 0
