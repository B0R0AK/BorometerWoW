# Architektur

```
Borometer/                das Addon (wird gezippt)
  BoroUI.toc
  Core/                   Infrastruktur, kritisch (Fable)
    Init.lua              Namespace, Modul-System, ns.IsSecret, ns.IsPlain, ns.Copy (tiefe Kopie)
    Debug.lua             Guard (Fehlergrenze, einmal melden), Profile
    Events.lua            ein Event-Frame für globale Events
    Scheduler.lua         ein OnUpdate, schläft ohne Aufgaben
    Pool.lua              Objekt-Pools
    Combat.lua            Defer-Queue für Secure-Änderungen im Kampf
    Config.lua            SavedVariables (BorometerDB), Profile, additive Defaults, Migrationen
    Mover.lua             gespeicherte Positionen, Unlock-Modus (für eigene Fenster)
    Skin.lua              Skin-Registry, lazy pro Blizzard-Addon
    Slash.lua             /bm, /borometer
  Media/Theme.lua         Design-Tokens aus Borometers DESIGN.md: Farben, Verläufe, Schriftrollen, Radien
  Media/Plate.lua         Theme:Plate (Metallplatte: Rundung, Verlauf, Ring, Lichtkante, Schatten), Haarlinien
  Media/Fonts/            Anton, Boro Sans (= Source Sans 3, verändert), OFL-Lizenzen
  Media/*.tga             Ring, Glutschein, Nine-Slice-Formen (tools/gen-media.py)
  Skins/Common.lua        Helfer für Skins: Panel, Tab, Button, Item-Slot (nur Alpha und eigene Regionen)
  Skins/Character.lua     Charakterfenster (Forever-Layout, Retail geschützt durch Prüfungen)
  Skins/Talents.lua       PlayerSpellsFrame: Rahmen, Tabs, Talentbaum-Hintergrund
  Skins/Window.lua        Skin.Window: allgemeiner Fenster-Skin, erkennt Bedienelemente an Vorlagen-Schlüsseln
  Skins/Windows.lua       Liste aller übrigen Fenster (Name, Blizzard-Addon, Optionen), Weltkarte, Dialoge
  Skins/Tooltips.lua      Tooltip-Farben (Post-Hook auf SharedTooltip_SetBackdropStyle)
  Skins/Bags.lua          Taschen und Item-Slots (Post-Hook auf UpdateItems)
  Modules/
    DamageMeterSkin/      Blizzards DamageMeter im Borometer-Design (fertig, ungetestet im Spiel)
    Data/                 Sitzung nach dem Kampf als Klartext-Snapshot (`ns.Data`), Teil von M02
    Ring/                 Glutring-Auswertung (Cooldown-Swipes, Halo-Animation), Teil von M03/M04
    UIScale/              UI-Skalierung, pixelgenau, unter 0,65 über UIParent
    WindowMover/          Blizzard-Fenster ziehen und Position merken
    XPBar/                eigener Erfahrungsbalken (ns.Mover)
    Minimap/              eckige Minimap im Ember-Rahmen (Position bleibt beim Edit Mode)
    (geplant) History, Breakdown, Live, Optionen, siehe docs/vorhaben/BACKLOG.md
tools/                    check.sh, Smoke-Test, Referenzen, gen-media.py (Ring-Texturen)
```

## Datenquelle: `C_DamageMeter`
- `IsDamageMeterAvailable()`, `GetAvailableCombatSessions()` (`sessionID`, `name`, `durationSeconds`), `GetCombatSessionFromType(sessionType, meterType)` und `…FromID(sessionID, meterType)` liefern `combatSources` (Spieler/Gegner), `GetCombatSessionSourceFromType/FromID(…, sourceGUID, sourceCreatureID)` liefert `combatSpells` (Zauber, Summe, pro Sekunde, Overkill).
- `Enum.DamageMeterSessionType`: Overall, Current, Expired. `Enum.DamageMeterType`: DamageDone, Dps, HealingDone, Hps, Absorbs, Interrupts, Dispels, DamageTaken, AvoidableDamageTaken, Deaths, EnemyDamageTaken.
- Events: `DAMAGE_METER_COMBAT_SESSION_UPDATED(type, sessionID)`, `DAMAGE_METER_CURRENT_SESSION_UPDATED`, `DAMAGE_METER_RESET`.
- **Secret-Regel:** Die Sitzung ist `SecretWhenInCombat`. Im Kampf sind Summen, DPS und Namen geheim (`name` und `sourceGUID` bedingt), nie geheim sind `classFilename`, `specIconID`, `isLocalPlayer`, `classification`, `deathRecapID`. Nach dem Kampf ist alles Klartext.

