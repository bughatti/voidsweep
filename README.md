# VoidSweep - Rare & Treasure Radar

**Works on:** WoW Midnight · WoW Forever

> **Please update (December 26, 2026):** on WoW Forever, the shared Void channel has lately been crowded and appears to be griefed by competing addons, so we redesigned it: from December 31 the Void network moves to a new channel every hour. Versions from before December 24 can't follow it: they stay behind on the old channel and share with far fewer players. Update all your Void addons in the CurseForge app. This version also keeps your Void online count after a /reload.

> **New: VoidNet.** All six Void network addons (VoidLayer, VoidSweep, VoidQuest, VoidGather, VoidBounty, VoidDungeon) now share one channel on WoW Forever, so you reach more players. Versions from before November 10, 2026 can't share at all: please update (the CurseForge app does it for you).

**A live map radar: rares, world bosses, treasures and lore that are up right now, with one click to get there.**

VoidSweep reads the game's own live spawn markers, so its pins show what's actually up right now, with the rare's health. It remembers every spot it has seen, shares spots and rare sightings between players, and hides treasures you've already looted. Click any pin for directions. On WoW Forever it spots rares from nameplates, your target and your mouseover, finds treasure chests and supplies (locked or not, and which ones somebody already opened), and tells you which campfires are worth sitting at.

---

## Features

### Live, not static
- **Up right now** — rares, world bosses, treasures and lore objects near you get a bright pin with a white ring; hover a rare to see its health
- **World bosses zone-wide** — the zone's world boss and events show as soon as you open the map, wherever you're standing
- **Remembers what it has seen** — once VoidSweep spots something, its pin stays on your map even after you fly away
- **Starter map included** — a fresh install already knows over 350 Midnight rares, treasures, world bosses and lore spots captured in game, and over 300 WoW Forever rares

### Shared between players
- **Spots others find** — when another VoidSweep player on your realm finds a rare, treasure or lore spot, it's added to your map too, so you can find places you've never been. On WoW Forever spots spread from player to player like a torrent, so you get the ones found while you were offline too
- **Zone catch-up** — entering a zone asks other players for the spots they know there
- **Easy to tell apart** — hover a dot to see whether it's your own spot or another player's, and whether a second player confirmed it; it becomes yours once you see it yourself
- **Rare sightings** — when another player sees a rare up, it lights up on your map for a few minutes
- **Hover a shared pin** to see when it was found and how many players confirmed it
- **Who's here** — entering a zone tells you how many other VoidSweep players are in it (`/vsw here` asks any time)
- **Players-here box** — a small box you can drag anywhere that keeps that count on screen, updated as people come and go (on WoW Forever its **VoidNet** line counts every Void addon player online, each once). Turn it on in the map menu or with `/vsw box`

### Clean map
- **One small colored dot per category** — red rares, orange world bosses, yellow treasures, purple lore, and on WoW Forever pink supplies. Every dot has the same size and brightness; a thin white ring means it's up right now, and its tooltip says the rest
- **Delve treasure that moves every run** (like the blue bags) — each spot you find it in gets a light-blue dot; once it's turned up in the same spot on **3 different visits** the dot turns **dark green**, meaning "it's usually here". Bags with no minimap icon count too — they're recorded when you open them
- **Looted treasures disappear** automatically
- **Rares never disappear** — they respawn, so a rare you've killed stays on your map and gets its white ring again when it's back
- **Click a pin for directions** — sets Blizzard's waypoint and arrow, cleared when you arrive. On another continent it points you to the right portal first, then on to the spot
- **Minimap pins** for remembered spots near you. They also show on VoidGather's gathering HUD

### Map menu
- **A button on the world map** to show or hide each category (with collected/total counts for the zone), completed treasures, minimap pins, sharing and the players-here box

