---
name: wkd-meeting
description: Stefans eigener Skill (WKD, nicht von der Firma) für Meetings im tricentis-vault - anlegen, mit Ergebnis schließen, aus Folgepunkten Tasks machen. Nur per Befehl.
argument-hint: "<wer/was, wann> | fertig <welches>: <Ergebnis> | folge <welches>"
disable-model-invocation: true
---

# Meeting anlegen, schließen, nachbereiten

Vault ist `$REPOS_DIR/tricentis-vault`. Zuerst seine `CLAUDE.md` lesen: Area, Sprache, was nicht hineindarf, wie committet
wird. Nichts aus einem Kundentermin mit Firma, Kontakt oder Fall-Titel eintragen, ein Fall steht nur als Tag.

```bash
T="nvim -n -i NONE --headless -u NONE -l $REPOS_DIR/tasks.nvim/scripts/tasks.lua"
V="--vault=$REPOS_DIR/tricentis-vault"     # bei jedem Aufruf mitgeben
```

Was gemeint ist, sagt der Text: ein Termin in der Zukunft ist „anlegen“, „war“, „fertig“ oder ein Ergebnis ist „schließen“,
„folge“ oder „daraus Tasks“ sind Folgepunkte. Mehreres auf einmal der Reihe nach.

## Anlegen

1. Tag und Uhrzeit vom heutigen Tag aus rechnen und ausschreiben. Fehlt der Tag, kurz fragen. Fehlt nur die Uhrzeit, ohne
   sie anlegen und das sagen.
2. Nachsehen, ob es das Meeting schon gibt oder etwas überlappt: `$T meetings --since=<tag> --until=<tag> $V`.
3. `$T meeting new <area> "<Titel>" --date=<YYYY-MM-DD> --time=<HH:MM> --duration=<45m> --location=<Ort> --tags=<a,b> $V`.
   Statt `--duration` geht `--end=<HH:MM>`. Mit `--online=<url>` kommt der Link dazu, mit `--tasks=<area/slug>` die Tasks, um
   die es geht. `--prep` legt eine Task zur Vorbereitung an, nur wenn Stefan sie will.
4. Genannte Themen als Punkte unter `## Agenda`, Leute unter `## Teilnehmer`, mit dem Edit-Tool.

## Schließen

1. Das Meeting mit `$T meetings --since=<tag> $V` finden. Passen mehrere, die Möglichkeiten nennen und fragen.
2. Was Stefan erzählt, auf die Abschnitte `## Protokoll`, `## Beschlüsse` und `## Folgeaufgaben` verteilen. Nichts dazudichten.
   Folgeaufgaben als `- [ ] <was, mit Verb>`, je Zeile eine.
3. `$T meeting close <id> --result="<ein, zwei Sätze>" $V`. Fiel es aus: `$T meeting set <id> --status=cancelled $V`.
   Ein Ergebnis mit Anführungszeichen, Backslash oder Umbruch danach mit dem Edit-Tool unter `## Ergebnis` schreiben.

## Folgepunkte zu Tasks

1. Nur, was Stefan selbst tun muss oder verfolgen will, wird eine Task. Was andere tun, bleibt eine Zeile im Meeting.
2. Je Punkt im Vault nach einer offenen Task suchen (`$T list $V | grep -i <stichwort>`). Gibt es sie, bekommt sie eine Notiz.
3. Erst ansehen, dann schreiben: `$T meeting followups <id> --area=<area> --dry-run $V`. Mit `--n=<nr>` nur ein Punkt. Ohne
   `--n` werden alle offenen Punkte Tasks, `--n` zählt alle Zeilen des Abschnitts.
4. Die neuen Tasks sind leer: `actor`, `effort`, `value` und Termin mit `$T set <id> … $V`, dann Zusammenfassung, Kontext und
   Akzeptanz füllen, wie im Skill `wkd-task`, Abschnitt 3.

## Prüfen, committen, melden

`$T check <area> $V`, eigene Warnungen beheben. Dann nur die eigenen Pfade:
`$T commit <pfade> --message="<Area>: <was>" $V`. **Nie pushen** (`GIT-04`), nicht pullen.

Melden: Meeting mit ID, Tag und Uhrzeit, je neuer Task eine Zeile, und was fehlte oder geschätzt ist. Der Commit steht in der
Commit-Liste als „nicht gepusht“.
