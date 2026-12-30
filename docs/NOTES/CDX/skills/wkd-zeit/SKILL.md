---
name: wkd-zeit
description: Stefans eigener Skill (WKD, nicht von der Firma) zum Eintragen und Ändern der Arbeitszeit im tricentis-vault. Nur per Befehl.
argument-hint: "[tag] <von-bis> <was>, gern mehrere"
disable-model-invocation: true
---

# Arbeitszeit eintragen

Vault ist `$REPOS_DIR/tricentis-vault`, die Area für Zeiten steht in seiner `CLAUDE.md`.

```bash
T="nvim -n -i NONE --headless -u NONE -l $REPOS_DIR/tasks.nvim/scripts/tasks.lua"
V="--vault=$REPOS_DIR/tricentis-vault"     # bei jedem Aufruf mitgeben
```

## 1. Den Tag ansehen

`$T time list <area> --since=<tag> --until=<tag> $V`, ohne Angabe ist es heute. Die CLI nimmt überlappende Zeiten ohne Warnung an.
Darum vor dem Eintragen selbst vergleichen, auch mit den Meetings des Tages (`$T meetings --since=<tag> --until=<tag> $V`).
Überlappt etwas: nicht eintragen, beide Einträge nennen und fragen.

Die Tagesdatei ändern auch andere Werkzeuge. Schon hier nachsehen, ob sie uncommittete Änderungen hat, das entscheidet in
Abschnitt 4: `git -C $REPOS_DIR/tricentis-vault status --short -- <area>/TIME/<tag>.md`.

## 2. Eintragen

```bash
$T time add <area> <YYYY-MM-DD> <HH:MM-HH:MM> <typ> "<was>" --tags=<a,b> $V
$T time add <area> <YYYY-MM-DD> <HH:MM-> <typ> "<was>" $V      # läuft noch
```

- **Typ:** `$T time types $V` zeigt alle. Meist `work`, dazu `customer_call`, `internal_call`, `training`, `administrative`,
  `lunch_break`. Passt keiner sicher, `work`.
- **Was:** wenige Worte. Ein Fall steht nur als Tag (`sap-<kurznummer>` oder `cs-<nummer>`), nie Firma, Kontakt oder Fall-Titel.
- „seit 9“ ist ein offener Eintrag, „bis eben“ endet jetzt. „Zwei Stunden an …“ ohne Uhrzeit: nach dem Beginn fragen.
- Urlaub und Krankheit nur auf ausdrückliche Ansage eintragen.

## 3. Ändern

`$T time set <area>/<tag>#<n> --end=<HH:MM> $V` schließt einen offenen Eintrag, `--time=`, `--type=`, `--title=` und `--tags=` ändern
ihn, `$T time remove <area>/<tag>#<n> $V` löscht ihn. `#<n>` ist die Stelle am Tag, nach Uhrzeit sortiert: sie
verschiebt sich mit jedem neuen oder gelöschten Eintrag, darum vor jeder Änderung neu auflisten.
Einträge, die Stefan nicht genannt hat, bleiben unberührt.

## 4. Committen, melden

- **War die Tagesdatei vorher sauber oder neu:** `$T commit <tagesdatei> --message="<Area>: <tag>" $V`. **Nie pushen** (`GIT-04`), nicht pullen.
- **Hatte sie schon Änderungen:** nicht committen, das sagen.

Melden: die neuen Einträge und die Liste des Tages mit der Summe der Arbeitszeit.
