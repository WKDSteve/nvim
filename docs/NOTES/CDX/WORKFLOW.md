# Workflow: neuer Claude-Code-Chat

Kurzanleitung, was beim Start eines neuen Chats passiert und was du selbst
tun musst. Hintergrund und Dateien: [README.md](README.md);
Konzept (Zeitdokument): tasks-vault `nvim-config/ROADMAP/reports/2026-11-10_konzept-multi-stack.md`.

## 1. Was Claude Code automatisch laedt (du musst nichts einfuegen)

| Quelle                                   | Inhalt                                             | Wo es herkommt                  |
|------------------------------------------|----------------------------------------------------|---------------------------------|
| `~/.claude/CLAUDE.md`                    | Kern ohne Vault: Sprache, Maschine, Git-Verbote    | Symlink auf `CLAUDE.global.md`  |
| `~/.claude/rules/rules-vault-*.md`       | Alle Arbeitsregeln mit Regel-ID (Kontext-Dokumente) | Symlinks auf `$RULES_VAULT/rulesets/arbeit/kontext/` |
| `~/.claude/settings.json`                | Allowlist + Hooks (`check-hook.js`, `check-stop.js`)| Merge aus `settings.global.json`|
| `<repo>/CLAUDE.md`                       | Stack-Regeln (Lua, Rust, C++, Web, Tauri)          | `templates/<stack>/`            |
| `<repo>/.claude/settings.json`           | Stack-Allowlist (cargo, pnpm, cmake ...)           | `templates/<stack>/`            |
| Env-Vars `NVIM_CONFIG_DIR`, `REPOS_DIR`  | Pfade fuer Docs/Repos                              | `setup-claude-code`             |
| Env-Var `NVIM_MACHINE_ROLE`              | Workstation oder privater Rechner                  | von Hand (Abschnitt 4)          |

Deshalb: **keine Regeln mehr in den Chat pasten.** Aendern sich Regeln, dann
in der jeweiligen Datei anpassen, committen, pushen. Arbeitsregeln stehen nur
einmal, im rules-vault (`$RULES_VAULT/rulesets/arbeit`, aendern mit
rules.nvim, danach `:Rules catalog` bzw. `rules.nvim/scripts/ruleset.lua catalog rulesets/arbeit`; dann
`node gen-standalone-prompts.js` hier);
`CLAUDE.global.md`, Repo- und Prompt-Vorlagen verweisen per Regel-ID darauf.
Die Prompt-Vorlagen (`:Cdx prompt base|full|tasks|base_workstation`) sind
darum kurz; fuer eine Sitzung ohne `~/.claude/rules` (Cloud, Rechner ohne
Klon) die Langfassung `*_standalone` nehmen (von `gen-standalone-prompts.js` aus
dem rules-vault erzeugt, nie von Hand aendern).
Muss eine Sitzung die Regeln eines Anlasses doch als Text bekommen (Cloud,
Brief an ein Child), legt `:Cdx rules <buendel>` sie aus dem rules-vault in die
Zwischenablage (`newChat`, `childChat`, `orchestrator`, ...; `--full` fuer den
Wortlaut); die Buendel unter `templates/RULES/` nennen nur Regel-IDs.

## 2. Ablauf pro neuem Chat

1. **Projektordner waehlen** (Desktop-App: Repo-Ordner statt "Kein Ordner").
   Ohne Ordner arbeitet Claude im leeren Scratch-Workspace und sieht weder
   `CLAUDE.md` noch Projekt-Settings des Repos.
2. **Aufgabe in einem Satz + Ziel-Repo nennen.** Beispiel:
   "Im ui.nvim: Picker X um Y erweitern, Tests in /TESTS."
3. **Bei Bedarf Kontext verlinken statt einfuegen:** Handover-Datei aus
   `$NVIM_CONFIG_DIR/docs` oder Backlog aus den wkdbooks nennen, Claude liest sie.
4. **Ein Chat = eine Aufgabe.** Nach Abschluss committet/pusht Claude auf
   `main` (Regel `GIT-01`). Fuer die naechste Aufgabe neuen Chat
   starten; Zwischenstaende gehoeren in ein Handover-File, nicht in den Chat.
5. **Am Ende pruefen:** `git log -1`, ggf. auf den anderen Maschinen `git pull`.

## 3. Neues Repo einrichten (einmal pro Repo)

```powershell
cd B:\repos\<repo>
node "$env:NVIM_CONFIG_DIR\docs\NOTES\CDX\new-project-claude.js" <nvim-plugin|rust|cpp|tauri|web>
git add CLAUDE.md .claude/settings.json; git commit -m "chore: add Claude Code project config"
```

- Existiert schon eine `CLAUDE.md`, wird die Vorlage als `CLAUDE.md.new`
  daneben gelegt (nichts wird ueberschrieben) - manuell zusammenfuehren.
- Alle `.nvim`-Plugin-Repos brauchen einmal `nvim-plugin`, sonst fehlen die
  Lua-Regeln (der Lua-Hook laeuft trotzdem global).
- Tauri-Projekte (docmap-desktop): Stack `tauri`.

## 4. Neue Maschine einrichten (einmal pro Rechner)