### WoW Forever
- **Every Classic rare on your map** — over 300 rares (Humar the Pridelord, Rocklance, Takk the Leaper and the rest) with a pin where they spawn, one pin per rare. Click for directions.
- **Rares light up when seen:** the Classic world has no live rare markers, so VoidSweep watches nameplates, your target and your mouseover. A rare you see gets the bright ring for 5 minutes ("UP · seen 1 min ago"), and a kill is remembered for 2 hours ("Killed 12 min ago") so you can guess when it's back. Sightings are shared with other VoidSweep players, and a kill on your layer reaches players who log in later too (a kill on another layer doesn't mark it dead for you). Once two players have seen a rare come back after a kill, its tooltip says "Usually back after about 30 min". Where you stood when you first see a rare whose spot Void players haven't confirmed yet is saved and shared, so its pin moves to where players really meet it.
- **Treasure chests and supplies:** WoW Forever has no chest markers, so VoidSweep sees a chest the way you do: hover it, walk up to it or open it. Battered and Solid Chests, footlockers, strongboxes and the rest get a yellow dot; **supplies** (Food Crates, barrels of milk and water, Weapon and Armor Crates) their own pink one. A chest you or another Void player saw in the last 15 minutes gets the white ring, with **Locked** (from its tooltip, or because you just picked its lock) and how long ago; one somebody opened says so for 30 minutes, so nobody runs to an empty spot. Opening one where nobody knew a chest could be saves that spot; to see the spots you opened chests at, turn on **Chests I opened before** in the map menu (off by default, so a rogue leveling Lockpicking on footlockers doesn't end up with a dot for every one). **Possible spots** (every place one can appear, from VoidDB) are off by default: turn them on in the map menu or with `/vsw chests`
- **Wandering quest NPCs:** some quest givers walk a long road (Rexxar in Desolace walks about 10,000 yards a loop). When you or another Void player of your faction sees one, a green pin shows where, with how long ago, for 20 minutes. When nobody has seen it lately, its usual road is drawn as small green dots, but only for NPCs that Void players have seen on that road on WoW Forever. Never the other faction's, never one whose quests you've all done. Turn them off in the map menu (Wandering NPCs).
- **Rares in dungeons and raids:** a rare (or rare elite) that shows up on a nameplate, your target or your mouseover plays a sound and says "Blind Hunter is here!", once per rare per run. Inside, there's no map pin and nothing is shared (every group has its own copy of the dungeon). With **VoidGPS**, its rare popup does this instead, so you never get two alerts.
- **Is this campfire worth sitting at?** Walk up to a player's campfire and a small box tells you, for *you*: "Worth sitting: 3 new buffs", or "Nothing new for you here". Each camp item gets a line: **NEW** with what you'd gain at your level (+8% stats, +21 Stamina...), **have** (minutes left), **covered** (your class buff of that kind already gives it, and they don't stack), **no use** (Intellect on a rogue, the other faction's banner) or **wait** (the tent's rested XP is on cooldown). While you rest it counts down to your buffs. Hovering a camp item adds the same verdict to its tooltip.
- **Campfires on your map:** when a VoidSweep player sits at a campfire, every Void player sees a fire icon on the world map and minimap. It goes away 10 minutes after the last player there reported it. Hover it for what's at the fire, judged for you, and which layer it's on; click it for the way there. A fire in your zone with a buff that's **NEW** for you brings up a small popup with how far it is, **Go**, and **Hop** when it's on another layer. Turn the icons, your own sharing or the popup off in the map's VoidSweep menu.
- **Sleeping bag invites:** unroll your Cozy Sleeping Bag and whispers with "bag" get a party invite for 15 minutes, with a whisper back saying where your bag is, with map coordinates ("Durotar (45.6, 13.1)") (never a plain "inv", one invite per player per bag). The camp box gets a **Bag** button: one click says it in /say and puts a star on you so they can find you; right-click takes the star off
- **Layers:** a rare a Void player sees on another layer of your zone asks "Hop there?", and one click brings you over with a Void player's help (`/vsw hop` hops to any other layer). Every VoidSweep player can bring others over: when one on your layer asks, you send a quick group invite that ends on its own (only while you're solo and out of combat, at most once every 2 minutes); **Help Void layer hopping** in the Void hub's quick switches turns that off (one switch for every Void addon). For a layer window, your layer under the minimap and one-click hops, add **VoidLayer**: it's on the same network.

---

## Slash Commands

| Command | What it does |
|---|---|
| `/vsw` | Open the map and say how many things are up and remembered |
| `/vsw rare` · `/vsw chest` · `/vsw worldboss` · `/vsw lore` · `/vsw supply` | Show or hide that category (supplies: WoW Forever) |
| `/vsw completed` | Show or hide treasures you've already looted |
| `/vsw minimap` | Minimap pins on or off |
| `/vsw sync` | Sharing with other players on or off |
| `/vsw here` | How many other VoidSweep players are in your zone |
| `/vsw box` | Players-here box on or off |
| `/vsw net` | Check that sharing works on your realm, and see how many other VoidSweep players are online there |
| `/vsw camp` | WoW Forever: the campfire box on or off |
| `/vsw bag` | WoW Forever: sleeping bag invites on or off |
| `/vsw chests` | WoW Forever: possible chest and supply spots on or off |
| `/vsw layers` | WoW Forever: the layers in your zone (VoidLayer's window if you have it) |
| `/vsw spawns` | List the treasure spots recorded for the delve you're in |
| `/vsw clear` | Forget every spot VoidSweep has learned or been sent |

---

## Getting Started

1. Install with the CurseForge app, or copy the `VoidSweep` folder into `World of Warcraft/_retail_/Interface/AddOns/` (WoW Forever: `_forever_/Interface/AddOns/`).
2. Restart WoW or `/reload`.
3. Open your map in any zone — the dots are VoidSweep. Click one to head there.

---

## Privacy & Data

- **What's shared:** spots VoidSweep finds (their name, kind, zone and map position), and when you see a rare or world boss up, which one and its health. On WoW Forever also the chests and supplies you see or open (which one, its spot from VoidDB, locked or not, and the layer number), and when you saw a rare killed (and the layer number), and how many minutes a rare stayed down before you saw it again (rounded: 5, 10, 15, 20, 30 ... minutes). And where you stood when you first saw a rare whose spot Void players haven't confirmed yet (once per rare). Nothing about your character, bags or gold.
- **How:** by hidden addon whisper, one player at a time. Like any whisper, the player who gets it can see which character sent it. "It's up" alerts go out live; that's what they're for.
- **Passed on (WoW Forever):** a spot two players agree on, and a kill time, is passed along by the players who have it; whoever gets it from them sees their name, not yours. One player's spot alone isn't passed on, so a single bad report can't spread. Votes are counted with a one-way code, not names; a spot keeps its finder's name only when an older VoidSweep reported it directly.
- **VoidNet, one network for the Void addons (WoW Forever):** VoidSweep, VoidLayer, VoidQuest, VoidGather, VoidBounty and VoidDungeon players of your faction meet in **one** hidden channel whose name and password change every hour, with backups. Spots, kill times and respawn times ride it.
- **Hard to break:** if someone takes the channel over, bans or kicks Void players or changes its password, everyone moves to a backup and that player is ignored for 24 hours. Nothing is shown as a list of names.
- **Kept on your computer:** the Void players you heard from in the last 2 hours (names and a time, deleted after 2 hours, never shown or shared) and players marked for attacking the channel (24 hours).
- **Older VoidSweep versions only reach each other.** Since December 22, 2026 the old channel is gone: it used up one of the chat channel slots the game allows. The old spot messages stop by themselves once no older version has been seen for 30 days (they start again if one shows up); `/vsw net` shows when one was last heard.
- With sharing off (`/vsw sync`), VoidSweep sends and takes nothing, and only your own sightings show.

---

## Good to Know

- **Settings are per character.** Each character keeps its own VoidSweep settings, and a new character starts with the settings of the one you played last, so nothing resets when you update. If you also run a Void addon with the hub icon by your minimap (VoidBags, VoidAH, VoidGather, ...), right-click it and pick **Copy settings from...** to take another character's settings. Your learned and shared spots stay shared.
- The game only shows a rare or treasure to addons when you're fairly close, so a spot appears once you or another VoidSweep player passes by.
- Sharing reaches players on your realm group who are online and running VoidSweep.
- Learned spots are saved per account; looted treasures are tracked per character.

---

## Compatibility

- **WoW Midnight** 12.1.5 (Season 2)
- **WoW Forever**
- Standalone — nothing else to install

---

## Credits

- **WoW Forever rares, treasure chests, supplies and their spawn spots** come from VoidDB. **VoidDB**, the game data the Void addons ship, is built from Blizzard's game data, finds shared by Void players, and open data: NorgannonDB by Maro, QuestieDB, pfQuest by Shagu, DungeonJournal by Exehn and CMaNGOS classic-db (GPL-3.0; pfQuest MIT). Full credits and licences: NOTICE.txt in the addon folder. Thank you to all of them.
- **Camp items and their buffs** come from [Campfire Tooltips: Forever](https://www.curseforge.com/wow/addons/campfire-tooltips) by GideonWhitlock (GPL-3.0-or-later, [source](https://github.com/GideonWhitlock/wow-forever-addons)). Thank you.

---

*Part of the Void addon family by Vede · GPL-3.0 licensed · [Source & bug reports](https://github.com/bughatti/voidsweep) · [All Void addons](https://www.curseforge.com/members/bughatti/projects) · free M+ & raid player lookups at [voidscout.io](https://voidscout.io) · more at [tinkerline.io](https://tinkerline.io/addons/voidsweep/) · [Discord](https://discord.gg/7ZHmx7zMDh)*
