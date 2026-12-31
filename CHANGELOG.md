# VoidSweep Changelog

## 1.0.0 — 2026-12-30

- **VoidSweep is now part of VoidLayer** (its Treasures & camps part). This version only hands your treasure spots, campfires and settings over to VoidLayer; updating installs VoidLayer for you.

## 0.2.69 — 2026-12-28

- **Resize any Void box: hold Ctrl + Alt and roll the mouse wheel over it.** It grows or shrinks around its middle, keeps its size and its spot after a reload, and comes back to the same place when you shrink it again next to the edge of the screen. The plain mouse wheel stays the camera's.
- Boxes that resize: the campfire box, the campfire alert and the Players online box.

## 0.2.68 — 2026-12-26
- **WoW Forever: the Void network now keeps its trusted keepers up to date by itself.** Players who have shared confirmed data for a month become keepers, and keepers who stop playing drop out, so finding a helper on another layer keeps working as the network grows. Contributions are only recorded on each player's own PC.
- **WoW Forever: zone keepers now work for the Alliance too.**

## 0.2.67 — 2026-12-26
- **WoW Forever: everything you share now also travels over the Void swarm,** not only the shared channel: herb, ore and skinning spots, quest and dungeon finds, rares, layers and the rest. The swarm has no size limit and no channel a griefer can take over, so sharing keeps working as more players join. Each kind of data only goes to players who share that kind (quest data never reaches someone without a quest addon), and a spot still only counts once several different players report it.

## 0.2.66 — 2026-12-26
- **WoW Forever: layer hops between Void players work much better.** Your addon carries the Void layer engine, which now finds helpers through each zone's *keepers*: a few long-time Void players who know which Void players are on which layer. With Help others change layer on (as before), you're one of the players others can find.
- **The next Void network now runs for everyone,** beside the current one: a few short whispers a minute, never in fights, dungeons, raids or battlegrounds.
- If you've shared a lot with other Void players for a month, your addon may also help as a zone keeper. A chat line tells you when it starts; turn off "Help others change layer" to stop.

## 0.2.65 — 2026-12-26
- WoW Forever: after a /reload the Void online count no longer drops to just your hourly channel for a minute or two: the lobby is read again right away and its last count is shown until then.
- Under the hood: groundwork for the next version of the Void network (switched off for now: nothing changes for you).

## 0.2.64 — 2026-12-24
- WoW Forever: while you hold a random hourly channel, the Players online count also counts the players in your half's usual channel, so it shows the whole network again instead of only you.

## 0.2.63 — 2026-12-24
- WoW Forever, fixed (the random hourly channels from December 31): the known Void player who picks the next hour's channel no longer picks a second one after a /reload in the last minutes of the hour. The channel already picked is kept, also when the reload ends after the hour.
- WoW Forever, fixed: right after logging in, the channel a picker had just made could be dropped because the game hadn't shown its member list yet. It now looks again for a few seconds first.

## 0.2.62 — 2026-12-24
- **WoW Forever: the Void sharing network gets much harder to grief.** From December 31 each hour's channel gets a random name, picked by a known Void player who joins it first (so they own it and nobody can ban others there), and the name is passed to every Void player over hidden whispers. Until now anyone could work out the channel names from the public code, sit in them ahead of time and keep players out. Until the 31st nothing changes. After it, older versions stay on the old channels and share with fewer players: update every Void addon.
- A channel name sent by players the addon doesn't know yet is checked before you stay (is its owner a known Void player?), and players who send fake names are ignored for the rest of the hour. Bursts of fake whispers can't pile up or make you hop channels.
- Fixed: on WoW Forever the network read only your first name. It now uses your first name and surname, the way other players see you.
- Shared spots (WoW Forever): a player only earns trust for a spot that another player saw too, once per spot, so two alts can't build trust by confirming each other.

## 0.2.61 — 2026-12-23
- **WoW Forever: the Void sharing network is now two halves.** The shared channel had grown to about 240 players, and the game started turning late joiners away ("blocked" right after logging in, or after the network moved channels). Each player now uses one of two channels, picked from their name, and the two halves tell each other how many are on the other side and who, so the Players online count still covers everyone and shared data still crosses over. Older versions all stay in the first half: update every Void addon.
- **WoW Forever, fixed: kept out of the channel for the rest of the hour.** When the channel won't let you in, the addon now tries again every 5 minutes, and a /reload tries again straight away. The status line no longer says you were banned: the game only says "not allowed", and a full channel is the likely reason.

