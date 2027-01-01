# 1. `irm URL | iex` gegenüber `curl URL | sh`

## 1.1 Kurzantwort

Ja. Man kann die beiden Muster als funktionale Gegenstücke betrachten:

```powershell
# PowerShell: Download response, then execute it as PowerShell code.
irm https://example.com/install.ps1 | iex
```

```bash
# Bash/sh: Download a script, then execute it as shell code.
curl -fsSL https://example.com/install.sh | sh
```

Beide Befehle verbinden zwei Schritte über eine Pipe:

1. Inhalte von einer URL abrufen.
2. Die empfangenen Inhalte unmittelbar als Programmcode ausführen.

Das ist jedoch nur eine konzeptionelle Entsprechung. Die Programme, Datenmodelle und Fehlerbehandlungen unterscheiden sich.

## 1.2 Was bedeutet `irm`?

`irm` ist unter Windows PowerShell und PowerShell 7 ein eingebauter Alias für:

```powershell
Invoke-RestMethod
```

`Invoke-RestMethod` sendet HTTP- und HTTPS-Anfragen und verarbeitet die Antwort. Bei JSON-Antworten erzeugt PowerShell beispielsweise häufig direkt PowerShell-Objekte. Bei Textantworten erhält man Text.

```powershell
# Display the command to which the alias resolves.
Get-Alias irm

# Retrieve a text or structured response from an HTTP endpoint.
Invoke-RestMethod -Uri 'https://example.com/api/status'
```

Für einen rohen Datei-Download ist `Invoke-WebRequest` oder ein expliziter Download mit `-OutFile` oft passender.

## 1.3 Was bedeutet `iex`?

`iex` ist der Alias für:

```powershell
Invoke-Expression
```

`Invoke-Expression` interpretiert einen String als PowerShell-Ausdruck beziehungsweise PowerShell-Code und führt ihn im aktuellen PowerShell-Kontext aus.

```powershell
# Store a harmless PowerShell expression as text.
$code = 'Write-Output "Hello from PowerShell"'

# Execute the text as PowerShell code.
Invoke-Expression $code
```

Bei `irm URL | iex` wird die HTTP-Antwort über die Pipeline an `Invoke-Expression` übergeben. Liefert der Server PowerShell-Code als Text, wird dieser ausgeführt.

## 1.4 Was bedeutet `curl | sh`?

`curl` ruft eine URL ab. Die Optionen bedeuten im verbreiteten curl-Aufruf:

- `-f`: HTTP-Fehlerstatus als Fehler behandeln.
- `-s`: weniger Ausgaben erzeugen.
- `-S`: Fehler trotz Silent-Modus anzeigen.
- `-L`: HTTP-Weiterleitungen verfolgen.

Die Pipe übergibt die heruntergeladenen Bytes beziehungsweise den Text an `sh`. Die Shell liest diese Eingabe als Shell-Skript und führt die Befehle aus.

```bash
# Download a shell script and execute it with sh.
curl -fsSL https://example.com/install.sh | sh
```

`sh` ist nicht zwingend Bash. Auf vielen Systemen verweist `/bin/sh` auf eine POSIX-kompatible Shell wie dash, ash oder eine andere Implementierung. Ein Skript, das Bash-spezifische Syntax verwendet, sollte ausdrücklich mit Bash ausgeführt werden.

```bash
# Execute a script that specifically requires Bash.
curl -fsSL https://example.com/install.sh | bash
```

## 1.5 Direkter Vergleich

| Aufgabe | PowerShell | Linux/macOS |
|---|---|---|
| HTTP-Antwort abrufen | `irm URL` | `curl URL` |
| Datei herunterladen | `Invoke-WebRequest -Uri URL -OutFile file` | `curl -o file URL` |
| Text als Code ausführen | `iex $text` | `sh -c "$text"` |
| Download direkt ausführen | `irm URL \| iex` | `curl -fsSL URL \| sh` |
| Skriptdatei ausführen | `.\script.ps1` | `./script.sh` oder `sh script.sh` |

## 1.6 Der entscheidende Unterschied: PowerShell-Objekte und Text

PowerShell besitzt eine objektbasierte Pipeline. Viele Cmdlets geben .NET-Objekte weiter, nicht bloß formatierte Textzeilen. Native Unix-Pipelines übertragen dagegen üblicherweise Byte- oder Textströme zwischen Prozessen.

`Invoke-RestMethod` ist auf die Verarbeitung von Web-APIs ausgelegt. Wenn die Antwort JSON ist, kann daraus ein Objekt werden. Für `Invoke-Expression` braucht man aber ausführbaren PowerShell-Text. Deshalb ist `irm URL | iex` nur sinnvoll, wenn der Server tatsächlich ein Skript als Text liefert.

Bei einem Installationsendpunkt sollte man außerdem den erwarteten Inhaltstyp und die tatsächlich empfangene Antwort prüfen. Eine Fehlerseite, ein Login-Redirect oder eine Proxy-Meldung kann sonst an der Stelle landen, an der man ausführbaren Code erwartet.