## Zwei Betriebsarten
1. **Im Kampf (Live):** nur Engine-Widgets. Balken über `StatusBar:SetMinMaxValues(0, session.maxAmount)` und `SetValue(source.totalAmount)`, Text über `SetFormattedText`/Kurzzahl-Formatter, Klassenfarbe aus `classFilename`. Reihenfolge ist die der API (nicht in Lua sortieren, Vergleiche gehen nicht).
2. **Nach dem Kampf (Auswertung):** auf `PLAYER_REGEN_ENABLED` (mit kurzer Verzögerung) die Sitzung lesen, Werte mit `issecretvalue` prüfen, **in eigene Tabellen kopieren** und erst dann rechnen: Anteile, Ring, Rangliste, Fähigkeiten. Optional als Verlauf in `BorometerDB` ablegen.

## Modul-Vertrag
```lua
local M = ns:NewModule("Name")
ns.Config:Register("name", { ...defaults... })   -- beim Laden der Datei
function M:OnEnable() end
function M:OnDisable() end                        -- oder: "wirkt nach /reload" dokumentieren
```
Module sprechen nur über `ns.*` Core-Dienste miteinander, nie über Globals.

## Spielversionen
Eine TOC für Retail (120105) und WoW Forever (16001). Forever ist kein eigener Classic-Client, sondern der 12.x-Client mit Spieltyp `camelot`: Blizzard lädt Mainline-Code plus `Camelot/`-Overrides. Frame-Namen der Skins sind gegen den Forever-Stand (`Gethe/wow-ui-source`, Branch `forever`, 1.60.1) geprüft, jeder Zugriff ist abgesichert, damit dieselben Dateien auf Retail laufen.

## Design
Maßgeblich ist `DESIGN.md` im Repo `B0R0AK/Borometer-Rework` (Stand 28.11.2026), Thema Dunkel. Übertragen auf WoW:
- Farben, Verläufe und Schriftgrößen stehen als Tokens in `Media/Theme.lua`, nie als Zahl an einer Regel.
- Flächen sind `Theme:Plate`-Platten aus Texturen am Besitzer (kein Mixin in Blizzard-Frames). Rundung über `SetTextureSliceMargins`, Verlauf über `SetGradient`.
- Abweichungen, weil WoW es nicht kann oder es nicht passt: Kontur nur auf Anton (WoWs `OUTLINE` ist für Fließtext zu dick), Anton ohne tabellarische Ziffern (die Schrift hat keine), Fenster behalten Blizzards Inhaltslayout (Karte mit Kopfzeile statt Begleit-App-Rahmen), kein Pergament-, TnL- oder Rauchglas-Thema, kein Schlagschatten (`--cast`): im Spiel getestet am 30.11.2026, über der hellen Spielwelt wirkt er als dunkler Hof um jedes Fenster; Hover der Knöpfe stärker als im Design (dazu `--tint-hover` und helle Schrift), weil „eine Stufe heller“ im Spiel nicht zu sehen war.
- Bewusste Abweichung (02.12.2026): Das Design „Blizzard“ der BoroUI-Einheitenfenster (`Modules/OwnFrames/Styles.lua`) zeigt Blizzards Rahmen-Atlasse, Balken-Atlasse und -Masken, Blizzards Schriften (`GameFontNormalSmall`, `TextStatusBarText`, `GameNormalNumberFont`) und deren Farben (Namen in `NORMAL_FONT_COLOR`, Gold auch auf Namen und Stufe). Theme- und Glut-Regel gelten dort nicht, weil der Wunsch ausdrücklich „aussehen wie das von Blizzard“ ist. Breite und Balkenhöhen der Einstellungen wirken in diesem Design nicht (Blizzards feste Geometrie je Fensterart, Offsets aus Blizzards XML-Ankern), die Skalierung schon. Das Design „Rund“ bleibt im Theme (Ring `ctlEdgeHi`/`pitch`, Form `Theme.shape[5]`).

