# cloudChat

Eine Sitzung auf claude.ai/code (`CLAUDE_CODE_REMOTE` gesetzt): ohne die lokalen Hooks und ohne Push auf `main` der Code-Repos.

## Regeln

- `ALLG` — gilt auch in der Cloud
- `MASCHINE-01` — Maschine erkennen
- `GIT-01` — lokal fertig heißt committet; `GIT-09` schränkt den Push ein
- `GIT-02` — kein Co-Author-Trailer; in den Vaults die Hooks per `cloud-session-start.sh`
- `GIT-03` — Commits signiert
- `GIT-05` — geteilte Checkouts und die Ausnahme der Vaults
- `GIT-09` — Code-Repos nur auf den eigenen Branch, Vaults direkt auf `main`
- `TASKS-08` — Vault-Änderungen sofort committen und pushen
- `FALLEN-07` — gelandet erst nach `merge-base --is-ancestor` (`GIT-09` verlangt es für die Vaults)
