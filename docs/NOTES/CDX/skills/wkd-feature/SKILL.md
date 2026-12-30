---
name: wkd-feature
description: Stefans eigener Skill (WKD, nicht von der Firma) für Wünsche und Fehler an seinen eigenen Werkzeugen - Neovim-Plugins (casedesk, tasks, mdview …), Desktop- und Web-Apps, nvim-Config. Prüft zuerst, ob es den User-Command oder die Funktion schon gibt, und legt sonst eine Feature- oder Bug-Task beim richtigen Repo an; gebaut wird nur auf "bauen". Laden bei "/wkd-feature", "ich hätte gern einen Befehl, der …", "casedesk soll …", "in tasks-desktop fehlt/geht nicht …". Nicht für Tosca oder andere Tricentis-Produkte.
argument-hint: "<plugin|app> <Wunsch oder Fehler> [bauen]"
---

# Wunsch oder Fehler an einem eigenen Werkzeug

## 1. Repo bestimmen

- `casedesk`, `tasks`, `mdview` usw. meinen das Plugin `<name>.nvim`. Mit `-desktop`, `-web`, `-mobile` oder „in der App“,
  „im Browser“ ist es die App. „Neovim“ ohne Plugin ist die nvim-Config (`$NVIM_CONFIG_DIR`, Area `nvim-config`).
- Betrifft es Plugin und App, entscheidet, wo die Logik liegt: die Daten rechnet die Engine (`tasks.nvim`, `docmap.nvim`,
  `rules.nvim`, `casedesk.nvim`), die App zeigt sie. Dann zwei Tasks, die der App mit `blocked_by` auf die der Engine.
- Teile, die mehrere Apps brauchen, gehören nach `appkit`, solche mehrerer Plugins nach `lib.nvim`.
- Unklar: eine kurze Frage mit den Möglichkeiten.

## 2. Gibt es das schon?

Immer zuerst nachsehen, Stand `origin/main` (`git -C <repo> fetch`, dann `git show` und `git grep`):

1. **Befehle und Tasten:** `docs/commands.md` oder `docs/COMMANDS.md`, `docs/BINDINGS.md`, `CHEATSHEET.md` des Repos.
   Bei `tasks.nvim` auch `tasks --help`.
2. **Funktion:** README und `docs/` nach zwei bis drei Stichworten, deutsch und englisch, dann der Code.
3. **Tasks:** offene (`tasks list <area>`) und erledigte (`tasks list <area> --done`) im tasks-vault.

| Ergebnis | Weiter |
| --- | --- |
| Gibt es | Befehl oder Weg nennen, mit Beispiel und Fundstelle. Fertig, keine Task. |
| Gibt es fast | Sagen, was fehlt; die Task beschreibt nur diese Lücke. |
| Task ist offen | Den Wunsch dort ergänzen, ID nennen. |
| Erledigt, geht aber nicht | Fehler; prüfen, ob der geladene Stand alt ist, sonst Bug-Task mit Verweis auf die alte. |
| Gibt es nicht | Abschnitt 3 |

## 3. Task anlegen

Wie `wkd-task`, Vault `dev`, dazu:

- `--kind=feature` oder `--kind=bug`, `--actor=cdx` (`pair`, wenn Stefan etwas entscheiden oder ansehen muss), `--scope=`
  passend (`usercmd`, `keymap`, `ui`, `config`, `api`, `docs`).
- **Neuer User-Command:** einen Namen vorschlagen, der in den vorhandenen Befehlsbaum passt (`:Case <wort>`, `:Tasks <wort>`),
  keinen neuen Hauptbefehl. In der Akzeptanz: Aufruf mit Argumenten, Vervollständigung, was bei falscher Eingabe passiert,
  Eintrag in der erzeugten Befehlsliste und in `BINDINGS.md`, Test.
- **Fehler:** was getan, was erwartet, was passiert ist; Fundstelle als `repo@sha` und Datei, wenn gefunden. Nicht
  nachgestellt heißt „nicht nachgestellt“.
- **Aus der Arbeit entstanden:** keine Kundendaten, keine Fallnummer, keine internen Adressen. Viele dieser Repos sind öffentlich.
- Passt die Maschine nicht dazu, das Tag nach `MASCHINE-05` setzen.

## 4. Nur bei „bauen“

Ohne dieses Wort endet der Skill nach Abschnitt 3. Mit ihm:

1. `CLAUDE.md` des Repos lesen, bei Lua den Skill `wkd-lua-nvim`, bei Web-Oberflächen `DOKU-06`. Vor dem Start `MASCHINE-02` bis
   `MASCHINE-06` beachten.
2. Task claimen (`TASKS-06`), bauen, testen, Doku und Bindings mitziehen (`DOKU-02`), pushen (`GIT-01`), reviewen (`REVIEW-02`).
3. Mit `tasks done` abschließen (`TASKS-07`).

## 5. Melden

Zuerst die Antwort auf „gibt es das schon?“, dann die Task-ID mit einem Satz, was sie enthält. Bei einem neuen Befehl den
vorgeschlagenen Namen nennen, damit Stefan ihn ändern kann.