## 0.2.60 — 2026-12-23
- **WoW Forever, fixed: "Layer helpers" showed 0.** Since the 12-22 update the Players online box and the layer window only counted players heard from since you logged in. They now count the Void players on the shared channel (every one of them can help you hop), less those who turned Help others off.
- **WoW Forever: when the Void sharing channel won't let you in,** the addon asks Void players who are inside. If they are, it stops knocking for the rest of the hour (every try leaves a dead channel entry until you log out), keeps sharing with the players it has heard from, and tries the next hour's channel. The status line says the channel "keeps you out (it may be full, or you were banned)".
- Fewer hidden whispers to players who have logged off: Void players heard from in the last few minutes are asked first, and a player who turned out to be offline is left alone for an hour (was 30 minutes).

## 0.2.59 — 2026-12-22
- **WoW Forever, fixed: Void sharing stuck on "blocked".** Each Void addon also kept its own old channel, and channels the game refused stayed in your list, until every chat channel slot the game allows was full and no channel could be joined. Void addons now use one channel only, leave the old ones and clean up after themselves. Versions before this one only reach each other: update all your Void addons.
- The Void addons panel matches VoidBars 2.0.2 ("Bars & combat" with its parts listed under it).
- Per-character settings are saved for a character new to the addon too.

## 0.2.58 — 2026-12-20
- **WoW Forever, fixed: "You aren't in a party." after a layer hop, from other addons too.** When the hop's helper leaves, the game still counts you as "in a group" of one for a while, and any addon that talks to the party then (DBM does) got that line back in chat. While nobody else is in your group it is now hidden; in a real group it still shows.

## 0.2.57 — 2026-12-14
- **WoW Forever, fixed: a "blocked action" error from VoidNet during fights.** When the game turned you away from the Void sharing channel and the retry landed in a fight, the addon tried to leave the channel mid-combat, which the game blocks (BugSack showed `LeaveChannelByName`). It now waits until the fight is over, then rejoins.

## 0.2.56 — 2026-12-12
- **WoW Forever: chest spots you opened before no longer stay on the map.** Every chest you opened where none was known to spawn was saved as a spot and kept a yellow dot on the map and minimap for good, so a rogue leveling Lockpicking on footlockers ended up with dozens of them. The spots stay saved, but now show only when you turn on **Chests I opened before** in the map menu (off by default). Chests seen in the last 15 minutes and ones opened in the last 30 still show as before.

## 0.2.55 — 2026-12-12
- **WoW Forever, fixed: a stray "You aren't in a party." in chat.** When a layer hop didn't go through (you accepted the helper's invite but the group never formed), VoidLayer still tried to leave the group as it moved on, and the game answered "You aren't in a party." at what looked like random moments. Now it only leaves a group you're really in. The fix reaches every Void addon you run.
- **WoW Forever, fixed: the players box could say "rejoining..." for minutes after you were back in.** When the game turns you away from the Void sharing channel for a moment (it does that after some loading screens), VoidNet tries again and gets back in, but the box only showed your numbers again at its next 5-minute check. Now it reads the channel as soon as you're back in, so the numbers return within seconds.

## 0.2.54 — 2026-12-10

- **WoW Forever: wandering quest NPCs.** Some quest givers walk a long road and are hard to find: Rexxar in Desolace, Morin Cloudstalker, Gann Stonespire, Warcaller Gorlach, Crier Goodman, Nikova Raskol and 17 more. When you or another Void player of your faction sees one (nameplate, target or mouseover), a green pin shows where, with how long ago, for 20 minutes. When nobody has seen it lately, its usual road is drawn as small green dots, but only where Void players have seen it on that road on WoW Forever (2 or more players). Never the other faction's, never one whose quests you've all done. Map menu: Wandering NPCs.

## 0.2.53 — 2026-12-09

- **WoW Forever, fixed: Void addons no longer take your low chat channel numbers.** The Void sharing channels used to be joined before the game's own, so General or Trade had a different number for you than for everyone else (ask a guildie "what number is General?" and yours didn't match). Now the Void channels are moved behind the game's channels and any you joined yourself, keeping their order, so /1, /2 and the rest match everyone else's. It happens by itself a few seconds after you log in, never in combat or in a battleground.

## 0.2.52 — 2026-12-08

