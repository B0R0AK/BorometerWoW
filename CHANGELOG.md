# Changelog

## 0.1.0 (in Arbeit)
- Umbenennung: aus dem Repo BoroFrame wird das Addon Borometer (Repo BorometerWoW). Entfernt: Unit Frames, Cooldown Manager, Boss-Timeline und alle Fenster-Skins.
- Core: Module, Events, Scheduler, Pools, Combat-Queue, Config mit Profilen, Mover, Skin-Registry, Slash-Befehle (`/bm`).
- Theme: Ember-Palette nach Borometer.
- Damage-Meter-Skin: Blizzards `DamageMeter` im Ember-Design (Modul `DamageMeterSkin`).
- Test: Headless-Smoke-Test mit simulierten Secret Values.
- Datenschicht (`Data`): nach dem Kampf Schaden und Heilung der letzten Sitzung als Klartext kopieren, bis zu 10 Kämpfe im Speicher.
- Ring (`Ring`): Auswertung als Glutring mit Anteilen je Quelle, Quellenliste, Tabs Schaden/Heilung. `/bm ring [demo]`.
- Tools: `tools/gen-media.py` erzeugt die Ring-Texturen.
- Neues Begleit-Addon `Borometer_Media`: sechs Leistentexturen (Glatt, Glanz, Kante, Glut, Rillen, Welle) und ein Hintergrund, registriert über LibSharedMedia für Plater und andere Addons. Erzeugt mit `tools/gen-bars.py --preview <png>`, Vorschau in `docs/media-vorschau.png`.
- Borometer_Media: segmentierte Leisten (20, 10 und 5 schräge Segmente; auch die äußeren Enden sind schräg; einheitliche Neigung 10 px über die Höhe) mit passendem Hintergrund, Vorschau in `docs/media-segmente.png`.
- Borometer_Media: Klinge (flache Leiste mit schrägen Enden, angelehnt an Destiny-2-HUDs), Klinge Segmente (3 Abschnitte), Klinge Raster (feine Teilstriche), je mit Hintergrund. Vorschau in `docs/media-klinge.png`.
- Borometer_Media: Texturen wieder in 256x32 (Rahmen 16-px-Kacheln, Glühen 256x64). 1024x128 sah im Spiel verpixelt aus: WoW tastet Addon-TGAs ohne Mipmaps ab, starkes Verkleinern erzeugt Treppen an schrägen Kanten.
- Borometer_Media: passende Hintergründe für Glatt, Glanz, Kante, Glut, Rillen und Welle. Klinge- und Segment-Hintergründe übernehmen jetzt Lichtkante und Teilstriche. Übersicht mit `tools/gen-overview.py` in `docs/media-uebersicht.png`.
- Borometer_Media: Muster-Leisten Chevron, Waben, LED, Gebürstet, Glutadern, Doppelstrich (je mit Hintergrund); Überlagerungen Absorb und Heilung; Funke, Rahmen (Backdrop-Kante), Ziel- und Bedrohungs-Glühen.
- Borometer_Media: TOC zusätzlich für WoW Forever (Interface 16001).
