#!/usr/bin/env bash
# Clones large API references into .refs/ (git-ignored) for deep lookups.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .refs
# clone <owner> <repo> [folder under .refs]
clone() { d=".refs/${3:-$2}"; [ -d "$d" ] && git -C "$d" pull -q || git clone -q --depth 1 "https://github.com/$1/$2" "$d"; }
clone Amadeus- WoWAddonDevGuide   # 12a_Secret_Safe_APIs.md, 13_Cooldown_Viewer_Guide.md, 01_API_Reference.md
clone Gethe wow-ui-source         # Blizzards eigener UI-Code und API-Doku
clone BigWigsMods BigWigs         # Timeline-Anbindung: Plugins/Timeline.lua, Plugins/BarStyles.lua
clone TheMouseNest Baganator-Example-Skin   # offizielles Beispiel zur Skin-Schnittstelle von Baganator (regionType, tags)
clone Adaptvx Waypoint-UI          # Waypoint UI (AdaptiveX): Rahmennamen und Aufbau für Skins/WaypointUI.lua
clone Jods-GH AbilityTimeline      # "Better Timeline" (v1.0.3): Themen-System, Rahmennamen und Aufbau für Skins/BetterTimeline.lua; keine Lizenzdatei, nichts übernehmen
clone funkydude BugSack              # BugSack: nur Aufbau und Rahmennamen lesen (sack.lua, config.lua), nichts übernehmen; für Skins/BugSack.lua
clone openmap-world openmap OpenMap  # OpenMap: nur Aufbau und Rahmennamen lesen, nichts übernehmen; für Skins/OpenMap.lua
clone marcusowensofficial-design ForeverDungeonJournal   # Dungeonjournal für WoW Forever: nur Aufbau und Rahmennamen lesen, nichts übernehmen
# Details! Damage Meter: nur die Skin-Schnittstelle lesen (functions/skins.lua, ChangeSkin in
# frames/window_main.lua, classes/include_instance.lua, functions/rowtexts.lua), nichts übernehmen.
[ -d .refs/Details ] && git -C .refs/Details pull -q || git clone -q --depth 1 https://github.com/Tercioo/Details-Damage-Meter .refs/Details
# Baganator, Auctionator, Chattynator, Platynator (plusmouse): die offiziellen Repos sind auf GitHub
# nicht öffentlich erreichbar (Stand 02.12.2026). Gelesen wird ihr Aufbau aus den unveränderten
# Kopien im UI-Paket MiliUI (nur diese Ordner, nichts daraus wird übernommen).
if [ ! -d .refs/MiliUI ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/MiliUIPackage/MiliUI .refs/MiliUI
fi
git -C .refs/MiliUI sparse-checkout set AddOns/Baganator AddOns/Auctionator AddOns/Chattynator AddOns/Platynator
# ForeverWisp (Leitfäden für WoW Forever): kein öffentliches Repo gefunden (Stand 02.12.2026).
# Quelle ist das CurseForge-Paket „foreverwisp“ (gelesen: Fassung 1.22.1), von Hand geladen und
# nach .refs/ForeverWisp-dl/x/ForeverWisp/ ausgepackt. Nur Aufbau und Rahmennamen lesen
# (Navigation.lua, Viewer.lua, Theme.lua, Appearance.lua, CustomThemes.lua), nichts übernehmen; für Skins/ForeverWisp.lua und
# Skins/ForeverWispArrow.lua.
echo "refs in .refs/"
