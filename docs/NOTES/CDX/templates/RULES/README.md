# RULES: Regel-Bündel je Anlass

Je Datei ein Bündel: die Regeln aus dem rules-vault, die für einen Anlass gelten. Die Dateien nennen nur Regel-IDs und
Familien; der Regeltext bleibt im rules-vault die Quelle (`$RULES_VAULT/rulesets/<regelwerk>/_rules/`).

```text
:Cdx rules <bündel>          Kurzform der Regeln in die Zwischenablage (eine Zeile je Regel, wie kontext/*.md)
:Cdx rules <bündel> --full   Wortlaut mit Begründung und Beleg (wie regeln/*.md)
:Cdx open rules <bündel>     die Bündel-Datei öffnen, um sie zu ändern
```

Die Namen ergänzen mit `<Tab>`, Groß-/Kleinschreibung egal. Gelesen wird aus `origin/main` des Vault-Klons (nach
einem kurzen `git fetch`; der geteilte Checkout wird nie gepullt), bei einem Ordner ohne git aus dem Ordner. Braucht
der Fetch länger als 15 s, läuft er im Hintergrund zu Ende (Neovim wartet beim Beenden bis zu 3 s darauf), und die Warnung nennt, wie alt `origin/main` ist. Fehlt
`$RULES_VAULT`, eine Familie oder eine Regel-Datei, kopiert der Befehl nichts und meldet den Fehler. Eine Regel ohne
Kurzform (ein Codeblock im Regeltext) kommt im Wortlaut, und der Kopf des Texts nennt sie.

## Bündel

| Bündel | Anlass |
|---|---|
| `newChat` | jede neue Sitzung, auch in der Cloud oder auf einem Rechner ohne `~/.claude/rules`: der Kern |
| `childChat` | Brief an ein Child einer Orchestrator-Sitzung |
| `orchestrator` | eine Sitzung, die Child-Chats verteilt, Fragen bündelt und selbst arbeitet |
| `cloudChat` | eine Sitzung auf claude.ai/code |
| `workstation` | Arbeit auf der Tricentis-Workstation |
| `review` | Review eines oder mehrerer Commits |
| `ciPush` | prüfen und pushen |
| `tasks` | Arbeit mit dem tasks-vault |
| `report` | Report, Nachschlagewerk oder Katalog im tasks-vault |
| `supportCase` | ein Tricentis-Support-Fall |
| `lernplan` | Lernpfad, Lernpunkte oder Lernplan |
| `luaPlugin` | Arbeit an einem Lua-Plugin oder der nvim-Config |
| `nativeApp` | Arbeit an einer nativen Desktop-App |
| `mobileApp` | Arbeit an einer Mobil-App |
| `webUi` | HTML, CSS oder Browser-JS einer Oberfläche |

## Form einer Bündel-Datei

```markdown
# <name>

<ein Absatz: der Anlass>

## Regeln

- `ALLG` — eine ganze Familie, Regeln nach Nummer
- `MASCHINE-01..08` — ein Bereich einer Familie (auch `MASCHINE-01..MASCHINE-08`)
- `GIT-04` — eine Regel
- `ruleset:lua` — nur ein Verweis auf ein ganzes Regelwerk (Familien, Größe, `regeln/`-Dokumente), nicht seine Regeln
```

Jeder Listenpunkt unter `## Regeln` beginnt mit genau einem Token in Backticks; der Text dahinter ist die Begründung
und wird nicht kopiert. Eine Regel, die zweimal vorkommt, steht einmal, an ihrer ersten Stelle. Ein neues Bündel ist
eine neue Datei in diesem Ordner, ohne Registrierung. `TESTS/cdx/rule_bundles_vault_spec.lua` prüft, dass jedes Token
jedes Bündels im rules-vault existiert und dass jedes Bündel hier in der Tabelle steht.
