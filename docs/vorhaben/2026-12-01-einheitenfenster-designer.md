# Designer für die Einheitenfenster (Plan)

Wunsch (01.12.2026): Elemente jedes Einheitenfensters einzeln anpassen, verschieben und
hinzufügen, in einer Vorschau-Fläche (wie Platynators Designer, aber eigene Umsetzung, nichts
übernommen). Zusätzlich: Zeitbalken für einen bestimmten Buff, Färben des Fensters durch einen
eigenen Buff. Rangfolge der Färbung: Debuff-Farbe (entfernbar) vor Buff-Farbe vor Klassenfarbe.

## Grundsätze
- Geheime Werte: Alles, was im Kampf geheim sein kann (Leben, Kraft, Auren), geht nur in
  Engine-Widgets (StatusBar, AuraContainer). Der Designer ändert nur Lage, Größe, Sichtbarkeit.
- Lage eines Elements: Ankerpunkt am Fenster (TOPLEFT) plus Versatz x, y in Fensterpunkten,
  Schriftgröße, an/aus. Ohne eigenen Eintrag gilt die Anordnung (Name links, Mitte, Kachel ...).
- Gespeichert in `ownframes.frames[<Fenster>].elements[<Element>]`; Gruppe und Boss teilen
  sich wie bisher einen Eintrag.
- Änderungen nur außerhalb des Kampfes (die Fenster sind geschützt).

## Schritte
1. **Grundlage** (01.12.2026): Element-Modell, Designer-Fenster mit vergrößerter Vorschau;
   Elemente Name, Lebenstext, Stufe, Kraft-Text: ziehen, auswählen, an/aus, Größe, zurücksetzen.
2. **Symbole** (01.12.2026, `Modules/OwnFrames/Icons.lua`): Rolle, Gruppenleiter,
   Schlachtzugsmarkierung, Bereitschaftscheck, Kampf/Ausruhen. Je Symbol ein Element mit Lage,
   Größe, an/aus; ohne Eintrag Grundlage nach Fensterart (Rolle in der Gruppe, Leiter bei Spieler
   und Gruppe, Markierung überall, Bereitschaft bei Spieler und Gruppe). Ereignisse, keine Abfrage.
3. **Weitere Texte** (01.12.2026, `Modules/OwnFrames/Texts.lua`): drei freie Texte je Fenster
   (Text 1–3), im Designer mit „Inhalt“: Leben, Leben %, Fehlt, Leben · %, Kraft, Kraft %, Name,
   Name kurz, Klasse, Stufe Klasse. Zahlen kommen fertig von der Engine (`UnitHealthMissing`,
   `UnitHealthPercent`/`UnitPowerPercent` mit `CurveConstants.ScaleTo100`) und werden nur
   formatiert; ein geheimer Name wird nicht gekürzt. Aktualisiert mit den Ereignissen des Fensters.
4. **Weitere Balken** (01.12.2026, `Modules/OwnFrames/Bars.lua`): „Zweite Kraft“ (Mana oder
   Klassenressource; ausgeblendet, wenn sie den Hauptbalken wiederholt) und „Buff-Zeitleiste“
   (AuraContainer der Einheit mit `includeSpellIDs` = der gewählte Zauber, wahlweise
   `isFromPlayerOrPlayerPet`, eine Schaltfläche in Balkengröße; Balken über `SetDurationBar`
   mit `RemainingTime`, Name über `SetSpellName`, Restzeit über `SetDurationText`). Im Designer
   mit Breite und Höhe; Zauber als ID oder Name. Blizzard erlaubt den Zauberfilter nur für
   hilfreiche Auren auf Spieler und Gruppe (`CanApplyIdentityCandidateFilters`).
5. **Färben durch einen Buff** (01.12.2026, `Modules/OwnFrames/BuffTint.lua`, Einstellung unter
   „Je Fenster“): AuraContainer der Einheit mit dem gewählten Zauber (`includeSpellIDs`, wahlweise
   nur eigener), eine Schaltfläche in Fenstergröße, die nur besteht, solange der Buff liegt. Sie
   färbt entweder die Füllung des Lebensbalkens (Textur an der Füllungstextur verankert) oder legt
   einen Schleier über das Fenster. Ebenen: Lebensbalken < Buff-Farbe (+3) < Texte (+4) <
   Debuff-Färbung (DispelGlow, +5); Debuff > Buff > Klasse ergibt sich daraus.

6. **Auren als Elemente** (01.12.2026, `Modules/OwnFrames/AuraElements.lua`): Buffs und Debuffs je
   Fenster als AuraContainer der Einheit mit Filter (Filterzeichenkette und Kandidatenfilter),
   Anzahl, je Reihe, Wachsrichtung, Restzeit. Mit Eintrag ersetzt das Element GroupAuras (Gruppe)
   bzw. Blizzards übernommene Aurenreihe (Ziel, Fokus).

## Offen
- Im Spiel prüfen: Ziehen in der Vorschau, Übernahme in die echten Fenster, Kampfsperre.
- Im Spiel prüfen (Schritt 3): Fehlt und Kraft % im Kampf (geheime Werte), Kraft % bei Fenstern ohne
  Kraftbalken, Name kurz bei Umlauten.
- Im Spiel prüfen (Schritt 4): Buff-Zeitleiste läuft ab (Richtung), auf Ziel und Fokus nach
  Zielwechsel, im Kampf; zweite Kraft beim Druiden in Gestalt, Klassenressourcen.
- Im Spiel prüfen (Schritt 5): Färbung „Lebensbalken“ folgt der Füllung (Anker an der
  Füllungstextur erlaubt?), Debuff-Farbe liegt sichtbar darüber, Gruppe und Fokus.
