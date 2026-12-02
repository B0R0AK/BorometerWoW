# Recherche: WoW Retail API (Midnight, Patch 12.1.5, TOC 120105)

> **Umfang geändert (2026-10-17):** Aus dem UI-Projekt BoroFrame ist das Damage-Meter-Addon **Borometer** geworden. Abschnitte zu Unit Frames, Auren, Cooldown Manager, Boss-Timeline, Nameplates und Fenster-Skins bleiben als geprüftes API-Wissen stehen, gehören aber nicht mehr zum Umfang. Maßgeblich für Borometer: Abschnitt „Damage Meter“ und `docs/ARCHITEKTUR.md`.

Stand: 2026-10-17. **Nichts davon wurde im Spiel getestet.**

## Quellen und ihr Gewicht
1. **warcraft.wiki.gg** (gelesen): `Secret_Values`, `Patch_12.0.0/12.0.5/12.0.7/12.1.0/12.1.5 API_changes`, Einzelseiten `API:…`. Maßgeblich.
2. **Blizzards UI-Code** (`Gethe/wow-ui-source`) und **BigWigs-Quellcode** (`BigWigsMods/BigWigs`): gelesen für Frame-Namen und die Timeline-Anbindung. Maßgeblich für das, was der Code tut.
3. **WoWUIBugs** (Issue-Tracker): nur Titel gelesen.
4. Community-Referenzen (`Amadeus-/WoWAddonDevGuide`, `DennysOliveira/wow-addon-dev`): teils KI-erzeugt, **widersprechen dem Wiki** (siehe unten). Nur als Wegweiser.

## Korrekturen gegenüber der ersten Fassung
| Annahme (Community-Guide) | Befund (Wiki/Code) |
|---|---|
| Interface 120005 | **120105** (12.1.5, 21.09.2026) |
| Secrets dürfen nicht verkettet/formatiert werden | **Verketten und `string.format` sind erlaubt**, das Ergebnis bleibt geheim. Verboten: Arithmetik, Vergleiche, `#`, Indizieren, Schlüssel, Aufruf |
| `C_EncounterTimeline.GetUpcomingEvents`, `GetCurrentPhase`, `GetPhaseInfo` | gibt es nicht. Real: `GetEventList`, `GetSortedEventList`, `GetEventInfo`, `GetEventState`, `GetEventTimeRemaining`, `GetEventTimer`, `GetTrackList`, `SetViewType` … |
| BigWigs-Anbindung unbekannt | geklärt: BigWigs liest die Blizzard-Timeline und sendet `BigWigs_StartBar`/`Pause`/`Resume`/`Stop`; eigene Optik über `BigWigsAPI:RegisterBarStyle` |
| `AbbreviateNumbers` mit eigener Tabelle | Signatur stimmt (`AbbreviateNumbers(n, {breakpointData=…})`), seit 12.0.5 gibt es den sanktionierten `C_StringUtil.CreateAbbreviatedNumberFormatter()`; wir nutzen ihn |
| `UnitHealthPercent` liefert nie Secrets | Ergebnis geheim nur, wenn die übergebene **Kurve** geheim ist (`SecretWhenCurveSecret`) |
| Nur Kampf macht Secrets | Auslöser sind "Secret Predicates": Kampf, Begegnung, M+, PvP-Match, Instanzkarten, Unit-Identität, Aura-/Cooldown-Zustand. Test im Spiel erzwingbar (siehe unten) |

## Neu verstanden, wirkt auf den Code
- **Secret Aspects / Anker:** `StatusBar:SetValue(secret)` macht Position und Maße der Bar und aller daran verankerten Regionen geheim. Wir lesen nie Maße oder Punkte von Bars. `FontString:SetText(secret)` macht `GetText()` geheim.
- **Test ohne Kampf:** `/console addonCombatRestrictionsForced 1` (außerdem `addonEncounterRestrictionsForced`, `addonChallengeModeRestrictionsForced`, `addonPvPMatchRestrictionsForced`, `addonMapRestrictionsForced`, `addonChatRestrictionsForced`). Das ersetzt Puppen-Tests im Kampf.
- **Boss-Timeline:** `SetViewType(Enum.EncounterTimelineViewType.None)` ist ausdrücklich für Addons, die die Anzeige übernehmen. Pro Event liefert `GetEventTimer(id)` ein Duration-Objekt, das direkt in `StatusBar:SetTimerDuration` geht (kein Lua pro Frame).
- **12.1.5:** deprecated Fallbacks entfernt (`GetItemInfo`, `GetItemCount`, `IsEquippedItem`, `GetCoinText` … nur noch über `C_Item.*`, `C_CurrencyInfo.*`). Neu `CreateFrameWithOptions`, `GetScriptBucketThrottleLimits`, `C_UnitAuras.GetAuraCasterGUID`, `GetRefreshCarryOverDuration`, Nameplate-CVars `nameplateTopInset/BottomInset/MotionSpeed`.
- Frame-Namen geprüft: `EncounterTimeline`, `CriticalEncounterWarnings`/`MediumEncounterWarnings`/`MinorEncounterWarnings`, `DamageMeter`, `EssentialCooldownViewer`, `UtilityCooldownViewer`, `BuffIconCooldownViewer`, `BuffBarCooldownViewer`, `CooldownViewerSettings`.

## Cooldown Manager (V07, Blizzards Code 12.1.5 Build 70448 gelesen)
- `Blizzard_CooldownViewer.toc` hat kein `LoadOnDemand`, hängt an `Blizzard_EditMode`. Das Modul hakt trotzdem auch über `ADDON_LOADED` ein, falls es später lädt.
- Edit Mode ersetzt auf jedem Viewer `SetPoint`, `ClearAllPoints`, `SetScale` durch Lua-Overrides (`EditModeSystemMixin:OnSystemLoad`), die Snap-Zustand schreiben und `EditModeManagerFrame:OnEditModeSystemAnchorChanged()` aufrufen. Aufruf aus Addon-Code taintet Edit Mode. Deshalb bewegt BoroFrame den Viewer nie, sondern verankert die Items an einem eigenen Halter-Frame (`ns.Mover`).
- In Standardposition hängen Essential, Utility und BuffIcon im `BottomManagedFrameContainer` (Reparent + Layout durch Blizzard). BuffBar nicht.
- Jeder Relayout-Weg (`RefreshLayout`, `OnShow`, Edit-Mode-Einstellungen) endet in `GridLayoutFrameMixin:Layout` am Viewer. Ein `hooksecurefunc(viewer, "Layout", …)` reicht. Item-Mixins werden nicht gehakt (Aura-Kette, Taint-Gefahr laut Community-Guide).
- Blizzard setzt die Swipe-Farbe bei jedem Refresh neu (`RefreshSpellCooldownInfo`), Swipe-Textur und Countdown-Font nur einmal (`OnLoad`).

## Damage Meter (`C_DamageMeter`), geprüft gegen das Wiki
- Funktionen: `IsDamageMeterAvailable`, `GetAvailableCombatSessions`, `GetCombatSessionFromType/FromID(sessionType|sessionID, meterType)`, `GetCombatSessionSourceFromType/FromID(…, sourceGUID, sourceCreatureID)`, `GetSessionDurationSeconds`, `ResetAllCombatSessions`.
- Sitzung: `combatSources[]`, `maxAmount`, `totalAmount`, `durationSeconds`; **`SecretWhenInCombat`**. Quelle: `sourceGUID` (bedingt geheim), `sourceCreatureID`, `name` (bedingt geheim), `totalAmount`, `amountPerSecond`, `deathTimeSeconds`, `sourceDisplayType` (Ally/Enemy), `factionGroup`; nie geheim: `classFilename`, `specIconID`, `isLocalPlayer`, `classification`, `deathRecapID`.
- Quellen-Detail: `combatSpells[]` mit `spellID`, `totalAmount`, `amountPerSecond`, `overkillAmount`, `isAvoidable`, `isDeadly`, `creatureName`, `combatSpellDetails` (Einheit, Klasse, Pet/Mob, Menge).
- Enums: `DamageMeterSessionType` (Overall, Current, Expired), `DamageMeterType` (DamageDone, Dps, HealingDone, Hps, Absorbs, Interrupts, Dispels, DamageTaken, AvoidableDamageTaken, Deaths, EnemyDamageTaken).
- Events: `DAMAGE_METER_COMBAT_SESSION_UPDATED(type, sessionID)`, `DAMAGE_METER_CURRENT_SESSION_UPDATED`, `DAMAGE_METER_RESET`.
- Folge: Auswertung nach dem Kampf ist mit Klartext möglich, Live im Kampf nur über Engine-Widgets.