- **WoW Forever, fixed: Void sharing no longer shows "blocked" after a loading screen.** Right after a loading screen (entering a dungeon, a battleground, a /reload) the game can turn you away from the sharing channel for a moment. VoidNet read that as a ban and used up every backup channel in seconds, so sharing stayed "blocked" for up to an hour. Now it tries the same channel again (after 20, 40 and 80 seconds) and only moves on if it keeps being refused; a real ban or a changed password still moves on at once. While it tries again, the Players online box says "rejoining..." instead of "blocked".

## 0.2.51 — 2026-12-07

- **WoW Forever: hijackers of the sharing channel are kept out, without hurting innocent players.** Only an act the game itself names (someone kicking or banning a player, or changing the channel password) can mark a player as a hijacker, and only after they were asked and never answered as a Void player over about half an hour; a Void player heard from in the last hour is never marked. Such a mark is shared with other Void players (it counts once 3 of them saw it), and a Void player who owns the channel bans marked hijackers from it. What is only suspected (someone handed moderator powers by hand, a refusal right after someone gained power) stays on your client: that player just isn't handed the channel.
- **WoW Forever, fixed: sharing no longer gets stuck on "blocked".** When VoidNet moved to a backup channel, it joined the new channel before the game had let go of the old one; the game refused that join, it was read as a ban, and every backup of the hour went in seconds: the players box said "blocked" until a /reload. It now leaves first and joins once the old channel is gone, and tries a refused join once more before it counts. When every backup refuses you (someone can take them over, since the names come from public code), it falls back to one of the hour's channels that still lets you in and stays there, instead of showing "blocked" for the rest of the hour; only if all four refuse you does it show "blocked", and it tries again every 5 minutes. A channel owner who doesn't answer now gets 5 checks a minute apart (was 3, 30 seconds apart) before everyone moves, so a Void player busy in a long boss fight isn't taken for a hijacker.

## 0.2.50 — 2026-11-26

- **Fixed: Void players losing each other every hour (WoW Forever).** On the hour, every player's addon checked the new hour's shared channel at once. With 200+ players the channel's owner couldn't answer them all in time, so most addons gave up on it and moved to backup channels: within minutes everyone was spread over 4 channels, sharing only with a slice of the others, and the players box dropped (230 to 65 on the Alliance side). Now a few players check right away and the rest later, spread out, so everyone stays together. A channel taken over by someone else is still left within minutes. Also: the players box shows the right count a minute after the hour instead of five, and a channel's owner is no longer missed in channels of 300+ players.

## 0.2.49 — 2026-11-25

- **Campfires on your map (WoW Forever).** When a VoidSweep player sits at a campfire, it shows on every Void player's world map and minimap as a fire icon. It goes away 10 minutes after the last player there reported it. Hover it to see what's at the fire, judged for you (NEW / have / no use), which layer it's on, and how many players reported it. Click it for the way there.
- **A small popup** when a fire in your zone has a buff that's NEW for you: how far and which way, its items, a **Go** button, and a **Hop** button when it's on another layer. The player who reported it is asked first, because they're standing on that layer.
- **Only a real campfire counts:** a fire shows only where a campfire was actually seen, so an inn fireplace (which gives the same buff) never shows as one.
- Switches in the map's VoidSweep menu: **Campfires** (the icons), **Share campfires I'm at**, **Campfire popup**.

## 0.2.48 — 2026-11-24

- **Layers work again after the game's November 20 update (WoW Forever).** The update gave every NPC a number of its own, so the layer read off the NPCs around you kept jumping. The layer engine every Void addon shares (from VoidLayer 0.6.0) now names your layer itself and lets the game keep the name right: a world refresh or a hop gives you a new name, Void players who turn out to be on one layer take one name, and a layer hop turns down an invite from a helper who's on your layer already.

## 0.2.47 — 2026-11-22

- **Sleeping bag: where it is, with coordinates (WoW Forever).** The invite whisper and the /say line name the spot with map coordinates, like "Durotar (45.6, 13.1)", instead of just the zone, and keep the bag's own spot after a reload.
- **Fixed: per-character settings on WoW Forever** after the game stopped giving addons your realm's name.
- **Layer hopping:** only layers a Void player can bring you to are offered (the same change as VoidLayer 0.5.2).

## 0.2.46 — 2026-11-20

- **Morgaine the Sly (Elwynn Forest) at her real spot (WoW Forever),** confirmed by players.
- **English names only.** A rare or chest shared by a player whose game is in another language is used only with its English name.

## 0.2.45 — 2026-11-20

