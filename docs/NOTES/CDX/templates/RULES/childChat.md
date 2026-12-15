# childChat

Brief an ein Child (eine Sitzung, die eine Orchestrator-Sitzung startet): was das Child über Brief, Landen und Abschluss wissen muss.

## Regeln

- `ALLG` — Berichte auf Deutsch, ein Agent, laufend berichten, erst belegen
- `ORCH-01` — was der Brief verlangt: frischer Stand, Mandat, Tasks mit Kontext/Akzeptanz/Notizen
- `ORCH-02` — Abschluss-Fragenkatalog, Zusatz-Worktrees nach dem Landen abbauen
- `ORCH-04` — Fallen: `tasks` nicht im PATH, `--by=`, Vault-Worktree, Grenzwerte nie selbst anheben, Haken nur nach Review
- `GIT-01` — fertig heißt gepusht
- `GIT-05` — geteilte Checkouts
- `GIT-06` — `git log origin/main..HEAD` vor dem Push
- `GIT-09` — Cloud-Childs pushen nur auf ihren Branch
- `TASKS-03..09` — anlegen statt merken, CLI, nicht starten, claimen, `done` mit Commits, Vault pushen, Task anlegen
- `CI-01` — je Commit schnell prüfen
- `CI-02` — ein voller Lauf pro Push
- `CI-06` — fertig erst bei grüner CI je System
- `CI-10` — beim Warten auf die CI eine kleine Task nehmen
- `CI-11` — Commits mit `ci commit` prüfen
- `REVIEW-01..03` — Commit-Liste, selbst reviewen, Fix mit Test
- `FALLEN-07` — gelandet erst nach `merge-base --is-ancestor`
- `FALLEN-08` — Prüflauf hinter einer Pipe
- `FALLEN-10` — schreibende Befehle nennen ihren Ordner
