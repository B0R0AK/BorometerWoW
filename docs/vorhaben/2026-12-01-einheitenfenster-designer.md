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
3. **Weitere Texte**: zusätzliche Textelemente mit Inhalt Leben (Zahl, Prozent, Fehlbetrag),
   Kraft, Name kurz, Klasse.
4. **Weitere Balken**: zweiter Kraftbalken (Mana in Gestalt), Zeitbalken für einen bestimmten
   Buff (AuraContainer mit `includeSpellIDs`, `isFromPlayerOrPlayerPet`, Dauerbalken der
   Aura-Schaltfläche).
5. **Färben durch einen Buff**: AuraContainer mit dem Buff; die Schaltfläche in Fenstergröße
   trägt einen Schleier in der gewählten Farbe. Ebene unter der Debuff-Färbung
   (DispelGlow), über dem Lebensbalken: Debuff > Buff > Klasse ergibt sich aus den Ebenen.

## Offen
- Im Spiel prüfen: Ziehen in der Vorschau, Übernahme in die echten Fenster, Kampfsperre.
