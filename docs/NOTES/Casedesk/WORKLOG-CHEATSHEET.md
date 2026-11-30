# Worklog-Cheatsheet: Arbeitszeit in casedesk mitloggen

Alle Tasten und Befehle des Worklogs auf einer Seite, danach jeder einzeln mit
Anwendungsfällen. Konzept und Regeln: `casedesk.nvim/docs/worklog.md`, Ablauf im
Alltag: [12_arbeitszeit-mitloggen.md](12_arbeitszeit-mitloggen.md).

Alles hier gibt es nur mit `worklog = { enabled = true }` in `setup()`. Ohne den
Schalter existiert weder eine Taste noch ein Log.

## Übersicht

| Taste | Befehl | Kurz |
| --- | --- | --- |
| `<leader>cw` | `:Case worklog pause [Text]` | Unterbrechung beginnen, dieselbe Taste beendet sie |
| `<leader>cW` | `:Case worklog note [Text]` | Notiz mit Zeitstempel, fragt nach dem Text |
| — | `:Case worklog note 20m [Text]` | Pause, die vor 20 Minuten begann und jetzt endet |
| `<leader>ct` | `:Case worklog add 45m [nr]` | Zeit nachtragen, die außerhalb von Neovim lag |
| `<leader>cl` | `:Case worklog [nr]` | Die Sitzungen dieses Case, neueste zuerst |
| `<leader>cL` | `:Cases worklog [Zeitraum]` | Bericht, Vorgabe: dieser Monat |
| — | `:Cases worklog last month --details` | Bericht mit Titeln und Notizen (Kundendaten) |
| — | `:checkhealth casedesk` | Läuft es, wohin schreibt es, welche Taste ist belegt |

Dauern: `45m`, `1h30`, `1:30`, `1.5h`. Zeiträume wie bei `:Cases week`: `week`,
`last month`, `last 4 weeks`, `year`. `[nr]` weglassen = Case des aktuellen Buffers.
Tasten umlegen: `keymaps = { worklog_pause = "<leader>xw" }` (Namen:
`worklog_pause`, `worklog_note`, `worklog_add`, `worklog_case`, `worklog_report`).

Was zählt als Zeit:

| Ereignis | Zeit am Case? |
| --- | --- |
| Case auf dem Schirm, etwas passiert | ja (gemessen) |
| Kurze Lücke (bis 30 min) im selben Case, nichts dazwischen | ja (wahrscheinlich) |
| `worklog add` | ja (nachgetragen) |
| Pause | nein, sie trennt zwei Abschnitte |
| Notiz | nein, nur Kontext |

---

## `<leader>cw` / `:Case worklog pause [Text]`

Beginnt eine Unterbrechung; dieselbe Taste beendet sie. Im Log steht eine Pause
von Beginn bis Ende mit dem Case, der auf dem Schirm war. Der Arbeitsabschnitt
davor endet an der Taste, nicht erst nach der Leerlaufzeit.

Anwendungsfälle:

- Mittagspause: `<leader>cw` beim Gehen, beim Zurückkommen nochmal.
- Jemand steht am Schreibtisch: `:Case worklog pause Kollege` (der Text steht im Log).
- Vergessen zu beenden: Tippst du, erinnert casedesk alle zehn Minuten daran. Es
  beendet die Pause nie selbst; Neovim schließen beendet sie.
- Achtung: Ein Absturz mitten in der Pause verliert sie, geschrieben wird erst am Ende.

## `<leader>cW` / `:Case worklog note [Text]`

Hält einen Moment fest, ohne Zeit zu buchen. Ohne Text fragt die Taste. Die Notiz
trägt den Zeitstempel und den Case auf dem Schirm, zählt aber nie als Arbeit an
ihm.

Anwendungsfälle:

- Anruf vom Kunden, den du später im Ticket erwähnen willst: `:Case worklog note Anruf vom Kunden`.
- Entscheidung festhalten, die nicht in einer Datei steht („wartet auf T2“).
- Ein Case, zu dem es nur Notizen gibt, erscheint nicht unter „Cases mit Arbeit“.
- Der Text steht im Bericht nur mit `--details`: er ist von Hand geschrieben.

## `:Case worklog note 20m [Text]`

Eine Dauer vor dem Text macht aus der Notiz eine **Pause, die vor dieser Zeit
begann und jetzt endet**. Für „ich war schon weg und habe die Taste vergessen“.

Anwendungsfälle:

- Zurück aus der Mittagspause ohne Taste: `:Case worklog note 45m Mittagspause`.
- Langes Telefonat ohne Case-Bezug: `:Case worklog note 1h30 Teams-Call`.
- Abgrenzung: `note 2 Mails` (Zahl ohne Einheit) ist eine gewöhnliche Notiz,
  `note 20m Mails` eine Pause.

## `<leader>ct` / `:Case worklog add 45m [nr]`

Trägt Zeit an einem Case nach, die **außerhalb von Neovim** lag. Die Zeit endet
jetzt; casedesk fragt, wofür. Die Taste fragt zuerst nach der Dauer, dann nach
dem Zweck.

Anwendungsfälle:

