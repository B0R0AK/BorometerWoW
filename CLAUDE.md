# Borometer (WoW)

Addon für WoW Retail (Midnight, Interface 120105 = Patch 12.1.5) und WoW Forever (Interface 16001, derselbe 12.x-Client mit Spieltyp `camelot`), in Lua. Name des Addons: **BoroUI** (bis 01.12.2026 Borometer; Ordner `BoroUI/` und `BoroUI_Options/` (Einstellungen, Designer und Assistent; lädt erst beim Öffnen über `ns.LoadOptions`, teilt den Namensraum über die Globale `BoroUI_NS`), Befehl `/boro`, gespeicherte Variable weiter `BorometerDB`), Repo: **BorometerWoW**. Das Repo trug früher den Namen BoroFrame (ein größeres UI, das aufgegeben wurde).
Aufgabe: (1) Blizzards eingebautes Damage Meter im Borometer-Design skinnen, (2) eigene Zusatzanzeigen auf Basis von `C_DamageMeter` (der Glutring als Auswertung nach dem Kampf wurde am 01.12.2026 entfernt, er doppelte Blizzards Meter), (3) schlanke UI im selben Design: Skalierung, Fenster verschieben, Charakter- und Talentfenster, XP-Balken, Minimap.
Design: Borometers `DESIGN.md` („Glühendes Metall“, Repo `B0R0AK/Borometer-Rework`), übertragen in `BoroUI/Media/Theme.lua` (Tokens, Schriftrollen) und `Media/Plate.lua` (Flächen). Abweichungen stehen in `docs/ARCHITEKTUR.md`, Abschnitt Design.

## Zuerst lesen
- `docs/ARCHITEKTUR.md` Aufbau und Datenmodell
- `docs/HANDBUCH.md` – was BoroUI für den Spieler kann, je Teil mit Menüweg und Fundstelle im Code; wird bei jeder sichtbaren Änderung im selben Commit nachgetragen (Eigentümer, 29.12.2026)
- `docs/WORKFLOW.md` wer baut was, mit welchem Modell
- `docs/RECHERCHE.md` geprüfter API-Stand und offene Punkte, die im Spiel getestet werden müssen
- Skills: `wow-midnight-api`, `wow-performance`, `borometer-conventions`
- Nachschlagen (vom Eigentümer genannt, 04.12.2026): `https://www.better-addons.com/` (Leitfaden für 12.x: Secret Values, Taint, Muster, Fallstricke), `https://wowlua.dev/api` (API-Suche für den Forever-Client `camelot`), Blizzards Forever-Quelltext `Gethe/wow-ui-source`, Branch `forever` (liegt in `.refs/wow-ui-forever`). Nur nachlesen, keinen Code übernehmen.

## Stil
Code so einfach wie möglich (Eigentümer, 04.12.2026): die kürzeste Lösung, die die harten Regeln hält; keine Abstraktion auf Vorrat. Kommentare auf Englisch, so knapp wie möglich (meist eine Zeile) und in einfachen Worten, die ein Neuling versteht und weitererklären kann (Eigentümer, 04.12.2026; er lernt daran mit): was die Stelle tut oder warum sie so ist, nicht beides, wenn eines reicht. Ein WoW-Fachwort (taint, secret value, hook, combat lockdown) beim ersten Auftreten in der Datei mit wenigen Worten erklären. Keine Abkürzungen, keine Verweise auf den Verlauf.

## Befehle
- `bash tools/check.sh` Syntax, TOC-Abgleich, Headless-Smoke-Test (Lua 5.1, simulierte Secret Values). Vor jedem PR. Exit-Code prüfen.
- `bash tools/fetch-refs.sh` Blizzards UI-Code, BigWigs und Community-Referenzen nach `.refs/`.
- Im Spiel: `/boro` (auch `/boroui`, alt `/bm`, `/borometer`) Menü, `/boro help` Hilfe, `/console scriptErrors 1`.
- Secrets außerhalb des Kampfes erzwingen (Tests im Spiel): `/console addonCombatRestrictionsForced 1`, ebenso `addonEncounterRestrictionsForced`, `addonChallengeModeRestrictionsForced`, `addonPvPMatchRestrictionsForced`, `addonMapRestrictionsForced`, `addonChatRestrictionsForced`. Nicht dauerhaft.

## Harte Regeln
1. `C_DamageMeter`-Sitzungen sind **im Kampf geheim** (`SecretWhenInCombat`), danach Klartext. Im Kampf: Rechnen, Vergleichen, `#`, Indizieren, Tabellenschlüssel, Aufrufen wirft einen Fehler; Verketten und `string.format` gehen, das Ergebnis bleibt geheim. Anzeigen heißt: unverändert an ein Engine-Widget reichen.
2. Eigene Auswertungen nur mit nicht geheimen Daten: erst nach `PLAYER_REGEN_ENABLED` lesen und mit `issecretvalue` prüfen, dann in eigene Tabellen kopieren.
3. Secure-Frames im Kampf nur über `ns.Combat:Defer`.
4. Kein `OnUpdate` pro Frame. `ns.Scheduler`, Engine-Timer, Pools.
5. Farben, Schriften, Radien nur aus `ns.Theme`; Flächen über `Theme:Plate`. Gold nur auf Zahlen, Auswahl und dem einen heißen Knopf (Glut-Regel).
6. Nichts, was nicht im Spiel getestet werden kann, als fertig melden. Offene Prüfungen kommen in den PR.
