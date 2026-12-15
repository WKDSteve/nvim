# newChat

Jede neue Sitzung, auch in der Cloud oder auf einem Rechner ohne `~/.claude/rules`: der Kern, der immer gilt.

## Regeln

- `ALLG` — Sprache, ein Agent, laufend berichten, erst belegen
- `MASCHINE-01..08` — wie `CLAUDE.global.md`: Maschine erkennen, Workstation-Grenzen, ai-Familie, native Apps, Tags, Pfade
- `GIT-01..06` — landen, kein Co-Author, signiert, nie pushen in die Tricentis-Repos, geteilte Checkouts, `git log` vor dem Push
- `REVIEW-01..04` — Commit-Liste, selbst reviewen, Fix mit Test, Linter auf null
- `DOKU-01` — Repo-Docs für Endnutzer, der Rest in den tasks-vault
- `DOKU-02` — README, Docs und Bindings mitziehen
- `DOKU-04` — wo die Regelwerke für Code liegen
- `TASKS-03..08` — anlegen statt merken, CLI, nicht starten, was Stefan gehört, claimen, abschließen, Vault pushen
- `CI-01` — je Commit schnell prüfen
- `CI-02` — ein voller Lauf pro Push
- `CI-06` — fertig erst bei grüner CI je System
- `CI-11` — Commits mit `ci commit` prüfen
- `FALLEN-01` — Backslashes nie durch die Shell
- `FALLEN-02` — Temp-Skripte mit eindeutigem Namen
- `FALLEN-07` — gelandet erst nach `merge-base --is-ancestor`
- `FALLEN-08` — Prüflauf hinter einer Pipe
- `FALLEN-10` — schreibende Befehle nennen ihren Ordner
- `FALLEN-11` — eigene Temp- und Build-Ordner
