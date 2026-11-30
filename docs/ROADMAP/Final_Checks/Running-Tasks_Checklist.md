# Live-Test-Checkliste — nvim-Plugin-UX-Backlog (Stand 2026-09-29)

Alle Features/Fixes aus dem heutigen UX-Backlog-Chat (T1–T9 + der anschließende
ultracode-Review mit vier Nachbesserungsrunden), die eine echte, interaktive
nvim-Session brauchen — Lint/Tests laufen bereits automatisiert grün, aber Fokus-
Verhalten, Live-Refresh-Timing und visuelles Theming lassen sich nur am echten
Bildschirm beurteilen. Checkbox-Konvention: `- [ ]` offen, `- [x]` verifiziert.
Bei jedem Punkt eine Zeile `Notiz:` zum Eintragen von Beobachtungen.

---

## Wie starte ich das?

Alle Commits sind bereits auf `main` gepusht (lib.nvim, ui.nvim, filetree.nvim,
replacer.nvim, sessions.nvim, lsp.nvim, WKDBooks, nvim-config). Betroffene
Repos: `lib.nvim`, `ui.nvim`, `filetree.nvim`, `replacer.nvim`, `sessions.nvim`,
`lsp.nvim`.

1. Falls deine `lazy.nvim`-Specs NICHT direkt auf `$REPOS_DIR/repos/<plugin>`
   zeigen (sondern eigene Klone unter `~/.local/share/nvim/lazy/` halten):
   dort für die sechs Repos oben `git pull` laufen lassen.
2. nvim neu starten (oder `:Lazy reload <plugin>` für jedes der sechs).
3. Für die `:UI kit-preset`-Punkte unten: mit `:UI kit-preset rounded`
   (Standard) starten, damit der Vorher/Nachher-Kontrast beim Umschalten
   sichtbar ist.

---

## T3 — lsp.nvim: keine Autocompletion bei `---`

- [x] In einer Markdown-Datei `---` tippen (z. B. Frontmatter-Trenner) — keine
      Plugin-Namen-Liste sollte mehr aufploppen. _(auto 2026-11-30: Blatt lsp.nvim/TESTS/sheets/completion-punctuation.sheet.lua grün, auf der installierten Config; zwei Schichten: markdown.nvim hr_completion_guard und lsp.nvim@e047cf3)_
  - Notiz:
- [x] Zum Vergleich: "do" tippen — "documentation.nvim" (oder ähnliche
      Plugin-Namen) sollte weiterhin ganz normal vorgeschlagen werden
      (Regressions-Check, dass normales Tippen nicht kaputtgegangen ist). _(auto 2026-11-30: dasselbe Blatt; documentation.nvim heißt jetzt docmap.nvim und wird angeboten)_
  - Notiz:

---

## T4 — lib.nvim: Chip ohne "mehr"-Flackern (`messages`-Default jetzt `false`)

- [x] Eine beliebige Chip-Notification auslösen (z. B. `:Hover all off`, oder
      eine gitsuite-Dashboard-Aktion) — nur der Chip rechts oben sollte
      erscheinen, kein zusätzliches Aufblitzen/Echo mehr unten am Bildschirm. _(auto 2026-11-30: Blatt lib.nvim/TESTS/sheets/notify-chip-quiet.sheet.lua grün, installierte Config: eine Info steht weder in `:messages` noch in der untersten Zeile)_
  - Notiz:
- [x] Danach `:Lib notify last` bzw. `:Lib notify history` öffnen — der volle
      Text sollte trotzdem vollständig da sein (History ist unconditional). _(auto 2026-11-30: dasselbe Blatt, beide Befehle getippt)_
  - Notiz:
- [x] **Wichtig zu entscheiden:** `:messages` selbst bekommt den Eintrag jetzt
      NICHT mehr automatisch (globaler Default geändert, betrifft alle ~30
      Plugins die `lib.nvim.notify` nutzen). Prüfen, ob dir das für alle
      Fälle reicht, oder ob bestimmte Meldungen (z. B. git push/pull-Fehler)
      weiterhin zwingend in `:messages` stehen sollen — dafür müsste der
      jeweilige Call-Site `messages = true` explizit setzen (noch nicht
      fleet-weit auditiert, nur der globale Default wurde umgestellt).
  - Notiz: 2026-11-30 entschieden „Nur Fehler“: `messages_min_level = ERROR`, von einem Fehler geht die erste Zeile nach `:messages` (lib.nvim@8f0cba0, lib.nvim@4ba1750); geprüft vom Blatt lib.nvim/TESTS/sheets/notify-chip-quiet.sheet.lua.

---

## T5 — lib.nvim: Chip-Titel aus der ersten Zeile

