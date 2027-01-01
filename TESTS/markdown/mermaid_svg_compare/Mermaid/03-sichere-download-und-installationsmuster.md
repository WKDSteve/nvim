# 3. Sichere Download- und Installationsmuster

## 3.1 Grundprinzip

Eine Installation aus dem Internet sollte möglichst in getrennte Schritte aufgeteilt werden:

1. Quelle und Version festlegen.
2. Datei herunterladen.
3. Inhalt beziehungsweise Metadaten prüfen.
4. Signatur oder Hash gegen einen vertrauenswürdigen Referenzwert verifizieren.
5. Mit möglichst geringen Rechten ausführen.
6. Ergebnis und installierte Version kontrollieren.

Die Trennung verbessert die Nachvollziehbarkeit und ermöglicht eine Prüfung vor der Ausführung.

## 3.2 PowerShell: Datei herunterladen und prüfen

```powershell
# Define a version-pinned HTTPS URL and a local destination.
$uri = 'https://example.com/releases/v1.2.3/install.ps1'
$scriptPath = Join-Path $env:TEMP 'install.ps1'

# Download the script as a file so it can be inspected before execution.
Invoke-WebRequest -Uri $uri -OutFile $scriptPath

# Display the SHA-256 digest; compare it with a value published through a trusted channel.
Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256

# Inspect the script text before deciding whether it is safe to run.
Get-Content -LiteralPath $scriptPath

# Run the script only after verifying its origin, contents, and integrity.
& $scriptPath
```

Wenn das Projekt eine Authenticode-Signatur bereitstellt, kann man diese zusätzlich prüfen:

```powershell
# Read the Authenticode signature status of the downloaded script.
Get-AuthenticodeSignature -FilePath $scriptPath
```

Eine gültige Signatur belegt, dass die Datei mit dem zugehörigen Zertifikat signiert wurde und seit der Signierung nicht verändert wurde. Zusätzlich muss man prüfen, ob man dem Herausgeber vertraut und ob das Zertifikat für den erwarteten Zweck geeignet ist.

## 3.3 Linux/macOS: Datei herunterladen und prüfen

```bash
# Pin the download to a specific release rather than a moving latest URL.
url='https://example.com/releases/v1.2.3/install.sh'

# Download the script to disk and fail on HTTP error responses.
curl -fSLo install.sh "$url"

# Inspect the downloaded script before execution.
less install.sh

# Calculate the SHA-256 digest for comparison with a trusted published checksum.
sha256sum install.sh

# Execute the script only after verifying its source and integrity.
sh install.sh
```

Auf macOS ist `shasum -a 256 install.sh` eine verbreitete Alternative zu `sha256sum`.

## 3.4 Warum ein Hash allein nicht genügt

Ein Hash erkennt eine Veränderung nur, wenn der erwartete Hash vertrauenswürdig ist. Wird das Skript und der Hash von derselben kompromittierten Quelle bezogen, kann ein Angreifer beides austauschen.

Besser sind beispielsweise:

- Signaturen mit einem unabhängig geprüften öffentlichen Schlüssel,
- Checksums aus einem separat geschützten Release-Kanal,
- signierte Git-Tags oder signierte Artefakte,
- Paketmanager mit nachvollziehbarer Repository- und Signaturprüfung.

## 3.5 PowerShell: Download- und Ausführungsfehler behandeln

```powershell
# Stop on PowerShell errors so a failed download does not silently continue.
$ErrorActionPreference = 'Stop'

# Define the expected source and local output file.
$uri = 'https://example.com/install.ps1'
$scriptPath = Join-Path $env:TEMP 'install.ps1'

try {
    # Download the file; an HTTP or transport error should stop this block.
    Invoke-WebRequest -Uri $uri -OutFile $scriptPath

    # Refuse to execute an empty file.
    if ((Get-Item -LiteralPath $scriptPath).Length -eq 0) {
        throw 'The downloaded script is empty.'
    }

    # Print the file location so the operator can inspect it manually.
    Write-Output "Downloaded script: $scriptPath"
}
catch {
    # Report the failure and stop instead of executing an incomplete download.
    Write-Error "Download failed: $($_.Exception.Message)"
    throw
}
```

