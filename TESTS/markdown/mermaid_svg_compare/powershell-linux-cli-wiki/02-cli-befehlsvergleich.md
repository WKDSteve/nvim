# 2. Vergleich populärer CLI-Befehle: PowerShell, Bash und Zsh

Dieser Abschnitt ordnet häufig verwendete Befehle nach ihrer Aufgabe. Die Entsprechungen sind funktional gemeint; sie sind nicht immer bytegenau oder semantisch identisch.

## 2.1 Befehlsauflösung und Hilfe

| Aufgabe | PowerShell | Bash/Zsh/Linux |
|---|---|---|
| Hilfe anzeigen | `Get-Help Get-Process` | `man ps` oder `ps --help` |
| Befehlsauflösung | `Get-Command git` | `command -v git` |
| Alias anzeigen | `Get-Alias ls` | `alias ls` |
| Alle Befehlsarten finden | `Get-Command *python*` | `type -a python` |
| Version anzeigen | `pwsh --version` | `bash --version`, `zsh --version` |

PowerShell-Befehle sind häufig Cmdlets mit dem Muster `Verb-Noun`, zum Beispiel `Get-ChildItem` oder `Stop-Process`.

## 2.2 Dateien und Verzeichnisse

| Aufgabe | PowerShell | Bash/Zsh |
|---|---|---|
| Aktuelles Verzeichnis | `Get-Location` | `pwd` |
| Verzeichnis wechseln | `Set-Location path` | `cd path` |
| Dateien auflisten | `Get-ChildItem` | `ls` |
| Verzeichnis erstellen | `New-Item -ItemType Directory path` | `mkdir -p path` |
| Datei kopieren | `Copy-Item src dst` | `cp src dst` |
| Datei verschieben | `Move-Item src dst` | `mv src dst` |
| Datei löschen | `Remove-Item file` | `rm file` |
| Dateiinhalt anzeigen | `Get-Content file` | `cat file` |
| Datei fortlaufend beobachten | `Get-Content file -Wait` | `tail -f file` |
| Text in Datei schreiben | `Set-Content file 'text'` | `printf '%s\n' 'text' > file` |
| An Datei anhängen | `Add-Content file 'text'` | `printf '%s\n' 'text' >> file` |

Achtung: PowerShell-Aliase wie `ls`, `cat`, `cp`, `mv` und `rm` verweisen häufig auf Cmdlets und verhalten sich nicht in jedem Detail wie die gleichnamigen Unix-Programme. Skripte sollten deshalb besser die vollständigen Cmdlet-Namen verwenden.

## 2.3 Prozesse und Systeminformationen

| Aufgabe | PowerShell | Bash/Zsh/Linux |
|---|---|---|
| Prozesse anzeigen | `Get-Process` | `ps aux` |
| Prozess nach Name suchen | `Get-Process pwsh` | `pgrep -a pwsh` |
| Prozess beenden | `Stop-Process -Id 1234` | `kill 1234` |
| Prozessbaum anzeigen | `Get-CimInstance Win32_Process` (mit Aufbereitung) | `pstree -p` |
| Umgebungsvariable lesen | `$env:PATH` | `printf '%s\n' "$PATH"` |
| Umgebungsvariable setzen | `$env:NAME = 'value'` | `export NAME='value'` |
| Systeminformationen | `Get-ComputerInfo` | `uname -a` |
| Speicherplatz | `Get-Volume` | `df -h` |
| Arbeitsspeicher | `Get-CimInstance Win32_OperatingSystem` | `free -h` |

## 2.4 Netzwerk und HTTP

| Aufgabe | PowerShell | Bash/Zsh/Linux |
|---|---|---|
| HTTP-GET / API | `Invoke-RestMethod URL` (`irm`) | `curl URL` |
| HTTP mit Header | `Invoke-RestMethod -Headers $headers -Uri URL` | `curl -H 'Name: value' URL` |
| Datei herunterladen | `Invoke-WebRequest -Uri URL -OutFile file` | `curl -o file URL` |
| HTTP-Status/Response untersuchen | `Invoke-WebRequest -Uri URL` | `curl -i URL` |
| DNS-Abfrage | `Resolve-DnsName example.com` | `dig example.com` oder `nslookup example.com` |
| Verbindung testen | `Test-NetConnection host -Port 443` | `nc -vz host 443` |
| Routing anzeigen | `Get-NetRoute` | `ip route` |
| Netzwerkverbindungen | `Get-NetTCPConnection` | `ss -tunap` |