- **More rares and treasure chests (WoW Forever).** 342 rare spots (was 326), and chest spots updated from WoW Forever's newest data.

## 0.2.44 — 2026-11-20

- **The first rare spots measured by VoidSweep players (WoW Forever).** Two or more players met Azzere the Skyblade and Sorrow Wing in the same place, so their pins now sit where players actually find them instead of where outside data put them. Every rare you see helps: once two players agree on a spot, the next version ships it.

## 0.2.43 — 2026-11-20

- **The camp box sees the Spinning Wheel** (WoW Forever), and the Loom, Tanning Rack, Anvil, Greenhouse, Field Guide and Basic Campfire. They were never recognized because their names are also ordinary world objects; now they count when you're at a campfire.

## 0.2.42 — 2026-11-18

- **Sleeping bag star after your group forms (WoW Forever).** The game takes raid markers off when a group forms, so your star was gone just when your guests could use it. The Bag button now turns into a gold **Star** button: one click puts the star back and says the bag line in /say again.
- **One chat line per rare.** A rare in view said "is up" again every minute; now once while it stays up (again after 5 minutes, a kill, or news from another layer).
- **Rare pins move to where players meet them (WoW Forever).** Where you stood when you first saw a rare whose spot Void players haven't confirmed yet is saved and shared; once two players agree, VoidDB ships that spot.
- `/vsw net` also says what came in from other players and how many questions you answered.

## 0.2.41 — 2026-11-17

- **WoW Forever: treasure chests and supplies on your map.** Forever has no chest markers, so VoidSweep never showed one. Now it sees a chest the way you do: hover it, walk up to it or open it. Battered and Solid Chests, footlockers, strongboxes and the rest get a yellow dot; supplies (Food Crates, barrels of milk and water, Weapon and Armor Crates) their own pink one and their own switch in the map menu.
- A chest seen in the last 15 minutes (by you or another Void player) gets the white ring, with **Locked** from its tooltip or because you just picked its lock; one somebody opened says so for 30 minutes. Opening one where nobody knew a chest could be adds that spot to your map. Every place one can appear (from VoidDB) is off by default: map menu **Possible spots**, or `/vsw chests`.
- **Smaller dots, all alike:** every dot is now the same small size and brightness on the world map and the minimap (like VoidGather); a thin white ring means it's up right now, and hovering a dot says the rest.
- WoW Forever: the vignette scanner no longer runs there (Forever has none).

## 0.2.40 — 2026-11-17

- **Layer helping finds players faster (WoW Forever).** A layer question now reaches the Void players it asks in about a second instead of eleven, so Refresh and hops see the other layers right away. Same message rate over time, well under the game's limit.

## 0.2.39 — 2026-11-17

- **VoidNet: one hidden channel for every Void addon (WoW Forever).** VoidLayer, VoidSweep, VoidQuest, VoidGather, VoidBounty and VoidDungeon now share ONE channel instead of one each. The Void players box shows **VoidNet** (every Void addon player online, each counted once) with **Layer helpers** under it. Players on an older version are still reached through the old channel, which goes away 30 days after the last of them updates.
- **Harder to grief:** the channel name changes every hour, with backups. If someone takes the channel over, bans or kicks Void players, or changes its password, every Void addon moves to the backup and ignores that player for 24 hours (a report from others counts only when 3 different Void players saw it). Nothing is shown as a list of names.
- **Help others change layer** moved to the hub's single **Help Void layer hopping** switch (the same one every Void addon uses).

## 0.2.38 — 2026-11-15

- **A Hop nobody could do now says why:** how many Void players on that layer were asked, and for each, whether they were in a group or fighting, had moved off that layer, had helping others turned off, or didn't answer. A player who moved off is no longer offered for that layer.

## 0.2.37 — 2026-11-15

- **Credits:** the game data this addon ships is now called **VoidDB**; full credits and licences of the open data in it are in NOTICE.txt and the README.

## 0.2.36 — 2026-11-15

- **WoW Forever: rare, treasure and lore spots now spread to everyone**, including players who log in later, over the Void sharing network (the one VoidQuest and VoidDungeon use). Two players' spot still confirms it on your map. You don't need VoidQuest for it.
- **Kill times stay around.** A rare another Void player killed on your layer shows as killed (with how long ago) even if you logged in after the news went out. A kill on another layer doesn't mark it dead for you.
- **"Usually back after about 30 min."** When Void players see a rare come back after a kill, the time it was down is shared. Once two players agree, the rare's tooltip says how long it usually stays down.
- **Players on older versions keep working.** Once no older VoidSweep has been seen for 30 days, the old spot messages stop by themselves (they start again if one shows up). `/vsw net` shows when one was last heard. Live "it's up" alerts and the players-here count work as before.

