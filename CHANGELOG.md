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

