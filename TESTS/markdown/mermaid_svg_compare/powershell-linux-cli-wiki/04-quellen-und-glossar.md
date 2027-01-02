# 4. Quellen und Glossar

## 4.1 Offizielle PowerShell-Dokumentation

| Thema | Quelle | Beschreibung |
|---|---|---|
| `Invoke-RestMethod` | [Microsoft Learn – Invoke-RestMethod](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/invoke-restmethod) | HTTP-/HTTPS-Anfragen und Verarbeitung der Antwort |
| `Invoke-WebRequest` | [Microsoft Learn – Invoke-WebRequest](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/invoke-webrequest) | Webanfragen und Download in Dateien |
| `Invoke-Expression` | [Microsoft Learn – Invoke-Expression](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/invoke-expression) | Auswertung eines Strings als PowerShell-Ausdruck |
| Aliase | [Microsoft Learn – about_Aliases](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_aliases) | Alias-Konzept und Auflösung |
| Execution Policy | [Microsoft Learn – about_Execution_Policies](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_execution_policies) | Skriptausführungsrichtlinien und deren Sicherheitsgrenzen |
| Pipeline | [Microsoft Learn – about_Pipelines](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_pipelines) | Objektbasierte PowerShell-Pipeline |
| `Get-Command` | [Microsoft Learn – Get-Command](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/get-command) | Auflösung von Cmdlets, Funktionen, Aliases und Programmen |

## 4.2 Offizielle curl- und Shell-Dokumentation

| Thema | Quelle | Beschreibung |
|---|---|---|
| curl Manual | [curl.se – man page](https://curl.se/docs/manpage.html) | Optionen wie `-f`, `-s`, `-S`, `-L` und `-o` |
| curl FAQ | [curl.se – FAQ](https://curl.se/docs/faq.html) | Verhalten und typische Fragen zu curl |
| Bash Manual | [GNU Bash Reference Manual](https://www.gnu.org/software/bash/manual/) | Bash-Syntax, Ausführung und Shell-Verhalten |
| POSIX Shell | [The Open Group – Shell Command Language](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html) | Standardisierte Shell-Syntax |
| GNU Coreutils | [GNU Coreutils Manual](https://www.gnu.org/software/coreutils/manual/) | Unix-Werkzeuge wie `cat`, `cp`, `mv`, `rm`, `sort` und `wc` |

## 4.3 Paketmanager und Supply Chain

| Thema | Quelle |
|---|---|
| Windows Package Manager | [Microsoft Learn – winget](https://learn.microsoft.com/windows/package-manager/winget/) |
| Homebrew | [Homebrew Documentation](https://docs.brew.sh/) |
| APT | [Debian APT User's Guide](https://www.debian.org/doc/manuals/apt-guide/) |
| npm Audit | [npm Docs – npm audit](https://docs.npmjs.com/cli/commands/npm-audit) |
| Python Packaging | [Python Packaging User Guide](https://packaging.python.org/) |

## 4.4 Glossar

| Begriff | Erklärung |
|---|---|
| Alias | Alternativer Name für einen Befehl, eine Funktion oder ein Cmdlet |
| Cmdlet | PowerShell-Befehl mit Verb-Noun-Namensschema |
| Execution Policy | PowerShell-Richtlinie zur Steuerung der Skriptausführung; keine vollständige Sicherheitsgrenze |
| HTTP | Protokoll für Webkommunikation |
| HTTPS | HTTP über TLS-verschlüsselte Transportverbindung |
| Invoke-Expression | PowerShell-Cmdlet, das einen String als Ausdruck auswertet |
| Invoke-RestMethod | PowerShell-Cmdlet für HTTP-/HTTPS-Anfragen und Antwortverarbeitung |
| Invoke-WebRequest | PowerShell-Cmdlet für Webanfragen, unter anderem Datei-Downloads |
| Pipeline | Verkettung von Befehlen, bei der die Ausgabe eines Befehls an den nächsten übergeben wird |
| POSIX | Familie standardisierter Schnittstellen und Verhaltensweisen für Unix-artige Systeme |
| SHA-256 | Kryptografische Hashfunktion zur Erzeugung eines 256-Bit-Prüfwerts |
| Shell | Kommandointerpreter, der Befehle und Skripte ausführt |
| Supply Chain | Kette aus Quellcode, Build-Systemen, Abhängigkeiten, Releases und Verteilung |
| TLS | Kryptografisches Protokoll zum Schutz von Netzwerkverbindungen |
| UAC | Windows User Account Control; Mechanismus zur Zustimmung beziehungsweise Begrenzung administrativer Aktionen |

## 4.5 Wichtige Merksätze

- `irm` ist der Alias für `Invoke-RestMethod`.
- `iex` ist der Alias für `Invoke-Expression`.
- `curl URL | sh` und `irm URL | iex` laden und führen Code unmittelbar aus.
- PowerShell-Pipelines transportieren normalerweise Objekte; Unix-Pipelines meist Bytes oder Text.
- PowerShell-Aliase können sich von gleichnamigen Unix-Programmen unterscheiden.
- Execution Policy ist keine Sandbox und schützt nicht zuverlässig vor absichtlich dynamischer Codeausführung.
- Ein Hash ist nur so vertrauenswürdig wie der Kanal, über den der erwartete Hash bezogen wurde.