## 0.2.35 — 2026-11-14

- The shared layer network now passes along how many players each Void player has seen on its layer (VoidLayer shows the quietest layer from it), and as a group leader VoidSweep re-invites a member who asks to rejoin onto your layer (VoidLayer's Rejoin button). Nothing else changes in VoidSweep.

## 0.2.34 — 2026-11-14

- **Sleeping bag invites (WoW Forever).** Unroll your Cozy Sleeping Bag and whispers with "bag" ("bag?", "sleeping bag pls") get a party invite for 15 minutes, with a whisper back saying where your bag is. Never a plain "inv", never a raid, one invite per player per bag, only while you can invite. The camp box gets a **Bag** button: one click says it in /say and puts a star on you so they can find you; right-click takes the star off. `/vsw bag` turns it off. A /reload keeps the bag going.
- **WoW Forever layers:** layer names are now the same for everyone on a layer ("Layer 6832"): tested with two players side by side, only the first number in the game's id is the layer. Rares "on another layer" are judged by it too, and a companion pet can't flip your layer any more.

## 0.2.33 — 2026-11-14

- **WoW Forever layers:** the layer network VoidSweep shares with VoidLayer got VoidLayer 0.2.0's update: layer names are the same for everyone ("Layer 98"), and your layer is read again right after the game's world refresh moves you (it kept showing the old one for up to 3 minutes).

## 0.2.32 — 2026-11-12

- **Fixed: a side of a box could be missing**, e.g. the right line of the recipes box and its buttons when the game window is an odd number of pixels wide. Every Void box now always shows all four border lines.

## 0.2.31 — 2026-11-12

- **Fixed: any chair counted as a Camp Chair** (an inn chair, the chairs in Scarlet Monastery). A chair counts only at a campfire now; a real Camp Chair is still always recognized.
- **Fixed: the campfire box popped up inside a dungeon** (a group member's campfire). It stays out of dungeons and raids now; hovering a camp item there still shows its verdict in the tooltip.
- **Rares in dungeons and raids:** a rare or rare elite you see on a nameplate, your target or your mouseover now plays a sound and says "<name> is here!", once per rare per run (no map pin, nothing shared: every group has its own copy). With VoidGPS's rare alerts on, VoidGPS speaks instead, so it's never twice.
- **WoW Forever:** the addon list no longer calls VoidSweep a Midnight radar; it works on WoW Forever too.
- **The players-here box:** its tooltip no longer covers the box while you drag it, and it opens above or below the box depending on where the box sits on screen.
- **Void hub button:** left-click opens one panel with all your Void addons by name, grouped, each with its own on/off switches (it replaces the ring of icons), with a background slider. The hub's info window now stays where you put it.

## 0.2.30

- **WoW Forever: sharing per faction** (the network VoidSweep shares with VoidGather and VoidLayer). Messages to the other faction never arrived and the players box counted them; Horde and Alliance now each have their own channel. `/vsw net` shows bounced whispers. Older versions stay on the old channel: please update.

## 0.2.29

- **WoW Forever, layer hops** (the engine VoidSweep shares with VoidLayer): when the Void players on another layer can't bring anyone over right now, the hop message now says so instead of "no Void player", and the player who brought you over is listed on the layer you landed on.

## 0.2.28

- **WoW Forever, layer hops** (the engine VoidSweep shares with VoidLayer): a hop now finishes as soon as you've moved to the other player's layer, and you're always taken out of the hop group afterwards. Before, a hop could wait for a stale layer number and leave you grouped.

## 0.2.27

- **WoW Forever:** pins to another continent take the zeppelin (and VoidGPS's learned boats when installed).

## 0.2.26

- **Nothing about other players is saved any more:** the short list of players who had just logged off (it kept the online count right after a reload) now lasts only for your session, and the old saved list is deleted.
- "Hop to any layer" with nobody to bring you over now says "on another layer", not "on that layer".

## 0.2.25

- **Layer hops that work:** a hop needs a Void player on the other layer to send you an invite, and with hosting off by default there was almost never one. Helping others change layer is now **on by default**, so every VoidSweep player can bring others over. A helping player only invites while solo, alive, out of combat and outside instances, at most once every 2 minutes and 8 times an hour, and the group ends on its own. A one-time chat line says so; the Void hub's quick switches (or `/vsw host`) turn it off, and anyone who turned it off before keeps it off.
- **One layer network with the new VoidLayer addon:** layers, hops and rares now go over their own hidden channel (daily password) shared by VoidSweep and VoidLayer players, so there are more players to hop with. With both installed, only one of them does the work.
- **Rares on other layers:** a rare a Void player sees on another layer of your zone asks "Hop there?", and the player who saw it brings you over.
- **No more "try again in a few seconds":** when nobody is known on that layer yet, a hop asks around and carries on by itself.
- Layers have short names now ("Layer A", "Layer B").
- **The campfire box closes when you leave:** right away when you ride, fly or take a flight path out of the fire's range, and 20 seconds after you walk off (it could stay about 40).
- **The Layers window moved to VoidLayer:** with both installed there were two windows showing the same thing. **Layers...** in the map button menu (and `/vsw layers`) opens VoidLayer's window, or lists the layers in chat without it.

## 0.2.24

- **Sit button on the campfire box:** one click and you sit down by the fire; rest a minute and the camp's buffs land. It hides while the rest timer counts down.
- **Close button (x) on the campfire box:** done with a fire? Close the box; it comes back at the next campfire you walk up to.
- **Fixed: box borders missing a side.** A box's left, right or bottom line could vanish, depending on where it sat on screen (the campfire box and its Sit button, the Layers window, the Players online box). Borders are now exactly one screen pixel and drawn so they can't round away.

## 0.2.23

- **Fixed: the campfire box now knows which buffs you already have.** On WoW Forever all camp buffs come as one buff, "Camp Benefits", that lists what you got ("Lodestone: Melee Attack Power increased by 32."). The box now reads that list, so after resting those items show **have** (with minutes left) instead of still saying NEW, and "Worth sitting" only counts what you'd really gain at the next camp.

## 0.2.22

- **WoW Forever: is this campfire worth sitting at?** Walk up to a player's campfire and a small box judges it for you: "Worth sitting: 3 new buffs" or "Nothing new for you here". One line per camp item: **NEW** with what you'd gain at your level, **have** (minutes left), **covered** (your class buff of that kind already gives it; they don't stack), **no use** (Intellect on a rogue, the other faction's banner) or **wait** (the tent's rested XP is on cooldown, or you're already rested). While you rest it counts down to your buffs, and the lines turn to "have" when they land. Items show up as you walk up to them or hover them, and hovering adds the same verdict to the item's tooltip. The box opens at the fire and goes away 20 seconds after you leave; drag it anywhere, `/vsw camp` turns it off. Camp item data from Campfire Tooltips: Forever by GideonWhitlock (GPL-3.0-or-later).
- **Layers window stays up:** Esc no longer closes it (only its X does), and it comes back after a reload or login if you left it open.

## 0.2.21

- **WoW Forever: layer hop.** `/vsw hop` moves you to another layer in your zone, `/vsw hop 6833-21` to that one. A VoidSweep player on that layer sends you a group invite, VoidSweep accepts it (only that one invite), checks that your layer really changed, and leaves the group again. No host answers, or you didn't move? It tries the next one. One hop every 5 minutes.
- **A rare up on another layer with a Void host there** now pops up "Hop?"; one click and you're on your way.
- **Hosting is opt-in:** `/vsw host`, or **Sweep: Host layer hops** in the Void hub's quick switches. Hosts only invite while solo, out of combat and outside instances, at most once every 2 minutes, and leave the group on their own after 3 minutes.
- If leaving the group ever sends you back to your old layer, VoidSweep notices and keeps you grouped on later hops (`/vsw hopstay` to change).
- **Layers window:** `/vsw layers`, or **Layers...** in the VoidSweep world-map button menu. It shows your layer, every layer other VoidSweep players reported in your zone (how many Void players, and a **Hop** button where one of them hosts), **Hop to any layer**, **Refresh**, what a hop is doing right now, the 5-minute hop timer, and the two options (host hops for others, stay grouped after a hop). Drag it anywhere; Esc closes it. `/vsw layers text` still prints the list in chat.

## 0.2.20

- **WoW Forever: which layers other VoidSweep players are on.** `/vsw layers` asks the VoidSweep players in your zone and shows each layer with how many Void players are on it, for example "6833-20 (you + 1 Void player) · 6833-21: 2 Void players". The map button's tooltip shows the same. When a rare is reported up on another layer, VoidSweep asks quietly, so it already knows whether a Void player is over there (that's what the coming layer hop needs).
- Only players in that zone answer, everyone else stays silent; a zone is asked about at most every 5 minutes, and only VoidSweep players in the sharing channel get an answer. Names are never shown or saved.

## 0.2.19

- **WoW Forever: rares know their layer.** Forever splits each zone into layers, and a rare that's up on someone else's layer isn't there for you. VoidSweep now works out your layer from the NPCs around you, and every rare sighting carries the layer it was seen on. Shared sightings say **your layer** or **another layer, not up for you**, in chat and on the map pin, so you stop riding to rares you can't see. A kill on another layer no longer marks the rare dead on yours.
- **Your layer** shows on the VoidSweep map button's tooltip and with `/vsw layer`.
- Players on 0.2.18 don't see sightings from players who know their layer until they update.

## 0.2.18

- **WoW Forever: sharing moved to a new password-protected channel, a fresh one every day.** The old channel was open: anyone could join it by hand, become its owner and ban players, which silently stops their sharing (it happened to VoidQuest's channel). Now every VoidSweep player joins that day's channel with its password, and at 00:00 UTC everyone moves to the next one together, so even if someone gets in, it only lasts until the next day. Players on older versions aren't counted until they update. Retail is unchanged.
- **"blocked" in the players box** when the game won't let you into the sharing channel, and `/vsw net` says why.

## 0.2.17

- **See what sharing is doing.** `/vsw net` now starts with the sharing traffic since the counter started: what was sent to and received from other VoidSweep players, and how often nothing went out because nobody else was online.

## 0.2.16

- **WoW Forever: rare pins light up.** The Classic world has no rare markers, so VoidSweep now sees a rare the way you do: its nameplate shows up, you target it or point at it. Its pin gets the white "up" ring for 5 minutes ("UP · seen 1 min ago"), and a kill is remembered for 2 hours ("Killed 12 min ago"), so you can tell when it might be back.
- **Shared with other VoidSweep players:** when someone sees a rare up, you get "Rathorian is up (seen by ...)" in chat and the pin lights up on your map too. Only rares VoidSweep knows, near their spot, are accepted.

## 0.2.15

- **WoW Forever: every Classic rare on your map.** Over 300 rares (Humar the Pridelord, Rocklance, Takk the Leaper and the rest) now have a pin where they spawn, one per rare, with directions on click. The Classic world shows no live markers for rares, so these pins show where to look; they don't light up when the rare is up. Data from VoidDB, see Credits.
- **The starter map is refreshed** with more Midnight rares, treasures, world bosses and lore spots. From now on it can also take in spots two or more players have shared (never single reports).
- **Starter-map pins say so.** Hover one you haven't seen yourself and it reads "Known spawn spot" instead of "Seen here before".
- **WoW Forever: the players box is right after a /reload.** Players who logged off stay on the sharing channel's list; VoidSweep already left them out once a message to them bounced, but forgot that on every reload, so the count jumped up for a minute. It now remembers.
- **Licence: VoidSweep is now GPL-3.0** (was MIT), because VoidDB's data includes GPL-3.0 open data. See Credits in the README.

## 0.2.14

- **WoW Forever: the players box shows the right count.** VoidGather, VoidQuest and VoidSweep each read their own sharing channel's member list, but the game hands out only one list at a time, so they took it from each other. A count could stick, and VoidSweep could lose its list of players to send rare alerts to. They now take turns.
- **Offline players stay off the count.** A player who logged off stays at 0 until a message to them goes through again. Before, they came back as "online" every 30 minutes.

## 0.2.13

- **Fixed: sharing errors during encounters.** While the game's chat lockdown is on (boss fights), system messages are hidden from addons; VoidSweep read one and errored. It now skips them.
- **Fixed: "VoidSweep tried to call a protected function".** It joined its sharing channel again even when already in it, which the game blocks in combat. It now joins only when it isn't in the channel, and waits until combat or the lockdown is over.

## 0.2.12

- **WoW Forever: offline players no longer counted or messaged.** Forever's sharing channel still lists players who have logged off. When one of them can't be reached, VoidSweep now leaves them out for 30 minutes, so the players box shows who's really online and rare alerts go to players who can get them.
- **The players box says "Players online" on WoW Forever** (it counts players online, not per zone, there), and it has room for VoidQuest's line too.

## 0.2.11

- **Sharing works again on WoW Forever.** Forever's live servers stopped carrying addon messages on the hidden sharing channel, so rare alerts and shared spots silently stopped arriving there. On Forever, VoidSweep now sends them by hidden addon whisper to a few other VoidSweep players online instead (they never show in chat). Retail is unchanged.
- **On Forever the players box counts VoidSweep players online** (Forever can't count them by zone any more). `/vsw here` says the same.

## 0.2.10

- **Settings are per character.** Each character keeps its own VoidSweep settings, and a new character starts with the settings of the one you played last, so nothing resets when you update. If you also run a Void addon with the hub icon by your minimap (VoidBags, VoidAH, VoidGather, ...), right-click it and pick **Copy settings from...** to take another character's settings. Your learned and shared spots stay shared.

## 0.2.9

- **Works with VoidGather's gathering HUD.** VoidSweep's minimap pins stay on the minimap and stay visible when VoidGather turns it into a see-through HUD in front of you.

## 0.2.8

- **Bigger starter map.** A fresh install now knows 358 spots (was 154), including far more of The Coiled Isle and Harandar.
- **Players-here box.** A small box you can drag anywhere showing how many other VoidSweep (and VoidGather) players are in your zone. Turn it on in the map menu or with `/vsw box`.

## 0.2.7

- **Directions across continents.** Clicking a pin in another zone or continent now sends you to the right portal first (Silvermoon, Orgrimmar, Stormwind, Voidstorm, Harandar), then on to the spot once you arrive. The waypoint still clears itself when you get there, and VoidSweep never touches a waypoint you set yourself.

## 0.2.6

- **Who's here.** When you enter a zone, VoidSweep tells you how many other VoidSweep players are in it ("3 other VoidSweep players are in Zul'Aman."). It stays quiet when nobody else is there; `/vsw here` asks anytime. Caves and city floors count as their zone, instances aren't counted, players with crowd sync off aren't counted, and players on an older VoidSweep don't answer yet.

## 0.2.5

- **Map pins:** changing maps in combat no longer leaves the old map's pins on the new one; a rare someone else reports as up now replaces your dim "remembered" pin instead of hiding behind it, and reports follow your category filters.
- **Map button counts** no longer count the same rare twice or count rares from other maps.
- **Sharing:** a report fades when it expires instead of waiting for a map redraw; one player can't keep a "2 players saw it" report alive alone; messages are paced properly.
- **Waypoints:** VoidSweep never clears a waypoint you set yourself, and only auto-clears its own when you're actually following it.
- World boss / event changes refresh the map.

## 0.2.4

- **`/vsw net` shows who else is out there.** Besides checking that sharing works, it now tells you how many other VoidSweep players are online on your realm group right now, and how many rare sightings and spots you've received from other players this session.

## 0.2.3

- **Smooth minimap pins.** Pins no longer jitter while you fly or ride; they now move with the minimap every frame instead of catching up a few times a second.

## 0.2.2

- **Minimap pins now actually show.** A bug kept every VoidSweep pin off the minimap (the world map was fine).
- **Random treasure spots in delves.** Treasure that moves every run (like the blue Mislaid Curiosity bags) is now counted spot-by-spot across your visits. Every spot shows as a faded light-blue dot from its first sighting and turns **dark green** once it's been seen there on 3 visits (also explained in the world-map button menu) — on the minimap and world map, with "seen here on 7 of 10 visits" on hover. `/vsw spawns` lists the spots for the delve you're in. Bags with no minimap icon are counted too - recorded the moment you open them.

## 0.2.1

- Updated for WoW 12.1.5 — no longer shows as out of date.

## 0.2.0 — first public release

- Live pins for rares, world bosses, treasures and lore objects that are up right now, with rare health on hover.
- World bosses and zone events show zone-wide as soon as you open the map.
- Remembers every spot it has seen; ships with a starter map of 150+ spots captured in game.
- Spots shared between players on your realm: new finds go to everyone, and entering a zone asks others for what they know there. Shared spots show fainter until a second player confirms them.
- Rare sightings shared between players (`/vsw sync` on/off, `/vsw net` to check).
- Rares and world bosses now stay on the map after you've killed them (dimmed until they're back up); looted treasures still disappear.
- Fixed: treasures disappearing when you flew past them.
- Fixed: category markers in the map menu showed as empty boxes.
- Fixed: the map button's gold ring sat off-center.
- Fixed: the `/vsw` help line was garbled.