**Im Spiel zu klären (Borometer):** (a) kommen `combatSources` bereits nach Betrag sortiert, auch im Kampf? (b) ab wann sind die Werte nach dem Kampf Klartext, direkt nach `PLAYER_REGEN_ENABLED` oder erst nach `DAMAGE_METER_CURRENT_SESSION_UPDATED`? (c) bleiben `name` und `sourceGUID` in Instanzen/PvP auch nach dem Kampf geheim (dann nur Klasse und Spezialisierung anzeigbar)? (d) was liefert `Overall` über mehrere Kämpfe, und wie lange hält Blizzard Sitzungen vor (Grenze für Verlauf)? (e) `Deaths`: was bedeutet `deathRecapID`, gibt es einen Zugriff auf den Bericht?

## Bekannte Blizzard-Bugs (WoWUIBugs, nur Titel gelesen)
| Issue | Befund | Betrifft |
|---|---|---|
| #884 | Cooldown-Manager: Debuffs auf dem Ziel brechen bei zweimaligem Zielwechsel im selben Frame | V07 |
| #875 | Cooldown Manager verfolgt Blutungen nicht | V07 |
| #881 | Nameplate-Debuffs: Dauerzahlen brechen nach 60 s | V10, V03 |
| #834 | `UnitChannelInfo`/`UnitChannelDuration` falsch bei Strahl des Frosts | V02 |
| #420 | `UnitPartialPower` für Beschwörer-Essenzen defekt | V04 |
| #888 | Aktionsleisten tainten, wenn Addon-Code sie im Kampf zeigt/versteckt | V14 |
| #876, #826, #811 | Taint in Chat-Eingabe, Dropdowns, Tooltip-Layout | V13d, V13f |
| #803 | Scrolling Combat Text kann tainten | – |

