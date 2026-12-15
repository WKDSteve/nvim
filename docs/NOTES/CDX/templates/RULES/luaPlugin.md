# luaPlugin

Arbeit an einem Lua-Plugin oder an der nvim-Config.

## Regeln

- `ruleset:lua` — über 450 Regeln: nur der Verweis auf die Dokumente, nicht der Text
- `REVIEW-04` — luacheck und stylua sauber, neue Features mit Tests
- `REVIEW-05` — wer Code portiert, nimmt die Randfälle mit
- `DOKU-02` — README, Docs und Bindings mitziehen
- `DOKU-04` — Regelwerke für Code und `lib.nvim`
- `CI-09` — `testing callers` vor einem Push, der Exporte entfernt
- `CI-15` — Bootstrap-Dateien nur über `testing init --update`
- `CI-16` — nicht anwendbarer Testfall endet mit n/a
- `CI-17` — lib.nvim zuerst landen
- `FALLEN-06` — `stylua` nur vom Repo-Root, mit Dateipfaden