- Telefonat mit dem Kunden zu Case 100001: `:Case worklog add 45m 100001`.
- Nachmittag in einer RDP-Sitzung auf der Kundenmaschine: `:Case worklog add 3h`
  (ohne Nummer gilt der Case des aktuellen Buffers).
- Reproduktion in der VDI, nicht in Neovim: `<leader>ct`, `1h30`, Zweck „Repro“.
- Das ist der einzige Weg, außerhalb von Neovim verbrachte Zeit als Arbeit zu
  zählen; sonst ist sie nur eine Lücke.

## `<leader>cl` / `:Case worklog [nr]`

Zeigt die aufgezeichneten Sitzungen eines Case, neueste zuerst, mit gemessener,
wahrscheinlicher und nachgetragener Zeit.

Anwendungsfälle:

- Wie viel Zeit steckt in diesem Fall, bevor ich ihn abgebe? `<leader>cl`.
- Nachsehen, ob ein vergessenes `worklog add` fehlt: Sitzungen mit Lücken fallen auf.
- Für einen anderen Case: `:Case worklog 100002`.

## `<leader>cL` / `:Cases worklog [Zeitraum]`

Der Bericht als Markdown in einem Wegwerf-Buffer, Vorgabe: dieser Monat. Er
nennt Cases mit Arbeit, davon schon vorher angefangene (mit Alter in Tagen und
Tagen mit Arbeit), neu angelegte und abgeschlossene, die Zeit je Case und jede
Sitzung. Standardmäßig nur Case-Nummern.

Anwendungsfälle:

- Monatsende: `:Cases worklog last month`.
- „Sie haben nur 30 Cases geschafft“: der Bericht zeigt, wie viele Cases über
  den Monat hinaus liefen und wie viel Zeit sie banden.
- Wochenrückblick: `:Cases worklog week`, vier Wochen: `:Cases worklog last 4 weeks`, Jahr: `:Cases worklog year`.
- Selbstkontrolle zwischendurch: `<leader>cL` zeigt den Monat bis jetzt.

## `:Cases worklog … --details`

Ergänzt Titel und Notizen. Das sind Kundendaten und von Hand geschriebener Text:
nur für dich lesen, nicht an einen Anbieter geben.

Anwendungsfälle:

- Nachvollziehen, was hinter einer Nummer steckt: `:Cases worklog last month --details`.
- Notizen eines Monats durchsehen, bevor du das Log an einen KI-Agenten gibst.

## Log mit einem KI-Agenten auswerten

Im Log-Ordner (letzte Zeile von `:checkhealth casedesk`) liegt eine `README.md`
mit allen Feldern und den Regeln der Auswertung. Den Ordner dem Agenten geben:

> Lies README.md und die Dateien dieses Ordners. Wann habe ich im November
> wahrscheinlich an welchem Case gearbeitet? Nenne je Case Zeitspannen, eine
> geschätzte Summe und wie sicher du bist, und trenne Cases, die schon vorher
> liefen, von neu angefangenen.

Im Log stehen nur Case-Nummern, aber nachgetragene Texte stehen wörtlich darin:
vorher ansehen.

## `:checkhealth casedesk`

Sagt, ob das Worklog läuft, wohin es schreibt und welche der fünf Tasten schon
anderweitig belegt ist (eine belegte Default-Taste bleibt unberührt).

Anwendungsfälle:

- Das Log bleibt leer: prüfen, ob `worklog.enabled` an und der Ordner beschreibbar ist.
- Eine Taste reagiert nicht: der Bericht nennt die Kollision, dann per `keymaps` umlegen.
- Vor dem Auswerten den Ordner für den Agenten finden.

---

## Ein Tag in Beispielen

| Wann | Was | Taste, Befehl |
| --- | --- | --- |
| 08:30 | losarbeiten | nichts, es läuft mit |
| 10:15 | Kollege unterbricht | `<leader>cw`, danach nochmal |
| 11:00 | Kundenanruf zu Case 100001 | nachher `:Case worklog add 30m 100001` |
| 12:00 | Mittag, Taste vergessen | `:Case worklog note 45m Mittagspause` |
| 14:00 | zwei Stunden RDP-Repro | `<leader>ct`, `2h`, Zweck „Repro“ |
| 16:30 | Fall abgeben, Aufwand prüfen | `<leader>cl` |
| Monatsende | Rückblick | `:Cases worklog last month` |

## Fallen

- Alles außerhalb von Neovim ist nur eine Lücke, bis du es mit `add` nachträgst.
- Ob eine Lücke Arbeit oder Ablenkung war, weiß das Log nicht; „wahrscheinlich“
  ist eine Schätzung (Lücken bis 30 min, nichts dazwischen).
- Das Log liegt nur auf diesem Rechner; für ein Backup `worklog.dir` auf einen
  gesicherten Ordner setzen.
- Terminals ohne Fokus-Ereignisse beenden einen Abschnitt erst nach der
  Leerlaufzeit (fünf Minuten); WezTerm, Windows Terminal und kitty melden sie.
- Vor dem Einschalten gibt es nichts; früher helfen `:Case history` und `:Case timeline`.