## Offen / im Spiel prüfen
| # | Frage | Vorhaben |
|---|---|---|
| 1 | Hat ein frischer `AbbreviatedNumberFormatter` brauchbare Standard-Schwellen, oder braucht er `SetBreakpoints(GetDefaultAbbreviationBreakpoints())`? Rundung prüfen | Unit Frames |
| 2 | Blizzard-Unit-Frames per `SetParent(hidden)` + `UnregisterAllEvents` ohne Taint, auch mit Edit Mode | Unit Frames |
| 3 | `SecureUnitButtonTemplate` mit `*type2 = "togglemenu"` in 12.1 | Unit Frames |
| 4 | `StatusBar:SetValue(secret, interpolation)` mit Smoothing: sichtbar sauber bei Boss-Frames (Max-Leben geheim)? | Unit Frames |
| 5 | Timeline: Verhalten von `SetViewType(None)` mit BigWigs-Modus `enhanced`; wann liefert BigWigs eigene Bars (`useCustomTimers`) statt Blizzard-Events | V08, V09 |
| 6 | Cooldown-Viewer-Frames skinnen/verschieben ohne Taint (Items am Halter, Viewer unberührt); sind Items in Standardposition im Kampf geschützt (`IsProtected`)? | V07 |
| 7 | Damage-Meter-Fenster: Skin reicht, oder eigene Darstellung nötig; `sourceGUID` ab 12.1.5 teils geheim | V11 |
| 8 | Party/Raid: Tokens, Namen und Klassenfarbe unter den Unit-Identity-Regeln | V05, V06 |
| 9 | Auren laufen über `AuraContainer` (`CustomAuraContainerTemplate`, `AddAuraGroup`), weil seit 12.1.0 die Instanz-ID-APIs von `C_UnitAuras` bei geheimen Auren einen Lua-Fehler werfen und `UNIT_AURA` komplett geheim ist (Quelle: `Patch_12.1.0/API_changes/notes`, PTR 3). Prüfen: Container als Kind eines `SecureUnitButton` ohne Taint, Dauertext statt Cooldown-Zahlen (Bug #881), `UpdateAllAuras` bei Zielwechsel im Kampf | V03 |
| 10 | `GetScriptBucketThrottleLimits`: was begrenzt Blizzard für Addon-Skripte, und wie nutzt der Scheduler das | Core |
| 11 | Raidfenster (02.12.2026, Annahmen aus `SecureGroupHeaders.lua` der Forever-Quelle, nicht im Spiel geprüft): `SecureGroupHeaderTemplate` mit `template = "SecureUnitButtonTemplate"` baut Kinder auch in 12.x; negatives `startingIndex` erzeugt alle fünf Kinder je Gruppe außerhalb des Kampfes; `initialConfigFunction` darf `SetWidth/SetHeight/SetAttribute` und `self:GetParent():CallMethod("BoroChild")` | Raid |
| 12 | Raidfenster: `OnAttributeChanged` (Attribut `unit`) feuert für Addon-Hooks, wenn der Header im Kampf Einheiten umsetzt; `RegisterUnitEvent`, `SetAlpha`, Balken und Texte auf den Kindern im Kampf ohne `ADDON_ACTION_BLOCKED`. Bleibt das Attribut gleich, während der Spieler dahinter wechselt, greift der Durchlauf bei `GROUP_ROSTER_UPDATE` | Raid |
| 13 | Raidfenster: Darf ein Addon `AuraContainer:SetUnit` und `C_UnitAuras.AddPrivateAuraAnchor` im Kampf aufrufen? BoroUI nimmt wie bisher an: nein. Wechselt die Einheit eines Raidfensters im Kampf, werden seine Auren, Färbungen und privaten Auren deshalb bis zum Kampfende ausgeblendet (statt die eines anderen Spielers zu zeigen). Geht es doch, sofort umbinden | Raid |
| 14 | Raidfenster: `CompactRaidFrameContainer` (und mit „in der Gruppe“ `CompactPartyFrame`) per `SetParent(hidden)` + `UnregisterAllEvents` + Alpha 0 ohne Taint, auch mit Edit Mode und der Raid-Steuerung (`CompactRaidFrameManager` bleibt unberührt: Markierungen, Bereitschaftscheck, Rollen) | Raid, RaidControl |
| 15 | Raidfenster: `GetNumGroupMembers()` im Raid nie geheim (Stufenwahl); Rollen-Sortierung über `groupBy = "ASSIGNEDROLE"`; Last bei 40 Spielern (120 AuraContainer für Auren und Debuff-Färbung, private Auren, Aggro-Durchlauf alle 0,1 s) unter dem Ziel aus `wow-performance` | Raid |
| 16 | Auren-System (02.12.2026): `AuraContainer:SetEnabled(false)` meldet die Unit-Ereignisse des Containers ab (so gelesen in `Blizzard_AuraContainer.lua`: `SetEnabled` ruft `UpdateEventRegistrations` und `UpdateAllAuras`) und ist für `CustomAuraContainerTemplate` von Addon-Code aus aufrufbar, außerhalb des Kampfes ohne Taint. BoroUI „löst“ einen Container so (dazu `Hide` am Halter); `SetUnit(nil)` gibt es nicht (`assert(type(unitToken) == "string")`). Prüfen: Aura aus- und wieder einschalten, Symbole kommen ohne `/reload` zurück, kein Lua-Fehler | OwnFrames |
| 17 | Auren-System: Ein Container, der erst entsteht, wenn die Raid-Kachel eine Einheit hat (statt beim Anmelden an `none`), zeigt die Auren sofort (erste Füllung über `SetUnit` + `AddAuraGroup`). Kachel, die ihre erste Einheit im Kampf bekommt: Auren erst nach dem Kampf (wie bisher beim Einheitenwechsel, Punkt 13) | OwnFrames |
| 18 | Auren-System: Aura-Symbole in der Kachel (Seite „Innen“, Raid) sind `EnableMouse(true)` (Tooltip, Zauber-ID); der alte Zeichenweg der Gruppe setzte das nicht ausdrücklich. Prüfen: Klick auf ein Symbol in der Kachel wählt weiter das Mitglied (sonst Maus an Symbolen in Kacheln abschalten) | OwnFrames |
| 19 | Auren-System: Übernahme alter Profile (Migration 3): Seite „Oben“ lässt Platz wie vorher, „Innen“ sitzt in denselben Ecken (Debuffs unten links, Buffs oben rechts), mehrere Reihen neben dem Fenster beginnen an der Ober- bzw. Unterkante; Raid-Kacheln eine Reihe mit höchstens drei Symbolen. Mit einem Profil von vor dem Umbau vergleichen | OwnFrames |
| 20 | Auren-System: Last im 40er-Raid. Erwartet: je Kachel höchstens ein Container je Art, die an ist (Debuffs, Buffs, Debuff-Färbung), keiner an Kacheln ohne Spieler; `/boro bars` und Addon-CPU vergleichen (Punkt 15 nannte 120 Container) | OwnFrames |
| 21 | Verschiebemodus wie Edit Mode (02.12.2026), Layouts: `C_EditMode.GetLayouts()` ist aus Addon-Code ohne Fehler und ohne Taint aufrufbar und liefert jedes Mal eine frische Tabelle (in der API-Doku ohne Einschränkung, belegt). `activeLayout` zählt Blizzards Presets mit (belegt in `EditModeManager.lua`: `UpdateLayoutInfo` stellt die Presets voran, `GetActiveLayoutInfo` indiziert diese Liste). Annahme, nur im Spiel prüfbar: die Zahl der Presets ist `Enum.EditModePresetLayouts` (2: Modern, Classic), auch in Forever; `layoutType` 2 = Charakter. Prüfen: Layout im Edit Mode wechseln, BoroUI-Plätze wechseln mit; `/dump C_EditMode.GetLayouts().activeLayout` gegen die Auswahl | Mover |
| 22 | Layouts: Feuert `EDIT_MODE_LAYOUTS_UPDATED` bei jeder Layoutwahl im Edit Mode, beim Speichern, Umbenennen, Löschen und beim Login nach `PLAYER_LOGIN`? Beim Spezwechsel liest Blizzards Manager die Layouts in `PLAYER_SPECIALIZATION_CHANGED` selbst (belegt), BoroUI tut dasselbe für `player`. Prüfen: Layout je Spezialisierung, Spez wechseln; Login mit einem anderen Charakter auf demselben BoroUI-Profil (Plätze des dortigen Layouts, kein sichtbarer Sprung nach dem Ladebildschirm); liefert `GetLayouts()` schon bei `PLAYER_LOGIN` das aktive Layout? | Mover |
| 23 | Layouts: Umbenennen im Edit Mode behält die Plätze (erkannt als „ein Schlüssel weg, einer neu, gleicher Typ“ innerhalb einer Sitzung). Prüfen: Layout umbenennen, kopieren (neues Layout übernimmt die aktuellen Plätze), löschen (Blizzard wechselt das Layout, BoroUI auch); Kampf während eines Wechsels (geschützte Rahmen folgen nach dem Kampf) | Mover |
| 24 | Auswahl: `GLOBAL_MOUSE_DOWN` feuert für Addons bei jedem Klick, auch in die Welt und auf Blizzards Auswahlkästen; `GetMouseFoci()` liefert dabei den Rahmen unter der Maus (in die Welt: `WorldFrame` oder nichts). Lesen von `system` und `Selection` an Blizzards Systemrahmen taintet nichts (nur Lesen). Prüfen: Klick in die Welt, auf ein Blizzard-System, auf ein BoroUI-Klappmenü (Auswahl bleibt), auf Namensplaketten (verbotene Rahmen, kein Fehler); `taint.log` nach einem Edit-Mode-Besuch mit Auswahl | Mover |
| 25 | Auswahl: `OnMouseUp` kommt auch nach einem Ziehen (BoroUI merkt sich das Ziehen ab `OnMouseDown`, beide Reihenfolgen sind abgedeckt). Esc: Der Tastenfänger hält Esc nur mit Auswahl zurück (`SetPropagateKeyboardInput(false)`); danach schließt Esc den Verschiebemodus bzw. Blizzards Edit Mode wie bisher. Prüfen: Esc mit und ohne Auswahl, im Edit Mode mit gleichzeitig gewähltem Blizzard-System (Blizzards Dialog und BoroUIs Feld überdecken sich nicht störend?) | Mover |
| 26 | Einstellfeld: Bleibt ein an den Griff verankertes, auf den Schirm geklemmtes Fenster (`SetClampedToScreen`) beim Ziehen im Bild? BoroUI rechnet Seite und Höhe selbst (`QuickSettings.Beside`), die Klemme ist nur die zweite Sicherung. Prüfen: Element an alle vier Ränder und in die Ecken ziehen, mit Pfeiltasten an den Rand, bei UI-Skalierung unter 0,65 | QuickSettings |
| 27 | Einrasten an Blizzard: `EditModeManagerFrame.registeredSystemFrames` ist eine einfache Liste (belegt: `RegisterSystemFrame` hängt an), Lesen taintet nicht. `IsVisible`, `GetEffectiveAlpha`, `GetRect`, `GetEffectiveScale` ersetzt Edit Mode nicht (belegt: `OnSystemLoad` ersetzt nur `SetPoint`, `ClearAllPoints`, `SetScale`, `SetShown`, `Hide`). Annahme, nur im Spiel prüfbar: `GetRect` liefert für geschützte Rahmen außerhalb des Kampfes Klartext; Rahmen mit geheimer Verankerung liefern Secrets (werden ausgelassen, kein Fehler). Prüfen: an Spielerfenster, Aktionsleiste, Minimap, Chat, Damage Meter einrasten, im Edit Mode und in „Rahmen verschieben“; `taint.log` und `specIconID`-Fehler am Damage Meter danach; mit `addonCombatRestrictionsForced 1` kein Lua-Fehler beim Ziehen | Mover |
| 28 | Einrasten: Rahmen, die BoroUI ersetzt hat, deren leere Blizzard-Kästen der Edit Mode aber zeigt (Aktionsleisten 2–8), sind Einrastziele, solange sie sichtbar sind und Alpha über 0 haben. Stört das? Hilfslinien: Strata `TOOLTIP`, 1 Pixel, Gold; lesbar über heller Welt? Last beim Ziehen mit ~60 Zielen (ein `OnUpdate` nur während des Ziehens) | Mover |
| 29 | Edit-Mode-Skin (02.12.2026), Taint: BoroUI schreibt nichts in die Tabellen von `EditModeManagerFrame`, `EditModeSystemSettingsDialog`, den Layout-Dialogen und ihren Kindern (kein Feld, kein `hooksecurefunc`, kein `HookScript`, kein `SetScript`; im Smoke-Test mit Stellvertreter-Rahmen geprüft, die jeden Schreibzugriff zählen). Belegt aus `LayoutFrame.lua`: `ResizeLayoutMixin:Layout` misst alle Kinder **und Regionen** und liest `ignoreInLayout`/`layoutIndex` von ihnen; deshalb legt der Skin an Layout-Rahmen (Manager, System-Dialog, Kästchen-Zeilen, `AccountSettings`, `Expander`) weder Regionen noch Kinder an. Die Karte ist ein eigener Rahmen unter `Border` (kein Layout-Rahmen, von Blizzard selbst `ignoreInLayout`). Nur im Spiel prüfbar: Edit Mode öffnen, Layout wechseln, speichern, System wählen, Regler ziehen, „Expand options“, danach Kampf mit Blizzards Damage Meter: kein „tainted by 'BoroUI'“, kein `ADDON_ACTION_BLOCKED` | Skins/EditMode |
| 30 | Edit-Mode-Skin, Ebenen: Die Karte liegt eine Frame-Ebene unter dem Fenster (`GetFrameLevel() - 1`, mindestens 0), Titelband und Karte auf derselben Ebene. Annahme: Blizzards Titel und Beschriftungen (Regionen des Fensters selbst) liegen darüber und das Titelband über der Kartenfläche. Prüfen: Titel, „Layout:“ und alle Kästchen lesbar; Karte beim System-Dialog (Ebene 200) und bei den Layout-Dialogen (Ebene 100) hinter dem Inhalt, auch nachdem Blizzard den Dialog angehoben hat | Skins/EditMode |
| 31 | Edit-Mode-Skin, „Save“ in Gold: Der Knopf bekommt eine Normal-Textur (Gold) und eine leere Disabled-Textur (`SetNormalTexture`/`SetDisabledTexture`, Schrift über die Font-Objekte des Knopfs). Annahme: Der Client zeigt die Normal-Textur nur bei aktivem Knopf und die Disabled-Textur sonst; gedrückt ohne Pushed-Textur bleibt die Normal-Textur. Prüfen: „Save“ ohne Änderungen ruhig, nach einer Änderung gold mit dunkler Schrift, gedrückt weiter gold; ebenso „Accept“ in den Layout-Dialogen (erst mit Namen) und „Save and Exit“ | Skins/EditMode |
| 32 | Edit-Mode-Skin, Neu-Malen: Blizzard setzt Schrift und Farbe selbst neu (belegt: `EditModeCheckButtonMixin:UpdateEnabled` ruft `Label:SetFontObject` bei jedem `OnShow`; `WowStyle1DropdownMixin:OnButtonStateChanged` ruft `Text:SetTextColor`). Ohne Hook malt BoroUI auf `EditMode.Enter`, ein Bild später und ein Bild nach jedem `GLOBAL_MOUSE_DOWN`/`GLOBAL_MOUSE_UP`, solange der Edit Mode offen ist. Prüfen: Flackern beim Öffnen und beim Aufklappen von „Expand options“ (ein Bild Blizzard-Schrift?); Text des Layout-Menüs wird unter der Maus weiß und erst beim nächsten Klick wieder gedämpft; Zeilen des System-Dialogs beim ersten Erscheinen (Pools); nach Tastatureingaben (Esc, Tab) gibt es kein Neu-Malen | Skins/EditMode |
| 33 | Edit-Mode-Skin, Optik: Schließen-Knopf (32 × 32 an der Ecke, „×“ mittig, Hover als kleine goldene Fläche), „i“-Knopf (entsättigt, sitzt weiter halb außerhalb der Karte), Regler (Rauten-Daumen, Pfeile), Scrollleiste der aufgeklappten Optionen, Eingabefeld und Import-Feld (ohne goldenen Fokusring, weil kein Hook). Blizzards `Label`-Breiten sind für Blizzards Schrift gesetzt: werden Beschriftungen abgeschnitten (deutscher Client)? | Skins/EditMode |
| 34 | BoroUI-Feld im Edit Mode: hängt mit `TOPLEFT`/`TOPRIGHT` an den unteren Ecken von `EditModeManagerFrame` (nur Ankerziel, `IsShown` gelesen). Belegt: `EditMode.Enter` feuert aus `OnShow` des Fensters (`EnterEditMode`), „Expand options“ ändert nur die Höhe (`Layout`), Ziehen setzt den Anker des Fensters neu. Prüfen: Feld gleich breit (510), zieht beim Verschieben mit, rutscht beim Aufklappen nach unten; bei UI-Skalierung 1,0 und aufgeklappten Optionen kann das Feld unten aus dem Bild ragen (Blizzards Fenster klemmt nur sich selbst an den Schirm) – stört das, braucht es ein Einklappen? Kein Taint durch die Verankerung an Blizzards Fenster; nach dem Verlassen bleibt kein Anker (`ClearAllPoints`) | Options/EditDock |
| 35 | Griff-Gruppen: Die Kästchen wirken nur im Edit Mode (das Feld mit den Schaltern gibt es nur dort); „Rahmen verschieben“ zeigt alle Griffe. Ist das verständlich, oder soll die Wahl auch dort gelten? Ausgeblendete Griffe sind versteckte Rahmen: kein Klick, kein Einrastziel, keine Auswahl. Einteilung: `Unit_` (auch Klassenressource, Raid), `CastBar_`, `ActionBar`, `PlayerAuras_`, Minimap und Quest-Tracker, `Holder_` (auch Mikromenü, Chat, Meter), Rest (Erfahrungsbalken, Gruppen-Steuerung) | Mover |
| 36 | Weniger Griffe: kein Griff für eine freie Zauberleiste oder Klassenressource, die aus ist; für die Gruppenfenster bei „Raidfenster auch in der Gruppe“; für Aktionsleisten, die BoroUI nicht anordnet; für Elemente, deren Modul oder Hauptschalter in dieser Sitzung abgeschaltet wurde (greift beim nächsten Öffnen des Verschiebemodus). Prüfen: jeden Fall im Spiel umschalten, Griff verschwindet und kommt wieder; gespeicherter Platz bleibt | Mover |
| 37 | Blizzards Meter-Einstellungen von BoroUI aus (02.12.2026), **Taint**: BoroUI schreibt nur über `C_EditMode.GetLayouts()` → Wert im Eintrag des Systems `Enum.EditModeSystem.DamageMeter` (23) des aktiven Layouts → `C_EditMode.SaveLayouts(info)`. Belegt: `GetLayouts`, `SaveLayouts`, `SetActiveLayout`, `OnLayoutAdded` haben in `EditModeManagerDocumentation.lua` keine Einschränkung (kein `HasRestrictions`, `IsProtectedFunction`, `SecureOnly`; nur `SecretArguments = AllowedWhenUntainted`, BoroUI übergibt keine Secrets). Belegt: Blizzards Manager wendet in seinem eigenen Handler von `EDIT_MODE_LAYOUTS_UPDATED` an (`UpdateLayoutInfo` → `UpdateSystems` → `systemFrame:UpdateSystem(systemInfo)`); der Handler läuft nicht in Addon-Code. Annahme, nur im Spiel prüfbar: Die Zahlen, die der Manager dabei aus der Layout-Tabelle liest, tragen keinen Taint von BoroUI (sie kommen aus der C-Seite zurück, nicht aus BoroUIs Tabelle). Prüfen: Schalter an, Balkenhöhe und Klassenfarbe ändern, dann Kampf (auch Instanz) mit Blizzards Meter: kein „tainted by 'BoroUI'“, kein `specIconID`-Fehler; `taint.log` (`/console taintLog 1`); danach Edit Mode öffnen, Meter wählen, speichern, wieder Kampf | DamageMeterSkin/BlizzLayout |
| 38 | Meter-Einstellungen, **Neu-Anwenden ohne /reload**: Aus dem Quelltext nicht zu entscheiden ist, ob der Client nach `SaveLayouts` aus Addon-Code `EDIT_MODE_LAYOUTS_UPDATED` sendet (Blizzards eigener `SaveLayouts` braucht das Ereignis nicht, er hat schon angewandt; das Ereignis ist `SynchronousEvent`). Bleibt es 0,5 s aus, ruft BoroUI einmal `C_EditMode.SetActiveLayout(<aktiver Index>)` (belegt: `SelectLayout` verlässt sich nach genau diesem Aufruf auf das Ereignis; unbelegt: ob der Client es auch bei gleichem Index sendet). Bleibt auch das aus, hält Blizzards Manager bis `/reload` seine alte Kopie, zeigt die alten Werte und schreibt sie beim nächsten „Save“ im Edit Mode zurück. Prüfen: Wert ändern, sieht man es sofort am Meter? `/boro meterlayout` zeigt „Gespeichert“, „Meldungen von Blizzard“ und „nachgefragt“; löst das Nachfragen eine Chat-Meldung oder ein Flackern aus? Bleibt der Wert nach `/reload` und Abmelden? | DamageMeterSkin/BlizzLayout |
| 39 | Meter-Einstellungen, Form der Daten: `SaveLayouts` bekommt die Tabelle von `GetLayouts` ohne Presets (belegt: so ruft es `ReconcileLayoutsWithModern`; `activeLayout` zählt die Presets mit). Das Meter ist ein System ohne `systemIndex`, seine Fenster sind Charakterdaten des Meters, keine Systeme (belegt: `EditModePresetLayouts.lua`, `DamageMeter.lua`). Gespeicherte Werte sind Rohwerte: Breite/Höhe/Balkenhöhe = Anzeige − Minimum (200/120/15), Abstand, Transparenz, Hintergrund, Textgröße = (Anzeige − Minimum) / Schritt (belegt: `EditModeSettingDisplayInfo.lua`; Forever identisch). Prüfen: jede der zwölf Zeilen gegen Blizzards Dialog (gleicher Wert, gleiche Wirkung), Stil „Mit Rahmen“/„Schmal“ nicht vertauscht, Wert 3 (`FullBackground`, nicht mehr angeboten) erscheint als „Mit Rahmen“; Charakter-Layout aktiv; Layout je Spezialisierung; Forever | DamageMeterSkin/BlizzLayout |
| 40 | Meter-Einstellungen, Sperren: Edit Mode offen erkennt BoroUI an `EditMode.Enter`/`EditMode.Exit` (EventRegistry, kein Blick auf den Manager). Prüfen: Zeilen gedimmt bei offenem Edit Mode, im Kampf, bei Preset, bei Schalter aus; eine Änderung kurz vor Kampfbeginn (0,3 s) geht verloren und wird nicht nachgeholt (so gewollt). Dimmen nur über Alpha: reicht das als „gesperrt“, oder braucht es eine sichtbarere Sperre? | DamageMeterSkin/LayoutOptions |
| 41 | „Eigenes Layout anlegen“ (nur bei aktivem Preset): Kopie des Presets aus `EditModePresetLayoutManager:GetCopyOfPresetLayouts()` (belegt: reines `CopyTable`, keine Frame-Methode), als Konto-Layout hinter das letzte Konto-Layout, `SaveLayouts`, dann `C_EditMode.OnLayoutAdded(index, true, false)` (belegt: dieselbe Folge wie `MakeNewLayout`, das ebenfalls eine Kopie des Presets samt `layoutIndex` speichert). Annahme: `OnLayoutAdded` aktiviert das Layout und sendet das Ereignis auch aus Addon-Code; ein Addon-Aufruf von `GetCopyOfPresetLayouts` taintet nichts Bleibendes. Prüfen: mit „Modern“ und „Classic“ anlegen, Layout erscheint im Edit-Mode-Menü und ist gewählt, alle Blizzard-Rahmen stehen wie im Preset, Name „BoroUI“/„BoroUI 2“, Grenze von fünf Konto-Layouts, danach Kampf ohne Taint; mit „Plätze je Layout“ (BoroUI-Plätze werden übernommen) | DamageMeterSkin/BlizzLayout |

Prüfmethode je Punkt: `/console scriptErrors 1`, Secrets erzwingen (siehe oben), Ergebnis hier nachtragen.

## Stand nach Welle 1 (gebaut, nicht im Spiel getestet)
Gebaut: Cast-Balken, Auren (AuraContainer), Frame-Extras, Cooldown Manager, Boss-Timeline, Damage-Meter-Skin, 12 Fenster-Skins. Der Smoke-Test prüft Struktur und Secret-Sicherheit gegen Attrappen, nicht das Verhalten des Clients.

**Wichtigste Prüfungen im Spiel, in dieser Reihenfolge**
1. Start ohne Lua-Fehler (`/console scriptErrors 1`), dann mit `addonCombatRestrictionsForced 1`, `addonEncounterRestrictionsForced 1`, `addonMapRestrictionsForced 1`.
2. Taint: `ADDON_ACTION_BLOCKED` und `taint.log` nach Edit Mode, Fenster öffnen im Kampf, Zielwechsel im Kampf.
3. Auren: Container als Kind eines `SecureUnitButton` ohne Fehler "implicitly gain Forbidden Aspects"; Auren erscheinen im Kampf (V03).
4. Casts: `SetTimerDuration` mit fremden Casts (geheime Duration), Reihenfolge INTERRUPTED vor STOP, `castBarID` je Cast eindeutig (V02).
5. Timeline: `overrideViewType = None` hält über Edit Mode; `GetEventTimer` an `SetTimerDuration`; mit BigWigs in `enhanced`, `blizzbars`, `blizztimeline` (V08, Punkt 5).
6. Cooldown Manager: Items am Halter nach Edit Mode, Layout- und Spezwechsel, Kampfbeginn bei "nur im Kampf" (V07).
7. Damage-Meter-Skin im und nach dem Kampf, alle vier Blizzard-Stile (V11).
8. Skins: je Fenster öffnen, Kontrast prüfen (Pergament, Marmor, Item-Slots), Schalter aus + `/reload` (V13a–f).
9. Frame-Extras: Klassenressourcen aller Klassen, Rollen-Icon mit geheimem Atlas, Heilvorhersage-Anker (V04).

**Bekannte Lücken**
- `Skins/Common.lua` enthält sechs Fassungen derselben Helfer (Suffixe `_a` bis `_e`) und 680 Zeilen. Konsolidierung steht aus.
- Nicht gestylt (bewusst): neues Menü-System (WoWUIBugs #826), Scrollbars und Checkboxen in den meisten Fenstern, Listenzeilen mit Pool-Frames.
- Nicht gebaut: Party, Raid, Nameplates, Inventar, Aktionsleisten, Optionen, Profile, BigWigs-Quelle, Lokalisierung.

## Performance-Befund
- `OnUpdate` pro Frame summiert sich bei hohen Frameraten, Timer oder Schwellen sind besser.
- Größter Hebel: Rendern an die Engine geben (`SetTimerDuration`, Duration-Objekte, Interpolation von `SetValue`).
- Gemessen wird, nicht geglaubt (`ns.Debug.Profile`, `GetAddOnCPUUsage`).

## Glutring (Data, Ring): im Spiel prüfen
| # | Frage |
|---|---|
| R1 | ~~`SetCooldown(GetTime() - f*SPAN, SPAN)` mit `SetReverse(true)` zeigt den Bogen 0..f?~~ **Getestet 30.11.2026 (Forever): nein**, der eingefrorene Swipe zeigt 1 − f (eine Quelle mit 100 % ergab einen leeren Ring). Auch mit `GetTime() - (1-f)*SPAN` blieb der Ring leer (2. Test 30.11.2026). **Ersetzt:** Der Ring besteht jetzt aus 180 gedrehten Segment-Texturen (`SetRotation`), eingefärbt nach Anteil. Prüfen: Ring sichtbar, Segmente ohne Lücken, Verlauf innen dunkler. |
| R2 | Ist die TGA (256x256, 32 Bit, oben links) ohne Rand-Artefakte sichtbar, und passt der Halo (`glow.tga`, ADD) auf den Ring? |
| R3 | Liefert `GetAvailableCombatSessions()` aufsteigende `sessionID`? (Code nimmt die größte.) Ist die Sitzung 1 s nach `PLAYER_REGEN_ENABLED` schon Klartext (3 Versuche im Abstand 1,5 s)? |
| R4 | Bleiben `name`/`sourceGUID` in Instanzen nach dem Kampf geheim? Dann zeigt der Ring den Klassennamen. |
| R5 | ~~Classic ("WoW Forever"): `C_DamageMeter` fehlt dort.~~ Widerlegt (2026-11-29): Forever hat `Blizzard_DamageMeter` (`AllowLoadGameType: standard, camelot`), siehe Abschnitt „WoW Forever“. Im Spiel prüfen, ob `C_DamageMeter` dort dieselben Sitzungen liefert. |

## WoW Forever (Stand 2026-11-29, Client 1.60.1 Build 71139)
Quelle: Blizzards UI-Code im Spiegel `Gethe/wow-ui-source`, Branch `forever` (nach `.refs/wow-ui-forever` klonen: `git clone --depth 1 -b forever https://github.com/Gethe/wow-ui-source .refs/wow-ui-forever`). Community-Seiten zu Forever widersprechen sich, maßgeblich ist der Code.
- **Interface 16001.** Der Client ist der 12.x-Client mit Spieltyp `camelot`. TOC-Zeilen wie `[Family]` (Mainline) und `[Game]` (Camelot) zeigen, was geladen wird. Secret Values und gesperrtes `COMBAT_LOG_EVENT_UNFILTERED` gelten wie in Retail.
- **Damage Meter:** `Blizzard_DamageMeter` ist identisch bis auf `Camelot/DamageMeterEntryOverrides.lua` (keine Klassifizierungs-Icons) und kleine Secret-Fixes. Unser Skin braucht keine Änderung.
- **Charakterfenster:** `Camelot/CharacterFrame.xml`, `PaperDollFrame.xml`: `CharacterFrame` (PortraitFrameBaseTemplate), `LeftPaneHost`, `RightPaneHost`, `CharacterStatsPaneScrollBox` (ScrollBox), Modus-Seitentabs `CharacterFrameModeTab1..6`, Slots inkl. `CharacterRangedSlot`, `CharacterAmmoSlot`.
- **Talente:** kein `Blizzard_TalentUI`, sondern `Blizzard_PlayerSpells` mit `Camelot/ClassTalents`: `PlayerSpellsFrame.TalentsFrame` mit `Background`, `BackgroundBorder`, `Divider*`, `specBackgrounds`, `TabSystem`, `ApplyButton`.
- **Minimap:** Mainline-`Minimap.xml` plus `Camelot/Minimap.lua`; `MinimapCluster:UpdateMinimapConfig()` setzt Maske und Kompass-Atlas bei jeder Änderung von `rotateMinimap` neu (darum der Post-Hook).
- **XP:** `Blizzard_StatusTrackingBar`, `MainStatusTrackingBarContainer` (Edit Mode).
- **Fensterlayout:** `FramePositionDelegate` ist lokal und `SetForbidden()`; nur die Globals `ShowUIPanel`, `HideUIPanel`, `UpdateUIPanelPositions` sind hakbar.
- **UI-Skala:** Blizzards Regler (CVar `uiscale`) reicht von 0,65 bis 1,15.

### Im Spiel prüfen (Forever-UI)
| # | Frage | Modul |
|---|---|---|
| F1 | Startet ohne Lua-Fehler (`/console scriptErrors 1`), auch mit `addonCombatRestrictionsForced 1`? | alle |
| F2 | `UIParent:SetScale` unter 0,65: alles scharf, kein Taint (`ADDON_ACTION_BLOCKED`), hält nach Grafikoptionen und Auflösungswechsel? | UIScale |
| F3 | Fenster ziehen: bleibt Position nach Öffnen eines zweiten Fensters (Panel-Layout)? Kein Taint beim Öffnen im Kampf? Stört Ziehen Klicks im Fenster (Charaktermodell, Talentbaum)? Falls ja: `/bm windows mod shift` | WindowMover |
| F4 | `PlayerSpellsFrame` ist zum Teil geschützt (Talente lernen): lässt er sich außerhalb des Kampfes ziehen, ohne Taint beim Anwenden von Talenten? | WindowMover, Talents |
| F5 | Charakterfenster: Kontrast Slots, Modell-Hintergrund, Werte-Liste (ScrollBox-Callback), alle sechs Modus-Tabs (Ruf, Fertigkeiten, PvP …) | Character |
| F6 | Talentfenster: Knoten lesbar auf gedimmter Spec-Grafik, Tabs zeigen Auswahl, Anwenden-Knopf sichtbar | Talents |
| F7 | Minimap eckig nach `rotateMinimap` an/aus, Rahmen nicht über der Karte, Zonentext lesbar, Buttons (Tracking, Kalender, Addon-Fach) klickbar | Minimap |
| F8 | XP-Balken: Erholt-Anteil, Ausblenden auf Maximalstufe, Blizzards Balken (Alpha 0) fängt noch Maus/Tooltip ab? | XPBar |
| F9 | Damage-Meter-Skin in Forever, alle Stile, ohne Klassifizierungs-Icons | DamageMeterSkin |
| F10 | Alle Fenster aus `Skins/Windows.lua` einmal öffnen: Inhalt sichtbar (nichts Wichtiges ausgeblendet), besonders die Fenster ohne Vorlage (Kalender, Erfolge, Chat-Einstellungen), bei denen alle eigenen Texturen ausgeblendet werden | Windows |
| F11 | Tabs: unten (Freunde, Sammlungen), oben, seitlich (Charakter-Modi), TabSystem (Berufe, Bank): Auswahl gold, Text lesbar | Window |
| F12 | Weltkarte: Titelleiste deckt keine Karte ab, Rahmen nur als Linie | Windows |
| F13 | Tooltips: Hintergrund dunkel, Qualitätsfarbe der Item-Tooltips bleibt sichtbar? Kein Taint beim Gesundheitsbalken (`GameTooltipStatusBar`, secureMixin) | Tooltips |
| F14 | Taschen: Slots nach Taschenwechsel und Sortieren, Qualitätsrahmen sichtbar, Taschen-Portrait anklickbar | Bags |
| F15 | Fenster, das im Kampf zum ersten Mal geöffnet wird: bleibt unverändert bis Kampfende, dann geskinnt, kein `ADDON_ACTION_BLOCKED` | Skin-Registry |
| F16 | `/bm skins`: Fenster lesbar, Schalter merken sich nach `/reload`, „nach /reload“-Hinweis stimmt, Hauptschalter aus = kein Skin | Skins |
| F17 | Baganator (Theme „Blizzard“): Rahmen, Slots, Knöpfe, Suchfeld, Tabs, Scrollbalken; Transparenz-Regler in Baganator bringt Blizzards Rahmen nicht zurück; anderes Baganator-Theme = Hinweis im Chat, kein Skin | Baganator |

### Baganator (Stand 2026-11-29, Version 855)
Quelle: Baganator-Code (Kopie in `MiliUIPackage/MiliUI`, `AddOns/Baganator`), Skinner (`jncl/Skinner`, `AddonSkins/Baganator.lua`). Das offizielle Repo war nicht erreichbar. TOC: `## Interface: 120100, 120105, 16001, …`, also auch Forever.
- `Baganator.API.Skins.RegisterListener(fn)`: `fn({ regionType, region, tags })` für jede neu erzeugte Region, nach Baganators eigenem Skin. `GetAllFrames()` liefert die schon erzeugten, `GetCurrentSkin()` den Schlüssel des aktiven Themes (`blizzard`, `dark`, `elvui` …).
- `regionType`: ButtonFrame, ItemButton, Button, IconButton, SearchBox, EditBox, TabButton, TopTabButton, SideTabButton, TrimScrollBar, CheckBox, Slider, InsetFrame, CornerWidget, Dropdown, Divider.
- Das Theme „blizzard“ setzt `Bg`, `TopTileStreaks`, `NineSlice` und die klassischen Rahmenteile bei jeder Einstellungsänderung per `SetAlpha` neu.

### Design (DESIGN.md) im Spiel prüfen
| # | Frage | Teil |
|---|---|---|
| D1 | Laden Anton und Boro Sans (`SetFont` mit TTF aus dem Addon-Ordner)? Umlaute, „·“, „…“, „✓“ sichtbar? Kyrillische oder asiatische Namen fallen auf leere Kästchen: dann für Spielernamen auf `STANDARD_TEXT_FONT` zurückfallen | Theme |
| D2 | Nine-Slice (`SetTextureSliceMargins`) mit den 32-px-TGAs: Ecken scharf bei UI-Skala 0,53 bis 1,15, keine Säume? | Plate |
| D3 | `SetGradient` auf geslicten Texturen: Verlauf über die ganze Fläche oder je Kachel? | Plate |
| D4 | Schlagschatten (`shadow.tga`) unter Fenstern sichtbar, aber nicht über Nachbarfenstern | Plate |
| D5 | Kontrast der kühlen Haarlinien (`hairStrong`) über hellen Zonen (Schnee, Wüste) | alle |
| D6 | Damage-Meter-Zeilen: Kante links und Mischfarbe bei allen vier Blizzard-Stilen, auch wenn Blizzard den Balken ausblendet | DamageMeterSkin |

### Erster Spieltest (Forever, 30.11.2026)
- Keine Lua-Fehler beim Login und beim Öffnen von Spielmenü, Charakter, Ruf, Fertigkeiten, Quest, Minimap, Damage Meter, Glutring. Schriften laden (D1 für Latein: ja).
- Gefunden und behoben: Schlagschatten wirkt als dunkler Hof (entfernt); Spielmenü-Knöpfe rot (Pool, jetzt Post-Hook auf `InitButtons`); Titel gelb bei Ruf/Fertigkeiten (`SetTitleColor`, jetzt Post-Hook); Blizzards XP-Balken blendet sich per Animation wieder ein (jetzt `StatusTrackingBarManager` versteckt); große Ringzahl ungerundet (`AbbreviateNumbers` rundet unter 1000 nicht, jetzt `Theme.Short`); Ringbogen leer (R1).
- Offen aus den Bildern: Questfenster zeigt noch Blizzards Pergament mit dunkler Schrift (eigener Skin nötig: Pergament aus, Schriftfarben der Questtexte hell).
| D7 | Damage Meter: Metallglanz-Linien hängen an der Füllung (Größe aus geheimen Werten). Erben sie den Secret-Aspekt ohne Fehler, auch im Kampf mit `addonCombatRestrictionsForced 1`? Eigene Zeile (`isLocalPlayer`) im Kampf erkannt? Reihenfarben: ist `entry.index` im Kampf Klartext? | DamageMeterSkin |
| D8 | Quest-Tracker: Lesbarkeit über hellem Boden (Wüste, Schnee); Textgröße im Edit Mode ändern, bleibt die Schrift? Ziehen der Questzeilen, Klick auf POI | ObjectiveTracker |
| D9 | `/bm meter`: jede Einstellung wirkt sofort, auch auf Zeilen, die erst später entstehen; Zurücksetzen | MeterOptions |
| D10 | Minimap-Kopfleiste: bleiben Zonenname, Uhr, Kalender, Addon-Fach an ihrem Platz nach Edit Mode („Kopf unter der Karte“), Zonenwechsel, `/reload`? Ist die Lupe (Verfolgung) in Forever sichtbar? | Minimap |
| D11 | Addon-Tasche: welche Addon-Knöpfe kommen mit (nur LibDBIcon)? Ziehen eines Knopfes, Addon blendet Knopf aus/ein. Rechtsklick pingt nicht mehr (Skript der Minimap ersetzt, Linksklick → Blizzard). Prüfen: Linksklick pingt weiter, Mausrad zoomt, kein Taint | MinimapTray |
| D12 | Weltkarte: Brotkrumen nach Zonenwechsel, Questlog-Knöpfe in allen Zuständen (Details, Liste), Maximieren/Minimieren | WorldMap |
| D13 | Mikromenü: aktiver Zustand bei offenem Fenster, gesperrte Knöpfe (Housing), Hinweis-Punkt sichtbar; kein Taint beim Öffnen von Fenstern über die Knöpfe im Kampf | MicroMenu |
| D14 | Edit Mode: Borometer-Leiste oben, Verschieben von XP-Balken und Glutring, Positionen bleiben nach Verlassen; Addon-Fach zeigt Borometer mit Symbol | Hub |
| D15 | Endcaps: Grafik weg (Alpha) auch nach Größenwechsel und Edit Mode; im Edit Mode bleibt Blizzards Auswahlrahmen klickbar | Hub |
| D16 | Glutring öffnet nicht mehr von selbst (Migration 2), nur über Menü, `/bm ring` oder den Schalter „nach jedem Kampf“ | Ring |
| D17 | Taschenleiste: Slots, Schlüsselbund, Anzahl freier Plätze lesbar; ausgeblendet auch nach Edit Mode und /reload; Taschen per B weiter offen | BagBar, Hub |
| D18 | Minimap 4:3/16:9: Maske schneidet Karte und Blips sauber; ~~Addon-Pins im abgeschnittenen Streifen~~ bestätigt 30.11.2026 ausgeblendet (Foreverwisp-Randmarkierung, Filter mit Grafiken); Klicks dort ohne Ping; Spielerpfeil mittig | Minimap |
| D19 | Kopf-Schalter: ausgeblendete Teile bleiben aus (Zonenwechsel, Kalender-Einladung, Edit Mode), Lücke in der Kopfleiste schließt sich | Minimap |
| D20 | Aktionsleisten: kein `ADDON_ACTION_BLOCKED`, auch bei /reload im Kampf (Skin wartet bis Kampfende); Icons eckig nach Talentwechsel, Haltungswechsel, Fahrzeug; Cooldown-Spirale, Reichweite (rot), Ausrüstungsrahmen sichtbar | ActionBars |
| D21 | Buffs/Debuffs: Icons eckig auch bei neuen Auren, Dauer lesbar, Debuff-Farbe sichtbar, Waffenverzauberungen | Auras |
| D22 | Endcaps ganz versteckt, auch im Edit Mode; wieder einschalten über das Menü; kein Taint beim Betreten des Edit Mode | Hub |
| D23 | Minimap-Methode „Größe (Test)“: wird das Kartenbild bei 16:9 verzerrt oder beschnitten? Liegen Addon-Symbole (HereBeDragons) innerhalb? Spielerpfeil mittig? Bleibt die Größe nach Edit Mode? | Minimap |
| D24 | Tag-/Nacht-Sonne in der Rahmenecke bei jeder Form und Edit-Mode-Größe | Minimap |
| D25 | Einheitenfenster: Klassenfarbe bleibt nach Schaden/Heilung (Blizzard färbt bei jedem Update grün), auch im Kampf; Ziel-Spieler in Instanzen (Identität geheim?) bleibt grün ohne Fehler; Porträt/Name/Stufe aus; Borometer-Rahmen: Platte sitzt unter Leben und Mana, Ring ums Porträt; kein `ADDON_ACTION_BLOCKED` | UnitFrames |
| D26 | Einheitenfenster neu: Name/Stufe bleiben aus (auch nach Stufenaufstieg, Fahrzeug, Zielwechsel); flache Balken behalten ihre Farbe nach Kraftwechsel (Druide Gestalt) und Klassifizierung (Elite-Ziel); Abzeichen der Stufe liegt hinter der Zahl, nicht davor | UnitFrames |
| D27 | „‹ Zurück“ in Skins, Damage Meter, Minimap, Einheitenfenster, Glutring; Minimap-Knopf: Klicks, Ziehen, Position nach /reload, bei 4:3 und 16:9 sichtbar, nicht in der Addon-Tasche | Widgets, Minimap |
| D28 | Minimap breit: Edit-Mode-Kasten so hoch wie die Karte, unten an den Rand ziehbar; Position nach /reload; Sonne, Zoom, Questsymbole am Rand; kein Taint-Fehler beim Verlassen des Edit Mode | Minimap |
| D29 | Erfahrungsbalken: Verlauf der Füllung sichtbar (SetGradient auf der StatusBar-Textur), Text im Balken lesbar bei 14–30 px, Erholt-Marke an der richtigen Stelle, im Kampf ausblenden | XPBar |
| D30 | ~~Quest-Pfeile bei 16:9 im sichtbaren Band~~ bestätigt 30.11.2026 (SetMinimapInsetInfo über 0..2π wirkt in Forever); offen: 4:3, Erweiterungsseite überschreibt nicht | Minimap |
| D31 | Gekoppelte Meter-Fenster: Fenster 2 unter 1 bleibt nach /reload, nach Edit-Mode-Verschieben von 1, nach Ziehen und Größe ändern von 2 angedockt; Blizzards gespeicherte Position überschreibt die Kopplung nicht | MeterLink |
| D32 | Einstellungsfenster: alle Seiten öffnen, Mausrad scrollt lange Seiten, Klappmenü der Schriften zeigt LSM-Schriften; Aussehen nach /reload: andere Schrift überall, Akzent Frost färbt Zahlen/Auswahl/heißen Knopf, Eckig ohne Rundungen, Deckkraft 60 % | Settings, Look |
| D33 | Meter-Optionen live: Verlauf und LSM-Textur auf der Füllung ohne Taint/Fehler im Kampf (SetTexture/SetGradient auf Blizzards Fülltextur), Namen in Zeilenfarbe, Zahlen in Akzent, Schatten statt Kontur, schwarzer Fensterhintergrund folgt Edit-Mode-Transparenz | DamageMeterSkin |
| D34 | Einheitenfenster-Optionen: Statustext-CVars wirken sofort; Lebenstext im Kampf (geheime Werte) mit eigener Schrift ohne Fehler; ausgeblendeter Text bleibt aus; Verlauf auf Leben/Mana; Name des Ziels in Klassenfarbe wechselt mit dem Ziel | UnitFrames |
| D35 | Minimap-Optionen: Zonenname in Akzent bleibt nach Zonenwechsel; Koordinaten draußen korrekt, in Instanzen leer ohne Fehler; Auto-Zoom setzt nach der Zeit auf 0; Mausrad aus; Uhr 24 h/Ortszeit wirkt sofort | Minimap |
| D36 | Erfahrungsbalken: Ruf auf Höchststufe (C_Reputation.GetWatchedFactionData in Forever? Name/Stufe/Fortschritt stimmen, Wechsel des beobachteten Rufs aktualisiert); flache und LSM-Textur, Kurzzahlen | XPBar |
| D37 | Fenster-Skins: Klappmenüs (DropdownButton), Häkchen (CheckButton ≤ 36 px), ItemButton in Händler/Post/Bank/Auktionshaus sehen richtig aus, keine Fehler; dunkles Questfenster: Text hell, Hintergrund weg in Quest-, Gesprächs-, Buch- und Kartendetails; Einstellung je Fenster wirkt | Skins |
| D38 | Charakterfenster: Qualitätsrahmen und Gegenstandsstufe stimmen nach Ausrüstungswechsel; Rufliste (ScrollBox) beim Scrollen gestylt, Balkenfarbe bleibt; keine Fehler im Kampf | Skins |
| D39 | Zauberbuch: Seiten dunkel, Einträge lesbar nach Blättern und Suche; Zauber per Klick aus dem Buch wirken auch im Kampf (kein ADDON_ACTION_BLOCKED durch den OnUpdate-Callback) | Talents |
| D40 | Minimap-Übernahme: Karte, Kopfleiste (Zone, Lupe, Uhr, Kalender, Fach, Post-/Handwerksanzeige) im Borometer-Rahmen, Größe/Skalierung/Ort; Questpfeile, Ping, Addon-Tasche, Zoom; Auge (QueueStatusButton) und Sonne an sinnvoller Stelle; Edit Mode ohne Fehler; kein Taint | Minimap |
| D41 | Aktionsleisten: Knöpfe in Borometers Rahmen, Seitenwechsel (Gestalt, Fahrzeug, Überschreibleiste), Tastenbelegung, Abklingzeiten, Reichweite; Edit-Mode-Größe der Blizzard-Leiste stört die Knopfgröße nicht; kein ADDON_ACTION_BLOCKED im Kampf; Blizzards Leistenkästen im Edit Mode leer | ActionBars |
| D42 | Eigener Quest-Tracker: Liste aktualisiert bei Fortschritt/Annahme/Abgabe; Questgegenstand per Klick benutzbar, auch im Kampf (kein Blockieren), Abklingzeit sichtbar; Blizzards Tracker bleibt aus (auch im Edit Mode); Klick/Rechtsklick auf Titel | QuestTracker |
| D43 | Buff-/Debuff-Rahmen: Leisten sitzen im Borometer-Rahmen und bleiben dort nach Edit Mode und neuen Auren; Rechtsklick bricht Buffs ab; Skalierung; kein Taint (SetPointBase statt Edit-Mode-SetPoint) | AuraFrames |
| D44 | Borometer-Rahmen: Spieler-/Ziel-/Fokusfenster, Meter, Buffs bleiben im Rahmen nach Edit Mode, Zielwechsel, Fahrzeug; Skalierung; kein ADDON_ACTION_BLOCKED (Einheitenfenster nur außerhalb des Kampfes); `/bm skin add` auf Dungeon Journal, Auctionator, Chattynator sieht ordentlich aus | Holder, Custom |
| D45 | Eigene Einheitenfenster: Leben/Mana im Kampf und in Instanzen (geheime Werte) ohne Fehler, Prozent/Zahl-Text, Klassen-/Reaktionsfarbe, Ziel des Ziels aktualisiert, Rechtsklick-Menü, Fokus; Blizzards Fenster aus ohne Fehler im Edit Mode; Weltkarte verschiebbar | OwnFrames, WindowMover |
| D46 | Eigene Buff-/Debuff-Fenster (CustomAuraContainerTemplate): entstehen in Forever ohne Fehler; Auren im Kampf und in Instanzen (geheim) aktualisieren sich; Restzeit, Stapel, Spirale, Typfarbe der Debuffs, goldenes Pulsieren im Ablauffenster; Sortieren (Restzeit/Name), Nur eigene, Dauerhafte aus; Rechtsklick bricht Buff ab, Tooltip; Waffenverzauberungen; Wachsen links/rechts, oben/unten; Änderungen nach dem Kampf; Blizzards Leisten bleiben aus (Edit Mode) | PlayerAuras |
| D47 | Designs der eigenen Einheitenfenster: Flach, Porträt (SetPortraitTexture, Zielwechsel), Glühendes Metall, Glas, Kompakt; Wechsel außerhalb des Kampfes ohne Fehler, Texte lesbar, Ziel des Ziels ohne Porträt | OwnFrames |
| D48 | Skin-Überarbeitung: Listenzeilen (Freunde, Ruf, Berufe, Gruppensuche, Post, Sammlungen) ohne Blizzard-Grafik, Haarlinie, Hover, gewählte Zeile golden; keine doppelte Fläche bei Ruf; goldene Beschriftungen hell; Regler und Balken; Kontrast „Hoch“; keine Fehler beim Öffnen aller Fenster | Lists, Window, Look |
| D49 | Gruppen-Steuerung als Knopf: Knopf nur in Gruppe/Raid, Klick öffnet/schließt Blizzards Manager unter dem Knopf, Lasche am Rand unsichtbar und nicht klickbar, Markierungen/Bereitschaftscheck funktionieren, kein Taint und kein ADDON_ACTION_BLOCKED (auch im Kampf), Edit Mode mit erzwungenen Gruppenfenstern | RaidControl |
| D50 | Skin-Revision: Dauer-Farbe der Blizzard-Buffs hält (SetVertexColor-Hook auf Duration ersetzt die Textfarbe nicht?), Charakterfenster beim ersten Öffnen ohne ScrollBox-Fehler, Tastenbelegung bleibt nach Aktionswechsel ausgeblendet/oben rechts, Dungeon Journal wird ohne Poll gefunden | Skins |