`curl` ist in PowerShell 7 üblicherweise das native curl-Programm, sofern es installiert und im `PATH` liegt. In älteren Windows-PowerShell-Umgebungen war `curl` teilweise ein Alias für `Invoke-WebRequest`. Daher bei Unsicherheit `Get-Command curl` verwenden.

## 2.5 Textverarbeitung und Pipeline

| Aufgabe | PowerShell | Bash/Zsh/Linux |
|---|---|---|
| Text suchen | `Select-String 'pattern' file` | `grep 'pattern' file` |
| Dateien finden | `Get-ChildItem -Recurse -Filter '*.log'` | `find . -name '*.log'` |
| Zeilen sortieren | `Sort-Object` | `sort` |
| Duplikate entfernen | `Sort-Object -Unique` | `sort -u` |
| Anzahl zählen | `Measure-Object` | `wc -l` |
| JSON parsen | `ConvertFrom-Json` | `jq` |
| JSON erzeugen | `ConvertTo-Json` | `jq -n` |
| Text ersetzen | `-replace 'old','new'` | `sed 's/old/new/g'` |

Der wichtigste konzeptionelle Unterschied: PowerShell-Pipelines transportieren typischerweise Objekte. Unix-Pipelines transportieren standardmäßig Text/Bytes. Das beeinflusst Sortierung, Filterung, Formatierung und Skriptkomposition.

## 2.6 Paketmanager und Softwareinstallation

| Ökosystem | Installieren | Aktualisieren |
|---|---|---|
| Windows winget | `winget install Git.Git` | `winget upgrade --all` |
| Windows Chocolatey | `choco install git` | `choco upgrade all` |
| Windows Scoop | `scoop install git` | `scoop update *` |
| Debian/Ubuntu APT | `sudo apt install git` | `sudo apt update && sudo apt upgrade` |
| Fedora DNF | `sudo dnf install git` | `sudo dnf upgrade` |
| Arch pacman | `sudo pacman -S git` | `sudo pacman -Syu` |
| macOS Homebrew | `brew install git` | `brew upgrade` |

Paketmanager verwalten Versionen, Abhängigkeiten und Installationsdateien. Sie sind im Allgemeinen besser nachvollziehbar als ein beliebiger Download mit anschließender direkter Skriptausführung. Auch Paketquellen und Maintainer müssen allerdings vertrauenswürdig sein.

## 2.7 Archive

| Aufgabe | PowerShell | Bash/Zsh |
|---|---|---|
| ZIP erstellen | `Compress-Archive -Path src -DestinationPath out.zip` | `zip -r out.zip src` |
| ZIP entpacken | `Expand-Archive -Path out.zip -DestinationPath out` | `unzip out.zip -d out` |
| tar.gz entpacken | `tar -xzf archive.tar.gz` | `tar -xzf archive.tar.gz` |
| tar.gz erstellen | `tar -czf archive.tar.gz folder` | `tar -czf archive.tar.gz folder` |

`tar` ist unter aktuellen Windows-Versionen häufig verfügbar, beispielsweise über Windows-Komponenten oder Entwicklungsumgebungen. Die Verfügbarkeit sollte geprüft werden.

## 2.8 SSH und Remote-Ausführung

| Aufgabe | PowerShell | Bash/Zsh |
|---|---|---|
| SSH-Verbindung | `ssh user@host` | `ssh user@host` |
| Datei kopieren | `scp file user@host:/path` | `scp file user@host:/path` |
| Remote-Befehl | `ssh user@host 'command'` | `ssh user@host 'command'` |

SSH ist plattformübergreifend verfügbar. Bei Remote-Befehlen ist zu beachten, welche Shell auf dem Zielsystem den übergebenen Text interpretiert.

## 2.9 Merksätze

- Ähnliche Befehlsnamen bedeuten nicht automatisch identisches Verhalten.
- PowerShell arbeitet objektorientiert in der Pipeline; Unix-Shells meist text-/byteorientiert.
- Aliase sind für interaktive Nutzung bequem, in Skripten aber oft weniger eindeutig.
- Für plattformübergreifende Dokumentation sollte man die vollständigen Befehle und ihre Unterschiede nennen.
- Paketmanager sind für reguläre Softwareinstallationen meist nachvollziehbarer als ungeprüfte Download-und-Execute-Pipelines.