1. Nvim-Config-Repo klonen bzw. pullen (Windows: `%LOCALAPPDATA%\nvim`).
2. Node.js installieren (Voraussetzung fuer Setup und Hooks), Claude
   Code/Desktop-App installieren und mit dem Account anmelden.
   **Nur auf einer Tricentis-Workstation:** vorher die Maschinenrolle von Hand
   setzen, das Setup-Skript tut es nie: `setx NVIM_MACHINE_ROLE workstation`,
   dann Terminal/App neu starten. Auf privaten Rechnern nichts setzen.
3. Setup ausfuehren:
   - Windows: `pwsh -File "$env:LOCALAPPDATA\nvim\docs\NOTES\CDX\setup-claude-code.ps1"`
   - Linux/macOS: `bash ~/.config/nvim/docs/NOTES/CDX/setup-claude-code.sh`
   Es zeigt die Maschinenrolle an (Workstation: muss dort `workstation` sein).
   Es klont bzw. pullt den rules-vault (nur sauber und auf `main`, sonst
   Warnung) und verlinkt dessen Kontext-Dokumente nach `~/.claude/rules/`
   (Workstation zusaetzlich `kontext/workstation/`).
   Im tasks-vault richtet es pro Rechner den Merge-Treiber `tasks-index`
   (generierte `TASKS.md` ohne Konflikte) und die Vault-Hooks ein:
   pre-commit lehnt eine veraltete `TASKS.md` ab, pre-rebase verbietet ein
   Rebase im geteilten Hauptklon (dort `tasks push`; Worktrees duerfen
   rebasen), post-merge warnt nach einem Fast-Forward-Pull. Dazu kommt der
   Alias `git tp` (= `tasks push --attempts=5`): lehnt `git push` im
   Hauptklon ab, weil eine andere Sitzung vorher gepusht hat, pusht `git tp`
   die eigenen Commits ueber einen Wegwerf-Worktree, ohne den Hauptklon
   umzuschreiben. Nachpruefen: `tasks merge-driver status`,
   `tasks hook status` und `git config alias.tp` im Vault.
   Am Ende zeigt das Skript, was schon installiert ist, und fragt nach
   Toolchain-Profilen (`nvim,cpp,rust,web,tauri`, oder `all` fuer alle). Auf
   der Workstation kommen auch die Bau-Toolchains; ausgelassen werden nur die
   Tools der ai-Familie.
   Einzeln nachholen: `scripts/install-tools/install-tools.ps1 -Profile nvim,rust -DryRun`
   (ohne `-DryRun` installiert es nach Rueckfrage); nur ansehen: `-Status`.
4. Claude-App/Terminal **neu starten** (Env-Vars greifen erst dann).
5. Repos klonen, pro Repo Abschnitt 3.
6. CLI-Tools der Plugins und Repos (rg, fd, gh, lazygit, pandoc, poppler,
   ImageMagick, tree-sitter, stylua, luacheck, …) mit einem Befehl, bevorzugt
   per winget; liest die `docs/install.json` aller geklonten Plugins, daher
   nach Schritt 5:
   - Windows: `pwsh -File "$env:LOCALAPPDATA\nvim\scripts\install-tools\install-tools.ps1"`
   - Linux/macOS/WSL: `bash ~/.config/nvim/scripts/install-tools/install-tools.sh`
   Erst ansehen mit `-List` / `--list`; `-All` nimmt die grossen Pakete
   (LibreOffice, Chrome, Ollama, OCR, Whisper) dazu. Liste und Optionen:
   `scripts/install-tools/README.md`. Dasselbe Skript wie die Profile aus
   Schritt 3, nur nach Gruppen statt nach Stack-Profilen ausgewaehlt.

## 5. Schnelltest, ob alles greift

Im neuen Chat in einem Repo fragen: "Welche Regeln aus CLAUDE.md gelten hier,
und was sind NVIM_CONFIG_DIR, REPOS_DIR und NVIM_MACHINE_ROLE?" Claude sollte die globalen und die
Repo-Regeln nennen und die richtigen Pfade kennen. Hooks pruefst du, indem
eine `.lua`-Datei absichtlich falsch formatiert wird: Claude bekommt dann den
stylua-Fehler zurueck.

## 6. Branches aus Claude-Sessions

Laeuft eine Session in einem Worktree, entsteht ein Branch `claude/<name>`.
Auf den lokalen Rechner holen:

```bash
git fetch --all
git merge origin/claude/<name>   # oder: git checkout claude/<name>
git push
```


## 7. Hook-Verhalten im Ueberblick

- **Nach jedem Edit** (`check-hook.js`): schnelle Einzeldatei-Checks
  (stylua/luacheck, rustfmt, clang-format, prettier).
- **Am Ende eines Durchlaufs** (`check-stop.js`): nur bei geaenderten Dateien
  `cargo clippy --all-targets -- -D warnings` (Rust) bzw. die Typpruefung des
  Projekts (TS): `pnpm`/`yarn`/`npm run check`, wenn die `package.json` neben der
  `tsconfig.json` ein `check`-Skript hat (z. B. svelte-check, das generische
  `.svelte`-Bauteile versteht) und `node_modules` installiert ist (Lockfile und
  `node_modules` nur bis zur Repo-Wurzel gesucht), sonst `tsc --noEmit` (wenn lokal installiert).
  Nach 5 min (`CHECK_STOP_TIMEOUT_MS`) blockiert es und beendet den ganzen Prozessbaum. Schlaegt das fehl, muss Claude erst korrigieren.
- Fehlende Tools werden uebersprungen, nie hart blockiert.