### Design-Revision (02.12.2026): Braunton und Menü
- **Flächen eine Stufe heller:** Die Werte aus DESIGN.md (Pech `060402` bis Grat `2e2110`, Verläufe `lift-1` bis `surf-on`) sind für ein App-Fenster auf dunklem Desktop gemessen; über der hellen Spielwelt wirkten sie schwarz statt braun. `Media/Theme.lua` hebt Flächen und Verläufe um etwa eine Stufe an (gleicher Farbton, gleiche Reihenfolge der Stufen), die Lichtkante ist kräftiger (`litEdge` 0,26 statt 0,16). Bewusste Abweichung von den gemessenen Werten; Tinte, Gold und die kühlen Ringe bleiben.
- **Einstellungsfenster wie die Begleit-App** (statt Seitenleiste mit Textliste): Grund in Pech mit Titelleiste (Wortmarke, Suche, Neu laden, Edit Mode, Schließen) und Statusleiste, links eine Symbolleiste mit einem Symbol je Gruppe (42 × 42, Name als Blase, gewählt mit goldener Kante 3 × 16), der Inhalt als eine abgerundete Fläche mit Luft zum Rand. Die Seiten einer Gruppe sind Umschalter auf einer Mulde im Kopf der Fläche. Vier Gruppen: Grundlagen, Unitframes (bis 02.12.2026 „Kampf“), Karte und Welt, Fenster und Blizzard. Die Symbole zeichnet `tools/gen-icons.py` (`Media/nav-*.tga`). Karten liegen eine Stufe heller (`lift-2`) auf der Fläche (`lift-1`).

