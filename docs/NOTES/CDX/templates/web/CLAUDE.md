# Web-Projekt (TypeScript)

- Paketmanager: pnpm. Vor "fertig": Lint, Typecheck und Tests des Projekts laufen lassen.
- Der globale Hook prueft Edits mit dem projektlokalen `prettier --check`
  (nur wenn in `node_modules` installiert).
- Neue Abhaengigkeiten nur nach Rueckfrage.
- Nie in `node_modules` schreiben (kein `cp`, kein Editor): die Dateien sind Hardlinks in den globalen pnpm-Store und aendern sich in allen Worktrees aller Apps mit demselben Paket. Ein lokales Kit nur ueber `pnpm add link:<pfad>` und vor dem Commit den Eintrag zurueck; nach einem Versehen `pnpm store status` und `pnpm install --force`.

- Markdown-Bilder aus `assets/` (appkit `ui-kit`, README): `parseMarkdown(text, { assets: true })` und eine `images`-Quelle (`ImageSource`) auf `Blocks`. Mit `background(url)` an der Quelle benennt die App die Adressen (ein SVG, Bytes ohne Rasterart), die nur als Hintergrund eines `role="img"` mit der Beschreibung gezeichnet werden (`Picture.svelte`): ein `<img>` bietet der Browser von selbst zum Öffnen an, und ein dort geöffnetes `blob:`-SVG ist ein Dokument im Origin der App und führt seine Skripte aus (weder die CSP der Seite noch die Header der Route erreichen es). Ein SVG daher nie als `<img>` setzen; `ImageSource.background` setzt jede App selbst (appkit `e9d5468`).

## Fallen bei Svelte 5 und Browser-Tests

- **Ein `$effect` trackt alles, was der Aufruf in ihm liest.** Ruft er eine Methode,
  die selbst Zustand liest (`this.graph`, `this.doc`), hängt er an diesem Zustand:
  wird er durch die Antwort der Methode wieder angestoßen, fragt er für immer neu
  (gesehen: 167 Anfragen in unter einer Sekunde). Der Aufruf gehört in
  `untrack(() => ...)`, und der Effekt hört nur auf das, worauf er hören soll
  (`void app.snapshot?.rev`). Was „schon gefragt für Stand X“ heißt, gehört in die
  App, nicht in eine lokale Variable der Komponente (sie ist weg, wenn die Ansicht
  neu gezeichnet wird).
- **Ein Effekt, der ein Element fokussiert, läuft vor dem Element.** Der Fokus
  kommt nach dem Bild (`requestAnimationFrame`), sonst nimmt ihn ein schließender
  Dialog zurück.
- **Unit-Tests sehen keine `$effect`.** Die Svelte-Unit-Tests laufen im Server-Build,
  `$effect` läuft dort nie. Was ein Effekt tut, nur im Browser-Test absichern:
  **Anfragen zählen** (`page.on('request')`, 1 s warten, Anzahl prüfen), nicht nur
  das Ergebnis ansehen. Ein Effekt-Fehler zeigt sich als zu viele Anfragen, nicht
  als falsche Anzeige.
- **Playwright**: `keyboard.press('F')` sendet keinen Shift (`event.shiftKey` ist
  false), ein Mensch mit Umschalt+f ist `press('Shift+f')`. Tests, die den
  gemeinsamen Vault ändern, brauchen eindeutige Titel (ein Suchbegriff eines anderen
  Tests darf nicht passen).
- **Nach `pnpm build` ist das eingebettete Binary alt**, wenn die Oberfläche in ein
  Binary eingebettet wird (Tauri/Rust): erst das Binary neu bauen (bei `include_dir`
  genügt `touch` auf die einbettende Datei), dann den Browser-Test starten.
- Git: In einer Cloud-Sitzung (`CLAUDE_CODE_REMOTE` gesetzt) nie auf `main` pushen, nur auf den eigenen Branch `claude/…`; gelandet wird lokal per Rebase, der Geräteschlüssel signiert dabei (`GIT-09`). Das „auf main pushen“ (`GIT-01`) gilt nur lokal.
