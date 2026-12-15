# ciPush

Prüfen und pushen: der Takt der Prüfläufe, der Landeweg und wann ein Push als gelandet gilt.

## Regeln

- `CI` — der ganze CI-Takt
- `GIT-01` — fertig heißt gepusht, ohne PR
- `GIT-03` — Commits signiert
- `GIT-06` — `git log origin/main..HEAD` vor dem Push
- `FALLEN-03` — Windows-Pipes und die falsche Bash
- `FALLEN-07` — gelandet erst nach `merge-base --is-ancestor`
- `FALLEN-08` — Prüflauf hinter einer Pipe