- [x] Eine echte mehrzeilige Fehlermeldung auslösen (z. B. gitsuite Dashboard
      `p`/`P` push gegen ein absichtlich veraltetes Remote, oder ein `git
      push` das lokal fehlschlägt) — Chip-Titel sollte die erste Zeile zeigen
      (z. B. "[gitsuite] docmap-desktop: push failed"), NICHT mehr generisch
      "[gitsuite] error"; der Rest der Meldung steht im Chip-Body darunter. _(auto 2026-11-30: Blatt lib.nvim/TESTS/sheets/notify-chip-quiet.sheet.lua grün; nur diese erste Zeile kommt nach `:messages`, lib.nvim@4ba1750)_
  - Notiz:
- [x] Eine normale einzeilige Meldung auslösen (z. B. `:CmpReloadWords`) —
      Titel bleibt wie bisher "quelle level" (z. B. "lsp.completion.personal_names info"). _(auto 2026-11-30: dasselbe Blatt)_
  - Notiz:

---

## T9 — ui.nvim: Statusline-Hover Live-State + `:UI progress`

- [x] `plugin_progress`-Segment in der Statusline hovern, während z. B.
      `:MyReposUpdate`, `:Reposcope update` oder ein `:Replace` mit Progress
      läuft — Tooltip zeigt den echten Live-Text, nicht nur die statische
      Beschreibung "Whichever plugin is currently running…". _(auto 2026-11-30: Blatt ui.nvim/TESTS/sheets/statusline-hover-live.sheet.lua grün, echte Mausbewegung, lib.nvim.progress-Operationen)_
  - Notiz:
- [x] Maus auf dem Segment stehen lassen (NICHT bewegen), während sich der
      Progress ändert — Tooltip sollte sich alle ~1s selbst aktualisieren
      statt einzufrieren. _(auto 2026-11-30: dasselbe Blatt)_
  - Notiz:
- [x] Zwei Operationen gleichzeitig laufen lassen, falls möglich (z. B. zwei
      Repo-Updates parallel anstoßen) — Tooltip zeigt sie als getrennte
      Zeilen, nicht als einen verschmolzenen Textblock. _(auto 2026-11-30: dasselbe Blatt)_
  - Notiz:
- [x] Während des Hovers normal im aktuellen Buffer weitertippen (Insert-Mode)
      — der Cursor darf NICHT in den Tooltip springen, Fokus bleibt im Buffer. _(auto 2026-11-30: dasselbe Blatt, Tippen während eines Refreshs)_
  - Notiz:
- [x] `:UI progress` direkt ausführen (auch ohne zu hovern) — zeigt Popup mit
      allen laufenden Operationen, oder "No plugin operation is currently
      running." wenn nichts läuft. _(auto 2026-11-30: Blatt ui.nvim/TESTS/sheets/ui-bindings-commands.sheet.lua)_
  - Notiz:

---

## T1 — ui.kit Theme-System (`:UI kit-preset`, neuer `hacker`-Preset)

- [x] `:UI kit-presets` ausführen — Liste zeigt u. a. `ascii`, `dock_left`,
      `double`, `hacker`, `menu`, `minimal`, `rounded`, `solid`; aktiver
      Preset ist markiert. _(auto 2026-11-30: Blatt ui.nvim/TESTS/sheets/ui-bindings-commands.sheet.lua und kit_preset_cmd_spec.lua)_
  - Notiz:
- [x] `:UI kit-preset hacker` ausführen — danach ein Popup/Toast auslösen
      (z. B. `:UI notify on` + irgendeine Notification, oder ein
      Confirm-Dialog) — sollte Matrix-Grün auf Schwarz + ASCII-Box zeigen. _(2026-11-30: Rahmen und Farben prüft das Blatt ui.nvim/TESTS/sheets/kit-preset-hacker-shot.sheet.lua; das Aussehen bleibt Urteil, Bild: ui.nvim/TESTS/sheets/out/kit.preset-hacker-shot.hacker.100x24.png)_
  - Notiz: 2026-11-30 am Bild abgenommen (Stefan: „passt“).
- [x] Direkt danach die Tabline anschauen — Chips sollten automatisch auf den
      flush/eckigen "hacker"-Style gewechselt haben (kombinierter Schalter),
      nicht mehr rounded. _(2026-11-30: der Wechsel des Stils ist im selben Blatt geprüft, das Aussehen zeigt dasselbe Bild)_
  - Notiz: 2026-11-30 am Bild abgenommen (Stefan: „passt“).
- [x] `:UI kit-preset rounded` (oder einen anderen Preset) danach ausführen —
      alles wechselt zurück, Tabline ebenfalls. _(auto 2026-10-29: ui.nvim/TESTS/kit_preset_cmd_spec.lua grün)_
  - Notiz:
