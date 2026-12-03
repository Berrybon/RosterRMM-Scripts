# RosterRMM-Scripts

Sammlung von Verwaltungs-, Wartungs- und Deinstallations-Skripten für **Roster RMM** (Linux, Windows, macOS).

## 📂 Ordnerstruktur

* `linux/` – Shell-Skripte (`.sh`) für Debian, Ubuntu, RHEL & Co.
* `windows/` – PowerShell-Skripte (`.ps1`) für Windows-Clients und -Server
* `macos/` – Shell-Skripte (`.sh`) für macOS-Systeme

---

## 📜 Verfügbare Skripte

### Linux

| Skript | Pfad | Shell | Beschreibung |
| :--- | :--- | :--- | :--- |
| **Roster Agent deinstallieren** | `linux/agent/uninstall-roster-agent.sh` | `shell (Linux/macOS)` | Stoppt den Roster-Dienst, deregistriert ihn und löscht Binary sowie Konfigurationsdaten entkoppelt im Hintergrund. |
| **Miyagi Backup-Check (ZFS+PBS)** | `linux/proxmox/check-miyagi-backup.sh` | `shell (Linux/macOS)` | Prüft ZFS-Replikation und PBS-Backup-Status über die lokalen CheckMK-Spool-Dateien des Miyagi-Workflows (funktioniert auch während der PBS-Host die meiste Zeit ausgeschaltet ist). Exit 0 = ok, Exit 1 = Fehler. Als Skript-Check (Exit-Code) in einer Richtlinie verwenden. |
| **Proxmox/Debian/Ubuntu Update + Reboot** | `linux/proxmox/proxmox-debian-update-reboot.sh` | `shell (Linux/macOS)` | Erkennt PVE/Debian/Ubuntu automatisch. Auf PVE: aktualisiert zuerst alle laufenden LXC-Container, dann den Host mit ZFS-Snapshot vor dem Upgrade, rebootet nur bei `REBOOT=YES` **und** vorhandenem neuem Kernel (Checks: dpkg --audit, proxmox-boot-tool). Steuerung über Umgebungsvariablen `REBOOT`/`AUTOREMOVE`. |

### Windows

| Skript | Pfad | Shell | Beschreibung |
| :--- | :--- | :--- | :--- |
| *In Planung* | `windows/...` | `PowerShell` | – |

### macOS

| Skript | Pfad | Shell | Beschreibung |
| :--- | :--- | :--- | :--- |
| *In Planung* | `macos/...` | `shell (Linux/macOS)` | – |

---

## ⚙️ Verwendung in Roster RMM

1. Gewünschtes Skript im Repository öffnen und den Inhalt kopieren.
2. In Roster RMM unter **Skripte** ein neues Skript anlegen.
3. Passende **Plattform** (`Linux`, `Windows`, `macOS`) und **Shell** auswählen.
4. Code einfügen und speichern.

## ⚠️ Sicherheitshinweise

* **Keine Zugangsdaten:** In diesem Repository werden keinerlei Server-URLs, API-Keys oder Enrollment-Tokens gespeichert.
* **Vorab testen:** Alle Skripte vor dem flächendeckenden Rollout auf einem Testsystem prüfen.

## 🙏 Credits

Einige Skripte in diesem Repository basieren auf oder sind inspiriert von der großartigen Arbeit des [Bashclub](https://github.com/bashclub) (u. a. miyagi-backup, proxmox-zfs-postinstall, trmm-scripts). Vielen Dank dafür!
