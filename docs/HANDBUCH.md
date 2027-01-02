# BoroUI Handbuch

Stand: 02.01.2027

> **So bleibt dieses Handbuch aktuell**
> Jede Änderung, die der Spieler sieht (neue Funktion, neue Einstellung, geändertes Verhalten, neuer Menüweg), wird im selben Commit hier nachgetragen. Commit heißt: ein gespeicherter Stand im Projekt. Dabei auch das Datum bei „Stand“ anpassen.
> Ändert sich ein Bild, ändere `tools/gen-handbuch.py` und führe `python3 tools/gen-handbuch.py` aus.

Alle Bilder sind **Skizzen**, keine Bilder aus dem Spiel. Sie zeigen die Formen, nicht jeden Pixel. Alle Namen sind erfunden.

## Inhalt

1. [Was ist BoroUI?](#was-ist-boroui)
2. [Installieren](#installieren)
3. [Befehle](#befehle)
4. [Erste Schritte](#erste-schritte)
5. [Das Einstellungsfenster](#das-einstellungsfenster)
6. [Die Teile](#die-teile)
7. [Das Design](#das-design)
8. [Wenn etwas nicht stimmt](#wenn-etwas-nicht-stimmt)
9. [Wörterbuch](#wörterbuch)
10. [Stand und offene Punkte](#stand-und-offene-punkte)

## Was ist BoroUI?

BoroUI ist ein Addon (ein Zusatzprogramm für das Spiel). Es gibt deiner Oberfläche ein gemeinsames Aussehen und ein paar neue Funktionen. Es läuft in **WoW Forever** und in **WoW Retail** (Midnight, Patch 12.1.5). Bis 01.12.2026 hieß es Borometer, darum heißen manche Dateien und der gespeicherte Speicher noch so.

![Der ganze Bildschirm mit beschrifteten Teilen](handbuch/bilder/ueberblick.png)
*Die Teile von BoroUI auf einen Blick. Die Plätze sind nur ein Beispiel.*

## Installieren

1. Kopiere **beide** Ordner, `BoroUI` und `BoroUI_Options`, in den Ordner `Interface/AddOns` deines Spiels.
2. `BoroUI` ist das Addon selbst. `BoroUI_Options` enthält Einstellungen, Designer und Willkommensfenster. Es lädt erst, wenn du eins davon öffnest.
3. Bringt ein Update neue Bilddateien mit, reicht `/reload` nicht. Beende das Spiel ganz und starte es neu.

Der Ordner `BoroMedia` im Projekt ist ein eigenes, freiwilliges Addon mit Balkenbildern für andere Addons. Du brauchst es für BoroUI nicht.

## Befehle

Du tippst sie in den Chat.

| Befehl | Wirkung |
|---|---|
| `/boro` | Einstellungen öffnen oder schließen (auch `/boroui`, früher `/bm`, `/borometer`) |
| `/boro help` | Liste aller Befehle |
| `/rl` | Oberfläche neu laden, wie `/reload` |
| `/boro welcome` | Willkommensfenster mit den Basisprofilen |
| `/boro unlock` | Bearbeitungsmodus: Teile verschieben |
| `/boro pick` | Ein Teil auf dem Bildschirm anklicken und seine Einstellungen öffnen |
| `/boro <Seite> [Bereich]` | Eine Seite direkt öffnen, z. B. `/boro chat input` |
| `/boro scale <0.3-1\|auto\|off>` | Größe der ganzen Oberfläche. `auto` = pixelgenau, `off` = Blizzards Regler |
| `/boro fight` | Karte des letzten Kampfs zeigen oder schließen (auch `/boro kampf`) |
| `/boro history` | Verlauf der gespeicherten Kämpfe (auch `/boro verlauf`) |
| `/boro status` | Bericht für eine Fehlermeldung, ohne Namen |
| `/boro resetpos` | Alle Plätze zurücksetzen (zweimal eingeben) |
| `/boro reset` | Profil zurücksetzen, lädt neu (zweimal eingeben) |

Es gibt weitere Befehle zur Fehlersuche (`/boro tray`, `/boro auras`, `/boro perf` und andere). `/boro help` nennt sie.

## Erste Schritte

Beim ersten Einloggen mit einem Charakter erscheint nach kurzer Zeit das **Willkommensfenster** (außer du bist im Kampf). Dort wählst du eines von neun **Basisprofilen**: Tank, Schaden oder Heiler, jeweils in drei Designs. Deine Rolle ist schon markiert, ein Bild zeigt, was wo steht. Ein Profil ist ein gespeicherter Satz aller Einstellungen und Plätze. Du kannst auch „Aktuelles Profil behalten“ oder „Später“ wählen. Nach der Wahl lädt die Oberfläche neu.

Dieselben neun Kacheln findest du später unter **Profile**, siehe [Profile](#profile-und-basisprofile).

## Das Einstellungsfenster

Öffne es mit `/boro`, mit dem Knopf an der Minimap (Linksklick) oder über das Addon-Fach an der Minimap.

![Seitenleiste und Übersicht der Einstellungen](handbuch/bilder/menue.png)
*Links die Seiten in drei Gruppen, rechts die Übersicht mit Kacheln.*

- **Übersicht** (Overview): jedes Teil als Kachel mit kleinem Bild, Stand und Schalter. Sie zeigt auch, was auf ein Neuladen wartet.
- **Reiter:** Was zusammengehört, teilt sich einen Eintrag in der Seitenleiste. Unter dem Seitentitel stehen dann Reiter, zum Beispiel bei **Einheitenfenster**: „Spieler, Ziel, Fokus“, „Zauberleisten“ und „Blizzard-Einheitenfenster“. Der goldene Strich zeigt den offenen Reiter, ein blasser Reiter gehört zu einem Teil, der aus ist, und ein grauer Punkt heißt, dass du dort etwas geändert hast. Der Eintrag öffnet den Reiter, auf dem du zuletzt warst. In diesem Handbuch steht so ein Weg als „Einheitenfenster → Zauberleisten“.
- **Suchen:** Das Feld „Einstellung suchen“ (Search settings) findet Einstellungen nach Namen, auch nach verwandten Wörtern („Unit frames“ findet Einheitenfenster).
- **Oben im Fenster** kannst du zwischen „Einfach“ (die wichtigen Einstellungen), „Alles“ und „Geändert“ (nur was du anders hast) wechseln.
- **„Geändert“ heißt: anders, als dein Profil begonnen hat.** Das gilt für jede Zeile, jede Zahl in der Seitenleiste und die Teile im Bild; Rechtsklick auf eine Zeile und „Zurücksetzen …“ einer Seite führen genau dorthin zurück. Auf der Karte eines Teils steht neben jedem veränderten Wert ein goldener Strich; ein Klick darauf stellt die Vorgabe wieder her. Vorgabe ist, was dein Design und dein Basisprofil mitbringen: Ein Basisprofil zählt nirgends als geändert, ein später gewähltes anderes Design nur als eine Änderung (die Zeile „Design“), und „Element zurücksetzen“ führt genau dorthin zurück. Das Profil merkt sich, aus welchem Basisprofil es entstand: Umbenennen, Kopieren, Export und Import ändern daran nichts. Auch die Bildschirmgröße von damals merkt es sich: Ein neuer Monitor oder eine andere UI-Skalierung macht keinen Wert zu einem geänderten. Ebenso zählt nicht, was BoroUI bei einem Update selbst an einem Profil ergänzt hat. BoroUIs eigene Vorgaben statt der des Basisprofils bekommst du mit „Profil zurücksetzen“ auf der Seite Profile, mit „Zurücksetzen“ unten auf der Meter-Seite und mit „Standard“ bei den fertigen Größen. Ein anderes Basisprofil ersetzt den Merker, „Profil zurücksetzen“ nimmt ihn weg. Ein Teil, das du selbst hinzugefügt hast (freier Text, Balken, Buffs oder Debuffs), zählt als ein Wert: Der Strich an „Zeigen“ entfernt es wieder. Was du danach an ihm änderst, hat eigene Striche und geht einzeln auf den Anfang zurück. Die Seite zählt sie mit und nennt sie im Abschnitt „Teile im Bild“ (Parts in the picture), die Übersicht in ihrer Liste: Ein Klick auf den Namen öffnet die Seite und wählt das Teil. Der graue Punkt in der Seitenleiste steht für alle Reiter seines Eintrags zusammen.
- **Die kleinen Bilder im Seitenkopf sind anklickbar**, zum Beispiel bei Aktionsleisten, Buffs, Tooltips, Minimap, Infoleiste, Damage Meter („Fenster 2“ und „3“) und Aussehen: Maus darüber zeigt einen hellen Rahmen und den Abschnitt, ein Klick führt zu den Einstellungen dieses Teils, auch wenn sie nur unter „Alles“ stehen.
- **Bild und Karte:** Auf „Spieler, Ziel, Fokus“, „Gruppe und Raid“, „Zauberleisten“, „Namensplaketten“ und „Damage Meter“ steht das Teil, um das es geht, groß im Bild. Ein Klick auf ein Teil darin zeigt rechts nur dessen Werte, ein Klick daneben wieder die Werte des Ganzen, siehe [Einheitenfenster](#einheitenfenster-spieler-ziel-fokus-begleiter-boss). Das Einstellungsfenster wird dafür so breit wie nötig und danach wieder wie vorher.
- Manche Schalter wirken erst nach dem Neuladen. Das Fenster sagt dir das.
- Ist ein Teil aus oder übernimmt ein anderes Addon (z. B. ElvUI, Bartender4), sagt die Seite das und bietet den nächsten Schritt an.

In diesem Handbuch stehen die deutschen Menünamen. In Klammern steht der englische Name, wie ihn ein englisches Spiel zeigt. Die Sprache von BoroUI stellst du unter **Allgemein** (General) ein.

*Für Claude:* `BoroUI_Options/Modules/Options/` (`Settings.lua` hat die Liste `PAGES`, `FamilyTabs.lua` die Reiter, `OverviewPage.lua`, `FlatSheet.lua`, `SearchList.lua`). Lade-Weg: `ns.LoadOptions`/`ns.WithOptions` in `BoroUI/Core/OptionsLoader.lua`. Übersetzung: `BoroUI/Locale/enUS.lua`.

## Die Teile

### Einheitenfenster: Spieler, Ziel, Fokus, Begleiter, Boss

**Was es macht:** BoroUI zeigt eigene Fenster mit Leben, Kraft (Mana, Wut und so weiter), Name und Stufe. Es gibt sie für dich, dein Ziel, das Ziel deines Ziels, den Fokus, deinen Begleiter und Bosse. Blizzards Fenster sind dann aus. Linksklick wählt das Ziel, Rechtsklick öffnet das Menü.

**Wo du es einstellst:** Einheitenfenster (Unit frames) → Spieler, Ziel, Fokus (Player, target, focus). Oben wählst du das Fenster oder „Für alle“ (For all).

**So ist die Seite aufgebaut:**
- **In der Mitte** steht das gewählte Fenster im Bild, gezeichnet wie im Spiel. **Rechts** steht die Karte mit den Werten.
- **Kein Teil gewählt** („Ganzes Fenster“, Whole frame): Die Karte zeigt, was zum ganzen Fenster gehört, also zeigen, Design, Größe, Platz und Verhalten.
- **Ein Teil angeklickt** (Name, Lebenstext, Kraftbalken, Zauberleiste, Debuffs …): Die Karte zeigt nur die Werte dieses Teils. Ein Klick neben das Fenster im Bild führt zurück. Die Liste über der Karte wählt dasselbe, auch Teile, die gerade aus sind.
- **Ziehen** verschiebt ein Teil, das **Mausrad** ändert seine Größe, die **Pfeiltasten** schieben es um einen Pixel (mit Umschalt um zehn). „+ Teil“ oder ein Rechtsklick fügt etwas hinzu. Unter dem Bild stehen die genauen Zahlen und das Ausrichten, im Bild „Raster“ und „Einrasten“.
- **Die Knöpfe links im Bild** zeigen einen Zustand: wenig Leben, Aggro, tot, offline, zaubert. Gespeichert wird dabei nichts.
- **Alles, was im Spiel am Fenster hängt, steht im Bild:** an Ziel und Fokus auch Blizzards Aurenreihe („Auren zeigen“, „Symbolgröße“). Eine eigenständige Zauberleiste steht im Bild unter dem Fenster; ein Klick wählt sie, ziehen lässt sie sich nur im Bearbeitungsmodus.
- **Zurück und Vor** sind die zwei Zeichen oben im Einstellungsfenster, auch Strg+Z und Strg+Y. „Vorher zeigen“ im Bild zeigt den Stand beim Öffnen, solange du die Maustaste hältst.
- „Kopieren von …“ (Copy from) oben holt die Teile oder alles von einem anderen Fenster. „Teile im Bild“ (Parts in the picture) am Ende der Karte setzt alle Teile zurück.
- **„Für alle“** hat kein Bild zum Anklicken: Dort stehen Farben, Texturen, Färbung nach Debuffs und Bedrohung für alle Fenster, darüber eine kleine Vorschau mit Spieler und Ziel.
- Das Zeichen „»“ neben einem Wert gibt ihn an die anderen Fenster weiter.

**Die wichtigsten Einstellungen:**
- **Design:** eines von fünf (unten).
- Breite, Balkenhöhen und Größe je Fenster, dazu eine Größe für alle.
- Farbe des Lebens: nach Klasse, nach Gegner oder Freund, fest, oder nach verbleibendem Leben.
- Lebenstext: Prozent, Zahl, beides oder aus. Für alle Fenster unter „Für alle“, für ein einzelnes am Teil „Lebenstext“ im Bild.
- Auren (Buffs und Debuffs) am Fenster, Symbole (Rolle, Anführer, Kampf), Porträt, Bedrohung (wenn du angegriffen wirst, färbt sich der Rand).
- Färbung, wenn ein Debuff auf der Einheit liegt, den du entfernen kannst.
- **Balken gleiten zum neuen Wert** (am Anfang an): Leben und Kraft laufen weich statt zu springen. Ein neues Ziel steht sofort richtig.
- **Funke am Ende des Kraftbalkens** (nur bei dir, am Anfang an): ein helles Licht an der Füllkante, das mitwandert.
- **Combopunkte** (Forever, Abschnitt Kraft beim Spieler): Segmente oder Punkte am Porträtring des Ziels (Design „Rund“), „Reihe am Spieler“ oder „Reihe am Ziel“. Am Ziel steht die Reihe unter dem Zielfenster, in jedem Design; die Auren rücken darunter.

![Die fünf Designs der Einheitenfenster](handbuch/bilder/einheiten-designs.png)
*Flach (Flat), Mit Porträt (With portrait), Rund (Round), Plakat 1 (Poster 1), Plakat 2 (Poster 2).*

**Plakat 1** hat kräftige schräge Balken. Die große Zahl steht daneben, der Name im Balken. **Plakat 2** hat eine sehr große Zahl, darunter Name und Klasse und einen feinen schrägen Strich für das Leben. Ziel und Fokus sind gespiegelt.

**Gut zu wissen:**
- Im Kampf sind manche Werte „geheim“: Das Spiel zeigt sie an, BoroUI darf sie aber nicht lesen oder ausrechnen. Die Balken laufen trotzdem.
- Manche Änderungen wirken erst nach dem Kampf.
- Sind BoroUIs Fenster aus, stellst du Blizzards Fenster unter Einheitenfenster → Blizzard-Einheitenfenster (Blizzard unit frames) ein. Oben auf der Seite stehen Spieler, Ziel und Ziel des Ziels als Bild; ein Klick auf Fenster, Balken, Name oder Lebenstext führt zu den Einstellungen. Auch der Knopf „Blizzards Fenster einstellen“ führt dorthin.

<sub>**Für Claude:** `BoroUI/Modules/OwnFrames/` (`OwnFrames.lua`, Zeichner `Styles.lua` = Rund, `Slant.lua` und `SlantNumber.lua` = Plakat, `FrameCopy.lua` = `OF.DESIGNS`), Combopunkte `ClassPower.lua`, Funke `PowerSpark.lua`, Seite `BoroUI_Options/Modules/Options/UnitPage.lua`, Bild und Karte `BoroUI_Options/Modules/OwnFrames/Designer*.lua` (`DesignerPage.lua` setzt sie in die Seite). Config `ownframes`: `comboAt`, `smoothFill`, `powerSpark`, `style` (`flat`, `portrait`, `round`, `poster`), `posterForm` (`blade` = Plakat 1, `number` = Plakat 2), `frames[...]`, `allScale`, `auraShape`. Blizzards Fenster: Modul `UnitFrames`, Config `unitframes`.</sub>

### Gruppe und Raid

**Was es macht:** Fenster für deine Gruppe (du und bis zu vier andere) und für den Raid. Jede Raidgröße kann eigene Kacheln und einen eigenen Platz haben.

**Wo du es einstellst:** Gruppe und Raid (Group and raid). Oben wählst du „Gruppe“ oder „Raid“ und beim Raid die Raidgröße.

**Die wichtigsten Einstellungen:**
- Anordnung der Gruppe: Liste, Kacheln nebeneinander oder Kacheln untereinander.
- Raidstufen mit eigener Kachelbreite, -höhe und Gruppen je Reihe. Design je Stufe: Standard, Flach oder Plakat.
- Debuffs und Buffs auf den Fenstern, auch „nur entfernbare“ oder „nur meine“.
- „Im Spiel zeigen“ (Show in the game): Beispielfenster ohne Gruppe.
- **Im Bild:** Gruppe und Raidstufe stehen auf der Seite im Bild, wie bei den [Einheitenfenstern](#einheitenfenster-spieler-ziel-fokus-begleiter-boss). Texte, Symbole, Kraftbalken, Debuffs und Buffs klickst du dort an; die Karte rechts zeigt ihre Werte.
- „Neue Stufe“ und „Diese Stufe kopieren“ legen eine weitere Raidgröße an, höchstens sieben.
- **Gruppen-Lasche** (Group tab): ein eigener Knopf statt Blizzards Lasche am linken Rand, siehe [Gruppen-Knopf](#gruppen-knopf-raid-werkzeuge).

![Gruppe als Liste und Kacheln, Raid als Kacheln und im Design Plakat](handbuch/bilder/gruppe-raid.png)
*Liste, Kacheln und Raid. Im Plakat-Design wird die Zahl bei wenig Leben (bis 35 %) rot.*

**Gut zu wissen:**
- Die Gruppe folgt dem Design der Einheitenfenster. Plakat 2 gibt es nur für die Liste. Kacheln sehen aus wie in Plakat 1.
- Plätze und Größen ändert BoroUI nur außerhalb des Kampfes.

<sub>**Für Claude:** `OwnFrames/Raid.lua`, `RaidLayout.lua`, `SlantGroup.lua`, `GroupAuras.lua`; Seite `BoroUI_Options/Modules/Options/GroupPage.lua`, `OwnFrames/RaidOptions.lua`, Bild `OwnFrames/DesignerPage.lua`. Config `ownframes`: `party`, `partyStyle`, `partyDir`, `partyPerRow`, `raid.tiers`, `frames.party`, `frames.raid20` usw.</sub>

### Zauberleisten

**Was es macht:** Zeigt, welcher Zauber gerade gewirkt wird, für dich, Ziel, Fokus, Begleiter und Bosse. Eine Leiste hängt am Fenster oder steht frei an eigenem Platz.

**Wo du es einstellst:** Einheitenfenster (Unit frames) → Zauberleisten (Cast bars). Oben wählst du die Leiste oder „Für alle“ (For all).

**So ist die Seite aufgebaut** (seit 02.01.2027 ohne eigenes Designer-Fenster):
- **In der Mitte** steht die gewählte Leiste im Bild, **rechts** die Werte der ganzen Leiste: Größe, zeigen, Platz, Breite, Abstand zum Fenster, beim Spieler auch Ticks und Blizzards Leiste.
- **Ein Teil angeklickt** (Balken, Zaubersymbol, Zaubername, Restzeit, Funke, Schild, Latenz): Die Karte zeigt nur dessen Werte. Höhe und Balkentextur stehen am Balken. Ziehen, Mausrad, Pfeiltasten und die Liste über der Karte gehen wie bei den Einheitenfenstern.
- **Die Knöpfe links im Bild** zeigen: zaubert, kanalisiert, nicht unterbrechbar, unterbrochen, fertig. Gespeichert wird dabei nichts.
- **„Für alle“** hat die Farben und den Schalter „Alle Zauberleisten sehen aus wie die des Spielers“. Solange er an ist, ändert ein Klick im Bild das Aussehen aller Leisten. Schaltest du ihn aus, beginnt jede Leiste mit dem Aussehen der Spielerleiste; als geändert zählt an ihr erst, was du danach an ihr änderst.
- Auf der Seite der Einheitenfenster führt das Teil „Zauberleiste“ mit dem Knopf „Zauberleiste gestalten“ hierher. Ziehst du die Leiste dort im Bild über oder unter das Fenster, ändert das denselben Platz.

**Die wichtigsten Einstellungen:** Zauberleiste je Fenster an oder aus; Platz (unter, über, im Fenster, eigenständig), Breite, Höhe; Symbol, Name, Restzeit, Funke, Latenz (Verzögerung zum Server); Farben je Zustand; Striche bei kanalisierten Zaubern; Blizzards Zauberleiste ausblenden.

![Zauberleisten und Buffs](handbuch/bilder/zauberleiste-auren.png)
*Zauberleisten in normal und Plakat, rechts Buffs und Debuffs.*

**Gut zu wissen:** Ob ein Zauber unterbrechbar ist, weiß im Kampf nur das Spiel. BoroUI reicht das an die Leiste weiter und zeigt sie dann anders.

<sub>**Für Claude:** `OwnFrames/CastBar.lua`, `CastLayout.lua`; `BoroUI_Options/Modules/Options/CastPage.lua`, `CastPreview.lua` („Für alle“), `OwnFrames/CastOptions.lua` (Zeilen), `CastDesigner.lua` (Bild), `CastInspector.lua` (Karte), `CastStage.lua` (Beispiel). Config `ownframes.cast` (`layouts`, `place`, `shared`).</sub>

### Buffs und Debuffs

**Was es macht:** Eigene Fenster für deine Buffs (gute Effekte) und Debuffs (schlechte Effekte). Dazu ein Fenster „Hervorgehobene“ für kurze eigene Effekte, das du einschalten kannst.

**Wo du es einstellst:** Auren und Abklingzeiten (Auras and cooldowns) → Buffs und Debuffs (Buffs and debuffs).

**Die wichtigsten Einstellungen:** Symbolgröße, Reihen, Wachstumsrichtung; Restzeit und Stapelzahl; Sortieren nach Restzeit oder Name; nur eigene, dauerhafte ausblenden; Form gerade oder schräg (Slanted); Rand in der Farbe der Debuff-Art; Ablauf-Spirale und Pulsieren kurz vor Ablauf.

**Gut zu wissen:** Rechtsklick bricht einen Buff ab. Im Kampf sortiert das Spiel selbst, weil Aurenwerte dann geheim sind. Sind die eigenen Fenster aus, stellst du Größe und Reihen in Blizzards Edit Mode ein. Debuffs tragen einen Rand in der Farbe ihrer Art (Magie blau, Gift grün und so weiter). Auf schrägen Symbolen hat jeder Debuff einen schrägen Rand, ohne Art in Rot.

<sub>**Für Claude:** `BoroUI/Modules/Auras/` (`PlayerAuras.lua`, `SlantIcon.lua`, `DispelLook.lua`), `BoroUI/Skins/Auras.lua` (Blizzards Symbole). Seite `AurasPage.lua`. Config `playerauras` (`buffs`, `debuffs`, `shape`, `highlightOn`), `auralook`, `dispellook`.</sub>

### Abklingzeiten und Swingtimer

**Was es macht:** Gestaltet Blizzards „Cooldown Manager“ (Anzeige, wann eine Fähigkeit wieder bereit ist) und in Forever den Swingtimer (Balken bis zum nächsten Schlag).

**Wo du es einstellst:** Auren und Abklingzeiten (Auras and cooldowns) → Abklingzeiten (Cooldowns) und → Swingtimer (Swing timer). Swingtimer gibt es nur in Forever.

**Die wichtigsten Einstellungen:** Form der Symbole (eckig, rund), Zahlengröße, Schrift, Balkenbild und Farben, Beschriftung.

**Das Bild:** Oben auf der Seite „Abklingzeiten“ stehen die vier Anzeigen mit erfundenen Zaubern. Anzeige, Symbol, Zahlen, Balken und Balkenschrift lassen sich anklicken und führen zu ihren Einstellungen. Die Seite „Swingtimer“ zeigt ebenso den gewählten Balken, unter „Für alle“ alle drei.

**Gut zu wissen:** Welche Zauber erscheinen, wo die Anzeigen stehen und wie groß sie sind, bestimmt Blizzard. BoroUI ändert nur das Aussehen. Ausschalten wirkt nach dem Neuladen.

<sub>**Für Claude:** `BoroUI/Skins/CooldownManager.lua`, `SwingTimer.lua`, `SwingLayout.lua`; Seite `CooldownsPage.lua`. Config `cooldowns`, `swing`.</sub>

### Aktionsleisten

**Was es macht:** Ordnet Blizzards Aktionsknöpfe in BoroUIs Rahmen an und gibt ihnen ein ruhiges Aussehen. Deine Tastenbelegung und die Seitenwechsel bleiben wie bei Blizzard.

**Wo du es einstellst:** Leisten (Bars) → Aktionsleisten (Action bars). Schalter „Leisten von BoroUI anordnen“ (Let BoroUI arrange the bars).

**Die wichtigsten Einstellungen:** je Leiste Spalten, Knopfzahl (1 bis 12), Größe, Abstand, Deckkraft, erst bei Maus darüber; Form eckig oder schräg; Tastenkürzel, Anzahl, Abklingzeit-Zahlen; rot bei zu weit entferntem Ziel; Glühen bei nutzbaren Fähigkeiten; Greifen und Wyvern (die Figuren links und rechts) ausblenden.

![Gerade und schräge Aktionsknöpfe](handbuch/bilder/aktionsknoepfe.png)
*Form „Schräg“ passt zum Plakat-Design.*

**Gut zu wissen:** Änderungen an den Leisten gehen nur außerhalb des Kampfes. Welche Leisten es überhaupt gibt, stellst du in den Spieloptionen ein. Manche Effekte von Blizzard bleiben auch bei schrägen Knöpfen eckig.

<sub>**Für Claude:** `BoroUI/Modules/ActionBars/`, Skins `ActionBars.lua`, `ActionButton.lua`, `ActionCooldown.lua`, `ActionState.lua`, `ActionText.lua`; Seite `ActionBarsPage.lua`. Config `actionbars` (`bars[1..9]`, 9 = Haltungen, `shape`).</sub>

### Damage Meter

**Was es macht:** Blizzards eingebautes Damage Meter (Anzeige von Schaden und Heilung) bekommt das BoroUI-Aussehen. Die Zahlen rechnet weiter Blizzard.

**Wo du es einstellst:** Damage Meter.

**Die wichtigsten Einstellungen:**
- **Design der Zeilen** (Row design): „BoroUI“, „Klinge“ (Blade) oder „Feine Linie“ (Fine line). Die letzten zwei sind das Design „Plakat“; bei ihnen gibt es „Eigene Zeile in Gold“.
  - **Klinge:** breite schräge Balken, der Name darauf, die Zahl daneben.
  - **Feine Linie:** Name und Zahl groß, darunter ein dünner schräger Strich. Vor der großen Zahl steht klein die zweite, zum Beispiel der Schaden pro Sekunde. Stell dafür die Zeilenhöhe in Blizzards Edit Mode auf 40, das ist die größte. In niedrigen Zeilen wird die Schrift kleiner.
- **Aufschlüsselung** (die Zauber eines Spielers, Klick auf eine Zeile): Bei Klinge und Feine Linie hat sie keinen Kasten. Oben stehen Name, Art, Kampfdauer und Summe, darunter je Zauber ein schräges Symbol, Name, Anteil und Zahl.
- Balkenfarbe, Symbole, eigene Zeile hervorheben, Farbe der Namen und Zahlen.
- **Das Bild** (seit 02.01.2027 statt des Zeilen-Designers): Oben „Alle Fenster“ gewählt, steht links ein kleines Meter mit erfundenen Zahlen. Darüber schaltest du zwischen „Meter“ und „Aufschlüsselung“ um. Klick auf Symbol, Balken, Name oder Wert: rechts stehen nur dessen Werte (Platz, Größe, Schrift, Kontur). Ziehen, Mausrad und Pfeiltasten wie bei den Einheitenfenstern. „Eigenes Zeilenlayout“ und „Zeile zurücksetzen“ stehen im Abschnitt „Zeilen“, für die Aufschlüsselung in deren Abschnitt. „Fenster 2“ und „Fenster 3“ zeigen weiter die kleine Vorschau.
- **Zeilen anordnen:** Name, Wert, Symbol und Balken mit der Maus, getrennt für Meter und Aufschlüsselung (die Zauber eines Spielers). „Nur Vorname“ (First name only) kürzt die Namen.
- Am Teil „Wert“: „Neben dem Balken“ (Beside the bar) stellt die Zahl neben den Balken; ohne Haken steht sie im Balken. Die Basisprofile „BoroLite“ nehmen die Klinge, „BoroStyle“ die Feine Linie.
- Fenster 2 und 3 an das Fenster davor koppeln.
- Zeigen: immer, im Kampf, in Gruppe, oder abdunkeln.
- Dazu Einstellungen für die Addons **Details!** (gleicher Stil, zwei gekoppelte Fenster).

![Meter-Zeilen in drei Designs und die Aufschlüsselung](handbuch/bilder/meter-zeilen.png)
*Oben „BoroUI“ und „Klinge“, unten „Feine Linie“ und die Aufschlüsselung.*

**Gut zu wissen:**
- Zeilenhöhe, Zeilenzahl, Fenstergröße und Zahlenformat stellst du in Blizzards Edit Mode ein.
- Im Kampf sind Namen und Zahlen geheim. „Nur Vorname“ greift dann nicht. In der Aufschlüsselung steht der Anteil dann wie bei Blizzard mit im Zahlentext und erst nach dem Kampf klein davor.
- Hast du das Plakat-Design schon länger, klick einmal auf „Klinge“ oder „Feine Linie“, dann kommt die neue Aufschlüsselung dazu.
- Eine frühere Auswertung als „Glutring“ nach dem Kampf wurde am 01.12.2026 entfernt.

<sub>**Für Claude:** `BoroUI/Modules/DamageMeterSkin/` (`DamageMeterSkin.lua`, `Entries.lua`, `RowDesign.lua`, `Poster.lua`, `FineLine.lua`, `Breakdown.lua`), Seite `BoroUI_Options/Modules/DamageMeterSkin/`. Config `meter` (`barCut`, `selfGold`, `row`, `corner`, `visibility`, `posterForm`, `bdHead`, `before`, `beforeLine`). Taint-Regeln (kein Schreiben in Blizzard-Tabellen) stehen in `docs/ARCHITEKTUR.md`.</sub>

### Kampfbericht

**Was es macht:** Nach jedem Kampf merkt sich BoroUI deine eigenen Zahlen aus Blizzards Damage Meter. Eine **Karte** zeigt einen Kampf, der **Verlauf** (Fight history) alle gespeicherten Kämpfe gegen denselben Gegner. Beides öffnet sich nicht von selbst.

**So öffnest du es:**
- `/boro fight` zeigt die Karte des letzten Kampfs, `/boro history` den Verlauf. Noch einmal eingeben schließt.
- Die Knöpfe „Letzten Kampf zeigen“ (Show last fight) und „Verlauf öffnen“ (Open history) in den Einstellungen.
- Das Feld „Letzter Kampf“ (Last fight) für Infoleiste oder Minimap: Klick öffnet die Karte, Rechtsklick den Verlauf. Es ist aus, bis du es einschaltest.

![Karte eines Kampfs und Verlauf](handbuch/bilder/kampfbericht.png)
*Links die Karte, rechts der Verlauf.*

**Was auf der Karte steht:** dein Schaden pro Sekunde (bei Heilern die Heilung), dein Platz in der Gruppe, der Vergleich mit dem Kampf davor und deinem Bestwert, fünf Zahlen, deine vier stärksten Zauber und der stärkste vermeidbare Schaden. Ein Klick auf die Karte öffnet den Verlauf. Ein Klick auf eine Zeile im Verlauf zeigt die Karte dieses Kampfs.

**Wo du es einstellst:** Damage Meter, Abschnitt „Kampfbericht“ (Fight report).

**Die wichtigsten Einstellungen:**
- Kämpfe lesen und speichern: an oder aus, gilt sofort.
- **Mindestdauer** (Shortest fight): Kürzere Kämpfe werden nicht gespeichert, Vorgabe 20 Sekunden.
- **Karte nach dem Kampf von selbst zeigen** (Show the card by itself after a fight): Vorgabe aus. Dazu, wie lange sie steht (12 Sekunden) und ob immer, nur in Gruppe oder nur allein. Die Maus auf der Karte hält sie fest.
- **Verlauf leeren** (Clear history): zweimal klicken.

**Gut zu wissen:**
- Eine Karte, die du selbst öffnest, bleibt stehen, bis du sie schließt (Escape oder ×) oder ein Kampf beginnt.
- Gespeichert werden je Charakter 60 Gegner mit je 30 Kämpfen, die ältesten fallen weg. Namen anderer Spieler speichert BoroUI nicht.
- Gelesen wird erst nach dem Kampf. Bleiben die Zahlen dann geheim, gibt es für diesen Kampf keinen Eintrag.
- Der Platz fehlt, wenn du allein bist oder die Zahlen der anderen geheim sind.
- Blizzards Damage Meter muss in den Spieloptionen an sein, sonst zählt niemand mit.

<sub>**Für Claude:** `BoroUI/Modules/FightReport/` (`FightReport.lua` Ablauf, `Reader.lua` Lesen, `Store.lua` Speicher, `Card.lua`, `History.lua`), Abschnitt `BoroUI_Options/Modules/FightReport/Options.lua`. Config `fightreport` (`card`, `minTime`, `showTime`, `where`), Daten in `BorometerDB.fightReports`, Platz `FightReport`.</sub>

### Minimap

**Was es macht:** Die kleine Karte in BoroUIs Rahmen, mit Kopfzeile (Zone, Uhr, Knöpfe), Infofeldern und einer Tasche für die Knöpfe anderer Addons.

**Wo du es einstellst:** Karte und Quests (Map and quests) → Minimap.

**Die wichtigsten Einstellungen:**
- **Fertiger Look** (Ready look): Rund: Schlicht, Eckig: Platte, Eckig: Rahmenlos, Schräg: Plakat (und weitere). Ein Look stellt Form, Kopf, Knöpfe und Infofelder auf einmal um.
- Form: eckig, abgerundet, rund oder schräg; Größe, Breite und Höhe.
- Kopfleiste über oder unter der Karte; Uhr, Kalender, Lupe, Zoom-Knöpfe einzeln an oder aus.
- **Addon-Tasche:** Rechtsklick auf die Karte öffnet sie. Der Minimap-Knopf von BoroUI: Linksklick Einstellungen, Rechtsklick Tasche.
- **Infofelder:** Koordinaten, Bilder pro Sekunde, Latenz, Gold, freie Taschenplätze, Haltbarkeit, Freunde, Gilde, Uhr, Gegenstandsstufe, Erfahrung, Post und weitere.
- Zoom mit dem Mausrad, automatisch herauszoomen; bei Kampf oder in Dungeons abdunkeln oder ausblenden.
- Taste zum Ein- und Ausblenden in den Tastenbelegungen (Abschnitt BoroUI).

![Drei Looks der Minimap](handbuch/bilder/minimap.png)
*Eckig mit Kopfleiste, Rund: Schlicht, Schräg: Plakat.*

**Gut zu wissen:** Das Spiel zeichnet Questgebiete über das ganze Kartenviereck. Auf der schrägen Karte schaltet BoroUI die Flächen ab, und die Basisprofile BoroLite und BoroStyle nehmen darum eine rechteckige Karte. Mit anderen Minimap-Addons (z. B. SexyMap) hält sich BoroUI zurück.

<sub>**Für Claude:** `BoroUI/Modules/Minimap/` (`Minimap.lua`, `Look.lua` mit `PRESETS`, `Slant.lua`, `Fields.lua`, `FieldData.lua`, `FieldMore.lua`, `Tray.lua`, `Takeover.lua`), Seite `BoroUI_Options/Modules/Minimap/`. Config `minimap` (`shape`, `takeover`, `mapSize`, `head`, `slantWide`, `tray`).</sub>

### Quest-Tracker

**Was es macht:** Eine eigene Liste deiner verfolgten Quests mit Zielen. Blizzards Liste ist dann ausgeblendet.

**Wo du es einstellst:** Karte und Quests (Map and quests) → Quest-Tracker (Quest tracker).

**Die wichtigsten Einstellungen:** Aufbau Liste, Faden oder Plakat; Breite, Höhe, Schriftgrößen, Hintergrund; Sortieren und Gruppieren (z. B. nach Gebiet); Weltquests, Erfolge, Rezepte und mehr dazunehmen; im Kampf abdunkeln oder ausblenden; automatisch einklappen.

**Das Bild:** Oben auf der Seite steht ein kleiner Tracker mit erfundenen Quests. Titel, Stufe, Entfernung, Symbol, Ziele, Fortschritt, fertige Quest, Weltquest und Überschriften lassen sich anklicken und führen zu ihren Einstellungen.

**Gut zu wissen:** Klick öffnet die Quest, Rechtsklick öffnet ein Menü, Umschalt+Klick lässt den Pfeil ihr folgen. Ist der Tracker von Questie an, weicht BoroUI aus (abschaltbar). Lange Zeilen umbrechen oder kürzen, wie du willst.

<sub>**Für Claude:** `BoroUI/Modules/QuestTracker/` (`QuestTracker.lua`, `Rows.lua`, `Clicks.lua`, `Data.lua`), Seite `QuestTrackerPage.lua`, Skin für Blizzards Liste `Skins/ObjectiveTracker.lua`. Config `questtracker` (`style`, `width`, `maxHeight`, `titleSize`, `lineSize`, `yieldToQuestie`).</sub>

### Tooltip

Der Tooltip ist das Infokästchen, wenn du mit der Maus auf etwas zeigst.

**Was es macht:** BoroUI gestaltet ihn und zeigt auf Wunsch mehr Angaben (Ziel der Einheit, Reittier, Anzahl eines Gegenstands, passende Quest).

**Wo du es einstellst:** Chat und Tooltips (Chat and tooltips) → Tooltips.

**Die wichtigsten Einstellungen:** Design „Wie bisher“ oder „Plakat“; Platz wie Blizzard, an der Maus oder an fester Stelle; Schriftgröße; Lebensbalken; Spielernamen in Klassenfarbe; im Kampf ausblenden.

![Tooltip in zwei Designs](handbuch/bilder/tooltip.png)
*Wie bisher und Plakat: dunkle Fläche, links eine schräge Kante in der Farbe der Einheit oder des Gegenstands.*

**Gut zu wissen:** Im Plakat-Design steht die Stufe oder Gegenstandsstufe groß in der Ecke, das Leben ist ein dünner Strich unter dem Namen. Der Tooltip wird dadurch nicht höher. Mit „Leben in Prozent“ steht der Wert klein neben der Stufe. Einzeilige Tooltips haben nur die Fläche, keine Kante.

**Gegenstände, aufgeräumt** (Abschnitt „Gegenstände“ der Seite, alle drei Schalter sind an):
- **Nicht anlegbar zeigen:** Kann dein Charakter den Gegenstand nicht anlegen, steht direkt unter der Art eine rote Zeile „Nicht anlegbar“ (englisch „Cannot equip“), bei einer nicht erlernten Waffen- oder Rüstungsart mit Grund („Cannot equip: Mace not learned“). BoroUI liest das aus Blizzards eigener roter Markierung und rät nichts dazu.
- **Schaden pro Sekunde groß:** Bei Waffen steht die Zahl groß in Gold unter der Art. Blizzards eigene Zeilen (Schaden, Tempo, Haltbarkeit, Stufe, Verkaufspreis) bleiben, wie sie sind; auch Blizzards kleine DPS-Zeile steht weiter darunter.
- **Zeilen anderer Addons beruhigen:** Was andere Addons anfügen (Preise, Zählungen, Bewertungen), steht unter einer feinen Linie und der Überschrift „Andere Addons“ in einer ruhigen Farbe. Texte und Reihenfolge bleiben; schreibt ein Addon Farben in seinen Text, bleiben die auch. Aus: die Addons zeigen wieder ihre eigenen Farben.
- **Fuß:** „Gegenstand-ID“ und „Im Besitz“ stehen als eine kleine Zeile ganz unten (links die ID, rechts der Besitz), unter einer feinen Linie. Schalter wie bisher: „IDs zeigen“ und „Anzahl im Besitz“.
- Grenzen: Ein Addon, das seine Zeilen erst spät nach dem Einloggen anmeldet, steht unter dem Fuß und behält seine Farben. Überschrift und kleine Schrift brauchen den Tooltip-Skin und „BoroUI-Schrift“. Die feinen Linien und der rote Streifen erscheinen ein Bild nach dem Tooltip.
- Das Bild oben auf der Seite zeigt den Aufbau an einer erfundenen Waffe; Nicht anlegbar, Schaden pro Sekunde und Andere Addons lassen sich anklicken.

<sub>**Für Claude:** `BoroUI/Skins/Tooltips.lua`, `TooltipPoster.lua`, `TooltipPlace.lua`, `TooltipHead.lua`; Zusatzangaben `BoroUI/Modules/Tooltips/` (Gegenstände: `ItemHead.lua` = Nicht anlegbar und DPS, `Foot.lua` = Grenze zu fremden Zeilen und Marken, `ItemFoot.lua` = fremde Zeilen und Fuß, `Item.lua`, `QuestItem.lua`). Seite `TooltipsPage.lua`, Bild `TooltipPreview.lua`. Config `tooltips` (`design`, `anchor`, `band`, `bar`), `tipinfo` (`cannotUse`, `dpsLine`, `quietOthers`, `foot`, `itemCount`, `quietLines`).</sub>

### Erfahrungsbalken (XP-Leiste)

**Was es macht:** Ein eigener Balken für Erfahrung, Ruf oder Ehre, mit Bonus aus der Rast. Blizzards Balken ist dann aus.

**Wo du es einstellst:** Leisten (Bars) → Erfahrungsbalken (Experience bar).

**Die wichtigsten Einstellungen:** Design Balken oder feine Linie; Breite, Höhe, senkrecht; was er zeigt und was auf Höchststufe; Text (immer, bei Maus darüber, aus) und wo er steht; erwartete Quest-Erfahrung; im Kampf ausblenden.

**Das Bild:** Oben auf der Seite steht ein Beispielbalken mit erfundenen Zahlen. Füllung, Quest-Anteil, erholte Erfahrung, Hintergrund, Text und zweiter Balken lassen sich anklicken und führen zu ihren Einstellungen. Erscheint der Text erst bei Maus darüber, zeigt ihn der Knopf „Maus darüber“ über dem Bild.

**Gut zu wissen:** Beim Zeigen nennt der Tooltip Erfahrung pro Stunde und Zeit bis zur nächsten Stufe. Rechtsklick auf den Balken setzt die Sitzung zurück.

<sub>**Für Claude:** `BoroUI/Modules/XPBar/` (`Line.lua` = Linie), Seite `BoroUI_Options/Modules/XPBar/Options.lua`. Config `xpbar` (`design`, `width`, `height`, `lineHeight`, `text`, `textPos`).</sub>

### Mikromenü und Taschenleiste

**Was es macht:** Das Mikromenü sind die kleinen Knöpfe für Charakter, Talente, Quests und so weiter. BoroUI kann sie selbst zeichnen. Die Taschenleiste ist die Reihe deiner Taschen unten rechts.

**Wo du es einstellst:** Leisten (Bars) → Mikromenü und Taschen (Micro menu and bags).

**Die wichtigsten Einstellungen:** Stil „Eine Leiste“, „Kacheln“ oder „Nur Symbole“; waagerecht oder senkrecht; Porträt am Charakterknopf; Blizzards Symbole statt BoroUIs Zeichen; erst bei Maus darüber; Taschenleiste ausblenden (Taschen öffnest du weiter mit B).

**Das Bild:** Oben auf der Seite stehen Menü und Taschen in klein. Klick auf die Leiste, den Charakterknopf, die Zeichen oder die Taschen, und die Seite springt zu den passenden Einstellungen.

**Gut zu wissen:** Ein Klick läuft immer durch Blizzards eigenen Knopf. Das ist nötig, damit das Spiel nichts blockiert.

<sub>**Für Claude:** `BoroUI/Modules/MicroMenu/MicroMenu.lua`, `BoroUI/Skins/BagBar.lua`; Seite `MicroPage.lua`. Config `micromenu` (`style` = `bar`/`buttons`/`icons`, `orient`, `portrait`, `blizzard`, `fade`), `hide.bagBar`.</sub>

### Chat

**Was es macht:** Gestaltet Blizzards Chatfenster und kann Teile davon ausblenden. Dazu ein Kopierfenster.

**Wo du es einstellst:** Chat und Tooltips (Chat and tooltips) → Chat.

**Die wichtigsten Einstellungen:** Hintergrund (Karte, nur Kopf, Verlauf); Knöpfe und Reiter zeigen oder ausblenden; Eingabezeile oben oder unten; Schriftgröße, Zeitstempel, Verblassen des Textes; Flüstern im Chat oder eigener Reiter.

**Das Bild:** Oben auf der Seite steht ein kleines Chatfenster mit erfundenen Nachrichten. Hintergrund, Kopfband, Reiter, Knöpfe, Scroll-Leiste, Kopieren-Knopf, Eingabezeile, Schrift, Zeitstempel, Namen und Flüstern lassen sich anklicken und führen zu ihren Einstellungen. Darüber schaltest du um: in Ruhe, mit der Maus darüber, beim Tippen.

**Gut zu wissen:** `/boro copy` öffnet die letzten Zeilen zum Markieren und Kopieren. Ist Chattynator geladen, zeichnet dieses den Chat, BoroUI gestaltet nur sein Aussehen. Dann gibt es die Wahl „Reiter und Knöpfe von Chattynator“ (Chattynator's tabs and buttons): „Mit Platte“ (ruhige Kästchen, nur der gewählte Reiter mit Gold) oder „Plakat“ (keine Kästchen, Reiternamen in Großbuchstaben, der gewählte Reiter auf einer kleinen, schräg geschnittenen Fahne mit Goldkante, die Symbole stehen frei). Die Plakat-Vorlagen wählen „Plakat“ und dazu die Eingabezeile „Nur Linie“. Ein Reiter mit neuer Nachricht blinkt als dünne Linie am Fuß; deren Farbe stellst du in Chattynator ein. Hintergrund, Deckkraft und Stil der Eingabezeile kommen von der Chat-Seite. Wann Chattynators Reiter und Knöpfe zu sehen sind und wo seine Eingabezeile steht, bestimmt Chattynator selbst (Zahnrad am Chat). Auch Chattynators Einstellungen, sein Kopierfenster und seine kleinen Fragen (Suchen, Umbenennen) sehen aus wie BoroUI.

<sub>**Für Claude:** `BoroUI/Skins/Chat.lua`, `ChatParts.lua`, `ChatCard.lua`, `ChatCopy.lua`, `Chattynator.lua`; Seite `ChatPage.lua`. Config `chatskin` (`tabStyle` für Chattynator). Chattynators Fenster und Dialoge: `BoroUI/Skins/Platynator.lua` (`ChattynatorDialog`).</sub>

### Infoleiste

**Was es macht:** Eine Leiste mit Gold, freien Taschenplätzen, Haltbarkeit, Freunden, Gilde, Latenz und mehr. Sie ist am Anfang **aus**.

**Wo du es einstellst:** Leisten (Bars) → Infoleiste (Info bar), Schalter „Infoleiste zeigen“.

**Die wichtigsten Einstellungen:** welche Felder; Schrift und Größe; waagerecht oder senkrecht; Hintergrund; Uhr 12 oder 24 Stunden.

**Gut zu wissen:** Rot heißt: Taschen voll, Rüstung unter 25 % oder Latenz über 400 ms.

<sub>**Für Claude:** `BoroUI/Modules/Hud/InfoBar.lua`, Felder aus `Minimap/Fields*.lua`; Seite `HudPage.lua`. Config `infobar`.</sub>

### Namensplaketten

**Was es macht:** Namensplaketten sind die kleinen Balken über den Köpfen von Gegnern. BoroUI kann sie selbst zeichnen, in vier eigenen Designs. Das Teil ist am Anfang **aus**; dann siehst du Blizzards Plaketten wie immer.

**Wo du es einstellst:** Namensplaketten (Nameplates), Schalter „BoroUIs Namensplaketten zeigen“. Die Seite steht in der Seitenleiste unter „Auf dem Bildschirm“. Der Schalter wirkt sofort, ohne Neuladen.

**Die Designs** (Namensplaketten → Design):
- **Standard:** Blizzards eigene Plaketten wie in WoW Forever. BoroUI zeichnet nichts und ändert nichts.
- **Block** (BoroUI): alles steht in der Breite des Balkens. Darüber links die Stufe, das Wort „ELITE“, „SELTEN“ oder „BOSS“ und der Name. Die Prozentzahl steht rechts im Balken. Die Zauberleiste dockt direkt unter dem Balken an, mit Symbol, Zaubername und Restzeit in der Leiste.
- **Leiste** (BoroUI): die Stufe in einem kleinen Feld links vom Balken, die Prozentzahl in Gold rechts davon, der Name mittig darüber. Der Rand des Stufenfelds zeigt die Art: Gold für Elite, Silber für Selten, Rot für Boss.
- **Klinge** (BoroStyle): eine große Zahl links, der Name in Großbuchstaben über einer kräftigen schrägen Klinge, Stufe und Art rechts über der Klinge. Bedrohung färbt die Klinge.
- **Plakat** (BoroStyle): große Zahl, daneben ein Block aus „STUFE 62 · ELITE“ und dem Namen, darunter ein feiner schräger Strich.

![Die vier Designs der Namensplaketten](handbuch/bilder/namensplaketten.png)
*Von links: Block, Leiste, Klinge, Plakat. Oben ein Gegner, in der Mitte dein Ziel, unten ein Elitegegner, der zaubert.*

**Ziel, Maus und Fokus hervorheben** (Namensplaketten → Hervorhebung): In allen vier Designs gibt es dieselben Mittel, und du stellst sie für jeden der drei Zustände einzeln ein. Oben wählst du mit „Hervorhebung für“ zwischen Ziel, Maus und Fokus.
- **Rand oder Linie:** Block und Leiste bekommen einen Rand um den Balken, Klinge und Plakat eine Linie darunter. Die Stärke stellst du in Pixeln ein (1 bis 4).
- **Schein hinter dem Balken:** ein weiches Licht, Stärke in Prozent. Ab Werk aus (seit 01.01.2027), weil es aufgesetzt wirkte.
- **Text heller, am Ziel Zahl in Gold:** Am Ziel wird die Lebenszahl golden (in Klinge und Plakat auch größer). Bei Maus und Fokus wird der Name heller.
- **Pfeile neben dem Balken:** zwei Pfeile, die von links und rechts auf den Balken zeigen. Form (Dreieck, Winkel, Doppelt), Größe und Abstand stehen am Teil „Pfeile“ im Bild; in Klinge und Plakat lehnen sie schräg wie der Balken.
- Gold trägt nur das Ziel. Maus und Fokus leuchten hell und neutral, damit du sie nie mit dem Ziel verwechselst.
- Vorgabe: Das Ziel hat Rand, Schein, goldene Zahl und Pfeile. Der Schein ist ein eigenes weiches Bild, das sich in „Klinge“ und „Plakat“ wie der Strich neigt. In „Plakat“ zeigen die Pfeile auf die Enden des Strichs. Die Maus hat Rand, Schein und helleren Namen. Der Fokus hat nur den Rand.
- **„Klinge“ und „Plakat“ seit 01.01.2027:** Lebensbalken und Zauberleiste sitzen in einer dunklen schrägen Fassung und tragen oben eine feine Glanzkante; der weiche Schatten entfällt dort. Ziel, Maus und Fokus färben eine schmale Kante in der Fassung (Ziel gold, sonst hell) statt eines Strichs darunter; „Randstärke“ macht sie dicker. Der Balken von „Plakat“ ist 6 statt 4 Pixel hoch und wächst am Ziel nicht mehr. Die Zauberleiste ist so breit wie der Lebensbalken, liegt direkt darunter und setzt dessen Schräge fort. Fundstelle: `BoroUI/Modules/Nameplates/Frame.lua` (`M.Cut`), `Highlight.lua`, `Designs.lua` (`under`).
- **Rahmen der Debuffs (seit 02.01.2027):** Ein Debuff an der Plakette zeigt seine Art genauso wie am Zielfenster und folgt derselben Einstellung wie dort (BoroUI-Rand, Blizzard-Rand, Rand mit Symbol, nur Symbol). Schräg: außen die Farbe der Art (Gift grün, Magie blau …, ohne Art rot), innen eine dunkle Kante, mit „Rand mit Symbol“ das Zeichen der Art an der Ecke. Fundstellen: `BoroUI/Modules/Nameplates/AuraLook.lua`, `BoroUI/Modules/Auras/DispelLook.lua`.
- Die Hauptschalter „Ziel hervorheben“, „Fokus hervorheben“ und „Unter der Maus hervorheben“ stehen unter „Ziel“.

**Lange Namen:** Die Plakette wächst mit dem Namen, bis zur „Höchstbreite bei langen Namen“ (Namensplaketten → Größe). Erst danach kürzt das Spiel den Namen. Im Kampf verrät das Spiel Addons die Namen von Gegnern nicht; BoroUI kann sie dann nicht messen. Eine Plakette, die erst im Kampf erscheint, behält darum ihre normale Breite, und ein langer Name ragt über den Balken hinaus, statt abgeschnitten zu werden.

**Was du einstellen kannst:** Was für die ganze Plakette gilt (Design, Größe, Aussehen, Ziel, Hervorhebung, Bedrohung, freundliche Namen), steht rechts neben dem Bild. Was zu einem Teil gehört (Lebensbalken, Texte, Zauberleiste, Zeichen, Auren), steht auf der Karte dieses Teils: Teil im Bild anklicken oder in der Liste darüber wählen. Seltene Zeilen zeigt die Ansicht „Alles“.
- **Größe:** Breite, Höchstbreite bei langen Namen, Gesamtgröße (die Höhe steht am Teil „Lebensbalken“). Unter „Alles“: Größe von Bossen und Größe von Dienern und unwichtigen Gegnern (100 % heißt: alle gleich groß), nach oben oder unten rücken.
- **Aussehen:** Balkentextur (dieselben Texturen wie bei den Einheitenfenstern; sie gilt auch für die Zauberleiste und die schrägen Balken), Textrand (Schatten, Kontur oder beides) und „Weiche Bewegung“: Das Leben gleitet, statt zu springen, und neue Plaketten blenden kurz ein. Unter jedem Balken liegt ein weicher Schatten.
- **Lebensbalken:** Lebenstext als Prozent, Wert (gekürzt, etwa 12,3K) oder beides; Klassenfarben für feindliche Spieler; Absorbschild (ein heller Streifen hinter dem Leben). Unter „Mehr“: die Hinrichten-Marke, ein Strich im Balken bei einem Prozentwert, den du wählst (am Anfang aus).
- **Texte:** Name, Stufe, Kennzeichen für Elite, Selten und Boss, Raid-Symbol.
- **Quest-Zeichen** (Teil im Bild): an Gegnern, die zu einer deiner Quests gehören. „Art des Quest-Zeichens“: das Bild des Spiels, ein schlichtes gelbes „!“ oder aus. Dazu Größe und Platz.
- **Quest-Fortschritt als Zahl** (Teil „Quest-Fortschritt“, am Anfang **aus**; Code: `Modules/Nameplates/Quest.lua`): eine kleine Zahl unter dem Quest-Zeichen, die sagt, wie weit deine Quest mit diesem Gegner ist, etwa „3/8“ oder „45 %“. Ist der Schritt erledigt, steht nichts. BoroUI liest dafür den Tooltip des Gegners, einmal wenn die Plakette erscheint und einmal kurz nach jeder Änderung im Questlog. In Dungeons und Raids und überall, wo das Spiel den Namen des Gegners vor Addons verbirgt, zeigt es nichts. Größe und Platz setzt du am Teil im Bild.
- **Beutezeichen** (Teil im Bild): das Zeichen, das das Spiel an der Einheit zeigt, mit der du gerade etwas tun kannst, zum Beispiel ein Beutel an einem Gegner mit Beute. BoroUI zeichnet es selbst an seine Plakette. Es folgt Blizzards Einstellungen für weiche Ziele (Spielmenü → Optionen → Steuerung); sind sie dort aus, erscheint nichts.
- **Ziel:** Ziel hervorheben, Ziel größer, andere Plaketten abdunkeln, Fokus hervorheben, Fokus-Zeichen (eine kleine helle Raute), unter der Maus hervorheben.
- **Zauberleiste:** zeigen, Höhe, Schrift, Symbol, Schild-Zeichen für Zauber, die sich nicht unterbrechen lassen (sitzt am Symbol), Ziel des Zaubers nennen („Holy Fire » Mira“). Neu am 01.01.2027, alle am Anfang an (Code: `Modules/Nameplates/Cast.lua`, `Kick.lua`):
  - **Höhe und Farbe:** In „Klinge“ und „Plakat“ ist die Leiste ein 8 Pixel hoher schräger Balken (früher ein 3-Pixel-Strich; Höhe am Teil „Zauberleiste“). Hell heißt: unterbrechbar und dein Unterbrecher ist bereit. Dunkel: dein Unterbrecher klingt ab. Grau mit Schild: nicht unterbrechbar.
  - **Unterbrochen** (so lange bleibt ein unterbrochener Zauber stehen): Wird ein Zauber unterbrochen, bleibt die Leiste 1 Sekunde voll in der Warnfarbe stehen (Farbe „Unterbrochen, fehlgeschlagen“ der Seite „Zauberleisten“), mit dem Wort „Unterbrochen“. Nennt das Spiel den Unterbrecher, steht sein Name dabei, bei Spielern in Klassenfarbe. Einstellbar von 0 bis 3 Sekunden; 0 schaltet es ab.
  - **Farbe nach deinem Unterbrecher:** Solange dein eigener Unterbrecher (Tritt, Zuschlagen, Gegenzauber und so weiter) nicht bereit ist, ist die Leiste dunkler (Bronze). Ist er bereit, hat sie ihre normale Farbe. Zauber, die sich nicht unterbrechen lassen, behalten ihre eigene Farbe und das Schild. Kennt deine Klasse keinen Unterbrecher, ändert sich nichts.
  - **Ziel des Zaubers in Klassenfarbe:** Der Name des Ziels steht dann am Ende der Zeile, in der Farbe seiner Klasse. Braucht „Ziel des Zaubers nennen“.
  - **Marke, wenn der Zauber auf dich zielt:** eine kleine orange Raute am linken Ende der Zauberleiste.
- **Combopunkte an der Plakette des Ziels** (Teil „Combopunkte“, am Anfang an): eine Reihe aus fünf Punkten, nur an deinem Ziel, für Schurken und für Druiden in Katzengestalt. In Klinge und Plakat sind es schräge Striche, in Block und Leiste kleine Kästen. Zaubert das Ziel, weicht die Reihe unter die Zauberleiste aus.
- **Bedrohung:** zeigen, als Rand oder Balkenfarbe, deine Rolle. Dazu zwei Teile im Bild: „Aggro-Wert“ und „Aggro in Prozent“ (beide am Anfang aus). Sie stehen unter der Plakette; bei 100 % wendet sich der Gegner dir zu.
- **Debuffs und Buffs:** siehe unten.
- **Freundlich und neutral:** „nur als Name“ wie bisher. Neu für diese Namen: Schrift (Text, Großbuchstaben, Anzeige), Größe und Farbe (Klassenfarbe bei Spielern, Reaktionsfarbe oder Weiß). Unter „Alles“: Textrand, Höhe über der Einheit und „Gilde als zweite Zeile“ (nur bei Spielern). Einen Lebensbalken haben diese Plaketten nicht.
- **Beruf von NPCs:** Unter dem Namen eines freundlichen oder neutralen NPCs steht, was er ist (etwa „Tailoring Supplies“ bei einem Händler). Vorgabe an; Schalter „Beruf von NPCs als zweite Zeile“ unter „Alles“. Nicht in Dungeons und Schlachtzügen. Fundstelle: `BoroUI/Modules/Nameplates/Friendly.lua` (`M.NpcTitle`).
- Jedes der vier Designs merkt sich seine eigenen Größen und Plätze.

**Debuffs und Buffs** (vier Teile im Bild): Vier Gruppen von Symbolen, jede mit eigenem Platz und eigener Karte.
- **Debuffs:** am Anfang **an** („Deine Debuffs an der Plakette“). Was sie zeigen, wählst du bei „Welche Debuffs“: nur deine, deine und Kontrollverlust, wie Blizzards Plaketten, oder alle.
- **Buffs** des Gegners (am Anfang aus): wichtige, solche, die du bannen oder stehlen kannst, oder alle.
- **Kontrollverlust** (am Anfang aus): Betäubungen, Verwandlungen und Ähnliches von allen Spielern, größer und mittig über der Plakette.
- **Schutzzauber** (am Anfang aus): die großen Schutzzauber des Gegners.
- Auf der Karte jeder Gruppe: zeigen, Größe, Höchstzahl, Richtung (nach rechts, nach links oder **aus der Mitte**: die Reihe bleibt mittig, egal wie viele Symbole stehen; Kontrollverlust wächst in einem neuen Profil aus der Mitte), Form (wie das Design, gerade, schräg), Reihen (1 oder 2), Abstand, Restzeit und ihre Größe, Stapelzahl, Ablaufschatten über dem Symbol, Reihenfolge (nach Restzeit, nach Name, wie Blizzard).
- **Schreibweise** der Restzeit: „Fein“ (Vorgabe) zeigt unter 3 Sekunden Zehntel, unter einer Minute ganze Sekunden ohne „s“, darüber Minuten („2m“). „Wie das Spiel“ lässt Blizzards Schreibweise.
- **Rand nach Art der Aura:** ein Rand in der Farbe der Art (Magie, Fluch, Gift, Krankheit). Bei Buffs am Anfang an und nur an dem, was du bannen oder stehlen kannst; bei den anderen Gruppen am Anfang aus.
- **Nur diese / Diese nie** (für Debuffs und Kontrollverlust): Zauber-IDs oder Namen, mit Komma getrennt, Enter speichert. Ein leeres Feld filtert nichts. Was BoroUI nicht als Zauber erkennt, nennt es im Chat und speichert es nicht. Für Buffs und Schutzzauber eines Gegners gibt es die Listen nicht: Dort vergleicht das Spiel keine einzelnen Zauber. Auch bei Debuffs greift eine Liste nur, wo das Spiel den Vergleich erlaubt; ist „Nur diese“ gesetzt, fällt alles andere weg.
- Den Platz jeder Gruppe ziehst du im Bild.
- Hat Kontrollverlust oder Schutzzauber eine eigene Gruppe, fehlt er in Debuffs oder Buffs. Kennt das Spiel das Ausschließen nicht, steht er doppelt.
- Die Auswahl trifft das Spiel nach seinen eigenen Merkmalen; BoroUI liest nicht mit, welcher Zauber auf einem Gegner liegt.
- Die Symbole zeichnet Blizzard, BoroUI gibt Auswahl, Form und Platz vor. Lässt sich eine Gruppe nicht an die Plakette binden, schaltet sich nur diese Gruppe bis zum nächsten Neuladen ab und sagt es einmal im Chat, mit ihrem Namen. Die anderen Gruppen und die Plaketten bleiben. Ein Fehler an einem einzelnen Symbol kostet nur dessen Aussehen.
- Änderst du Aura-Einstellungen im Kampf, bekommen Platz und Auswahl sie sofort, das Aussehen der Symbole (Größe, Form, Schrift, Rand) erst nach dem Kampf: Im Kampf lässt das Spiel Addons an fertige Symbole nicht heran.

**Stapeln der Plaketten:** Ob sich Plaketten übereinander stapeln oder überlappen, stellt das Spiel ein, getrennt für Gegner und Freunde: Spielmenü → Optionen → Namensplaketten, Auswahl zum Stapeln (der Knopf „Blizzards Plaketten-Optionen …“ im Abschnitt Design führt dorthin). BoroUI ändert diese Einstellung nicht. Gestapelt wird nach Blizzards unsichtbarer Plakette, nicht nach BoroUIs Bild; eine eigene Stapelfläche setzt BoroUI nicht, weil das Spiel keinen Weg zeigt, sie wieder zurückzunehmen.

**Im Test** (Namensplaketten → Im Test, nur in der Ansicht „Alles“; alle drei am Anfang aus). Diese Teile sind gebaut, aber im Spiel noch nicht erprobt:
- **Eigene Klickfläche:** Die Fläche, auf die die Maus reagiert, folgt BoroUIs Plakette. Im Kampf erlaubt das Spiel die Änderung nur in dem Moment, in dem eine Plakette erscheint; sonst bleibt Blizzards Fläche.
- **Blizzards Zusatzanzeigen zeigen:** Questbalken und ähnliche Anzeigen, die Blizzard an manche Gegner hängt, bleiben sichtbar. Sie stehen dort, wo Blizzards eigene Plakette sie hinsetzt.
- **Blizzards eigenes Zeichen am weichen Ziel:** statt BoroUIs Beutezeichen bleibt Blizzards Zeichen sichtbar, an seinem Platz an Blizzards Plakette. (Früher hing es am Schalter für die Zusatzanzeigen; wer den an hatte, behält nur die Zusatzanzeigen.)

**Das Bild:** Links auf der Seite steht eine große Beispiel-Plakette, rechts daneben die Werte. Ein eigenes Designer-Fenster gibt es nicht mehr (seit 02.01.2027). Bei „Standard“ gibt es kein Bild, denn dort zeichnet BoroUI nichts; im schmalen Fenster führt „Teile einstellen …“ zum großen.
- **Teile:** Lebensbalken, Name, Stufe, Lebenstext, Elite-Wort, Raid-Symbol, Zauberleiste, Quest-Zeichen, Quest-Fortschritt, Fokus-Zeichen, Hinrichten-Marke, Absorbschild, Pfeile, Beutezeichen, Aggro-Wert, Aggro in Prozent, Combopunkte, Debuffs, Buffs, Kontrollverlust, Schutzzauber.
- **Anklicken:** Ein Klick auf ein Teil zeigt rechts nur dessen Werte, ein Klick daneben wieder die der ganzen Plakette. Die Liste über der Karte („Ganze Plakette“) wählt auch Teile, die gerade aus sind. Die Suche wählt das passende Teil von selbst.
- **Verschieben:** Teil anklicken und ziehen, oder mit den Pfeiltasten um 1 px rücken (mit Umschalt 10 px). Lebensbalken, Hinrichten-Marke und Absorbschild stehen fest; sie lassen sich nur anklicken und einstellen.
- **Einstellen:** Auf der Karte eines Teils stehen zum Beispiel: zeigen, Schriftgröße oder Größe, Ankerpunkt; bei der Zauberleiste auch Höhe, Symbol, Schild-Zeichen und Ziel des Zaubers; bei der Hinrichten-Marke der Prozentwert; beim Quest-Zeichen die Art; bei den Pfeilen Form und Abstand zum Balken; bei den Combopunkten Höhe, Breite eines Punkts und Abstand (hast du sie verschoben, weichen sie der Zauberleiste nicht mehr aus); bei den vier Aura-Gruppen Auswahl, Höchstzahl, Reihen, Richtung und Form; beim Lebensbalken die Höhe. Das Mausrad ändert die Größe des gewählten Teils.
- **Ankerpunkt** (Anchor): die Stelle des Lebensbalkens, an der ein Teil hängt. Machst du den Balken breiter, wandert ein Teil an der rechten Ecke mit. „Platz im Design“ ist die Vorgabe.
- **Zustand zeigen:** Normal, Ziel, Zaubert (ein Zauber, der auf dich zielt, mit der Marke und dem Ziel in Klassenfarbe), Unterbrochen (die stehen gebliebene Leiste in der Warnfarbe mit dem Namen des Unterbrechers), Aggro (mit Beispielzahlen für die Bedrohung), Elite, Boss (mit einem Zauber, der sich nicht unterbrechen lässt), Quest (mit Quest- und Beutezeichen und, wenn eingeschaltet, dem Quest-Fortschritt „3/8“), Fokus, Maus darüber, Freundlich. Das ändert nur das Beispiel, nicht deine Einstellungen.
- **Zustand und Zeilen:** Ist kein Teil gewählt, springt die Seite bei „Ziel“, „Maus darüber“ und „Fokus“ zur Hervorhebung dieses Zustands, bei „Aggro“ zur Bedrohung und bei „Freundlich“ zu den freundlichen Namen. Umgekehrt zeigt „Hervorhebung für“ den gewählten Zustand im Bild.
- Die Symbole der Aura-Gruppen sind auf der Bühne erfunden; sie stehen in der gewählten Form (in Klinge und Plakat schräg) und bei „aus der Mitte“ mittig.
- **Im Kampf** zeigt die Karte der vier Aura-Gruppen keine Felder, nur einen Hinweis; nach dem Kampf stehen sie wieder da. Alle anderen Teile bleiben einstellbar.
- **Design** rechts wechselt zwischen Block, Leiste, Klinge und Plakat, auch im Spiel.
- Das Elite-Wort ist nur im Block ein eigenes Teil. In der Leiste zeigt es der Rand des Stufenfelds, in Klinge und Plakat steht es bei der Stufe.
- **Zurück:** „Teil zurücksetzen“ auf der Karte und „Design zurücksetzen“ (Abschnitt Design, Ansicht „Alles“) holen die Vorgabe; „Rückgängig“ und „Wiederholen“ oben im Einstellungsfenster (auch Strg+Z, Strg+Y) gehen Schritt für Schritt.
- Jede Änderung siehst du sofort an den Plaketten im Spiel.

**Gut zu wissen:**
- **Nach dem Update:** Die Designs sind neu gezeichnet. Plätze und Größen, die du vorher im Designer verschoben hattest, gehen einmal auf die neuen Vorgaben zurück. Alle Schalter (was du zeigst, welches Design, Ziel, Bedrohung) bleiben. Dein früheres „BoroUI“ heißt jetzt „Block“, „BoroStyle“ heißt „Plakat“.
- Die Stufe steht in Schwierigkeitsfarbe: Grau gibt keine Erfahrung, Gelb ist etwa deine Stufe, Rot liegt deutlich darüber. „??“ heißt: viel zu hoch oder ein Boss. Das Wort „ELITE“ trägt dieselbe Farbe.
- Bedrohung: Wer nicht tankt, sieht Orange, kurz bevor ein Gegner sich ihm zuwendet, und Rot, wenn er es getan hat. Ein Tank sieht Rot, wenn er einen Gegner verloren hat. Ob du Tank bist, erkennt BoroUI an deiner Rolle in der Gruppe, sonst an deinen Talenten; du kannst es auch fest einstellen.
- Die Hinrichten-Marke ist nur ein Strich an fester Stelle. BoroUI weiß im Kampf nicht, wie viel Leben ein Gegner hat, und kann darum nichts umfärben, wenn er unter die Marke fällt.
- Das Schild-Zeichen braucht das Symbol des Zaubers. Ohne Symbol zeigt nur die Farbe der Leiste, dass sich ein Zauber nicht unterbrechen lässt.
- Ohne „Eigene Klickfläche“ gehört die Fläche, auf die du klickst, weiter Blizzard. Sitzt BoroUIs Plakette sichtbar daneben, rückt „Nach oben oder unten rücken“ sie zurecht.
- Welche Einheiten überhaupt Plaketten zeigen und ob sie sich stapeln, stellst du bei Blizzard ein. Der Knopf „Blizzards Plaketten-Optionen …“ öffnet die Seite dort. BoroUI ändert diese Einstellungen nie von sich aus.
- Die Bedrohungszahl ist der rohe Wert des Spiels. BoroUI darf im Kampf nicht mit ihr rechnen und kann sie darum nicht umrechnen.
- Im Kampf kennt nur das Spiel Leben, Namen und Zauber der Gegner. BoroUI reicht sie ungelesen an die Anzeige weiter. Deshalb geht manches nicht: Namen selbst kürzen, einzelne Gegner anders färben, Debuffs nach eigener Liste zeigen.
- Freundliche Plaketten in Dungeons und Raids bleiben immer Blizzards; das Spiel gibt sie Addons nicht.
- Läuft ein anderes Addon für Plaketten (Platynator, Plater, Kui, Threat Plates, NeatPlates), zeichnet BoroUI nichts.
- Geht bei einer Plakette etwas schief, zeigt BoroUI für sie wieder Blizzards Plakette.
- `/boro perf` führt die Plaketten als eigenen Bereich „Nameplates“.

<sub>**Für Claude:** `BoroUI/Modules/Nameplates/` (`Nameplates.lua`, `Frame.lua`, `Designs.lua`, `Cast.lua`, `Unit.lua`, `Extras.lua`, `Highlight.lua`, `Signs.lua`, `Combo.lua`, `Friendly.lua`, `Auras.lua`, `AuraLook.lua`, `Risky.lua`); Seite `BoroUI_Options/Modules/Nameplates/Options.lua` und `OptionsMore.lua`, Bild `Designer.lua`, Karte `DesignerFields.lua` (`ns.NameplateDesigner`), gezeichnet mit `Preview.lua`; gemeinsame Bühne `Options/DesignStage.lua`. Config `nameplates` (`design`, je Design `boro`, `bar`, `blade`, `slant` mit `parts`; `highlight`, `friendly`, `texture`, `textEdge`, `animate`, `auras`, `softIcon`; Marke `layout`). Regeln in `docs/ARCHITEKTUR.md`, Abschnitt Namensplaketten; das Redesign und die neuen Teile sind im Spiel noch nicht geprüft, Liste in `docs/RECHERCHE.md`.</sub>

### Gruppen-Knopf (Raid-Werkzeuge)

**Was es macht:** In einer Gruppe erscheint ein Knopf „Gruppe“ oder „Raid“ mit Mitgliederzahl und Rollen. Ein Klick öffnet eine Karte: Bereitschaftscheck, Rollenabfrage, Countdown, in Raid oder Gruppe umwandeln, Weltmarkierungen.

**Gut zu wissen:** Im Fensterstil „Plakat“ ist der Knopf keine runde Pille, sondern eine dunkle schräge Fläche über einem feinen Strich. Der Strich wird golden, solange die Karte offen ist. In der Karte stehen die Weltmarkierungen dann frei unter einer schrägen Linie, ohne Kästchen.

**Wo du es einstellst:** Gruppe und Raid, Abschnitt „Gruppen-Lasche“ (Group tab). Ausschalten bringt nach dem Neuladen Blizzards Lasche zurück.

**Gut zu wissen:** Manche Knöpfe darf nur der Leiter oder sein Helfer benutzen. Die Rollenabfrage ist im Moment ein offener Punkt, siehe unten.

<sub>**Für Claude:** `BoroUI/Modules/RaidControl/` (`RaidControl.lua`, `Card.lua`), Config `raidcontrol`.</sub>

### Fenster von Blizzard und anderen Addons (Skins)

Skin heißt: nur ein anderes Aussehen, die Funktion bleibt gleich.

**Was es macht:** Fast alle Fenster von Blizzard bekommen das BoroUI-Aussehen: Charakter, Talente, Zauberbuch, Taschen, Bank, Händler, Post, Quests, Gespräche, Weltkarte, Gruppensuche, Gilde, Kalender, Berufe, Auktionshaus, Einstellungen, Dialoge, Beute und mehr. Auch viele Addons: Questie, Details!, BigWigs, Baganator, Chattynator, Leatrix Maps, BugSack, RestedXP und weitere.

**Wo du es einstellst:**
- Blizzards Fenster (Blizzard's windows) → Blizzards Fenster: jedes Fenster einzeln an oder aus, mit Filter. Befehl: `/boro skins`.
- Blizzards Fenster → Charakter und Talente (Character and talents): neuer Aufbau des Charakterfensters, Design „Bühne“, Gegenstandsstufe und Qualitätsrand, Betrachten-Fenster, Talentfenster mit Übersicht.
- Aussehen für alles (Look of everything): Schriften, Kontur, Akzentfarbe, Deckkraft, Ecken, „Stil der Fenster“ (Wie bisher oder Plakat), dunkle Questtexte.
- `/boro skin add`: Das Fenster unter der Maus bekommt den Skin, auch aus fremden Addons.

**Stil der Fenster „Plakat“** (Poster): Er gilt für alle Fenster, die BoroUI gestaltet, und für BoroUIs eigene (Einstellungen, Designer, Dialoge, Kampfbericht). Du wählst ihn unter **Aussehen für alles**, danach neu laden.

![Dasselbe Fenster wie bisher und im Stil Plakat](handbuch/bilder/fensterstil.png)
*Links „Wie bisher“, rechts „Plakat“.*

- **Fläche:** dunkel und ohne Rahmen. Hast du für ein Fenster einen farbigen Rand gewählt (Akzent, Klasse), bleibt der.
- **Titel:** groß in Großbuchstaben, darunter eine Linie mit schrägen Enden.
- **Wichtige Zahl:** groß und golden rechts im Kopf. Im Charakterfenster und beim Betrachten ist es die Gegenstandsstufe, im Talentfenster die freien Punkte. Gibt das Spiel die Zahl gerade nicht frei, fehlt sie.
- **Reiter:** Wörter ohne Kasten. Unter dem gewählten liegt ein schräger goldener Strich. Im umgebauten Charakterfenster stehen die Reiter dafür unter dem Fenster.
- **Knöpfe und Eingabefelder:** Wörter über einer feinen Linie, die unter der Maus heller wird. Gefüllt ist nur der eine wichtige Knopf.
- **Listen und Menüs**, die aufklappen, behalten ihren Rand, damit sie sich vom Fenster abheben.

**Außerdem:** Blizzards Fenster lassen sich mit der Maus verschieben und merken sich ihren Platz (`/boro windows reset`, `/boro windows mod shift`). Das eigene **Beutefenster** stellst du unter **Komfort** ein.

**Gut zu wissen:** An- und Ausschalten wirkt meist nach dem Neuladen. Geschützte Fenster ändert BoroUI nur außerhalb des Kampfes. Unter Blizzards Fenstern gibt es auch „Baganator: im Titel nur den Vornamen zeigen“.

**Baganator:** In Baganator muss das Theme „Blizzard“ gewählt sein, dann legt BoroUI sein Aussehen darüber. Wie es aussieht, folgt „Stil der Fenster“:
- *Wie bisher:* ruhige Karte, der Name steht zwischen den Knöpfen, jeder Platz hat einen dunklen Kasten, Geld ist golden.
- *Plakat:* der Name groß über der schrägen Linie, Knöpfe und Reiter ohne Kasten, ein goldener Strich unter dem gewählten Reiter, Kategorienamen in Großbuchstaben, flache Plätze.

<sub>**Für Claude:** `BoroUI/Skins/` (je Datei ein Fenster oder eine Gruppe, Helfer `Common.lua`, `Window.lua`), Liste und Namen `Modules/Skins/Labels.lua`, `Modules/WindowMover/`, `Media/PosterHead.lua` (Kopf, Linie, Strich und Zahl im Stil Plakat; Knöpfe, Karten und Felder über `Theme:Plate` in `Media/Plate.lua`), Gegenstandsstufe im Kopf `Skins/CharacterExtras.lua` (`X.HeadLevel`), Baganator in `Skins/Baganator.lua` und `BaganatorHead.lua`. Config `baganator`, `skins`, `skinLook`, `look`, `windows`, `character`.</sub>

### Weltkarte

**Was es macht:** Zeigt auf der großen Karte Eingänge zu Dungeons und Raids, Namen der Nachbargebiete, Flugpunkte und Reisewege, deine Notizen und Koordinaten.

**Wo du es einstellst:** Karte und Quests (Map and quests) → Weltkarte (World map).

**Die wichtigsten Einstellungen:** was gezeigt wird, Größe der Schilder und der kleinen Karte, Notizen an oder aus.

**Das Bild:** Oben auf der Seite steht eine erfundene Karte. Eingänge, Namen, Flugpunkt und Schiff, Geistheiler, Schild, Notiz, eigener Punkt und Koordinaten lassen sich anklicken und führen zu ihren Einstellungen.

**Gut zu wissen:**
- Alt+Klick auf die Karte setzt eine Notiz. `/boro note <Text>` setzt eine an deinem Standort. Notizen gelten für das ganze Konto.
- `/boro way 45.2 61.8` setzt einen Wegpunkt, `/boro way clear` entfernt ihn.
- Ist Leatrix Maps geladen, zeichnet BoroUI manches nicht doppelt.

<sub>**Für Claude:** `BoroUI/Modules/WorldMap/`, Seite `WorldMapPage.lua`, Skins `WorldMap.lua`, `OpenMap.lua`. Config `worldmap`.</sub>

### Komfort: Händler, Lehrer, Gespräch

**Was es macht:** Kleine Helfer bei Händlern und NPCs.

**Wo du es einstellst:** Komfort (Comfort).

**Die wichtigsten Einstellungen:** Knopf „Plunder verkaufen“ oder automatisch verkaufen (Plunder = graue Gegenstände); automatisch reparieren (auf Wunsch aus der Gildenbank); Gespräch mit den Tasten 1 bis 9 und 0 wählen; „Alles lernen“ beim Klassenlehrer; eigenes Beutefenster, auch an der Maus; Skin für die Würfelrahmen.

Dazu der **Ruhemodus** (Rest mode): Außerhalb des Kampfes werden BoroUIs Teile durchscheinend. Ein Ziel oder die Maus holt sie zurück. Er ist am Anfang aus.

<sub>**Für Claude:** `BoroUI/Modules/Npc/`, `Modules/Loot/Loot.lua`, `Modules/Hud/RestMode.lua`; Seiten `ComfortPage.lua`, `NpcSection.lua`. Config `npc`, `restmode`.</sub>

### Verschieben und Bearbeitungsmodus

**Was es macht:** Im Bearbeitungsmodus ziehst du alle Teile von BoroUI an ihren Platz. Jedes hat einen Griff (engl. Mover), also einen Rahmen mit Namen.

**Wo du es einstellst:** `/boro unlock`, oder auf den Seiten der Knopf „Verschieben“ (Move). Auch **Allgemein** hat einen Abschnitt „Bearbeitungsmodus“.

**Bedienung:**
- Ziehen verschiebt. Umschalt beim Ziehen schaltet das Einrasten aus.
- Klick wählt ein Teil (goldener Rand) und öffnet ein kleines Einstellfeld daneben.
- Pfeiltasten: 1 Pixel, mit Umschalt 10. Taste H blendet einen Griff aus.
- Oben ist eine Leiste mit Raster, Einrasten, **Speichern** und **Verwerfen**.
- Im Menü der Leiste: „Plätze zurücksetzen“ und **Für diesen Bildschirm anordnen** (Arrange for this screen).

**Gut zu wissen:**
- Im Kampf pausiert der Modus.
- BoroUI hat seine eigene Bearbeitung. Die Plätze in Blizzards Edit Mode fasst BoroUI nicht an, außer beim Damage Meter und wo du es ausdrücklich wählst (z. B. „In Blizzards Layout schreiben“).
- Plätze können je Edit-Mode-Layout verschieden sein (`/boro layouts` zeigt sie).

<sub>**Für Claude:** `BoroUI/Core/Mover*.lua`, `Edit*.lua`, `Holder.lua`; `BoroUI_Options/Modules/Options/EditBar.lua`, `QuickSettings.lua`. Config `movers`, `moverOptions`, `moverLayouts`, `holders`. `Core/` nur durch die dafür vorgesehenen Agenten ändern.</sub>

### Profile und Basisprofile

**Was es macht:** Ein Profil speichert alle Einstellungen und Plätze. Jeder Charakter nutzt eines. Basisprofile sind fertige Vorlagen.

**Wo du es einstellst:** Profile (Profiles).

**Die wichtigsten Einstellungen:**
- **Dieses Profil** (This profile): umbenennen, zurücksetzen, neu anlegen (als Kopie oder leer).
- **Sicherungen** (Backups): BoroUI legt vor Zurücksetzen, Kopieren und Import eine Kopie an. Höchstens fünf je Profil. Du kannst sie zurückholen.
- **Wechseln und kopieren** (Switch and copy).
- **Profil je Spezialisierung:** Beim Wechsel bietet BoroUI das passende Profil an.
- **Import und Export** (Import and export): ein Profil als Text (beginnt mit `BORO1:`) weitergeben oder einfügen.
- **Basisprofile** (Base profiles): drei Reihen (Standard, BoroLite, BoroStyle) mit je drei Kacheln (Tank, Schaden, Heiler). „In Gebrauch“ steht auf deinem jetzigen, „Deine Rolle“ in der Spalte deiner Rolle.

Es gibt neun: drei Rollen mal drei Designs. Die **Rolle** bestimmt Aufbau und Inhalt, das **Design** das Aussehen.

| Design | Tank | Schaden | Heiler |
|---|---|---|---|
| **Standard:** schlichte, schlanke Fenster | „Tank“ | „Schaden“ | „Heiler“ |
| **BoroLite:** große Zahlen neben kräftigen schrägen Balken (hieß früher Plakat 1) | „BoroLite Tank“ | „BoroLite Schaden“ | „BoroLite Heiler“ |
| **BoroStyle:** sehr große Zahlen über feinen Strichen, große Aktionsknöpfe, dein Meter-Balken in Gold (hieß früher Plakat 2) | „BoroStyle Tank“ | „BoroStyle Schaden“ | „BoroStyle Heiler“ |

| Rolle | Was sie mitbringt |
|---|---|
| Tank | Bedrohung an allen Fenstern (auch an Ziel und Fokus), alle Debuffs am Ziel, eingehende Heilung, Bossfenster |
| Schaden | Deine Debuffs am Ziel, Zauberleisten für Ziel und Fokus, Gruppe am Rand |
| Heiler | Spieler und Ziel links neben der Figur, darunter Gruppe oder Raid als Raster, entfernbare Debuffs markiert, deine HoTs auf der Gruppe |

![Die neun Basisprofile](handbuch/bilder/basisprofile.png)
*So sieht jedes Basisprofil auf 2560 × 1440 aus. Dieselben Bilder stehen im Spiel auf den Kacheln, dort gerechnet für deinen Bildschirm.*

**Bildschirme:** Alle neun rechnen Plätze und Größen beim Wählen aus deinem Bildschirm. Geprüft sind 1920 × 1080, 2560 × 1440, 3840 × 1600 und 3840 × 2160 mit den üblichen UI-Skalierungen (automatisch, 0,64 bis 0,67 und 1,0). Änderst du später Auflösung oder Skalierung, wähle das Basisprofil noch einmal.

**Gut zu wissen:**
- BoroLite und BoroStyle legen ein **neues** Profil an. Dein jetziges bleibt. Gibt es das Profil schon, sichert BoroUI es vorher.
- Ein älteres Profil mit dem Namen „Plakat“ oder „Plakat 2“ bleibt unverändert und gilt als „BoroLite Schaden“ oder „BoroStyle Schaden“.
- BoroLite und BoroStyle setzen nicht: Platz und Größe von Blizzards Meter, das Einschalten weiterer Leisten in den Spieloptionen, fremde Addons und Spieleinstellungen.
- Wählst du Tank, Schaden oder Heiler aus der Reihe Standard, stellt BoroUI auch Blizzards Damage Meter an (wenn Details! nicht da ist) und gibt Details! und Questie passende Plätze.
- Nur auf Bildschirmen, die schmaler sind als 16:9 (z. B. 4:3), schiebt BoroUI Teile der Reihe Standard auseinander. „Für diesen Bildschirm anordnen“ setzt sonst die Plätze des Basisprofils zurück.
- BoroLite und BoroStyle geben auch dem Beutefenster und der Haltbarkeitsfigur einen festen Platz.
- Chat und Damage Meter gehören Blizzard: ihre Größe rechnet BoroUI nicht um.

<sub>**Für Claude:** `BoroUI_Options/Modules/Welcome/` (`Welcome.lua` mit `W.PRESETS`, `StartProfile.lua`, `StartHealer.lua`, `StartPoster.lua` = BoroLite, `StartPoster2.lua` = BoroStyle, `StartRoles.lua` = Rollen und Bildschirmgröße), Kacheln `Modules/Options/ProfileTiles.lua`, `BoroUI/Core/Profiles.lua`, `Backups.lua`, `MoverFit.lua`; Seiten `ProfilesPage.lua`, `ProfileBackups.lua`. Gespeichert in `BorometerDB`.</sub>

### Allgemein

**Wo:** Allgemein (General).

Größe der ganzen Oberfläche (UI-Skalierung, UI scale: Blizzards Regler, pixelgenau oder fester Wert), Sprache („Wie das Spiel“), Größe des Einstellungsfensters, Bearbeitungsmodus, Blizzards Teile (was BoroUI ausblendet) sowie Befehle und Diagnose.

<sub>**Für Claude:** `BoroUI/Modules/UIScale/`, `Options/GeneralPage.lua`, `ToolsPage.lua`, `BlizzardPage.lua`. Config `uiscale`, `general`, `hide`.</sub>

## Das Design

**Glühendes Metall:** dunkle, warme Flächen wie Bronze, helle Schrift und ein Bernstein-Gold, das wenig vorkommt. Schriften: **Anton** für Zahlen und Überschriften, **Source Sans 3** für Text.

**Die Glut-Regel:** Gold bedeutet etwas. Es steht nur auf
1. Zahlen,
2. der Auswahl (was gerade gewählt ist),
3. dem einen „heißen“ Knopf, der dich weiterbringt.

Zwei bestellte Ausnahmen:
- Die schräge Fahne der Chat-Reiter im Plakat-Stil (Chattynator) hat eine schmale goldene Kante. Fenster und Tooltip haben keine Fahne mehr; die Kante des Tooltips trägt die Farbe der Einheit oder des Gegenstands, nie Gold.
- „Eigene Zeile in Gold“ im Damage Meter füllt deinen Balken golden (nur im Zeilen-Design Plakat).

**Plakat + Klinge:** Keine Kästen, große Zahlen, schräge Schnitte wie eine Klinge. Es gibt zwei Spielarten:
- **Plakat 1:** kräftiger Balken, Zahl daneben, Name im Balken.
- **Plakat 2:** sehr große Zahl oben, Name und Klasse darunter, Leben als feiner Strich.

Dazu passend: Zauberleiste, Gruppe, Raid (eigene Kacheln), Meter-Zeilen, schräge Aktionsknöpfe und Buffs, Tooltip, XP als Linie, schräge Minimap, Quest-Tracker und Fensterstil. Jedes lässt sich einzeln ein- und ausschalten.

## Wenn etwas nicht stimmt

1. **Fehler sichtbar machen:** `/console scriptErrors 1`. Dann zeigt das Spiel Fehlermeldungen an. Ausschalten mit `0`.
2. **Neu laden:** `/rl` oder `/reload`. Bei neuen Bilddateien das Spiel ganz neu starten.
3. **Bericht kopieren:** `/boro status`. Er enthält Version, Spiel, Auflösung, Module, Einstellungen und letzte Fehler, ohne Namen.
4. **Nur die Plätze sind falsch:** `/boro resetpos` (zweimal) oder „Für diesen Bildschirm anordnen“.
5. **Einstellungen sind durcheinander:** Unter Profile eine **Sicherung** zurückholen. Sonst `/boro reset` (zweimal). Das setzt das Profil auf die Vorgaben zurück.
6. **Ein Teil stört:** auf der Übersicht ausschalten oder `/boro module <Name> off` (`/boro modules` listet die Namen).

**Was BoroUI bewusst nicht anfasst:**
- Blizzards eigene Plätze im Edit Mode (außer beim Damage Meter und wo du es selbst wählst).
- Fremde Addons: nur Aussehen, und ein paar Plätze bei der Wahl eines Basisprofils (Details!, Questie).
- Spieleinstellungen (CVars, das sind versteckte Schalter des Spiels): nur wenige und nur wenn du es wählst oder ein Teil sie braucht, z. B. das Meter beim Basisprofil, Dungeoneingänge auf der Karte, Chat-Schalter und der Kontrast der Questtexte.
- Deine Tastenbelegung.

## Wörterbuch

- **Skin:** nur ein neues Aussehen für ein Fenster, die Funktion bleibt.
- **Profil:** ein gespeicherter Satz aller Einstellungen und Plätze.
- **Mover (Griff):** der Rahmen, mit dem du ein Teil im Bearbeitungsmodus verschiebst.
- **Kampfsperre:** Im Kampf erlaubt das Spiel Addons nicht, bestimmte Fenster zu ändern. BoroUI holt es nach dem Kampf nach.
- **Geheime Werte:** Im Kampf darf ein Addon manche Zahlen anzeigen, aber nicht lesen oder damit rechnen.
- **Aura:** ein Buff (gut) oder Debuff (schlecht) auf einer Figur.
- **Edit Mode:** Blizzards eigener Bearbeitungsmodus für seine Fenster.
- **Taint:** Wenn ein Addon etwas von Blizzard „anfasst“ und das Spiel danach eine Aktion blockiert („Aktion blockiert“).

## Stand und offene Punkte

**Stand: 31.12.2026.** Version 0.1.0 (in Arbeit).

**Noch nicht im Spiel geprüft** (Auswahl, Einzelheiten in `docs/RECHERCHE.md` und `CHANGELOG.md`):
- Die Namensplaketten, ganz: Fehler und Taint im Kampf, Klicken auf Plaketten, Verhalten in Dungeons und Raids.
- Die Plakat-Teile der Stufe 2 und die neun Basisprofile auf den vier Auflösungen. Plakat 2 in Gruppe und Einheitenfenstern.
- Fensterstil Plakat in der neuen Form ohne Fahne (alle Fenster), Plakat-Tooltip, schräge Aura-Symbole, XP als Linie, schräger Quest-Tracker und Minimap.
- Einheitenfenster, Zauberleisten, Meter-Zeilen und Namensplaketten im Bild der Einstellungsseite (Bild, Karte, Liste der Teile), das eigene Beutefenster und das eigene Mikromenü, der neue Talent-Reiter, der Bearbeitungsmodus.
- Der Kampfbericht: wann Blizzard die Zahlen nach dem Kampf freigibt, Platz in der Gruppe, Namen der Gegner in Instanzen.
- Viele ältere Skins. Die Punkte stehen Abschnitt für Abschnitt in `docs/RECHERCHE.md`.

**Bekannte offene Wünsche:**
- Die Rollenabfrage (Role Check) reagiert nicht.
- Offene Frage: Sollen neutrale Ziele im Kampf rot werden?
- Die Kachel „Action bars“ der Übersicht sagt wenig aus.