- [x] Statusline-Hover-Tooltip (siehe T9 oben) während `hacker`-Preset aktiv
      ist erneut hovern — sollte jetzt AUCH grün/ASCII sein (vorher immer
      hart auf "rounded" gepinnt, unabhängig vom aktiven Preset). _(auto 2026-11-30: Blatt ui.nvim/TESTS/sheets/statusline-hover-live.sheet.lua)_
  - Notiz:
- [x] filetree.nvim Float-Preview (`<Tab>` im Tree bei `mode = "float"`)
      während `hacker`-Preset aktiv öffnen — auch themed. _(auto 2026-11-30: Blatt filetree.nvim/TESTS/sheets/preview-float-focus.sheet.lua)_
  - Notiz:
- [x] replacer.nvim `:ReplaceTest`-Panel während `hacker`-Preset aktiv öffnen
      — auch themed UND weiterhin normal editierbar (Cursor landet im Panel,
      Tippen in Pattern-/Sample-Zeile funktioniert). _(auto 2026-11-30: Blatt replacer.nvim/TESTS/sheets/replacetest-panel.sheet.lua, echte Tasten)_
  - Notiz:
- [x] sessions.nvim Marks-Preview (falls genutzt) öffnen — themed, wenn
      ui.nvim installiert ist. _(auto 2026-11-30: Blatt sessions.nvim/TESTS/sheets/sessions-marks-kit.sheet.lua)_
  - Notiz:

---

## Fokus-Diebstahl-Fixes (aus dem ultracode-Review, wichtig zu bestätigen)

- [x] Statusline hovern, während im aktuellen Buffer normal weitergetippt
      wird — Fokus bleibt im Buffer, Cursor springt NICHT in den Tooltip
      (Duplikat von T9 oben, hier nochmal als eigener Fokus-Check). _(auto 2026-11-30: Blatt ui.nvim/TESTS/sheets/statusline-hover-live.sheet.lua)_
  - Notiz:
- [x] filetree.nvim im Float-Preview-Modus (`mode = "float"`): `<Tab>` auf
      einem Datei-Knoten drücken, dann normal im Tree weiternavigieren
      (j/k) während die Preview offen ist — Cursor bleibt im Tree, landet
      NICHT im Preview-Fenster. _(auto 2026-11-30: Blatt filetree.nvim/TESTS/sheets/preview-float-focus.sheet.lua, die Preview folgt j/k)_
  - Notiz:

---

## replacer.nvim / pickers.nvim — nur Doku-Ergänzung, zur Bestätigung (T6)

Kein Code geändert, nur `docs/BINDINGS.md` ergänzt — bereits vorhandene
fzf-lua-Features, die vorher nirgends dokumentiert waren:

- [x] `:Replace` ausführen (fzf-lua-Backend, Standard wenn installiert) —
      `<S-Up>`/`<S-Down>` scrollt die Preview seitenweise. _(auto 2026-11-30: Blatt replacer.nvim/TESTS/sheets/replace-fzf-keys.sheet.lua grün, installierte Config)_
  - Notiz: diese Config pinnt `engine = "telescope"` (lua/plugins/personal/specs/edit.lua); fzf-lua nur mit `:Replace … --engine=fzf`, so prüft es auch das Blatt.
- [x] `<F3>` in derselben Preview drücken — togglet Zeilenumbruch (löst das
      "lange URL wird abgeschnitten"-Problem eleganter als Scrollen). _(auto 2026-11-30: dasselbe Blatt)_
  - Notiz:
- [x] `<F1>` drücken — öffnet das eingebaute fzf-lua-Cheatsheet mit allen
      aktiven Tasten (ersetzt den ursprünglich gewünschten eigenen
      Legend-Popup). _(auto 2026-11-30: dasselbe Blatt)_
  - Notiz:

---

## Bereits verifiziert / kein Live-Test nötig

Diese Punkte aus dem ursprünglichen Backlog brauchten keine Code-Änderung
(Ist-Zustand war schon korrekt) — nur zur Vollständigkeit gelistet:

- **T2** (filetree.nvim blinkendes "unsaved changes"-Icon) — bestätigte,
  dokumentierte Neo-tree-Grenze, nichts zu testen.
- **T7** (runtime-analysis.nvim 7-Tage-Reminder) — läuft bereits über
  `lib.nvim.notify` mit `popup = true`, profitiert automatisch von T4 oben.
- **T8** (`:MyPlugins reclone` Popup) — Summary-Text vor Ja/Nein war schon
  vollständig, nichts geändert.

---

*Erstellt aus dem Chat-Verlauf der Session vom 2026-09-29 (UX-Backlog T1–T9 +
ultracode-Review mit vier Nachbesserungsrunden zu Fokus-Diebstahl,
Live-Refresh-Race-Condition und Chip-Titel-Truncation). Vollständige
Commit-Liste mit Hashes im Handover:
`docs/ROADMAP/handovers/myplugins_ux_backlog_HANDOVER.md`.*
