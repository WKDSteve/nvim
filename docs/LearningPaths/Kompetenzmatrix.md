# Kompetenzmatrix

Wo stehe ich fachlich, gemessen am intellektuellen Niveau der akademischen Stufen? Es geht nicht um den
Titel, sondern um das Können dahinter. Verknüpft mit dem [Lernplan](Lernplan.md); fehlende Bücher stehen
in der Beschaffungsliste (`$REPOS_DIR/Literatur/Beschaffungsliste.md`).

Die Phasen und Blöcke in der Spalte „Lernplan“ (Phase 0–7, M1–M4, T1–T2) sind seit 2026-11-21 Lernpfade im tasks-vault:
`ALL/se-phase-<n>-…` und `ALL/se-m1-…` bis `ALL/se-t2-…`, zusammen im Projekt `ALL/lernplan-software-engineering`;
Rust zusätzlich im Projekt `tasks-desktop/rust-stack-der-app-familie`. Ihre Nachweise heben die Zeilen hier.

## Die Skala

Jedes Gebiet bekommt **zwei** Werte auf derselben Skala:

- **T (Theorie):** Was ich erklären, herleiten und beweisen kann.
- **P (Praxis):** Was ich selbst bauen kann, ohne KI-Hilfe beim Schreiben.

Der Grund für zwei Werte: „Profi“ ist eine Praxis-Stufe, „Bachelor“ eine Wissens-Stufe. Ein Profi-Entwickler
liegt in der Theorie oft unter Bachelor-Niveau und ein frischer Bachelor in der Praxis unter Profi. Mit nur
einem Wert würde die Skala diese beiden Achsen vermischen.

| Stufe | Name | T: Theorie (Kriterium) | P: Praxis (Kriterium) | Nachweis, damit die Stufe zählt |
|---|---|---|---|---|
| 0 | Unbekannt | Begriffe sagen mir nichts | nie benutzt | – |
| 1 | Newbie | kenne die Begriffe, kann sie grob einordnen | Tutorials nachbauen | – |
| 2 | Fortgeschritten | kann die Kernkonzepte frei erklären (Feynman-Test: ohne Notizen, einem Laien) | kleine eigene Programme ohne Vorlage | Erklärung schriftlich in WKDBooks, ohne Nachschlagen |
| 3 | Profi | kenne die Trade-offs und typischen Fehler, lese Fachbücher flüssig | baue und warte produktive Software, andere nutzen sie | Projekt, das andere einsetzen; Code-Review durch Dritte |
| 4 | Bachelor | löse die Übungen und Klausur eines Bachelor-Moduls unter Zeitdruck | Abschlussprojekt-Niveau: nicht triviales System von Grund auf (z. B. Shell, malloc, Interpreter) | alte Uni-Klausur ohne Hilfsmittel bestanden **und** Projekt ohne KI |
| 5 | Master | lese aktuelle Fachpaper und reproduziere ihre Ergebnisse; kenne die Grenzen des Gebiets | implementiere ein klassisches Paper nach (z. B. Raft, ein GC, ein Register-Allokator) | reproduziertes Paper mit Messungen, öffentlich |
| 6 | Doctor | erzeuge **neues** Wissen: ein Ergebnis, das es vorher nicht gab | Werkzeug oder Methode, die über den Stand der Technik hinausgeht | Begutachtete Veröffentlichung (Konferenz, Journal) oder gleichwertig anerkannter Beitrag |
| 7 | Professor | überblicke das ganze Gebiet, ordne Forschung ein, kann es lehren | leite Vorhaben, an denen andere forschen | Lehrbuchkapitel, Survey, betreute Arbeiten |
| 8 | Mastermind | präge das Gebiet; andere bauen auf meinen Ideen auf | (Knuth, Lamport, Liskov, Thompson) | Das Gebiet sieht nach dir anders aus |

**Regeln:**

- **Ohne Nachweis gilt die Stufe darunter.** Gelesen ist nicht verstanden; ein Kapitel zu Ende gelesen gibt
  noch keine Stufe.
- **Lesen bringt dich bis Stufe 5.** Ab Stufe 6 muss etwas Neues entstehen, das kein Buch liefern kann.
  Ab dort zählen Forschung, Austausch und Kritik durch Fachleute.