### Seite „Boro Frames“ (02.12.2026)
- Die Seite der Einheitenfenster (Schlüssel bleibt `ownframes`) baut `Modules/Options/OwnFramesPage.lua`, ihre wiederverwendeten Karten (Größe und Texte, Färbung durch einen Buff, Auren an der Gruppe, Färbung durch Debuffs, Allgemein) `OwnFramesBlocks.lua`; Zauberleisten (`CastOptions.lua`: `CL.BuildBarCard` je Fenster, `CL.BuildSharedOptions`), Raid (`RaidOptions.lua`, gibt die gewählte Stufe zurück) und Boss-Auren hängen sich wie bisher an. `Settings.Sheet` ist das Kartenraster der Seiten, jetzt mit Bereichen: `s.area(key, label)` beginnt einen Bereich, nur der gewählte wird gezeigt (`f.SetArea`, `f.area`), Karten merken ihr Aufklappen je Bereich (`<bereich>/<titel>`), `s.bare()` ist eine Zeile ohne Karte (Designer-Knopf eines Bereichs), `opts.top` lässt Platz für einen Kopf. Die Suche nennt den Bereich neben der Seite und `RevealObj` öffnet ihn; `Settings:Open(key, area)` öffnet eine Seite auf einem Bereich (QuickSettings über `OwnFramesPage.AreaOf(id)`).
- Bereiche nach Fenster, nicht nach Thema: alles zu einem Fenster in einem Bereich, wirklich Gemeinsames unter „Allgemein“ („gilt für alle Fenster“), was alle Zauberleisten teilen unter „Zauberleisten“. Der Designer-Knopf eines Bereichs öffnet `Designer.Open(key)`; Gruppe und Boss (keine eigenen Frames) wählt danach `Designer.SelectFrame`.
- Widgets: `UI.Button` behält seinen Ring (`keepRing`, Karten sind wie Knöpfe lift-2), `UI.Choice` hat `FitTo(maxW)` und wird als Dropdown gezeichnet, wenn es nicht passt (Sheet-Zeilen und `UI.Foldify` rufen das), `UI.SectionCard:SetVisible`. Neu in `Options/Tiles.lua`: `UI.ActionTile`, `UI.ChoiceTiles`, `UI.Chips`.
- Die übrigen Reiter der Gruppe (Buffs und Debuffs: `Options/AurasPage.lua`, Aktionsleisten: `Options/ActionBarsPage.lua`, Damage Meter: `DamageMeterSkin/Options.lua`, seit 02.12.2026 ein Sheet statt eingebettetem Dialog) bauen ihren Kopf mit `Options/PageHead.lua` (`ns.PageHead.Sheet`: Hauptschalter mit Hinweis, Kacheln, Bereichs-Umschalter; `Finish` zeigt den gemerkten Bereich). Jede Seite merkt ihren Bereich für die Sitzung (`P.area`) und nennt in ihrem `PAGES`-Eintrag `areaOf(id)`; `Settings.AreaOf(key, id)` liefert damit QuickSettings den Bereich eines Movers (Aktionsleisten wählen dabei auch die Leiste). `UI.ActionTile` kann mit `opts.macro` ein sicherer Makro-Knopf sein (Kachel „Edit Mode öffnen“ mit Blizzards `/editmode`). Schrift und Kontur: Buff-Fenster über `DesignKit.FontPicker/OutlinePicker` („Wie alle“ als `"all"` gespeichert, weil `KindConfig` fehlende Werte auffüllt), Meter über `Look:TextFontChoices`/`Look:OutlineChoices`; PlayerAuras und die Meterzeilen setzen die Kontur mit `Theme:ApplyOutline`.
- Gruppe „Karte und Welt“ (02.12.2026) nach demselben Muster: Minimap (`Minimap/Options.lua`, Bereiche Form und Größe, Kopfleiste, Knöpfe, Zoom und Sichtbarkeit) und Erfahrungsbalken (`XPBar/Options.lua`, Bereiche Balken, Text, Modi) sind Sheets statt eingebetteter Dialoge; Weltkarte (`Options/WorldMapPage.lua`), Quest-Tracker (`Options/QuestTrackerPage.lua`, Bereiche Aussehen, Quests, Verhalten, Blizzards Tracker) und Chat (`Options/ChatPage.lua`) stehen in eigenen Dateien statt in `Settings.lua`. Kleine Seiten (Weltkarte, Chat) haben Kopf und Karten, aber keine Bereiche (`PageHead.Sheet` ohne `areas`). Hauptschalter: Modul (Minimap, MapExtras, XPBar), `questtracker.enabled`, beim Chat der Skin `skins.enabled.Chat`. Movers `Minimap`, `QuestTracker`, `XPBar` öffnen über `areaOf` den ersten Bereich. Der Erfahrungsbalken setzt die Kontur mit `Theme:ApplyOutline` (`xpbar.textEdge` ist ein Schlüssel von `Look.OUTLINE_LIST`).

### Design-Revision (01.12.2026)
Kritik nach DESIGN.md: Das Spiel-UI wirkte wie eine Vorlage (Rahmen um jedes Feld, zentrierte Titel mit dicker Kontur, Gold auf der Bedienung, Linien unter jeder Zeile). Umgesetzt, systemisch:
- **Leise Ringe:** Kleine Platten (Radius unter 9: Felder, Knöpfe, Plätze, Mulden) zeichnen in Ruhe keinen Ring. `Plate:SetRing` zeigt ihn nur bei einer Farbe mit Bedeutung (Qualität, Debuff-Typ, Fokus-Gold, Hover-Kante `ctlEdgeHi`). Fenster, Karten und Schwebendes behalten ihre Kante; `keepRing` behält jeden Ring.
- **Titelleiste:** eine Pech-Stufe oben im Fenster (Platte in voller Fenstergröße, auf die Höhe der Leiste beschnitten), der Titel links (14 px) ohne Kontur.
- **Köpfe:** Rollen `section` und `headline` ohne Kontur; Feldköpfe links.
- **Zahlen:** Werte in heller Tinte (`inkHi`), Gold nur auf der einen Zahl, der Auswahl und dem heißen Knopf.
- **Listen:** keine Linie unter jeder Zeile; die Zeilen trennt der Hover-Schimmer.

