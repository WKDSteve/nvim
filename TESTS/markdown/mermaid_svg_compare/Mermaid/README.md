# PowerShell und Linux-CLI: Befehle, Aliase und sichere Muster

Diese kleine Wissenssammlung erklärt den Vergleich von `irm URL | iex` mit `curl URL | sh` und ordnet weitere häufige CLI-Befehle unter PowerShell, Bash und Zsh ein.

## Dateien

- [01 – irm und iex](01-irm-iex-und-curl-sh.md): Bedeutung, Vergleich, Beispiele und Sicherheitsrisiken.
- [02 – CLI-Befehlsvergleich](02-cli-befehlsvergleich.md): PowerShell- und Unix-Äquivalente für häufige Aufgaben.
- [03 – Sichere Download- und Installationsmuster](03-sichere-download-und-installationsmuster.md): Prüfsummen, Signaturen, Vorschau und robuste Skriptmuster.
- [04 – Quellen und Glossar](04-quellen-und-glossar.md): Offizielle Dokumentation und Begriffe.

## Kernaussage

Ja: `irm URL | iex` ist in PowerShell funktional vergleichbar mit `curl URL | sh` unter Linux/macOS, wenn die URL ein PowerShell-Skript liefert. Beide Muster laden entfernten Text und führen ihn unmittelbar aus.

Die Befehle sind aber nicht identisch: `irm` ist `Invoke-RestMethod` und verarbeitet HTTP-Antworten abhängig vom Inhaltstyp; `curl` ist ein HTTP-Client. `iex` ist `Invoke-Expression`; `sh` startet eine Shell und interpretiert den gelieferten Text als Shell-Programm.

Beide Muster sind bequem, aber sicherheitskritisch: Wer die URL kontrolliert oder kompromittiert, kann Code mit den Rechten des aufrufenden Benutzers ausführen.
