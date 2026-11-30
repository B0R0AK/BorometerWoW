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
- WoW Forever: TOC lädt auch im Forever-Client (`## Interface: 120105, 16001`). Forever läuft auf dem 12.x-Client mit `C_DamageMeter`, Damage-Meter-Skin, Datenschicht und Ring gelten dort unverändert.
- UI-Skalierung (`UIScale`): `/bm scale <0.4-1.15|auto|off>`, `auto` = pixelgenau (768 / Bildschirmhöhe), unter 0,65 über `UIParent:SetScale`.
- Fenster verschieben (`WindowMover`): Blizzard-Fenster per Linksklick ziehen, Position gemerkt, `/bm windows reset`, `/bm windows mod <taste>`.
- Skins: Charakterfenster (`Skins/Character.lua`) und Talentfenster (`Skins/Talents.lua`) im Ember-Design; gemeinsame Helfer in `Skins/Common.lua` (Panel, Tab, Button, Item-Slot).
- XP-Balken (`XPBar`): eigener Balken mit Erholt-Anteil und 10-%-Marken, verschiebbar mit `/bm unlock`.
- Minimap (`Minimap`): eckig, Ember-Rahmen, Kompassring ausgeblendet, `GetMinimapShape` für Minimap-Button-Bibliotheken.
- Skins für alle übrigen Fenster (`Skins/Window.lua`, `Skins/Windows.lua`): ein allgemeiner Fenster-Skin für Blizzards Vorlagen (PortraitFrame, ButtonFrame, BasicFrame, DefaultPanel, Dialoge) mit Titelleiste, Inset, Tabs (unten, oben, seitlich, TabSystem), Knöpfen, Eingabefeldern und Scrollbalken. Gilt für 39 Fenster plus Weltkarte und Dialoge (`StaticPopup1-4`).
- Tooltips (`Skins/Tooltips.lua`) und Taschen inklusive Item-Slots (`Skins/Bags.lua`).
- Skin-Registry: Skins, deren Blizzard-Addon im Kampf lädt, laufen erst nach dem Kampf.
- Modul `Skins`: Einstellungsfenster `/bm skins` mit einem Schalter pro Skin (gruppiert: Charakter, Fenster, Händler & Post, Sammlung & Inhalte, Gruppe & Gilde, System, Addons), Hauptschalter, „Alle an/aus“, „Neu laden“. Außerdem `/bm skin <name> on|off` und `/bm skins list`. Änderungen wirken nach `/reload` und werden im Fenster so markiert.
- Baganator-Skin (`Skins/Baganator.lua`) über Baganators öffentliche Skin-Schnittstelle (`Baganator.API.Skins`), nur zusammen mit Baganators Theme „Blizzard“.
- Design nach Borometers `DESIGN.md` („Glühendes Metall“, Stand Borometer-Rework 28.11.2026):
  - Schriften Anton (Zahlen, Überschriften, Wortmarke) und Source Sans 3 (als „Boro Sans“, siehe `Media/Fonts/README.md`) statt Friz Quadrata; Rollen und Skala 11–60 in `Theme.roles`/`Theme.fs`.
  - Alle Tokens aus `DESIGN.md` im Theme: Flächenstufen, Verläufe (`lift`, `surf-on`, heißer Knopf), Lichtkante, kühle Knopfkante und Haarlinien, zwölf Reihenfarben, Trefferarten.
  - `Theme:Plate`: Metallplatten mit Rundung (Nine-Slice-Texturen 5/6/9/11 px aus `tools/gen-media.py`), Verlauf, Ring, Lichtkante und Schlagschatten.
  - Fenster als Karte mit Kopfzeile (Anton 17 über Haarlinie) statt Titelleiste mit Bernsteinlinie; Tabs als Umschalter, Seitentabs als Symbolleiste mit Goldmarke, Knöpfe als Metallplatten, ein heißer Knopf (Talente anwenden, „Neu laden“ nur wenn nötig), Felder, Mulden, Tooltips.
  - Damage Meter nach der Kompakt-Regel: Füllung 62 % in `comb` gemischt, volle Farbkante links, Namen halbfett, Zahlen in Anton; ohne eigene Farbe Amber.
  - Glutring: große Zahl ist die Rate (Anton, Glutschein), Liste mit Spur unter dem Namen, die nie unter Zahlen läuft.
  - XP-Balken mit Metallglanz und Schein am Balkenende, Minimap als Karte, Skins-Fenster neu gesetzt.
- Nach dem ersten Spieltest (Forever, 30.11.2026, keine Lua-Fehler): Schlagschatten unter Fenstern, Minimap, XP-Balken, Glutring und Skins-Fenster entfernt; Spielmenü-Knöpfe (aus Blizzards Pool, nach jedem Öffnen) und Kopfplatte des Spielmenüs geskinnt; Fenstertitel bleiben in Textfarbe, auch wenn Blizzard sie beim Tab-Wechsel gelb färbt (Ruf, Fertigkeiten).
- Zweite Runde nach dem Spieltest: Blizzards XP-Balken bleibt aus (Verwalter versteckt statt Alpha), große Zahl im Glutring gerundet nach der Punkt-Regel (`Theme.Short`: 3.7, 466.8k, 1.37M), Ringbogen zeigt den Anteil (vorher leer bei 100 %), „1 Quelle“.
- Weltkarte: Fläche unter der Karte (vorher schwebten Titel, Navigationsleiste und Questlog frei über der Welt).
- Damage Meter: Einstellungsfenster `/bm meter` (wirkt sofort): Balkenfarbe (Klasse, Amber, Reihenfarben), Stärke der Füllung, Farbkante, Metallglanz, eigene Zeile hervorheben (Goldkante, Schimmer, beides), Zahlen in Anton oder Textschrift, Schriftgrößen, Kontur, Kopfzeile dunkel oder durchsichtig, Titelgröße, Rahmenlinie. Was Blizzards Edit Mode kann, steht nicht doppelt drin. Gemeinsame Bedienelemente in `Modules/Options/Widgets.lua` (`ns.UI`).
- Quest-Tracker (`Skins/ObjectiveTracker.lua`): Kopfzeilen in Anton mit Haarlinie statt Metallbalken, Questtitel halbfett und Ziele in der Textschrift mit Schatten; Blizzards Farben und die Textgröße aus dem Edit Mode bleiben.
- Knöpfe: sichtbarer Hover (goldener Hover-Schimmer, hellerer Ring, helle Schrift); nur „eine Stufe heller“ war über der Spielwelt nicht zu sehen.
- Minimap: Kopfleiste über der Karte mit Verfolgung, Zonenname, Uhr, Addon-Fach und Kalender (vorher schwebte der Zonenname versetzt darüber). Tasche für Addon-Knöpfe (LibDBIcon): Rechtsklick auf die Karte öffnet sie, Esc oder nochmal Rechtsklick schließt.
- Weltkarte: Questlog-Knöpfe (Zurück, Abgeben, Teilen, Verfolgen), Navigationsleiste als Brotkrumen auf einer Mulde, Maximieren-Knopf getönt.