## 1.7 Sicherheitsrisiko: Download und Ausführung in einem Schritt

Das Muster ist nicht grundsätzlich bösartig. Es wird von legitimen Projekten für Installationsskripte verwendet. Es birgt aber ein erhebliches Vertrauensrisiko:

- Der Server kann jederzeit anderen Code ausliefern.
- DNS, TLS-Zertifikate, CDN, Hosting-Konto oder Release-Prozess können kompromittiert werden.
- Ein beweglicher URL-Pfad wie `/latest/install.ps1` kann morgen einen anderen Inhalt liefern.
- Der Code wird häufig mit den Rechten des aktuellen Benutzers ausgeführt.
- Wird die Shell zuvor als Administrator beziehungsweise root gestartet, erhält auch das Skript diese erhöhten Rechte.
- Der Code kann weitere Dateien herunterladen, Prozesse starten, Konten verändern oder Daten auslesen.
- Bei einer Pipeline sieht man den Inhalt vor der Ausführung nicht automatisch.

HTTPS schützt die Übertragung gegen viele Manipulationen auf dem Transportweg. HTTPS beweist aber nicht, dass der Anbieter vertrauenswürdig ist oder dass der ausgelieferte Code harmlos ist.

> Merksatz: `irm URL | iex` und `curl URL | sh` bedeuten praktisch „Code aus dem Internet laden und sofort ausführen“. Die eigentliche Sicherheitsentscheidung steckt im Vertrauen in Quelle, Release-Prozess und Inhalt.

## 1.8 Besseres Vorgehen: erst herunterladen, dann prüfen, dann ausführen

PowerShell:

```powershell
# Define the script URL and a local inspection path.
$uri = 'https://example.com/install.ps1'
$scriptPath = Join-Path $env:TEMP 'install.ps1'

# Download the script to a file instead of executing the response immediately.
Invoke-WebRequest -Uri $uri -OutFile $scriptPath

# Display the downloaded content for inspection.
Get-Content -LiteralPath $scriptPath

# Calculate a SHA-256 hash for comparison with a trusted published checksum.
Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256

# Execute only after the source and contents have been verified.
& $scriptPath
```

Linux/macOS:

```bash
# Download the script to a local file instead of piping it directly to a shell.
curl -fsSLo install.sh https://example.com/install.sh

# Inspect the script before execution.
less install.sh

# Calculate a SHA-256 checksum for comparison with a trusted published value.
sha256sum install.sh

# Execute only after verifying the source and contents.
sh install.sh
```

Ein Hash ist nur dann ein Echtheitsnachweis, wenn der erwartete Hash über einen unabhängigen, vertrauenswürdigen Kanal bezogen wurde. Einen Hash von derselben kompromittierten Download-Seite zu laden, schützt nicht vor einer Manipulation dieser Seite.

## 1.9 PowerShell-Execution-Policy ist keine Sicherheitsgarantie

Die PowerShell Execution Policy steuert, unter welchen Bedingungen Skriptdateien geladen werden dürfen. Sie ist ausdrücklich kein vollständiges Sicherheits- oder Sandbox-System.

`Invoke-Expression` führt einen String im laufenden PowerShell-Prozess aus. Deshalb darf man nicht annehmen, dass die Execution Policy einen solchen dynamischen Ausdruck zuverlässig wie eine gespeicherte `.ps1`-Datei blockiert.

Auch `Set-ExecutionPolicy Bypass` sollte nicht als normale Lösung verwendet werden. Es entfernt eine Schutzschranke für Skriptdateien, macht unbekannten Code aber nicht vertrauenswürdig.

## 1.10 Wann ist das Muster vertretbar?

Ein solches Installationsmuster kann vertretbar sein, wenn:

- die Quelle offiziell und eindeutig dem Projekt zugeordnet ist,
- die Verbindung per HTTPS erfolgt,
- der Installationsmechanismus vom Projekt dokumentiert ist,
- der Inhalt beziehungsweise Release nachvollziehbar geprüft werden kann,
- möglichst eine feste Version statt eines veränderlichen `latest`-Endpunkts verwendet wird,
- das Skript nicht unnötig mit Administrator-/Root-Rechten läuft,
- die Aktionen des Skripts nachvollziehbar sind.

Für kritische Systeme sind signierte Releases, Paketmanager oder reproduzierbare Installationsprozesse vorzuziehen.

## 1.11 Zusammenfassung

`irm URL | iex` ist das PowerShell-Gegenstück zu `curl URL | sh`, sofern der Server PowerShell-Code liefert. `irm` ruft die Webantwort ab, `iex` führt den empfangenen Text aus. Das ist bequem, aber riskant. Sicherer ist: herunterladen, Inhalt prüfen, Hash oder Signatur verifizieren und erst danach ausführen.