### Aussehen und Einstellungsfenster (30.11.2026)
- `Media/Look.lua` liest den Abschnitt `look` und ändert beim Login, vor dem Start der Module, die Tokens in `ns.Theme` an Ort und Stelle (Schriftpfade und -größen der Rollen, Akzentrampe aus Gold, `Theme.look` für Deckkraft, Ecken, Rahmenlinien). `Theme:Plate` liest `Theme.look`. Änderungen brauchen ein Neuladen.
- `Modules/Options/Settings.lua` ist das eine Einstellungsfenster. Die Dialoge der Module bleiben eigene Bausteine (`UI.Dialog`) und werden als Seiten eingebettet (`UI.Embed`, `Options:Frame()`); ihr `Toggle` öffnet die Seite.
- Aufbau seit 01.12.2026 (Neuordnung; seit 02.12.2026 vier Gruppen, siehe Design-Revision 02.12.2026): drei Gruppen. **Grundlagen** (Allgemein: Sprache, Skalierung, Größe der BoroUI-Fenster; Aussehen; Profile; Module; Werkzeuge: Rahmen verschieben, Blizzard-Fenster ziehen, Zauber-IDs, Befehle), **Anzeigen** (Einheitenfenster, Buffs und Debuffs, Aktionsleisten, Minimap, Weltkarte, Quest-Tracker, Chat, Erfahrungsbalken, Damage Meter), **Fenster und Blizzard** (Fenster-Aussehen, Skins, Blizzard-Rahmen, Blizzard-Einheitenfenster, Blizzard ausblenden). Seitenschlüssel bleiben stabil (`general`, `minimap`, `meter` …), neu sind `tools`, `worldmap`, `chat`, `blizzard`; `Core/Mover.lua` führt die Gruppen-Lasche auf `blizzard`.
- Gestaltung: Seitenleiste, Seitenkopf und Inhalt sind Pech-Stufen über der Fensterplatte (Clip-Rahmen mit einer Platte in Fenstergröße, wie die Titelleiste in `Skins/Window.lua`). Jeder Abschnitt ist eine Karte (`UI.SectionCard`: lift-1, Haarlinie, Kopfband mit Lichtkante, Pixellinie darunter); `UI.Foldify` macht aus den Abschnitten der eingebetteten Dialoge dieselben Karten, die Skins-Seite ebenso.

### Sprachen (30.11.2026)
- Quelltext der Texte ist deutsch. `Core/Locale.lua` stellt `ns.L` bereit (Tabelle und Funktion); `Locale/enUS.lua` übersetzt, Schlüssel ist der deutsche Text. Fehlt eine Übersetzung, erscheint der deutsche Text.
- Die Widgets (`Options/Widgets.lua`) und `ns.Debug.Print` übersetzen selbst; formatierte Texte übersetzen ihr Muster vor `format` (`L("Stufe %d"):format(n)`).
- Sprache: `general.language` = auto | de | en, auto nach `GetLocale()`. Gilt nach dem Neuladen.

