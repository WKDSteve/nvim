Gibt es in diesem Chat noch etwas, dass nicht als Task angelegt wurde?
Wenn ja:
  a) Erledige alles was offen ist und du erledigen kannst gleich hier
  b) Decisions erledigen wir gleich: Erkläre mir das Problem, empfehle etwas und lass mich in einer Selection wählen
  c) Den Rest lege als Task im tasks-vault an
     Jede neue Task bekommt Kontext, Akzeptanz und Notizen (kein leerer `<!-- -->`-Rumpf); prüfe das am Ende mit
     `grep -c '<!--'` über die neuen Dateien und fülle nach, was noch Vorlage ist.

Bezüglich möglicher Handläufe:
  - Checke, ob davon etwas mit `testing.nvim` sheets/ bzw featuresheets testbar ist.

  Das ist mir immer lieber, weil die Tests dann dauerhaft bleiben und bei anderen Änderungen im Repo nochmals geprüft werden können.
  Alles was trotzdem händisch bleibt bitte als "Abnahme- Liste" in den tasks-vault eintragen. also `needs-live-test`-Tag.

Ein Child in der Cloud hat den tasks-vault nicht: es hängt ihn (mit Push) und bei Bedarf den rules-vault mit `add_repo`
an, schreibt die Task-Dateien von Hand nach `TASKS-09` und lässt `TASKS.md` unberührt; der Brief sagt vorher, ob dieser
Katalog zum Auftrag gehört.

(Abschluss-Fragenkatalog: `ORCH-02`; Tasks anlegen `TASKS-03`, `TASKS-09`.)

Lege einen Katalog der Tasks/Features/Feedback des ganze Chats hier + alle seine child chats an - von Beginn  bis hierher (auch eventuell archivierte) - update regelmäßig und lege ihn als Report im Backlog/tasks-vault an. Feedback gleich analysieren und ev. als Tasks anlegen.
