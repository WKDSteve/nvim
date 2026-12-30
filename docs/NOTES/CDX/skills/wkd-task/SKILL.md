---
name: wkd-task
description: Stefans eigener Skill (WKD, nicht von der Firma) zum Anlegen von Tasks im richtigen Vault (tricentis-vault für die Arbeit, tasks-vault für Plugins und Apps). Laden bei "/wkd-task", "leg das als Task an", "mach daraus eine Task", "Task im Tricentis-Vault", "neue Task" oder einer Liste von Punkten, die Tasks werden sollen. Nicht für Wünsche an ein Plugin oder eine App (wkd-feature) und nicht zum Abarbeiten von Tasks.
argument-hint: "[tri|dev] <was zu tun ist, gern mehrere Punkte>"
---

# Task anlegen

Aus einem Satz wird eine fertige Task: richtiger Vault, richtige Area, keine Dublette, committet. Nicht nachfragen,
was sich aus dem Text oder dem Gespräch ergibt. Angelegt wird, die Arbeit selbst wird nicht begonnen.

## 1. Vault bestimmen

Steht `tri` oder `dev` vorn, gilt das. Sonst:

| Inhalt | Vault |
| --- | --- |
| Arbeit im Job: Fall, Kunde, Kollege, Meeting, VDI, Lernen, Organisation, KB-Artikel | `tri` = `$REPOS_DIR/tricentis-vault` |
| Code oder Doku eines Plugins, einer App, der nvim-Config | `dev` = `$REPOS_DIR/tasks-vault`, ein Wunsch oder Fehler dort nach `wkd-feature` |

Eine Fallnummer im Text heißt `tri`. Bleibt es unklar, eine kurze Frage mit den zwei Möglichkeiten stellen.

- `tri`: zuerst `$REPOS_DIR/tricentis-vault/CLAUDE.md` lesen. Dort stehen Areas, Tags, Actor, Erinnerung und Abschnitte.
- `dev`: `TASKS-09`, `TASKS-10` und `TASKS-13`; die Area ist der Ordner im Vault, meist der Name des Repos.

## 2. Aufteilen und Dubletten suchen

- Je Ergebnis eine Task. Teilschritte ohne eigenen Abschluss sind Checkboxen einer Task (`TASKS-11`).
- Mit zwei bis drei Stichworten und dem Fall-Tag in den offenen Tasks **des ganzen Vaults** suchen, nicht nur in der Area.
- Gibt es schon eine passende, bekommt sie den neuen Punkt oder eine Notiz. Das sagen, statt eine zweite anzulegen.

```bash
T="nvim -n -i NONE --headless -u NONE -l $REPOS_DIR/tasks.nvim/scripts/tasks.lua"
V="--vault=$REPOS_DIR/tricentis-vault"     # bei jedem Aufruf mitgeben
$T list $V | grep -i -E 'stichwort1|stichwort2'
```

## 3. Anlegen

```bash
$T new <area> "<Titel>" --kind=task --actor=<me|pair|cdx> --effort=<XS..XL> --value=<1..5> \
  --tags=<a,b> --summary="<ein Satz>" --lang=de $V
$T set <id> remind=<YYYY-MM-DD> $V         # nur mit Termin zum Nachsehen; `new` kennt remind nicht
```

- **Titel:** was zu tun ist, mit Verb, ohne Kundendaten.
- **Datum:** „bis Freitag“ ist `--due`, „am Freitag nachsehen“ ist `remind`. Immer als Datum ausschreiben, vom heutigen Tag gerechnet.
- **`prio`** nur, wenn Stefan sie nennt. Geschätzte Werte für `effort` und `value` in den Notizen als geschätzt kennzeichnen.
- Danach die Datei mit dem Edit-Tool füllen: Kontext, Akzeptanz als Checkboxen, Notizen. Nur, was bekannt ist. Text mit
  Backslash, Backtick oder Umbruch nie durch die Shell geben (`FALLEN-01`).
- **Nur `tri`:** vor dem Committen Titel, Zusammenfassung und Text auf Firma, Kontakt und Fall-Titel lesen. Steht etwas
  davon drin, entfernen und das sagen.

## 4. Prüfen und committen

`$T check <area> $V`, eigene Warnungen beheben. Dann nur die eigenen Dateien committen:

- **`tri`:** `$T commit <pfad zur task> --message="<Area>: <was>" $V`. **Nie pushen** (`GIT-04`), nicht pullen.
- **`dev`:** in einem eigenen Worktree des tasks-vault anlegen (`GIT-05`), `V` zeigt dann auf ihn. Läuft die Sitzung schon
  in einem, diesen nehmen. Nach dem Commit `git pull --rebase origin main`, `git push origin HEAD:main` und die Landung
  prüfen (`FALLEN-07`).

## 5. Melden

Je Task eine Zeile: ID, Titel, Actor, Termin oder Erinnerung, neu oder ergänzt. Dazu nur, was geschätzt oder
weggelassen wurde. Der Commit kommt in die Commit-Liste, bei `tri` als „nicht gepusht“.