### Raidfenster (02.12.2026)
- `Modules/OwnFrames/Raid.lua`: ein `SecureGroupHeaderTemplate` je Raidgruppe (1–8, `groupFilter`), Kinder aus `SecureUnitButtonTemplate`. Blizzards sicherer Code erzeugt, zeigt und ordnet die Kinder und setzt ihr Attribut `unit`, auch im Kampf. Alle 40 Kinder entstehen beim Anmelden außerhalb des Kampfes. `OwnFrames.Adopt` bestückt ein Kind mit denselben Bausteinen wie die Gruppenfenster (`decorate`, `layout`, `watchUnit`, `onEvent` sind dafür aus `build` herausgelöst); Größe, Ort und Sichtbarkeit gehören dem Header.
- Stufen („Raidprofile“): `ownframes.raid.tiers = { { id, max } … }` (Standard 20/30/40, bis zu sieben), je Stufe eine eigene Einstellung `ownframes.frames[<id>]` (Größe, Design, Texte, Elemente, Anordnung `orient/perLine/gap/groupGap/sort`). Die Raid-Kinder lesen über `FrameConfig` immer die Stufe in Gebrauch. Gewählt nach `GetNumGroupMembers()` bei `GROUP_ROSTER_UPDATE`; Umschalten, Attribute, Größen und Orte nur außerhalb des Kampfes (`ns.Combat:Defer`).
- `RaidLayout.lua`: Block-Geometrie, Header-Attribute, Plätze im Verschiebemodus (`Unit_<Stufe>` oder gemeinsam `Unit_raid`), Vorschau. `RaidOptions.lua`: Karten „Raid“ und „Raid-Stufen“.
- Datenmodell nur additiv (neue Schlüssel `ownframes.raid`, `ownframes.frames.raid*`), keine Migration.

### Auren-Raster, Boss-Auren, freie Klassenressource (02.12.2026)
- Boss-Auren sind kein eigener Container: `Modules/OwnFrames/BossAuras.lua` legt einmal je Profil das Debuff-Element des Designers für `ownframes.frames.boss` an (`elements.debuffs` mit `side = "left"`, Merker `bossAuras`). `OF.AuraPlace` setzt ein Element mit `side` neben das Fenster (vertikal mittig); eigene `x`, `y` aus dem Designer gehen vor. Die Karte „Auren an den Bossen“ bearbeitet denselben Eintrag.
- Raster: Designer-Elemente kennen `growY` (`down` | `up`), die Reihen ergeben sich aus `max` und `perRow`. `groupdebuffs`/`groupbuffs` haben `rows` und `grow`; `max` zählt die Symbole einer Reihe. Seite `above` hängt die Reihe über das Gruppenfenster, `PlaceInGroup` lässt dafür Platz (`GroupAuras.RoomAbove`).
- Klassenressource „frei“ (`ownframes.classPowerPos = "free"`): der Halter hängt in einem eigenen Anker `Unit_classpower` (Verschiebemodus, Seite `ownframes` über das Präfix `Unit_`, auch in Profilkopien); sonst am Spielerfenster wie bisher.