- **Mit KI gebaut zählt für P höchstens bis 3.** Ab Stufe 4 muss ich jede Zeile selbst geschrieben haben
  oder herleiten können.
- **Halbe Stufen** sind erlaubt (`3.5` = Nachweis für 4 begonnen).
- **Jedes Quartal neu einstufen** (in der Datei des Gebiets) und die alten Werte in die [Historie](#historie) schreiben.

## Profilziel: T-Form

Nicht überall Master. Sinnvoll ist ein **T-Profil**: in ein bis zwei Gebieten in die Tiefe (Stufe 5 als
Ziel), in der Breite Bachelor-Niveau (Stufe 4). Naheliegend für die Tiefe, nach Interessen und Bestand:
**Systeme** (Betriebssysteme, Rechnerarchitektur) und **Programmiersprachen** (Compiler, Interpreter, Lua).

## Aktuelle Einstufung

Die Einstufung liegt seit 2026-12-23 im tasks-vault, eine Datei je Gebiet:
`$REPOS_DIR/tasks-vault/ALL/ROADMAP/competences/<gebiet>.md` (Gruppe, T, P, Ziel 12 und 24 Monate, Datum der
Einstufung, Begründung und nächster Nachweis). Die Lernpfade nennen ihr Gebiet dort im Feld `competence:`.
Übersicht mit den verknüpften Pfaden: `tasks competences --vault=$REPOS_DIR/tasks-vault`.

Die erste Einstufung ist eine Schätzung von Claude vom 2026-10-29, aus Notizen und Repos abgeleitet, **noch nicht
durch Nachweise geprüft**; `?` heißt: keine Grundlage, zuerst ein Einstufungstest. Neue Gebiete und neue Werte
werden dort eingetragen, nicht mehr hier.

## Weitere Ideen zu diesem Punkt

- **Einstufung kalibrieren, nicht schätzen.** Für jedes Gebiet mit `?` zuerst eine alte Klausur
  ohne Vorbereitung schreiben. Das Ergebnis ist der Startwert, nicht das Gefühl.
- **Stufe 5 braucht Austausch.** Ein Lesekreis (z. B. Papers We Love), Konferenzvorträge (CppCon,
  Handmade, Strange Loop sind archiviert) und Beiträge zu großen Open-Source-Projekten. Ein angenommener
  Patch in Neovim-Core oder LuaJIT ist ein echter Praxis-Nachweis über Stufe 3.
- **Stufe 6 ohne Titel ist möglich**, aber selten: Es braucht ein offenes Problem, Zeit und Gutachter.
  Der realistische Weg dorthin führt über einen Workshop-Beitrag oder eine Zusammenarbeit mit einem
  Lehrstuhl.
- **Feynman-Test als Gewohnheit:** Nach jedem Kapitel eine Erklärung in WKDBooks ohne Nachschlagen. Was
  dabei hakt, ist noch nicht Stufe 2.

## Historie

| Datum | Änderung |
|---|---|
| 2026-10-29 | Erste Einstufung (Schätzung Claude, ungeprüft) |
| 2026-10-29 | Bestand um rund 1.560 Bücher in fünf Themen-Repos erweitert; Hinweise bei IT-Security und ML/KI ergänzt, Einstufung unverändert |
| 2026-11-24 | Neue Zeile „SAP im Support“: Ziel 12 Monate T 3 / P 1 (Stefan), heute nicht eingestuft |
| 2026-11-24 | Neue Zeile „VDI und Application Delivery“: Ziel 12 Monate T 3 / P 2 (Stefan), heute nicht eingestuft |
| 2026-12-21 | Neue Zeile „Zertifikate, PKI und TLS“: Ziel T 3 / P 3 (Stefan), heute nicht eingestuft |
| 2026-12-22 | Neue Zeile „Key Vaults und Secrets (Tosca)“: Ziel T 3 / P 2 (Stefan), heute nicht eingestuft |
| 2026-12-23 | Tabelle „Aktuelle Einstufung“ in den tasks-vault überführt (30 Gebiete), Werte unverändert |
