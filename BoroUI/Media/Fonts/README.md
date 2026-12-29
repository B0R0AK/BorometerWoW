# Schriften

Dieselben zwei Schriftfamilien wie im Borometer (DESIGN.md, Typography): Anton für Zahlen und
Überschriften, Source Sans 3 für allen Text. Beide stehen unter der SIL Open Font License 1.1
(Lizenztexte in diesem Ordner).

- `Anton.ttf`: unverändert, google/fonts `ofl/anton/Anton-Regular.ttf`.
- `BoroSans-Regular.ttf`, `BoroSans-SemiBold.ttf`: **veränderte Fassung von Source Sans 3**
  (google/fonts `ofl/sourcesans3/SourceSans3[wght].ttf`). Aus der variablen Schrift sind die
  Stärken 400 und 600 als feste Schnitte gezogen, und die Null mit Schrägstrich (`zero`) ist in
  die Zeichentabelle eingebacken, weil WoW keine OpenType-Features einschalten kann. Die Ziffern
  sind in Source Sans 3 schon tabellarisch. Source Sans trägt den reservierten Schriftnamen
  „Source“ (OFL, Abschnitt 3), darum heißt die veränderte Fassung „Boro Sans“.
- `BoroCaps.ttf`: **veränderte Fassung von Anton** (`tools/gen-caps.py`): jeder Kleinbuchstabe zeigt
  das Bild seines Großbuchstabens (ß das ẞ). Namen anderer Einheiten sind im Kampf geheim, Lua darf
  sie nicht umschreiben; mit dieser Schrift stehen sie trotzdem in Großbuchstaben (Design „Plakat“).
  Anton hat keinen reservierten Schriftnamen; die Lizenz ist dieselbe.

Boro Sans ist erzeugt mit fontTools (`varLib.instancer`, dann Umbenennung in der name-Tabelle).
