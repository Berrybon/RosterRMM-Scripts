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