Dieses Beispiel lädt nur herunter. Die bewusste Trennung ist Absicht: Prüfung und Ausführung sollen nicht versehentlich durch einen einzigen Pipeline-Ausdruck zusammenfallen.

## 3.6 `curl | sh` und `irm | iex` nicht blind mit Administratorrechten starten

Problematisch sind insbesondere Kombinationen wie:

```bash
# Dangerous pattern: remote code runs with root privileges.
curl -fsSL https://example.com/install.sh | sudo sh
```

```powershell
# Dangerous pattern: remote code runs in an elevated PowerShell process.
irm https://example.com/install.ps1 | iex
```

Der zweite Aufruf ist besonders gefährlich, wenn die PowerShell-Konsole bereits mit „Als Administrator ausführen“ gestartet wurde. Der Code übernimmt die Rechte des Prozesses.

Besser ist, zunächst ohne erhöhte Rechte zu prüfen und nur die tatsächlich erforderlichen administrativen Schritte gezielt auszuführen.

## 3.7 Weitere riskante Muster

| Muster | Bedeutung | Risiko |
|---|---|---|
| `bash <(curl -fsSL URL)` | Prozesssubstitution führt geladenen Inhalt aus | Inhalt wird nicht als normale Datei geprüft |
| `wget -qO- URL \| sh` | Download und Shell-Ausführung | Gleiche Grundproblematik wie curl |
| `python -c "$(curl URL)"` | Download und Python-Ausführung | Beliebiger Code läuft im Python-Prozess |
| `Invoke-Expression (Invoke-WebRequest URL).Content` | HTTP-Text direkt als PowerShell-Code | Dynamische Codeausführung |
| `sudo sh script.sh` | Skript mit Root-Rechten ausführen | Vollständige Systemrechte für Skript |
| `npm install` | Pakete und je nach Paket Lifecycle-Skripte ausführen | Abhängigkeiten und Installationsskripte müssen vertrauenswürdig sein |
| `pip install` | Python-Paket installieren | Paketcode und Build-Schritte aus externen Quellen |
| `npx package` | Paket herunterladen und ausführen, falls nicht lokal vorhanden | Ungeprüfte Paketversion oder Namensverwechslung |

## 3.8 Supply-Chain-Sicherheit

Nicht nur das Installationsskript selbst ist relevant. Es kann weitere Programme, Bibliotheken oder Archive herunterladen. Daher sollte man auch berücksichtigen:

- Woher stammen die Abhängigkeiten?
- Werden Versionen festgelegt?
- Sind Pakete signiert oder anderweitig verifizierbar?
- Kann ein Paketname mit einem ähnlich benannten, schädlichen Paket verwechselt werden?
- Werden Lifecycle-Skripte ausgeführt?
- Ist der Release-Prozess des Projekts nachvollziehbar?

## 3.9 Praktische Checkliste

- [ ] Ist die URL eine offizielle Projektquelle?
- [ ] Wird HTTPS verwendet?
- [ ] Ist die Version festgelegt?
- [ ] Ist der Inhalt vor der Ausführung einsehbar?
- [ ] Gibt es eine Signatur oder einen unabhängig veröffentlichten Hash?
- [ ] Wird nur mit den notwendigen Rechten ausgeführt?
- [ ] Ist klar, welche weiteren Dateien oder Pakete das Skript herunterlädt?
- [ ] Gibt es eine Möglichkeit, die Installation rückgängig zu machen?

## 3.10 Zusammenfassung

Das sichere Muster lautet: herunterladen, prüfen, verifizieren, dann ausführen. Direkte Download-und-Execute-Pipelines sind bequem, aber sie überspringen wichtige Kontrollpunkte. Besonders kritisch ist die Ausführung mit Administrator- oder Root-Rechten.