### Ein Auren-System für die Einheitenfenster (02.12.2026)
Ersetzt den Absatz „Raster“ oben, soweit er `groupdebuffs`/`groupbuffs` nennt.
- **Eine Quelle:** Debuffs und Buffs jedes BoroUI-Einheitenfensters sind die Einträge `ownframes.frames[<Einstellung>].elements.debuffs` / `.buffs`. Designer, Einstellungskarten und Container lesen nur sie. Felder: `show`, `size`, `spacing`, `perRow` (je Reihe), `max` (gesamt; Reihen = `max / perRow`), `filter` (Debuffs `all | dispellable | mine | own`, Buffs `all | own | timed`), `maxDur`, `grow` (`right | left`), `growY` (`up`, sonst unten), `side` (`left | right | above | inside`), `align = "edge"` (neben dem Fenster an Ober- bzw. Unterkante statt mittig), `x`/`y` (freier Platz aus dem Designer, geht vor `side`), `time`, `only`, `without`.
- **Dateien:** `AuraModel.lua` (reine Funktionen: Vorgaben, `OF.AuraPlace` für alle Seiten samt „Buffs hinter bzw. über den Debuffs“, `OF.SetAuraSide`, `OF.AuraEntry`, `OF.AuraFresh`, `OF.AuraRoomAbove` für `PlaceInGroup`), `AuraElements.lua` (Blizzards `AuraContainer` je Fenster und Art, Aussehen der Symbole), `AuraOptions.lua` (Karten „Auren an der Gruppe“, „Auren an den Raidkacheln“ je Stufe, „Auren an den Bossen“; `OF.AuraChanged` meldet Änderungen zwischen Seite und Designer), `GroupAuras.lua` (nur noch Übernahme und Vorgaben), `BossAuras.lua` (Vorgabe der Bosse).
- **Übernahme:** `groupdebuffs`/`groupbuffs` bleiben registriert und unverändert gespeichert, werden aber nur noch einmal gelesen. `GroupAuras.FromOld(kind, alt, raid)` macht daraus einen Eintrag (`enabled → show`, `max → perRow`, `max × rows → max`, `timer → time`, `mode`/`onlyDispel → filter`, `onlyMine → own`, sonst `timed`, `maxDur`, `side`, `grow → growY`; Raid-Kacheln: innen, eine Reihe, höchstens drei). Config-Migration 3 (`Core/Config.lua`, `DB_VERSION = 3`) ruft das für jede gespeicherte Gruppen- und Raid-Stufen-Einstellung aller Profile; `FrameConfig` holt es für später entstehende Einstellungen nach (neue Stufe, importiertes Profil). Merker `groupAuras` je Einstellung: ein entferntes Element bleibt entfernt, ein schon vorhandenes Designer-Element bleibt. Die Basisprofile (`Welcome.lua`, Feld `auras`) schreiben die Elemente über dieselbe Umrechnung.
- **Container nur bei Bedarf:** gebaut und gebunden nur, wenn das Element an ist und das Fenster in Gebrauch (`OF.AuraInUse`: Raid-Kachel hat eine Einheit; Gruppenfenster nicht durch „Raidfenster auch in der Gruppe“ ersetzt). Sonst „gelöst“: Halter versteckt, `AuraContainer:SetEnabled(false)` (meldet die Unit-Ereignisse ab; `SetUnit(nil)` gibt es nicht). Gruppen- und Bossfenster gelten ohne Einheit als in Gebrauch, weil die Einheit im Kampf erscheint und dann nichts gebunden werden darf. Bauen, Binden, Lösen nur außerhalb des Kampfes (`OF.UpdateAuraElements`, `Raid.lua` holt es nach dem Kampf nach). Dasselbe gilt für die Debuff-Färbung (`DispelGlow.lua`); Zeitleisten und Buff-Färbung entstanden schon bisher nur mit Eintrag. `OF.AuraContainerCount()` zählt gebaute und gebundene.
- **Zwei Wege zu Gruppen-Kacheln bleiben** (`partyStyle = "tiles"` und `raid.inParty`), siehe Bericht im Changelog: verschiedene Technik (fünf feste Fenster mit Zustandstreiber gegen `SecureGroupHeader`), verschiedene Einstellungen (`frames.party` gegen Raid-Stufe), verschiedene Plätze im Verschiebemodus. Beide lesen jetzt dieselbe Art Auren-Einträge.

### Basisprofile nach Vorlagenbildern (02.12.2026)
- `Modules/Welcome/Welcome.lua`: Plätze je Rolle in `W.ROLE_PLACES` (Schaden und Tank teilen `W.PLACES`, Heiler `W.HEALER_PLACES`), `W.Places(role, w, h)` rechnet sie beim Wählen aus der Größe von UIParent (`fy` = Anteil der Höhe). Raid-Stufen (`raid.tiers`, `frames.raid20/30/40`) und ihre Plätze `Unit_raid20/30/40`, `Unit_raid` gehören zum Preset.
- Neue Einstellungen der Einheitenfenster: `ownframes.nameColor` (`text` | `class`, nur Spieler, Klasse erst nach `ns.IsPlain`), feste Farbe `dark` (`C.ridge`), `frames[<key>].text` als eigener Lebenstext je Fenster vor `ownframes.text`.

### Designer-Baukasten, Schrift und Kontur je Text, Kopieren zwischen Fenstern (02.12.2026)
- **Konturen:** `Media/Look.lua`, `Look.OUTLINE_LIST` ist die eine Liste (Schlüssel, Name, Font-Flags, Schatten 0/1/2) für „Aussehen → Kontur der Schrift“ und jeden Text der Designer: `none`, `shadow`, `shadowthick`, `outline`, `thick`, `outlineshadow`, `thickshadow`, `slug`, `slugthick`, `slugshadow`, `mono`, `monooutline`. Flags nach dem Wiki (TBFFlags: `OUTLINE`, `THICKOUTLINE`, `MONOCHROME`, `SLUG`); „Schatten“ ist `SetShadowOffset`/`SetShadowColor` (`Theme:ApplyShadow`, 1 px bzw. 2 px voll schwarz), kein Flag. `Theme:ApplyOutline(fs, file, size, key, baseFlags, baseShadow)` setzt Schrift, Flags (Rückfall ohne `SLUG` über `Look:SetFlags`) und Schatten; `key = nil` („Wie alle“) nimmt die globale Einstellung über die eigenen Flags und den eigenen Schatten des Textes. Welche Texte je Text geändert wurden, merkt eine schwache Tabelle, damit „Wie alle“ den Schatten zurücksetzt, ohne Felder in fremde Schriften zu schreiben. Global setzt `Look:Apply` `Theme.outline` (Flags) und `Theme.outlineShadow` (Schatten, von `SetRole` und `FontObject` gelesen). Migration im Abschnitt `look` (Merker `outlineV = 2`): `none → shadow`, `outline → outlineshadow`, `thick → thickshadow`.
- **Je Text:** Designer-Einträge tragen `font` (Schlüssel aus `Look:TextFontChoices`, auch `body`/`display`) und `outline`; nil heißt „Wie alle“. Einheitenfenster: `OF.StyleText` (Texts.lua) nach `LayoutStyle`, ohne Eintrag bleibt die Schrift des Layouts, im Design „Blizzard“ also Blizzards Schriftobjekt. Zauberleisten: `name`/`time` im Layout (`CastLayout.lua`). Meter: `meter.row|spellRow.name|value.font/outline`, angewandt in `Entries.lua` nur mit `SetFont` und Schatten auf Blizzards FontStrings (`DMS.LayoutOf`).
- **Kopieren und Größe:** `Modules/OwnFrames/FrameCopy.lua` ist die Quelle der Größenfelder (`OF.SizeFields`, `OF.SizeStepper`; Raid-Stufen mit eigenen Namen und Grenzen), der Designs (`OF.DESIGNS`, `OF.TIER_DESIGNS`, `OF.DesignOf/SetDesign`: Raid-Stufe eigenes `style`, sonst `ownframes.style` für alle) und von `OF.CopyFrame(from, to, "elements"|"all")`. „elements“ kopiert `elements` und die Textschalter (`OF.TEXT_FIELDS`), „all“ dazu `scale`, `width`, `health`, `power`, zwischen Raid-Stufen `Raid.CopyTier`. Die Seite Unitframes (`OwnFramesBlocks.FrameBlock`, `RaidOptions`) und der Designer bauen ihre Felder daraus. Der Rückgängig-Zustand des Designers trägt bei Nicht-Raid-Fenstern `OF.FrameFields` (Größe, Textschalter, gemeinsames Design) neben den Elementen.
- **Baukasten:** `Modules/Options/DesignKit.lua` (`ns.DesignKit`): `History` (Undo/Redo mit Zusammenfassen gleicher Schritte und Grenze 40), `Batch` (ein Apply je Bild), `Grid`/`GridPx`, `SnapOffset`/`SnapNear`, `AlignPoint`, `Keys` (Pfeile, Strg+Z/Y, Entf, Tab), `ListRow`, `GridChecks`, `PosBar`, `Confirm` (zwei Klicks), `FontPicker`/`OutlinePicker`. Unitframes-Designer, Zauberleisten-Designer (mit `CastInspector.lua`) und Meter-Zeilen-Designer nutzen ihn; Modell, Vorschau, Drop-Logik und Inspektor bleiben je Designer (zu verschieden: Einheitenfenster mit absoluten Plätzen und Elementarten, Zauberleiste und Meterzeile mit Ankerpunkten).
