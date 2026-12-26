----------------------------------------------------------------------
-- VoidNet: ONE channel for every Void addon on WoW Forever, with its protection (2026-11-17).
--
-- The user: "build the one channel move" ... "we need to move them all over at once" ... "we also need to
-- think about the backup and security" -> hourly channel names, 3 backups, a saved backup slot, a 2-hour
-- memory of Void players, hostile marks shared with a 3-witness rule ("better safe than sorry").
--
-- THE CHANNEL. On Forever a channel is only a member list (the game refuses addon messages sent into
-- it); messages go by addon whisper. One hourly channel per faction ("Vn" + 6 letters, slot 0 = main,
-- 1..3 = backups) is the member list for every Void addon. Each addon keeps its own message prefix, so
-- each keeps the game's own budget per prefix (~10 at once, then ~1 a second).
--
-- THE PROTECTION (ported from VoidBounty 0.3.4/0.3.5, tested live 11-14 with two PCs). Anyone can work
-- out the name and password (the code is public); the first member owns a channel and an owner can ban.
--   * keep it: an owner leaving (logout / reload) hands ownership to a Void player who has talked on
--     the network; VoidNet never names moderators, so while one of ours owns it nobody can be banned.
--   * check it: everyone reads who owns the channel. An owner nobody has heard from gets up to 3 pings
--     30 s apart; a Void client answers. No answer, the game refusing us (banned / other password), or a
--     hostile owner = the channel was taken: everyone moves to this hour's next backup and tells the
--     others ("M"), so the network follows within about a minute. A /reload keeps the hour's backup.
--   * hostile: the game names who banned / kicked someone in our channel or changed its password (never
--     a VoidNet action). That character is marked hostile: never trusted, answered, whispered or handed
--     the channel, and a channel it owns is left. Witnesses tell the network ("H"); a mark from others
--     counts once 3 different Void players saw it, so one liar can't mark anyone. Marks last 24 hours.
--     No list is ever shown: net commands give counts; the raw notices stay in the saved log.
--   * keep sharing: the channel only FINDS players. Messages also reach Void players heard from in the
--     last hour, so a ban costs finding new players, not the network. The last 2 hours of them are saved
--     (names and time only, deleted after 2 hours, never shown or shared), so a /reload under attack
--     still reaches them.
--
-- TWO HALVES (VERSION 10, 2026-12-23). A full channel turned late joiners away, so the network is two halves, each with
-- its own hourly channel, backups and protection; a player's half comes from their name. The halves tell each other
-- their count and some names (N / n) so the players box and sharing still cover both. See VN.SHARDS.
--
-- OLD VERSIONS. Each addon's OLD channel (VoidQuest "Vq", VoidLayer "Vl", VoidSweep "Vs", VoidGather "Vg",
-- VoidBounty "Vb" hourly) is kept while players on an old version are on it (members of the old channel
-- who never show up on the one channel), and dropped 30 days after the last one. Messages are unchanged.
--
--   local vn = ns.VoidNet.New({ prefix = "VLAYER", legacy = { tag = "Vl", salt = 58313 [, hourly = true] },
--                               db = savedTable, onRoster = fn })
--   It answers like a WhisperNet object: vn.roster, vn:Pick(k), vn:Others(), vn:RequestRoster(force),
--   vn:Reachable(name), vn:Noted(name), vn:Sent(name, result), vn.bounces, vn.onBounce = fn(name)
--   vn:Heard(name)      a message with this prefix came from name: they run this addon (false = hostile:
--                       drop the message)
--   vn:Join(), vn:Day() (the 60 s check: true when the channel changed), vn:Void(), vn:Channel(),
--   vn:LegacyInfo(), vn:Hostile(name)
--   ns.VoidNet.Core():Report() -> lines for a /net command
--
-- Copied as-is into each addon that carries it (source: wow-addons/_shared/VoidNet.lua). The newest copy
-- loaded runs the one core (_G.VoidNetCore) for every addon on this PC.
----------------------------------------------------------------------
if (select(2, ...) or {}).netOff then return end   -- VoidMap Dungeon/Gate.lua: neither the quest guide nor the WoW Forever dungeon guide runs there
local _, ns = ...
local VN = {}
ns.VoidNet = VN
local VERSION = 11   -- 11 (2026-12-23): a RANDOM channel each hour, picked and owned by a trusted leader (founders
-- for now), told by whisper (S / s); a 30-day record of confirmed contributions per player (VN.TRUST_*);
-- 10 (2026-12-23): the network in TWO halves (a channel each, picked by name), each half
-- told the other's count and some names (N / n); kept out of a channel = knock again every 5 minutes, nothing saved
-- over a /reload; 9 (2026-12-22): kept out of our channel (full, or banned) is found by asking Void players inside (Q / q) + a refused retry: no more knocking that hour (nobody marked from it); refusals log the member count; 8 (2026-12-22): every old per-addon channel goes now (VN.LEGACY_END); refusals log the channel counts; leave our channels of the last 24 hours, refused (disabled) entries too: they piled up to 17 of 20 slots and every join failed; 7 (2026-12-16): hide "You aren't in a party." while nobody else is in the group (DBM after a layer hop); 6 (2026-12-14): an owner whose ping bounced (logged off) is no reason to move, whispers of the last 30 s kept over a /reload (their bounce stays hidden); 5 (2026-12-14): no channel leave / join while chat is locked (a fight blocked the retry's leave); 4 (2026-12-11): a retry that got back in reads the list at once (the box said "rejoining..." for up to 5 min); 3 (2026-12-08): "not allowed" = try the same channel again before moving on

VN.TAG, VN.SALT = "Vn", 52817        -- the one channel (hourly, per faction; salt + slot for the backups)
VN.PREFIX       = "VOIDNET"          -- the guard's own messages: O ping, o answer, M moved, H hostile seen
VN.OLD_DAYS     = 30                 -- an old channel stays this many days after its last old-version player
-- the user, 2026-12-22: old-version players kept turning up, so the 30 days never ran out and every old channel stayed
-- (each one a chat slot). All old channels go on this day (UTC days, as Net.Day); old versions then only share with
-- each other until they update.
VN.LEGACY_END   = 20810   -- the user, 12-22 evening: "then we need to convert to the swarm now" (it was 20815, 12-28): the old
                           -- channels kept every client at the server's channel limit, so they go now (20810 = 12-23 UTC)
VN.HEARD_LIVE   = 7200               -- someone who sent us an addon's prefix counts as running it this long
VN.EXPLORE      = 0.25               -- chance a full pick trades one known user for one other member
VN.RECENT_HEARD = 600                -- a Void player heard within this (s) is picked before older ones (fewer offline whispers)
VN.SEEN_LIVE    = 7200               -- a one-channel read older than this no longer proves "new version"
VN.MAX_SLOT     = 3
VN.OLD_HOURS    = 24  -- channels of this many past hours are left when we join (refused / kept ones used up slots, 12-22)
-- 5 pings a minute apart (the user, 2026-12-07: was 3 x 30 s; a Void player in a long boss fight, whispers held back,
-- missed them and read as a hijacker, moving everyone to backups a griefer could squat)
VN.PING_EVERY, VN.PING_TRIES, VN.PING_WAIT = 60, 5, 60
VN.OWNER_GONE   = 600                -- an owner whose ping bounced (logged off): not pinged again for this long
VN.PINGERS      = 8                  -- about this many clients check a new owner at once (the rest wait, see Guard)
VN.PING_LATER, VN.PING_SPREAD = 120, 900   -- the others check from 2 minutes on, spread over 15 minutes
VN.CHECK_SOON   = 30                 -- told "we moved": check the owner within this many seconds
VN.LOCK_SPREAD  = 300                -- a check that came due while whispers were held back: re-spread over this
VN.PEER_FRESH   = 3600               -- a Void player heard from within this is trusted (owner, hand-over)
VN.REMEMBER     = 7200               -- saved memory of Void players: 2 hours, then deleted
VN.HOSTILE_FOR  = 86400              -- a hostile mark lasts 24 hours
VN.WITNESSES    = 3                  -- different Void players who must report the same hostile act
VN.TELL         = 12                 -- players told "we moved"
VN.SPREAD       = 12                 -- players told "hostile seen"
VN.ASK_INSIDE   = 3                  -- Void players asked "are you inside?" when our channel refuses us (ban check)
VN.ASK_AGAIN    = 300                -- asked again after this long (s) if the channel still refuses us
VN.SEND_EVERY   = 1.1                -- the game allows ~1 a second per prefix
-- "not allowed in channel" with no ban or password behind it: try the same channel again after these waits (s)
-- before it counts as refused. 2026-12-08, live: right after a loading screen the game turned us away from the
-- channel we'd been in for 40 minutes, the backup too, then let us back in; the guard had read it as a ban and
-- used up every backup in 30 s: "blocked" until the next hour.
VN.SOFT_WAIT    = { 20, 40, 80 }
-- TWO HALVES (2026-12-23, live: the network channel had 244 members and turned late joiners away with "not allowed",
-- while new, empty channels always let them in; Blizzard publishes no limit, but every refusal since 12-22 fits a
-- full channel). Each player's half comes from their name, so every client works out anyone's half the same way;
-- half 0 keeps the old channel names (older versions are all there), half 1 has its own hourly channels, backups and
-- owner checks. The halves tell each other their count and a few names (N / n), so the players box still counts
-- everyone and sharing still crosses over.
VN.SHARDS       = 2
VN.SHARD_SALT   = 1000               -- half k's channels: salt + k * this (+ slot)
VN.NAMES_MAX    = 8                  -- names in one "n" answer
VN.OTHER_FRESH  = 900                -- the other half's count is shown this long after it was told (s)
VN.LOBBY_FRESH  = 150                -- a leader's lobby list counts in the box this long after it was read (s)
VN.KNOCK_EVERY  = 300                -- kept out of our channel: knock again this often (a full channel frees up)
VN.PEEK_ODDS    = 3                  -- nobody knows the other half: about this many of our half peek each 5 minutes
VN.PEEK_NAMES   = 40                 -- names kept from a peek
VN.PEEK_CROWD   = 3                  -- a peek that saw fewer than this tries the next slot next time
VN.ASK_COLD     = 60                 -- no contact with the other half: ask our half for names this often (s)
-- RANDOM HOURLY CHANNELS (VERSION 11, 2026-12-23). The user: "randomize every hour what the next channel ... is going
-- to be ... there's no way anybody can guess that ... only known players are trusted to be managers to maintain for
-- that hour" + "a trusted manager has to have been using it for a month" + "they have to have CONTRIBUTED, not just
-- be a part of" (and a contribution counts only once another player confirmed it, the swarm's rule). Live 12-23: our
-- formula channels (anyone can work them out from the public code) were owned by non-Void players at the hour and
-- turned Vede away. Now a leader picks a RANDOM channel (name + password) for each hour, joins it first (so a trusted
-- player owns it: nobody can ban there), and tells the network by whisper (S); a player who missed it asks (s). With
-- no leader online the formula channel (VN.TAG + code) is used as before, also as the lobby for asking.
-- Leaders in this first version: the founders only (the user's characters). Every client keeps the 30-day record of
-- confirmed contributions from now on (VN.TRUST_*); it decides whose relays count at once and who may be handed the
-- channel, and once real records exist it can let regular players lead too.
VN.FOUNDERS = {
    ["Vede Tinkerline"] = true, ["Amorae Tinkerline"] = true, ["Mirathel Tinkerline"] = true, ["Murrath Tinkerline"] = true, ["Murrathe Tinkerline"] = true,   -- (Murrathe: the Alliance collector on the laptop, 12-26)
    ["Vedi Tinkerline"] = true, ["Vediathon Tinkerline"] = true, ["Twelve Seventeight"] = true, ["Tinkerline Bankalt"] = true,
    ["Vede Datasets"] = true, ["Death Bobb"] = true, ["Felecia Tinkerline"] = true, ["Shammy Tinkerline"] = true,
    ["Stratosphere Tinkerline"] = true, ["Warden Chai"] = true,
}
VN.TRUST_DAYS   = 30                 -- trusted: the first confirmed contribution at least this many days ago ...
VN.TRUST_MIN    = 8                  -- ... and confirmed contributions on at least this many different days
VN.TRUST_KEEP   = 60                 -- a name with no confirmed contribution for this many days is forgotten
VN.ANNOUNCE_AT  = 3300               -- seconds into the hour: the leader picks the next hour's channel (:55)
VN.OWNS_TRIES   = 4                  -- reads of a new pick's member list (3 s apart) before "not ours" with no owner shown
VN.SPREAD_FIRST = 12                 -- players the leader tells itself
VN.SPREAD_RELAY = 6                  -- players each one who took it on passes it to
VN.SECRET_VOTES = 3                  -- players we don't trust who must name the same channel before we follow
VN.SECRET_WAIT  = 300                -- a follower whose random channel fails waits this long for a new one, then the lobby
VN.ASK_SECRET   = 300                -- in the lobby: ask for this hour's channel this often (s)
-- the go-live day (UTC days, as Net.Day; 20810 = 2026-12-23): until then a leader picks nothing, so nobody leaves the
-- players still on older versions (they ignore S); the record of contributions and the answers run from now. A test
-- client can start early: _G.VoidNetSecretTest = true (VoidDev, the user's test characters only).
VN.SECRET_FROM  = 20818   -- 2026-12-31
local SECRET_CODE = "bcdfghjkmnpqrstvwxz23456789"
local SECRET_NAME = "^Vn" .. ("[bcdfghjkmnpqrstvwxz2-9]"):rep(6) .. "$"

local function secret(v) return issecretvalue and issecretvalue(v) or false end
local function hourNow()
    local t = GetServerTime and GetServerTime()
    if type(t) ~= "number" then t = time() end
    return math.floor(t / 3600)
end
VN.Hour = hourNow

local function chatLocked()
    if InCombatLockdown and InCombatLockdown() then return true end
    local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not f then return false end
    local ok, v = pcall(f)
    if not ok or secret(v) then return true end
    return v == true
end
VN.ChatLocked = chatLocked

local function joinedTo(name) local id = name and GetChannelName(name); return id and id > 0 end
-- in the game's channel list at all, also as a refused (disabled) entry: GetChannelName says 0 for those, so joinedTo
-- missed them and they were never left (2026-12-22, live: 17 of the 20 channels a character can have, 6 of them our
-- refused backups from earlier hours; every new join then "not allowed" / "invalid name")
-- how many channels the game lists: joined, and refused (disabled) entries; for the saved log (2026-12-22: the
-- server refused every join at 10 joined, or so it looked: each refusal now says how many there were)
local function channelCounts()
    if not GetChannelList then return 0, 0 end
    local t, on, off = { GetChannelList() }, 0, 0
    for i = 1, #t - 2, 3 do if t[i + 2] == true then off = off + 1 else on = on + 1 end end
    return on, off
end
local function listed(name)
    if not (GetChannelList and type(name) == "string") then return false end
    local t, want = { GetChannelList() }, name:lower()
    for i = 1, #t - 2, 3 do
        local n = t[i + 1]
        if type(n) == "string" and not (issecretvalue and issecretvalue(n)) and n:lower() == want then return true end
    end
    return false
end

local function hideFromChat(name)
    C_Timer.After(2, function()
        if not joinedTo(name) or not ChatFrame_RemoveChannel then return end
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            local cf = _G["ChatFrame" .. i]
            if cf then ChatFrame_RemoveChannel(cf, name) end
        end
    end)
end

local function validName(n) return type(n) == "string" and n ~= "" and #n <= 48 and not n:find("[|:\n]") and not secret(n) end
-- THE SWARM (VoidNet12, on for every player since 12-26): Void players it heard from first hand lately. Every Void addon's
-- data goes to them too, not only to channel members (the user 12-26: "I need all data from all the old channel add-ons
-- to go over VoidNet"). The channel stays beside it for older versions, and retires once they've updated.
local function swarm() local s = rawget(_G, "VoidNet12Core"); return (type(s) == "table" and s.on and type(s.book) == "table") and s or nil end
local function swarmSpoke(name) local s = swarm(); return s and s.Spoke and s:Spoke(name) or false end
-- letter = the sharer's message type ("Q" quest, "G" gather ...): only contacts that said they share it (their "#LGQ"
-- tag), so quest data never goes to someone without a quest addon (the user 12-26); nil = every live contact (counts)
local KIND_OF = { VLAYER = "L", VGATHER = "G", VBNTY = "H", VQUEST = "Q", VSWEEP = "S", VCraftN = "C" }
local function swarmNames(letter)
    local s, out = swarm(), {}
    if not s then return out end
    for n in pairs(s.book) do
        if swarmSpoke(n) and validName(n) and (not letter or (s.Handles and s:Handles(n, letter))) then out[#out + 1] = n end
    end
    return out
end
VN.SwarmNames = swarmNames

-- a player's half of the network: from the name alone, the same on every client
local function shardOf(name)
    if type(name) ~= "string" or name == "" or secret(name) then return 0 end
    local h, s = 0, name:lower()
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
    return h % VN.SHARDS
end
VN.ShardOf = shardOf

----------------------------------------------------------------------
-- The core: one per PC, built by the newest copy loaded (all files are loaded before any addon asks)
----------------------------------------------------------------------
if type(rawget(_G, "VoidNetReg")) ~= "table" then rawset(_G, "VoidNetReg", { list = {} }) end
local REG = rawget(_G, "VoidNetReg")
table.insert(REG.list, { v = VERSION, ns = ns })

function VN.Core()
    local have = rawget(_G, "VoidNetCore")
    if have then return have end
    local best
    for _, c in ipairs(REG.list) do if not best or c.v > best.v then best = c end end
    rawset(_G, "VoidNetCore", best.ns.VoidNet.BuildCore())
    return rawget(_G, "VoidNetCore")
end

function VN.BuildCore()
    local Net = ns.WhisperNet
    local C = { version = VERSION, facades = {}, dbs = {}, owner = nil, pinged = {}, answered = {}, seen = {},
                witness = {}, queue = {}, G = {}, sentCount = 0 }
    -- saved state (one table, put in every attached addon's saved data; the newest one found is kept)
    C.state = { stamp = 0, peers = {}, hostile = {}, log = {} }
    C.me = Net.Me()
    -- (C:RefreshMe() reads it again at Start and every 15 s and moves to the right half if it changed: a safety net; the
    -- 12-24 "first name only" bug was the name code dropping the surname, see WhisperNet Net.Me)
    C.shard = shardOf(C.me)   -- our half of the network (see VN.SHARDS)
    C.vouched = {}            -- [name] = time(): told by a Void player that it's on the other half's channel (N / n)
    C.otherCount = nil        -- { n, at }: the other half's channel count, as one of its members told us
    local function log(kind, a, b)
        local l = C.state.log
        -- the same line again within 10 s is counted on the last one (2026-12-08: 15 "invalid name" notices in
        -- 4 s would have pushed the earlier story out of the 50 kept)
        local last = l[#l]
        if last and last.k == kind and last.a == a and last.b == b and last.ch == C.channel and time() - (last.t or 0) <= 10 then
            last.n = (last.n or 1) + 1
            return
        end
        l[#l + 1] = { t = time(), k = kind, a = a, b = b, ch = C.channel }
        while #l > 50 do table.remove(l, 1) end
    end
    C.Log = log

    -- memory: Void players heard (time()), saved 2 h; hostile marks, 24 h
    function C:Prune()
        local now = time()
        for n, t in pairs(self.state.peers) do if type(t) ~= "number" or now - t > VN.REMEMBER then self.state.peers[n] = nil end end
        for n, h in pairs(self.state.hostile) do
            if type(h) ~= "table" or now - (tonumber(h.t) or 0) > VN.HOSTILE_FOR then self.state.hostile[n] = nil end
        end
        for n, w in pairs(self.witness) do
            for s, t in pairs(w) do if now - t > 3600 then w[s] = nil end end
            if not next(w) then self.witness[n] = nil end
        end
        -- random channels: a day; the trust record: VN.TRUST_KEEP days after the last confirmed contribution
        for n, t in pairs(type(self.state.secretSeen) == "table" and self.state.secretSeen or {}) do
            if type(t) ~= "number" or now - t > 86400 then self.state.secretSeen[n] = nil end
        end
        local today = Net.Day()
        for n, r in pairs(type(self.state.trust) == "table" and self.state.trust or {}) do
            if type(r) ~= "table" or today - (tonumber(r.l) or 0) > VN.TRUST_KEEP then self.state.trust[n] = nil end
        end
        self.state.stamp = now
    end
    -- Hostile = a mark that ACTS (whispers dropped, owner left, shared, banned). A SOFT mark (MarkSoft: only inferred)
    -- is just a Suspect: never handed the channel, nothing else (the user, 2026-12-07: "make sure we are not marking
    -- or banning people innocently"; Sol: a soft mark had blocked pings and answers, so a suspect owner "never
    -- answered" and the network moved).
    function C:Hostile(name)
        local h = name and self.state.hostile[name]
        if not (h and not h.soft and time() - (tonumber(h.t) or 0) <= VN.HOSTILE_FOR) then return false end
        -- heard on the network AFTER the mark (a merged save, an answer): a Void client, the mark was wrong (Sol 12-07)
        local p = tonumber(self.state.peers[name])
        if p and p > (tonumber(h.t) or 0) then return false end
        return true
    end
    function C:Suspect(name)
        local h = name and self.state.hostile[name]
        return h and (time() - (tonumber(h.t) or 0) <= VN.HOSTILE_FOR) or false
    end
    function C:Fresh(name, within)
        local t = name and not self:Hostile(name) and self.state.peers[name]
        return t and time() - t < (within or VN.PEER_FRESH) or false
    end
    -- a member: on the one channel's list now, or seen there at a read in the last hour (a whisper alone
    -- never makes a stranger trusted: Sol-style rule, the tests' "stranger is ignored")
    function C:IsMember(name)
        if not validName(name) then return false end
        -- the owner the game named: a list of 300+ is read in a window that often misses row 1, and its answer to our
        -- ping was then dropped as a stranger's, so a healthy owner "never answered" (vnet-hour-sim, 500 players)
        if name == self.owner then return true end
        local t = self.seen[name]
        if t and time() - t < VN.PEER_FRESH then return true end
        for _, n in ipairs(self.main.roster or {}) do if n == name then return true end end
        -- on the other half's channel, as a Void player of ours told us (we can't read that list ourselves)
        local v = self.vouched[name]
        if v and time() - v < VN.PEER_FRESH then return true end
        return false
    end
    function C:Peer(name, member)
        if not validName(name) or name == self.me then return end
        if not (member or self:IsMember(name)) then return end
        local new = not self:Fresh(name)
        self.state.peers[name] = time()
        if name == self.owner then self.pinged[name] = nil end
        if new then self:Notify() end
    end
    -- Void players heard within `within` (default 1 h), reachable, not hostile
    function C:FreshList(within)
        local out = {}
        for n, t in pairs(self.state.peers) do
            if time() - t < (within or VN.PEER_FRESH) and not self:Hostile(n) and self.main:Reachable(n) then out[#out + 1] = n end
        end
        return out
    end

    function C:Attach(f, db)
        self.facades[#self.facades + 1] = f
        -- the cut-over day for every addon on this PC, also an older one whose own copy doesn't know it (an old VoidMap
        -- next to a new VoidGather shares this core but kept, and rejoined, its old channel: Astra release review
        -- 12-22). Its "keep the old channel?" answers no from that day on: it leaves the channel and never rejoins.
        if f.legacy and type(f.LegacyKept) == "function" and rawget(f, "LegacyKept") == nil then
            local own = f.LegacyKept
            f.LegacyKept = function(o, ...)
                if Net.Day() >= VN.LEGACY_END then return false end
                return own(o, ...)
            end
        end
        -- An older addon's copy (before the halves) has its own count and Pick, which know nothing of the other half:
        -- the core adds it here, so its players box counts both halves and its sharing can reach the other half too
        -- (Codex Astra 12-23)
        if not rawget(f, "halves") and type(f.Void) == "function" and type(f.Pick) == "function" then
            local ownVoid, ownPick = f.Void, f.Pick
            f.Void = function(o, ...)
                local n = ownVoid(o, ...)
                local add = self:OtherCount()
                if n and add > 0 then return math.max(n, (self.main:Others() or 0) + add) end
                return n
            end
            f.Pick = function(o, k, ...)
                local out = ownPick(o, k, ...)
                if type(out) ~= "table" or type(k) ~= "number" then return out end
                local used = {}
                for _, n in ipairs(out) do used[n] = true end
                local more = {}
                for _, n in ipairs(self:VouchedList()) do if not used[n] then more[#more + 1] = n end end
                if #more == 0 then return out end
                if #out >= k then
                    -- a full pick: now and then one of them goes to the other half (as the new Pick's explore step;
                    -- Codex Sol 12-23: a full list never let the other half in)
                    if k > 1 and math.random() < VN.EXPLORE then out[#out] = more[math.random(#more)] end
                    return out
                end
                while #out < k and #more > 0 do out[#out + 1] = table.remove(more, math.random(#more)) end
                return out
            end
        end
        if type(db) == "table" then
            -- every Void addon's account data holds a copy (the last save wrote the same table to all of them,
            -- but an addon that was off last session has an older one): MERGE them, never pick one, because
            -- Prune moves the stamp to now and a newer copy loading later must still count (Sol, 2026-11-17)
            local saved, st = db.vnetCore, self.state
            if type(saved) == "table" and saved ~= st then
                local stamp = tonumber(saved.stamp) or 0
                for n, t in pairs(type(saved.peers) == "table" and saved.peers or {}) do
                    if type(t) == "number" and t > (tonumber(st.peers[n]) or 0) then st.peers[n] = t end
                end
                for n, h in pairs(type(saved.hostile) == "table" and saved.hostile or {}) do
                    local cur = st.hostile[n]
                    if type(h) == "table" and (tonumber(h.t) or 0) > (type(cur) == "table" and tonumber(cur.t) or 0) then st.hostile[n] = h end
                    -- marks a test build of 12-07 saved from mere inference (a moderator made by hand, a refusal after a
                    -- power change) load as SOFT, never as marks that act (Sol)
                    local why = type(h) == "table" and h.why
                    if why == "made someone moderator" or why == "made moderator by hand"
                        or why == "refused us right after gaining power" then h.soft = true end
                end
                if saved.helpPopup then st.helpPopup = true end
                -- the trust record (first day: the earliest; days and last day: the most), our own, random channels seen
                local function mergeRec(a, b)
                    if type(b) ~= "table" then return a end
                    if type(a) ~= "table" then return { f = b.f, d = b.d, l = b.l, p = b.p } end
                    a.f = math.min(tonumber(a.f) or math.huge, tonumber(b.f) or math.huge)
                    a.d = math.max(tonumber(a.d) or 0, tonumber(b.d) or 0)
                    -- l / p = the two latest DIFFERENT active days of both copies (Codex Sol 12-26: p was dropped on load,
                    -- so a reload could change a check-in's list within the day)
                    local days = {}
                    for _, v in ipairs({ tonumber(a.l), tonumber(a.p), tonumber(b.l), tonumber(b.p) }) do days[#days + 1] = v end
                    table.sort(days, function(x, y) return x > y end)
                    a.l, a.p = days[1], nil
                    for i = 2, #days do if days[i] ~= a.l then a.p = days[i]; break end end
                    return a
                end
                if type(saved.trust) == "table" then
                    st.trust = type(st.trust) == "table" and st.trust or {}
                    for n, r in pairs(saved.trust) do if type(n) == "string" then st.trust[n] = mergeRec(st.trust[n], r) end end
                end
                st.mine = mergeRec(st.mine, saved.mine)
                if type(saved.secretSeen) == "table" then
                    st.secretSeen = type(st.secretSeen) == "table" and st.secretSeen or {}
                    for n, t in pairs(saved.secretSeen) do
                        if type(n) == "string" and type(t) == "number" and t > (st.secretSeen[n] or 0) then st.secretSeen[n] = t end
                    end
                end
                -- whispered in the last 30 s before a /reload: their "No player named" answer can come back after it,
                -- when nothing remembered the whisper, and showed in chat (2026-12-14, live, 5 s after a /reload)
                for n, t in pairs(type(saved.recentWhispers) == "table" and saved.recentWhispers or {}) do
                    local ago = type(n) == "string" and type(t) == "number" and time() - t
                    if ago and ago >= 0 and ago <= 30 then
                        local at = GetTime() - ago
                        if (self.main.whispered[n] or -math.huge) < at then self.main.whispered[n] = at end
                    end
                end
                if stamp > (self.newest or 0) then   -- the newest save's backup slot and log
                    self.newest = stamp
                    st.slot = type(saved.slot) == "table" and saved.slot or nil   -- the newest save's, even "none"
                    st.log = type(saved.log) == "table" and saved.log or st.log
                    -- the hour's fallback and the channels that refused us (2026-12-07; Sol: they were never merged,
                    -- so a /reload walked the refused backups again)
                    st.lastResort, st.lastResortK = tonumber(saved.lastResort), tonumber(saved.lastResortK)
                    st.refused = type(saved.refused) == "table" and saved.refused or nil
                    st.banned = type(saved.banned) == "table" and saved.banned or nil   -- (the hour's ban on us: Codex 12-22)
                    st.secret = type(saved.secret) == "table" and saved.secret or nil   -- (the hour's random channel, for a /reload)
                    st.nextSecret = type(saved.nextSecret) == "table" and saved.nextSecret or nil   -- (the next hour's, picked at :55)
                    st.mineSkipUntil = tonumber(saved.mineSkipUntil)
                end
            end
            self.dbs[#self.dbs + 1] = db
            for _, d in ipairs(self.dbs) do d.vnetCore = self.state end
            self:Prune()
        end
    end

    function C:Notify()
        for _, f in ipairs(self.facades) do
            pcall(f.CheckLegacy, f)
            if f.spec.onRoster then pcall(f.spec.onRoster) end
        end
    end

    -- the channel of (hour, slot), of our half unless k says which (half 0 = the names from before the halves)
    local function channelFor(hour, s, k) return Net.DailyChannel(VN.TAG, VN.SALT + (s or 0) + (k or C.shard) * VN.SHARD_SALT, hour) end
    C.ChannelFor = channelFor
    local hour = hourNow()
    -- the backup of this hour we were on (a /reload); attached dbs may load later, so re-checked in Start
    C.hour, C.slot = hour, 0
    C.channel, C.pw = channelFor(hour, 0)

    -- the member list of the one channel, shared by every addon on this PC (one read, one set of
    -- offline marks); the owner flag is read only inside a real read of OUR list
    C.main = Net.New(C.channel, function()
        if C.reading then
            local now = time()
            for _, n in ipairs(C.main.roster or {}) do C.seen[n] = now end
            for _, f in ipairs(C.facades) do pcall(f.NoteShared, f) end
            local o = C:RosterOwner()
            if o then C:SetOwner(o) else C:Guard() end
            -- the list's owner flag can be stale: not sure who owns it? ask the game (its answer comes back as
            -- a CHANNEL_OWNER notice, see the notice handler), at most once a minute
            -- (it used to ask the game with DisplayChannelOwner here: that's a protected call on WoW Forever, blocked
            -- every time from addon code -- BugGrabber "AddOn tried to call the protected function", 2026-11-28 -- so
            -- the answer never came; the owner is learned from the list and the notices instead)
            C:ReadySuccessor()
        else
            C:Guard()
        end
        C:Notify()
    end, {})
    -- a bounce belongs to the addon(s) that whispered that name in the last 30 s, counted once each (live 11-17:
    -- VoidLayer showed every Void addon's bounces, twice: the shared list and its old channel both counted)
    C.main.onBounce = function(n)
        local now = GetTime()
        for _, f in ipairs(C.facades) do
            local t = f.noted and f.noted[n]
            if t and now - t <= 30 then
                f.bounceCount = (f.bounceCount or 0) + 1
                if f.onBounce then pcall(f.onBounce, n) end
            end
        end
        -- our ping to the owner bounced: the owner is logged off. The game keeps a logged-off player on the member
        -- list (owner flag too) for a while; an owner who isn't online can't ban or lock anyone, so that's no reason
        -- to leave. 2026-12-14, live: 5 pings to a logged-off owner bounced, then "owner never answered" moved us and
        -- the "we moved" whispers went to 10 more logged-off players (all bounced), and every client did the same.
        -- Stop pinging, read the list again (the real owner shows), check this name again after VN.OWNER_GONE.
        local o = C.owner
        local p = o and C.pinged[o]
        if p and (p.n or 0) > 0 and not p.offline and o:lower() == n then
            p.offline = time()
            log("OWNER_OFFLINE", o)
            C.ownerSure = nil   -- a notice made it "sure": the list may name the real owner now (Sol review)
            C.main:RequestRoster(true)
            C_Timer.After(VN.OWNER_GONE + 1, function() C:Guard() end)
        end
    end
    local readRoster = C.main.ReadRoster
    C.main.ReadRoster = function(self, ...)
        C.reading = true
        local ok, err = pcall(readRoster, self, ...)
        C.reading = false
        if not ok then error(err, 0) end
    end

    function C:RosterOwner()
        local i = self.main:DisplayIndex()
        if not (i and C_ChatInfo and C_ChatInfo.GetChannelRosterInfo) then return nil end
        local _, _, _, _, count = GetChannelDisplayInfo(i)
        for r = 1, math.min(tonumber(count) or 0, 300) do
            local ok, name, isOwner = pcall(C_ChatInfo.GetChannelRosterInfo, i, r)
            if ok and isOwner == true and not secret(name) then return Net.Canon(name) end
        end
    end

    -- channels to leave: the other slots of this hour and every slot of the last
    -- (both halves: a client that was on half 0 before the halves came, a /reload onto the new version, leaves it)
    function C:OldChannels()
        local out = {}
        for k = 0, VN.SHARDS - 1 do
            for s = 0, VN.MAX_SLOT do
                local a = channelFor(self.hour, s, k); if a ~= self.channel then out[#out + 1] = a end
                -- the last day's, not only the last hour's: a channel kept from earlier (a refused entry, a reload in the
                -- middle) stayed for good and used up a channel slot (2026-12-22)
                for back = 1, VN.OLD_HOURS do out[#out + 1] = (channelFor(self.hour - back, s, k)) end
            end
        end
        for _, o in ipairs(Net.OldDailyChannels(VN.TAG, VN.SALT, self.hour)) do out[#out + 1] = o end
        -- random channels of the last day (not the one we're on, nor the next hour's we picked and sit in already)
        local nxt = self.secrets and self.secrets[self.hour + 1]
        for n in pairs(type(self.state.secretSeen) == "table" and self.state.secretSeen or {}) do
            if n ~= self.channel and not (nxt and nxt.name == n) then out[#out + 1] = n end
        end
        -- (a leader keeps the lobby it sits in as a beacon: Beacon)
        if self.lobbyName and self.secretOn and self:Leads() then
            local keep = {}
            for _, n in ipairs(out) do if n ~= self.lobbyName then keep[#keep + 1] = n end end
            out = keep
        end
        return out
    end
    function C:Ours(name)
        if type(name) ~= "string" or secret(name) then return false end
        -- (a random channel we were told of)
        for n in pairs(type(self.state.secretSeen) == "table" and self.state.secretSeen or {}) do
            if n:lower() == name:lower() then return true end
        end
        name = name:lower()
        for k = 0, VN.SHARDS - 1 do
            for s = 0, VN.MAX_SLOT do
                if name == channelFor(self.hour, s, k):lower() or name == channelFor(self.hour - 1, s, k):lower() then return true end
            end
        end
        return false
    end

    C.retry = CreateFrame("Frame")
    -- a second after the event, never inside it (the game reports "not restricted" while dispatching a
    -- restriction change, even one about to start)
    C.retry:SetScript("OnEvent", function(fr)
        if C.retryWaiting then return end
        C.retryWaiting = true
        C_Timer.After(1, function()
            C.retryWaiting = false
            if chatLocked() then return end
            fr:UnregisterAllEvents()
            C:Join()
            -- and each addon's old channel, skipped while locked (Sol, 2026-11-17: it waited for the next day otherwise)
            for _, f in ipairs(C.facades) do pcall(f.JoinLegacy, f) end
        end)
    end)
    function C:Join()
        if chatLocked() then
            for _, ev in ipairs({ "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_END" }) do self.retry:RegisterEvent(ev) end
            -- the lockdown can also end with no fight or zone change (Sol): the restriction event says so
            pcall(self.retry.RegisterEvent, self.retry, "ADDON_RESTRICTION_STATE_CHANGED")
            return
        end
        local leaving = false
        for _, old in ipairs(self:OldChannels()) do
            if joinedTo(old) or listed(old) then LeaveChannelByName(old); leaving = true end   -- (refused entries too)
        end
        if not leaving then return self:JoinNow() end
        -- The server takes a moment to let us go, and a join sent before that was refused (NOT_ALLOWED_IN_CHANNEL),
        -- which read as "banned": the user, 2026-12-07, every backup of the hour "refused" in 33 s, then "blocked"
        -- until a /reload. Join once the old ones are really gone (checked every 0.5 s, 6 s at most).
        local want, tries = self.channel, 0
        local function after()
            if self.channel ~= want then return end   -- moved on meanwhile: that move joins
            tries = tries + 1
            for _, old in ipairs(self:OldChannels()) do
                if (joinedTo(old) or listed(old)) and tries < 12 then return C_Timer.After(0.5, after) end   -- (refused entries hold a slot too: Codex 12-22)
            end
            self:JoinNow()
        end
        C_Timer.After(0.5, after)
    end
    function C:JoinNow()
        if chatLocked() then return self:Join() end   -- (Join waits for the lockdown to end)
        if self.bannedFrom == self.channel then return end   -- banned here this hour: no knocking (Guard ends it if we're let in)
        if not joinedTo(self.channel) then
            self.joinedAt = time()
            JoinTemporaryChannel(self.channel, self.pw)
        end
        hideFromChat(self.channel)
        -- check it a little later even with no notice: the game sends none for a channel it already lists as refused
        -- (2026-12-07: after a /reload onto a refused backup nothing ever checked it again). From the join itself, so
        -- a join a lockdown held back gets its check too (Sol).
        local ch = self.channel
        C_Timer.After(12, function() if self.channel == ch and not chatLocked() then self:Guard() end end)
    end
    -- Refused: try the same channel again before it counts (leave the refused entry, join again). -> true when a
    -- retry was started.
    --   * soft (no ban or password behind it: "not allowed", or listed as refused with no notice): up to
    --     #VN.SOFT_WAIT tries, after VN.SOFT_WAIT[n] s. 2026-12-08, live: right after a loading screen the game turned
    --     us away from the channel we'd been in for 40 minutes (and the backup), then let us back in.
    --   * hard (banned / another password): once, and only right after our own join (the 12-07 leave/join race).
    -- Back in, the count starts over (Guard), so a later refusal gets its tries again.
    function C:RetryJoin(soft)
        self.retried = self.retried or {}
        local ch = self.channel
        local n = tonumber(self.retried[ch]) or (self.retried[ch] and 1 or 0)
        if soft then
            if n >= #VN.SOFT_WAIT then return false end
        elseif n >= 1 or time() - (self.joinedAt or 0) > 60 then
            return false
        end
        n = n + 1
        self.retried[ch] = n
        self.retrying = ch   -- other checks wait for it (Sol 12-07: a second Guard moved on mid-retry)
        self.retrySoft = soft and ch or nil
        log("RETRY", soft and "not allowed" or "refused right after joining", soft and tostring(n) or nil)
        -- a refused channel can still be listed (disabled) while GetChannelName says 0: leave it either way
        if joinedTo(ch) or Net.Blocked(ch) then LeaveChannelByName(ch) end
        -- the retry is over: read the list now, so the players box drops "rejoining..." and shows the count again
        -- (the user, 2026-12-11: "stuck on rejoining" until the 5-minute re-read, though it was back in)
        local function done()
            if self.retrying ~= ch then return end
            self.retrying, self.retrySoft = nil, nil
            if self.channel == ch and joinedTo(ch) then self.main:RequestRoster(true) end
        end
        C_Timer.After(soft and VN.SOFT_WAIT[n] or 3, function()
            if self.channel ~= ch or self.bannedFrom == ch then return done() end   -- (banned meanwhile: stop)
            self:JoinNow()
            C_Timer.After(5, function()
                done()
                if self.channel == ch then self:Guard() end
            end)
        end)
        return true
    end
    -- for the players box: "rejoining..." instead of "blocked" while a soft retry of this channel runs
    function C:Rejoining(ch)
        return type(ch) == "string" and type(self.retrySoft) == "string" and self.retrySoft:lower() == ch:lower() or false
    end

    -- the guard's own whispers (VOIDNET prefix): paced, guard traffic first, held through a lockdown
    function C:Send(to, msg)
        if not validName(to) or self:Hostile(to) or to == self.me then return end
        table.insert(self.queue, 1, { to = to, msg = msg })
        if self.pumping then return end
        self.pumping = true
        local function step()
            local job = table.remove(self.queue)
            while job and self:Hostile(job.to) do job = table.remove(self.queue) end
            if not job then self.pumping = false return end
            if chatLocked() then
                table.insert(self.queue, job)
                C_Timer.After(5, step)
                return
            end
            self.main:Noted(job.to)
            local ok, res = pcall(C_ChatInfo.SendAddonMessage, VN.PREFIX, job.msg, "WHISPER", job.to)
            self.main:Sent(job.to, ok and res or nil)
            self.sentCount = self.sentCount + 1
            C_Timer.After(VN.SEND_EVERY, step)
        end
        step()
    end

    -- go to channel (hour, s): leave the one we're in, forget its owner, join, read its members
    function C:SwitchTo(h, s)
        local name, pw = channelFor(h, s)
        if name == self.channel then return end
        self.secretOn, self.state.secret = nil, nil   -- (the formula channels: no leader, or the lobby)
        self.state.slot = s > 0 and { hour = h, slot = s, k = self.shard } or nil   -- (k: which half; older saves = half 0)
        self:DoSwitch(name, pw, h, s)
    end
    function C:DoSwitch(name, pw, h, s)
        if name == self.channel then return end
        self.channel, self.pw, self.hour, self.slot = name, pw, h, s
        self.owner, self.ownerSure, self.pinged = nil, nil, {}
        self.main:SetChannel(name)
        -- join once the queued "we moved" whispers are out (receivers check we were a member)
        C_Timer.After(2 + #self.queue * VN.SEND_EVERY, function()
            self:Join()
            C_Timer.After(3, function() self.main:RequestRoster(true) end)
            -- everyone arrives over the next ~15 s (each client's own hour tick): read the list again, or the count
            -- showed the first dozen arrivals until the 5-minute re-read (live 11-26: 13 right after noon)
            for _, t in ipairs({ 30, 90 }) do
                C_Timer.After(t, function() if self.channel == name then self.main:RequestRoster(true) end end)
            end
        end)
        self:Notify()
    end

    -- "we moved to backup s": the owner first, then channel-mates heard from, then other fresh peers;
    -- each client passes it on once (it moves once per slot, so it can't echo)
    function C:TellMoved(s)
        local told, n = {}, 0
        local function tell(name, mate)
            if n < VN.TELL and name and name ~= self.me and not told[name] and not self:Hostile(name)
                and (mate or self:Fresh(name)) then
                told[name] = true; n = n + 1; self:Send(name, ("M:%d:%d"):format(s, self.hour))
            end
        end
        tell(self.owner)
        -- channel-mates, heard from or not: one who never heard from us can't follow us, but it checks the owner
        -- itself right away (see "M"), so the network finds a silent owner in minutes (vnet-hour-sim -squat)
        local list = self.main.roster or {}
        local start = #list > 0 and math.random(#list) or 1
        for k = 0, #list - 1 do tell(list[(start - 1 + k) % #list + 1], self.main:Reachable(list[(start - 1 + k) % #list + 1])) end
        for name in pairs(self.state.peers) do tell(name) end
    end

    -- the hour's channels that refused us (a ban / another password), kept for a /reload this hour
    function C:RefusedHere()
        local r = self.state.refused
        if type(r) ~= "table" or r.hour ~= self.hour or type(r.slots) ~= "table" or (tonumber(r.k) or 0) ~= self.shard then
            r = { hour = self.hour, slots = {}, k = self.shard }
            self.state.refused = r
        end
        return r.slots
    end

    function C:Move(reason)
        -- on a random channel there are no backups to walk: a leader picks a new channel for the hour; anyone else
        -- waits for it (VN.SECRET_WAIT), then goes to the lobby (the 15 s check)
        if self.secretOn and self.secretOn.hour == self.hour then
            if self:SecretLive() and self:Leads() and self:Bump(reason) then return end
            if not self.G.secretWait then
                self.G.secretWait, self.G.secretWaitAt = true, time()
                log("SECRET_WAIT", reason)
            end
            return
        end
        local refused = self:RefusedHere()
        if reason == "refused" then refused[self.slot] = true end
        if self.lastResort ~= self.hour and self.slot < VN.MAX_SLOT then
            log("MOVED", reason)
            local to = self.slot + 1
            self:TellMoved(to)
            self:SwitchTo(self.hour, to)
            self.G.moves = (self.G.moves or 0) + 1
            return
        end
        -- Every backup refused us or was taken, or the channel we fell back to refuses us now. 2026-12-07, live: the
        -- main channel's moderator (Burnie) banned the user, backups 2 and 3 refused him, and only backup 1 (a quiet
        -- owner) would have let him in; "blocked" for the rest of the hour. Fall back to the first of the hour's
        -- channels that hasn't refused us, and stay: a quiet or hostile owner or "we moved" won't move us again this
        -- hour. All four refusing = "blocked", tried again every 5 minutes.
        for s = 0, VN.MAX_SLOT do
            if not refused[s] and s ~= self.slot then
                self.lastResort = self.hour
                self.state.lastResort, self.state.lastResortK = self.hour, self.shard   -- kept for a /reload this hour (Sol: it walked the backups again)
                log("FALLBACK", reason, tostring(s))
                self:SwitchTo(self.hour, s)
                return
            end
        end
        if self.lastResort ~= self.hour then self.lastResort, self.state.lastResort, self.state.lastResortK = self.hour, self.hour, self.shard end
        if not self.G.stuck then self.G.stuck = true; self.G.stuckAt = time(); log("NO_BACKUP_LEFT", reason) end
    end

    -- Banned from our own channel (2026-12-22, the user: "i thought we had built this to stop this from happening";
    -- "start on the ban handling"). Outside a channel the game only says "not allowed", the same as a passing refusal,
    -- and the guard's ban detection only sees bans of OTHERS (from inside). Live 12-22: the network channel refused
    -- Vede again and again while a brand-new channel joined fine. So on a refusal we ask Void players we know whether
    -- THEY are inside that channel (Q / q). Void players inside while our retry is refused too = we were put out: stop
    -- knocking for the hour (every try leaves a dead entry in the channel list until logout) and keep sharing with the
    -- players heard from. Nobody is marked from this (Codex 12-22: one lying answer could frame an innocent owner, and a
    -- moderator may have done it): the players inside see the game's own "X banned Y" notice, which names who did it,
    -- and the guard's witness rule (Witness / 3 reports) acts on that.
    function C:AskInside()
        local ch, a = self.channel, self.askedInside
        if a and a.ch == ch and time() - a.t < VN.ASK_AGAIN then return end   -- (again after a while: a later ban)
        a = { ch = ch, to = {}, inside = {}, t = time() }
        self.askedInside = a
        -- players of our half first (they'd be in it); on half 0 the others too (older versions all sit in half 0).
        -- Half 0 asks in the old words (older versions answer them); half 1 names its half (older versions don't
        -- answer, so they can't answer about the wrong channel)
        local mine, rest = {}, {}
        for _, name in ipairs(self:FreshList()) do
            if shardOf(name) == self.shard then mine[#mine + 1] = name elseif self.shard == 0 then rest[#rest + 1] = name end
        end
        for _, name in ipairs(rest) do mine[#mine + 1] = name end
        local q = self.shard == 0 and ("Q:%d:%d"):format(self.slot, self.hour) or ("Q:%d:%d:%d"):format(self.slot, self.hour, self.shard)
        local n = 0
        for _, name in ipairs(mine) do
            if n >= VN.ASK_INSIDE then break end
            n = n + 1
            a.to[name] = true
            self:Send(name, q)
        end
        if n > 0 then log("ASKED_INSIDE", tostring(n), ch) end
    end
    -- an answer: only noted (Guard decides, once our retry is refused as well)
    function C:OnInsideAnswer(sender, s, h, inside, owner, count)
        local a = self.askedInside
        if not (a and a.ch == self.channel and a.to[sender]) then return end   -- only answers we asked for
        if tonumber(h) ~= self.hour or tonumber(s) ~= self.slot or inside ~= "1" then return end
        if a.inside[sender] then return end
        a.inside[sender] = owner ~= "-" and Net.Canon(owner) or "?"
        a.members = math.max(a.members or 0, tonumber(count) or 0)   -- (how full it is, as they see it)
        log("INSIDE_SAYS", sender, tostring(count))
    end
    -- Void players are inside, and the retry was refused too: we are kept out (the channel may be full: the game
    -- only ever said "not allowed", never "banned", 12-22; or an owner / moderator put us out). 2026-12-23, live: kept
    -- out 15 s after the whole network moved to a backup (244 members inside), and v9 then stopped for the rest of the
    -- hour and saved it, so a /reload didn't try either. Now: nothing saved, and Knock tries again every 5 minutes.
    function C:BannedHere()
        local a, ch = self.askedInside, self.channel
        if not (a and a.ch == ch and next(a.inside)) then return false end
        if (tonumber(self.retried and self.retried[ch]) or 0) < 1 then return false end   -- not before a retry failed
        local n, owners, owner = 0, {}, nil
        for _, o in pairs(a.inside) do
            n = n + 1
            owners[o] = (owners[o] or 0) + 1
            if o ~= "?" and owners[o] >= 2 then owner = o end   -- (shown only when 2 agree; never marked)
        end
        local again = self.bannedFrom == ch
        self.bannedFrom, self.bannedAt = ch, time()
        self.G.bannedMe = { ch = ch, owner = owner, at = time() }
        self.state.banned = nil   -- (never kept over a /reload any more: a reload is a fresh try)
        if not again then
            log("KEPT_OUT", owner or "?", ("%d Void player%s inside, %d members"):format(n, n == 1 and "" or "s", a.members or 0))
        end
        self:RefusedHere()[self.slot] = true
        self.retrying, self.retrySoft = nil, nil
        self:Notify()
        return true
    end
    -- kept out: knock once more (leave the refused entry, join after 3 s). A full channel lets us in once someone
    -- leaves; refused again = Guard leaves it at that until the next knock.
    function C:Knock()
        local ch = self.channel
        if self.bannedFrom ~= ch or chatLocked() then return end
        self.bannedAt = time()
        if joinedTo(ch) or Net.Blocked(ch) then LeaveChannelByName(ch) end
        C_Timer.After(3, function()
            if self.channel ~= ch or self.bannedFrom ~= ch or chatLocked() then return end
            self.joinedAt = time()
            JoinTemporaryChannel(ch, self.pw)
            hideFromChat(ch)
            C_Timer.After(5, function() if self.channel == ch then self:Guard() end end)
        end)
    end

    function C:Guard()
        if not self.channel then return end
        -- a channel on trial (OnSecret): its owner decides
        if self.trial and self.secretOn == self.trial and self.owner then
            -- (we own it ourselves = it was empty and we made it: nobody stood behind the claim. A founder trusts itself,
            -- so an untrusted name for an empty channel passed as checked and was spread: Codex Sol 12-24)
            if self.owner == self.me then return self:EndTrial(false, "nobody was in it")
            elseif self:Trusted(self.owner) then self:EndTrial(true) else return self:EndTrial(false, "its owner isn't trusted") end
        end
        if self.retrying == self.channel then return end   -- a retry of this channel is under way
        if self.bannedFrom == self.channel then
            -- put out by its owner: no more knocking this hour; in after all (a join that went through, an unban): over
            if not (joinedTo(self.channel) and not Net.Blocked(self.channel)) then return end
            self.bannedFrom, self.G.bannedMe, self.askedInside = nil, nil, nil
            self.state.banned = nil
            self:RefusedHere()[self.slot] = nil   -- (it let us in: a move may come back to it; Codex Astra 12-23)
            log("BAN_OVER", self.channel)
        end
        if Net.Blocked(self.channel) or Net.Refused(self.channel) then
            -- no leave / join while the game holds chat (combat, some fights): it blocks LeaveChannelByName from an
            -- addon (2026-12-13, live: a retry's 5 s re-check landed in a fight, ADDON_ACTION_BLOCKED). Join waits
            -- for the lockdown to end, joins, and its own 12 s check brings us back here.
            if chatLocked() then return self:Join() end
            local hard = Net.Refused(self.channel)   -- banned / another password (the game said so)
            -- only the plain "not allowed" (a password change or the game's own BANNED notice: the backups, as before;
            -- members inside would truthfully say "inside" after a password change: Codex 12-22)
            if not hard and not self.secretOn then   -- (a random channel: no inside check, its leader replaces it)
                if self:BannedHere() then return end   -- Void players inside and our retry refused too: stop knocking
                self:AskInside()   -- are Void players inside it? (answers are noted; a refused retry then decides)
            end
            -- refused while settled in it (not a fresh join: the leave/join race), soon after someone gained power
            -- there: they put us out. Marked here only (one player's view; nothing shared; a soft mark never acts)
            local p = self.power
            -- (this channel's, never a Void player heard from: Sol 12-07)
            if p and p.ch == self.channel and time() - p.at <= 120 and time() - (self.joinedAt or 0) > 60
                and p.name ~= self.me and not self:Fresh(p.name) then
                self.power = nil
                self:MarkSoft(p.name, "refused us right after gaining power")
            end
            if self:RetryJoin(not hard) then return end
            self.recovering = nil
            return self:Move("refused")
        end
        -- in: a later refusal here gets its tries again
        -- (really in, not just out of the list between a leave and a join)
        if self.retried and self.retried[self.channel] and self.retrying ~= self.channel and joinedTo(self.channel) then
            self.retried[self.channel] = nil
        end
        -- (and the "who's inside" answers: a later refusal asks afresh, never reuses answers from before we got in; Codex)
        if self.askedInside and self.askedInside.ch == self.channel and self.retrying ~= self.channel and joinedTo(self.channel) and not Net.Blocked(self.channel) then
            self.askedInside = nil
        end
        if self.recovering and self.G.stuck then   -- the 5-minute retry got in: sharing again
            self.G.stuck, self.G.stuckAt, self.recovering = nil, nil, nil
            log("RECOVERED", "joined after all")
        end
        local o = self.owner
        if o and self:HardHostile(o) then
            -- back on the main channel after every backup: nowhere better to go; staying in still finds players (Sol)
            if self.lastResort == self.hour then return end
            return self:Move("owner is hostile")
        end
        if o == self.me then self:BanHostiles() end
        if not o or o == self.me or self:Fresh(o) then return end
        local now = time()
        local p = self.pinged[o]
        if not p then
            -- only about VN.PINGERS clients check a new owner right away; the others check later, spread out. On
            -- the hour every client pinged the new owner at once, it could answer ~1 a second, and with 200+ players
            -- most gave up on it and moved: the network split over all 4 channels every hour (live 2026-11-26).
            -- A silent owner is still found by the first checkers within ~2 minutes; their "we moved" brings the rest.
            local members = #(self.main.roster or {}) + 1
            local wait = 0
            if members > VN.PINGERS and math.random() * members >= VN.PINGERS then
                wait = VN.PING_LATER + math.random() * VN.PING_SPREAD
            end
            p = { n = 0, at = -VN.PING_EVERY, from = now + wait }
            self.pinged[o] = p
        end
        if now < p.from then
            -- one timer per deadline: when the deadline moves (CheckSoon, a re-spread in a hold) a new one is set;
            -- an older timer just calls Guard early, which waits again (Sol review, 2026-11-26)
            if p.armed ~= p.from then
                local want = p.from
                p.armed = want
                C_Timer.After(want - now + 0.5, function() self:Guard() end)
            end
            return
        end
        -- while the game holds whispers back (some fights) neither a ping nor its answer gets through
        if chatLocked() then
            if p.n > 0 then p.at, p.first = now, now end   -- a hold isn't silence: neither the wait nor the doubt runs
            -- a check not started yet that came due here: spread it out again, or every client whose turn passed
            -- during the hold would ping the owner together once it lifts (Sol review, 2026-11-26)
            if p.n == 0 then
                p.from = now + VN.PING_EVERY + math.random() * VN.LOCK_SPREAD
                return self:Guard()
            end
            if not self.G.lockWait then
                self.G.lockWait = true
                C_Timer.After(VN.PING_WAIT, function() self.G.lockWait = nil; self:Guard() end)
            end
            return
        end
        -- the owner's ping bounced (logged off, see C.main.onBounce): no more pings and never a move for it; after
        -- VN.OWNER_GONE, a name still listed as owner is checked from the start (back online, or still gone)
        if p.offline then
            if now - p.offline < VN.OWNER_GONE then return end
            p.offline, p.n, p.at, p.first = nil, 0, -VN.PING_EVERY, nil
        end
        if p.n >= VN.PING_TRIES then
            -- back on the main channel after every backup refused us (2026-12-07): a quiet owner is no reason to leave
            -- it again this hour (staying beats "blocked")
            if now - p.at >= VN.PING_WAIT then
                if self.lastResort == self.hour then return end
                return self:Move("owner never answered")
            end
            return
        end
        if now - p.at < VN.PING_EVERY then return end
        p.n, p.at = p.n + 1, now
        p.first = p.first or now
        log("PING", o, tostring(p.n))
        self:Send(o, "O:" .. p.n)
        C_Timer.After(VN.PING_EVERY + 1, function() self:Guard() end)
    end

    -- a Void player says the owner is gone: if our own check of it is still waiting its turn (see Guard), do it
    -- within VN.CHECK_SOON s instead. Never a move by itself, so a griefer can only make us ping a little earlier.
    function C:CheckSoon(o)
        local p = o and o == self.owner and o ~= self.me and not self:Fresh(o) and self.pinged[o]
        if not (p and p.from and p.from > time() + VN.CHECK_SOON) then return end
        p.from = time() + math.random() * VN.CHECK_SOON
        self:Guard()   -- sets the timer for the new deadline
    end

    -- sure = learned from the game's own notice or the old owner's word. The member list's owner flag is often STALE
    -- (live 11-17: it still named a player who had left, and the new owner never saw itself flagged), so it only
    -- fills in an owner we don't know yet and never overrides a sure one.
    -- a full "First Surname" for a first name the game gave, when exactly one member (or we) has it
    function C:ByFirstName(first)
        if type(first) ~= "string" or first == "" or secret(first) then return nil end
        if first:find(" ") then return Net.Canon(first) end
        local hit
        local function try(n)
            if type(n) == "string" and (n == first or n:match("^(%S+) ") == first) and n ~= hit then
                if hit then hit = false else hit = n end
            end
        end
        try(self.me)
        for _, n in ipairs(self.main.roster or {}) do if hit == false then break end try(n) end
        return hit or nil
    end

    function C:SetOwner(name, sure)
        name = Net.Canon(name)
        if not name or secret(name) then return end
        if not sure and self.ownerSure then return end
        self.owner = name
        if sure then self.ownerSure = true end
        self:Guard()
    end

    -- an owner keeps a successor ready: pings up to 2 members it hasn't heard from (each every 10 min)
    C.successorAsked = {}
    function C:ReadySuccessor()
        if not (self.owner and self.owner == self.me) then return end
        local now, n = time(), 0
        for _, name in ipairs(self.main.roster or {}) do
            if n >= 2 then return end
            if name ~= self.me and not self:Hostile(name) and not self:Fresh(name)
                and now - (self.successorAsked[name] or -600) >= 600 then
                self.successorAsked[name] = now
                n = n + 1
                self:Send(name, "O:0")
            end
        end
    end

    -- logging out while we own the channel: hand it to a Void player in it. NOT on a /reload (the owner keeps the
    -- channel through a reload, live 11-17; handing it over each reload left nobody knowing who owned it). The game
    -- tells everyone but the NEW owner, so we tell them ourselves first ("W"), straight out (no queue: we're leaving).
    function C:HandOver()
        if self.reloading or not (self.owner and self.owner == self.me) then return end
        -- members on the list first; else a Void player seen on the channel this hour (the list may predate them:
        -- live 11-17 the owner read it alone, the next player joined a minute later)
        local cands = {}
        for _, name in ipairs(self.main.roster or {}) do cands[#cands + 1] = name end
        -- (seen on OUR channel: never a player of the other half, who can't take a channel it isn't in)
        for _, name in ipairs(self:FreshList()) do
            local t = self.seen[name]
            if t and time() - t < VN.PEER_FRESH then cands[#cands + 1] = name end
        end
        -- trusted players first (the random channel: VN.FOUNDERS / VN.TRUST_*), then any Void player heard from
        local trusted = {}
        for _, name in ipairs(cands) do if self:Trusted(name) then trusted[#trusted + 1] = name end end
        for _, name in ipairs(cands) do trusted[#trusted + 1] = name end
        for _, name in ipairs(trusted) do
            if name ~= self.me and self:Fresh(name) and not self:Suspect(name) then   -- never a suspect (soft mark)
                if C_ChatInfo and C_ChatInfo.SendAddonMessage then
                    pcall(C_ChatInfo.SendAddonMessage, VN.PREFIX, ("W:%d:%d"):format(self.slot, self.hour), "WHISPER", name)
                end
                pcall(SetChannelOwner, self.channel, name)
                self.owner, self.ownerSure = name, true
                return name
            end
        end
    end

    ------------------------------------------------------------------
    -- TRUST: confirmed contributions per player (VN.TRUST_*). state.trust[name] = { f = first day, d = days, l = last
    -- day } (UTC days, Net.Day); state.mine = the same for our own data sent (whether we may lead). This PC only.
    ------------------------------------------------------------------
    -- a value this player sent us was confirmed by another player (or by us): one day counted at most once
    function C:Contributed(name)
        name = Net.Canon(name)
        if not validName(name) or name == self.me or self:Hostile(name) then return end
        local t = self.state.trust
        if type(t) ~= "table" then t = {}; self.state.trust = t end
        local today = Net.Day()
        local r = t[name] or { f = today, d = 0 }
        t[name] = r
        -- p = the active day before the last: a check-in reads the record as of yesterday (r.l == today -> r.p), so a
        -- re-sign on the same day signs the very same list (one-time keys, VoidNet12 S:CertList)
        if r.l ~= today then r.d, r.p, r.l = (r.d or 0) + 1, r.l, today end
    end
    -- we shared data of our own today (our own record: may we lead?)
    function C:SharedData()
        local today = Net.Day()
        local r = self.state.mine
        if type(r) ~= "table" then r = { f = today, d = 0 }; self.state.mine = r end
        if r.l ~= today then r.d, r.l = (r.d or 0) + 1, today end
    end
    local function qualifies(r, today)
        return type(r) == "table" and today - (tonumber(r.f) or today) >= VN.TRUST_DAYS and (tonumber(r.d) or 0) >= VN.TRUST_MIN
    end
    function C:Trusted(name)
        if not validName(name) or self:Hostile(name) then return false end
        if VN.FOUNDERS[name] then return true end
        local t = self.state.trust
        return qualifies(type(t) == "table" and t[name], Net.Day())
    end
    -- may WE pick a channel? a founder, or our own record qualifies (whether others agree shows: see Echoed)
    function C:Leads()
        if self:Hostile(self.me) then return false end
        if VN.FOUNDERS[self.me] then return true end
        if (tonumber(self.state.mineSkipUntil) or 0) > time() then return false end   -- (our last pick wasn't followed)
        return qualifies(self.state.mine, Net.Day())
    end
    function C:SecretLive() return Net.Day() >= VN.SECRET_FROM or rawget(_G, "VoidNetSecretTest") == true end
    -- we lead now: nobody we trust owns our channel (or we do); random channels are live
    function C:LeaderNow()
        if not (self:SecretLive() and self:Leads()) then return false end
        local o = self.owner
        return o == nil or o == self.me or not self:Trusted(o)
    end
    -- a player we may tell / answer: trusted, with a confirmed contribution, or a Void player heard from lately
    function C:Known(name)
        if not validName(name) or self:Hostile(name) then return false end
        if self:Trusted(name) or self:Fresh(name) then return true end
        local t = self.state.trust
        return type(t) == "table" and t[name] ~= nil
    end

    ------------------------------------------------------------------
    -- RANDOM CHANNELS: one per hour per half, { hour, gen, name, pw, by }. A newer generation (a leader replaced a
    -- channel that went wrong) beats an older one; within a generation the lower name wins, so two leaders picking at
    -- once still end on the same channel everywhere.
    ------------------------------------------------------------------
    C.secrets, C.secretVotes = {}, {}
    local function code(n)
        local t = {}
        for i = 1, n do local k = math.random(#SECRET_CODE); t[i] = SECRET_CODE:sub(k, k) end
        return table.concat(t)
    end
    -- is a better than b? A "strong" pick (our own, from a trusted player, or its owner checked) beats one only untrusted
    -- players vouched for, whatever the generation (griefer catalog #8/#9, 12-24: three alts sending a made-up channel at
    -- generation 99 would have pulled a whole half off the leader's pick onto a channel they own)
    local function better(a, b)
        if not b then return true end
        if (a.strong and true or false) ~= (b.strong and true or false) then return a.strong and true or false end
        if a.gen ~= b.gen then return a.gen > b.gen end
        return a.name < b.name
    end
    function C:RememberSecret(name)
        local s = self.state.secretSeen
        if type(s) ~= "table" then s = {}; self.state.secretSeen = s end
        s[name] = time()
    end
    function C:SecretMsg(rec) return ("S:%d:%d:%d:%s:%s"):format(rec.hour, self.shard, rec.gen, rec.name, rec.pw) end
    -- tell n players: our channel's members and Void players of our half we know, trusted ones first; never twice.
    -- everyone = the leader's own pick: every member of our channel (in the first month only founders are trusted,
    -- and a relay from a player not trusted needs VN.SECRET_VOTES agreeing, so the leader tells everyone itself;
    -- vnet-hour-sim 12-23: with 12 + relays, 114 of 119 never heard). Strangers can hear the name: they can't own it.
    function C:Spread(rec, n, everyone)
        if rec.trial then return end   -- (never one still on trial: Codex Astra)
        local trusted, rest, seen = {}, {}, {}
        local members = {}
        if everyone then for _, name in ipairs(self.main.roster or {}) do members[name] = true end end
        local function add(name)
            if not validName(name) or name == self.me or seen[name] or rec.told[name] or self:Hostile(name)
                or not self.main:Reachable(name) or not (members[name] or self:Known(name)) then return end
            seen[name] = true
            if self:Trusted(name) then trusted[#trusted + 1] = name else rest[#rest + 1] = name end
        end
        for _, name in ipairs(self.main.roster or {}) do add(name) end
        for _, name in ipairs(self:FreshList()) do if shardOf(name) == self.shard then add(name) end end
        -- a leader also tells every founder of our half itself (few; one offline just doesn't get it): two leaders who
        -- picked apart hear each other and end on the same channel (vnet-hour-sim 12-23: three founders, three channels)
        if everyone then
            for name in pairs(VN.FOUNDERS) do
                if shardOf(name) == self.shard and validName(name) and name ~= self.me and not seen[name] and not rec.told[name] then
                    seen[name] = true
                    trusted[#trusted + 1] = name
                end
            end
        end
        local msg, sent = self:SecretMsg(rec), 0
        local function take(list)
            while sent < n and #list > 0 do
                local name = table.remove(list, math.random(#list))
                rec.told[name] = true
                sent = sent + 1
                self:Send(name, msg)
            end
        end
        take(trusted)
        take(rest)
    end
    -- follow rec if it beats what we follow for its hour; true when it changed
    function C:AcceptSecret(rec, why)
        if not better(rec, self.secrets[rec.hour]) then return false end
        rec.told = rec.told or {}
        self.secrets[rec.hour] = rec
        self:RememberSecret(rec.name)
        self:SaveNext(rec)
        log("SECRET", rec.by or "?", ("%s gen %d %s"):format(rec.hour == self.hour and "this hour" or "next hour", rec.gen, why or ""))
        if rec.hour == self.hour and self.channel ~= rec.name then
            self:SwitchToSecret(rec)
        elseif rec.hour == self.hour + 1 and rec.by == self.me and not chatLocked() and not joinedTo(rec.name) then
            -- our own pick for the next hour: in it at once, so we own it before anyone else hears of it
            self.joinedAt = time()
            JoinTemporaryChannel(rec.name, rec.pw)
            hideFromChat(rec.name)
        end
        return true
    end
    -- the next hour's channel, kept for a /reload between :55 and the hour (live 12-24 07:56: a reload a minute after
    -- our :55 pick made a second pick, and the first had already gone out: two channels for one hour). Only one we
    -- trust (our own, a trusted player's, owner-checked); a weaker one in its place clears it.
    function C:SaveNext(rec)
        if not (rec and rec.hour == self.hour + 1) then return end
        -- (a regular player's own pick only once someone passed it back: WatchEcho drops it otherwise, and a /reload before
        -- its 90 s must not keep it: Codex Sol 12-24)
        local unproven = rec.by == self.me and not VN.FOUNDERS[self.me] and not rec.echoed
        self.state.nextSecret = (rec.strong and not rec.trial and not unproven)
            and { hour = rec.hour, k = self.shard, name = rec.name, pw = rec.pw, gen = rec.gen, by = rec.by } or nil
    end
    -- the next hour's (a /reload between :55 and the hour): kept, so no second pick goes out. Our own: we are still in it
    -- (a /reload keeps the channels and their owner), so it is ours at the hour as planned. Once, at Start's 9 s or at the
    -- first channel claim heard, whichever is first (a claim heard before could replace the save: Codex Sol 12-24; claims
    -- only come after every addon has loaded, so every saved copy has merged by then)
    function C:RestoreNext()
        if self.nextRestored then return end
        self.nextRestored = true
        local nx = self.state.nextSecret
        if self:SecretLive() and type(nx) == "table" and tonumber(nx.hour) == self.hour + 1 and (tonumber(nx.k) or 0) == self.shard
            and type(nx.name) == "string" and nx.name:match(SECRET_NAME) and type(nx.pw) == "string" and not self.secrets[self.hour + 1] then
            local by = Net.Canon(nx.by)
            self.secrets[self.hour + 1] = { hour = self.hour + 1, gen = tonumber(nx.gen) or 0, name = nx.name, pw = nx.pw, by = by, told = {},
                strong = true, mine = by == self.me and time() or nil }
            self:RememberSecret(nx.name)
            log("SECRET_KEPT", by or "?", "next hour, after a reload")
        end
    end
    -- pick a channel for hour h (generation gen) and tell the network
    function C:Announce(h, gen)
        if not self:SecretLive() or self.picking or chatLocked() then return nil end   -- (the go-live day: Codex Astra 12-23)
        local rec = { hour = h, gen = gen or 0, name = VN.TAG .. code(6), pw = code(8), by = self.me, told = {}, mine = time(), strong = true }
        if not better(rec, self.secrets[h]) then return nil end
        -- in it BEFORE anyone hears of it: the first in owns it (vnet-hour-sim 12-23: the move waited for 120 queued
        -- whispers, a follower got in first and owned it, and players checking the owner left again). Told only once
        -- we're really in, alone (a join the game refused, e.g. too many channels, would hand it to whoever came
        -- first: Codex Astra 12-23).
        self.picking = rec
        self.joinedAt = time()
        JoinTemporaryChannel(rec.name, rec.pw)
        hideFromChat(rec.name)
        C_Timer.After(3, function()
            local function drop(why)
                self.picking = nil
                log("SECRET_JOIN_FAILED", why)
                -- (remembered, so the next cleanup leaves it if the game holds chat now: Codex Sol)
                self:RememberSecret(rec.name)
                if (joinedTo(rec.name) or listed(rec.name)) and not chatLocked() then LeaveChannelByName(rec.name) end
            end
            if not better(rec, self.secrets[h]) then return drop("someone else's pick came") end
            if not joinedTo(rec.name) or Net.Blocked(rec.name) then return drop("the game didn't let us in") end
            -- we must OWN it: read its member list (only the selected channel has one: select it, read 3 s later) and find
            -- the owner flag on our own name (a count alone can be missing: Codex Sol)
            self:OwnsCheck(rec.name, function(mine)
                self.picking = nil
                if not mine then return drop("not ours") end
                if not better(rec, self.secrets[h]) then return drop("someone else's pick came") end
                -- (tell first: moving to it clears the member list we tell from)
                self:Spread(rec, math.huge, true)
                self:AcceptSecret(rec, "we picked it")
                self:WatchEcho(rec)
            end)
        end)
        return rec
    end
    -- do we own channel `name`? fn(true / false), after selecting it and reading its list
    function C:OwnsCheck(name, fn)
        local function index()
            for d = 1, (GetNumDisplayChannels and GetNumDisplayChannels() or 0) do
                local n, header = GetChannelDisplayInfo(d)
                if not header and type(n) == "string" and n == name then return d end
            end
        end
        -- An owner flag on the list decides at once. No list yet (the channel not listed, no members, nobody flagged) is
        -- no answer: select it again and look again, up to OWNS_TRIES reads 3 s apart. Live 12-24 07:42: right after
        -- login one read 3 s after joining found no owner on a brand-new channel ("not ours"), the next pick 9 s
        -- later was fine.
        local function select()
            local i = index()
            if i and SetSelectedDisplayChannel and not (ChannelFrame and ChannelFrame:IsShown()) then pcall(SetSelectedDisplayChannel, i) end
        end
        local tries = 0
        local function read()
            tries = tries + 1
            local i = index()
            if not (C_ChatInfo and C_ChatInfo.GetChannelRosterInfo) then return fn(false) end
            if i then
                local _, _, _, _, count = GetChannelDisplayInfo(i)
                for r = 1, math.min(tonumber(count) or 0, 50) do
                    local ok, n, isOwner = pcall(C_ChatInfo.GetChannelRosterInfo, i, r)
                    if ok and isOwner == true and not secret(n) then return fn(Net.Canon(n) == self.me) end
                end
            end
            if tries >= VN.OWNS_TRIES or not joinedTo(name) then return fn(false) end
            Net.Turn(function() select(); C_Timer.After(3, read) end)
        end
        Net.Turn(function() select(); C_Timer.After(3, read) end)
    end
    function C:WatchEcho(rec)
        local h = rec.hour
        -- not a founder: if nobody passes it back within 90 s, the others don't trust us yet; let it go
        if not VN.FOUNDERS[self.me] then
            C_Timer.After(90, function()
                if self.secrets[h] == rec and not rec.echoed then
                    log("SECRET_DROPPED", "nobody followed")
                    self.secrets[h] = nil
                    local nx = self.state.nextSecret   -- (a dropped pick never comes back with a /reload: Codex Sol 12-24)
                    if type(nx) == "table" and nx.name == rec.name then self.state.nextSecret = nil end
                    self.state.mineSkipUntil = time() + 3600   -- (don't try again this hour)
                    if h == self.hour then self.secretOn = nil; self.state.secret = nil; self:SwitchTo(self.hour, 0) end
                end
            end)
        end
        return rec
    end
    -- our random channel went wrong (a quiet or hostile owner, refused): a leader picks a new one for this hour
    function C:Bump(reason)
        local cur = self.secretOn
        log("SECRET_BUMP", reason)
        return self:Announce(self.hour, (cur and cur.gen or 0) + 1)
    end
    -- go to a random channel
    function C:SwitchToSecret(rec)
        -- one only untrusted players vouched for: on trial now, its owner decides (griefer catalog #8/#9)
        if rec.votes and not rec.strong and not rec.trial then
            rec.trial = time()
            self.trial = rec
            log("SECRET_TRIAL", rec.by, "votes")
            C_Timer.After(40, function()
                if self.trial == rec then self:EndTrial(false, "no owner seen") end
            end)
        end
        self.secretOn = rec
        self.G.secretWait, self.G.secretWaitAt = nil, nil
        self.state.slot = nil
        -- (a channel on trial isn't saved: a /reload goes back to the lobby, never past the owner check; Codex Astra)
        self.state.secret = not rec.trial and { hour = rec.hour, k = self.shard, name = rec.name, pw = rec.pw, gen = rec.gen, by = rec.by } or nil
        self:DoSwitch(rec.name, rec.pw, rec.hour, 0)
    end
    -- "which channel this hour?": up to 3 players we know of our half, trusted ones first
    function C:AskSecret()
        if self.secrets[self.hour] then return end
        self.askedSecretAt = time()
        local trusted, rest = {}, {}
        for _, n in ipairs(self:FreshList()) do
            if shardOf(n) == self.shard then
                if self:Trusted(n) then trusted[#trusted + 1] = n else rest[#rest + 1] = n end
            end
        end
        for _, n in ipairs(self.main.roster or {}) do if self:Known(n) then rest[#rest + 1] = n end end
        -- and up to 3 founders of our half (a brand-new player knows nobody, and the lobby's leaders can be banned from
        -- it: Codex Astra); one offline just doesn't answer
        local founders = {}
        for n in pairs(VN.FOUNDERS) do if shardOf(n) == self.shard and n ~= self.me then founders[#founders + 1] = n end end
        local asked, used = 0, {}
        local function ask(n)
            if used[n] or n == self.me then return false end
            used[n] = true
            asked = asked + 1
            self:Send(n, ("s:%d:%d"):format(self.hour, self.shard))
            return true
        end
        -- (founders on their own count: offline ones mustn't use up the asks for players who know: Codex Sol)
        for _ = 1, 3 do if #founders > 0 then ask(table.remove(founders, math.random(#founders))) end end
        local others = 0
        for _, list in ipairs({ trusted, rest }) do
            while others < 3 and #list > 0 do
                if ask(table.remove(list, math.random(#list))) then others = others + 1 end
            end
        end
        if asked > 0 then log("ASKED_CHANNEL", tostring(asked)) end
    end
    -- someone told us the channel of an hour
    function C:OnSecret(sender, h, k, gen, name, pw)
        if not self:SecretLive() then return end   -- (before the go-live day nobody follows a random channel)
        self:RestoreNext()   -- (our saved next-hour pick first: Codex Sol 12-24)
        if not gen or gen > 999 then return end   -- (a 300-digit generation broke the message format: griefer #17, 12-24)
        if k ~= self.shard or (h ~= self.hour and h ~= self.hour + 1) then return end
        if not (name:match(SECRET_NAME) and #pw >= 4 and #pw <= 16 and pw:match("^[%w]+$")) then return end
        local cur = self.secrets[h]
        local v = self.secretVotes[h] or {}
        self.secretVotes[h] = v
        local key = gen .. "|" .. name .. "|" .. pw   -- (the password too: a third voice with another password is no agreement, Codex Astra)
        local trusted = self:Trusted(sender)
        local vv = v[key]
        if not trusted and self.trialFailHour == self.hour and self.liars and self.liars[sender] then return end   -- (griefer #12)
        -- a flood of made-up claims can't grow this without end, nor crowd out a real one: a player we don't trust backs
        -- at most 3 different claims an hour (started or joined: Codex Sol), and at most 40 are counted; trusted always
        if not trusted then
            v.by = v.by or {}
            if not (vv and vv.from[sender]) and (v.by[sender] or 0) >= 3 then return end
            if not vv then
                local nk = 0
                for kk in pairs(v) do if kk ~= "by" then nk = nk + 1 end end
                if nk >= 40 then return end
            end
        end
        if not vv then
            vv = { n = 0, from = {} }
            v[key] = vv
        end
        if not vv.from[sender] then
            vv.from[sender], vv.n = true, vv.n + 1
            if not trusted then v.by[sender] = (v.by[sender] or 0) + 1 end
        end
        if cur and cur.name == name and cur.gen == gen then
            if cur.pw == pw then
                cur.told[sender] = true
                if trusted and not cur.strong then cur.strong, cur.votes = true, nil; self:SaveNext(cur) end   -- (a trusted player backs it: Codex Astra 12-24)
                if cur.by == self.me and not cur.echoed then cur.echoed = true; self:SaveNext(cur) end   -- (someone took our pick on: they trust us)
                -- the one on trial: a trusted player vouches for it (not votes: one alt starts a trial, two more "agree" and
                -- the owner check was skipped; griefer catalog 12-24)
                if cur.trial and self.trial == cur and trusted then self:EndTrial(true) end
                return
            end
            -- the same channel with another password: only a trusted player corrects one we took on trial or on votes
            if not (trusted and (cur.trial or not self:Trusted(cur.by))) then return end
            cur.pw = pw
            cur.strong, cur.votes = true, nil
            self:SaveNext(cur)
            if self.secretOn == cur then
                self.pw = pw
                if not cur.trial then self.state.secret = { hour = cur.hour, k = self.shard, name = cur.name, pw = pw, gen = cur.gen, by = cur.by } end
                if not joinedTo(cur.name) then self:Join() end
            end
            log("SECRET_PASSWORD", sender)
            -- (a trusted player vouches for it: a trial is settled now, before its timer runs out: Codex Sol)
            if cur.trial and self.trial == cur then self:EndTrial(true) end
            return
        end
        local rec = { hour = h, gen = gen, name = name, pw = pw, by = sender, told = {}, strong = trusted or nil, votes = not trusted or nil }
        for s in pairs(vv.from) do rec.told[s] = true end
        if not better(rec, self.secrets[h]) then return end
        if not (trusted or vv.n >= VN.SECRET_VOTES) then
            -- one player we don't trust names this hour's channel: try it and look who owns it (Guard: a trusted owner =
            -- real, we stay and pass it on; else we leave at once). A griefer can't make a trusted player own a fake.
            -- (only from the lobby: a channel we already follow is never left for a claim we can't check)
            -- (and not again within 2 minutes of a failed one: a stream of fakes can't keep us joining and leaving)
            if h ~= self.hour or self.trial or self.secrets[h] or self:Hostile(sender) or (self.trialUntil or 0) > time() then return end
            rec.trial = time()
            self.trial = rec
            log("SECRET_TRIAL", sender)
            self:AcceptSecret(rec, "on trial: its owner decides")
            C_Timer.After(40, function()   -- (no owner seen by then: not real)
                if self.trial == rec then self:EndTrial(false, "no owner seen") end
            end)
            return
        end
        -- votes for THIS hour = a trial at once: the same limits as one claim (one trial at a time, the 2-minute pause after a
        -- failed one, never from a hostile sender), or alts raising the generation keep players bouncing (Codex Astra 12-24)
        if not trusted and h == self.hour and (self.trial or self:Hostile(sender) or (self.trialUntil or 0) > time()) then return end
        -- (tell first: moving to it clears the member list we tell from; a leader tells its whole channel)
        -- (one only votes back is passed on once its owner checked out: EndTrial)
        if trusted then
            if self:Leads() then self:Spread(rec, math.huge, true) else self:Spread(rec, VN.SPREAD_RELAY) end
        end
        self:AcceptSecret(rec, trusted and "from a trusted player" or (vv.n .. " players agree"))
        -- a pick from a player who isn't a founder: say we took it on (its 90 s check; Codex Astra: the ones it told
        -- never passed it back to it, so a good pick was dropped)
        if not VN.FOUNDERS[sender] then self:Send(sender, self:SecretMsg(rec)) end
    end
    -- A leader on the hour's random channel also sits in the lobby (this hour's formula channel) and tells everyone who
    -- turns up there where the network is, once a minute (players logging in mid-hour have nobody to ask).
    function C:Beacon()
        self.beaconAt = time()
        local rec = self.secretOn
        if not (self:Leads() and rec and rec.hour == self.hour and not rec.trial) or chatLocked() then return end
        local name, pw = channelFor(self.hour, 0)
        self.lobbyName = name
        local refused = Net.Blocked(name)
        if not joinedTo(name) and not refused then
            JoinTemporaryChannel(name, pw)
            hideFromChat(name)
        end
        self.lobby = self.lobby or Net.New(name, function()
            local r, lb = self.secretOn, self.lobby
            -- (its list counts in the box too: LiveLobby; redrawn only when its count or members changed, at most twice a
            -- minute: the box counts names once across both lists, so the same count with other names can change it,
            -- Codex Astra 12-24)
            if lb and lb.channel == self.lobbyName and lb.count then
                -- (a list that had gone stale counts again from now: redrawn even when it's the same, Astra 12-24)
                if not self:LiveLobby() then self.lobbyShown = nil end
                self.lobbyAt = time()
                -- kept over a /reload: the box shows it until the list is read again (the user 12-25: "a reload shouldn't break
                -- anything", it showed 34 for a minute or two before the lobby came back)
                self.state.lobbySeen = { n = lb:Others() or lb.count, at = time(), hour = self.hour }
                local names = {}
                for i, n in ipairs(lb.roster or {}) do names[i] = n end
                table.sort(names)
                local sig = lb.count .. ":" .. table.concat(names, ",")
                if self.lobbyShown ~= sig then self.lobbyShown = sig; self:Notify() end
            end
            if not (r and lb and lb.channel == self.lobbyName) or r.trial then return end   -- (never one on trial: Codex Sol)
            local msg, n = self:SecretMsg(r), 0
            for _, m in ipairs(lb.roster or {}) do
                if n >= 40 then break end
                if validName(m) and m ~= self.me and not r.told[m] and not self:Hostile(m) and self.main:Reachable(m) then
                    r.told[m] = true
                    n = n + 1
                    self:Send(m, msg)
                end
            end
        end, {})
        if self.lobby.channel ~= name then self.lobby:SetChannel(name) end
        self.lobby:RequestRoster(true)
        -- still in it with a known count = still fresh: the game sends the list again only when it changed, so an unchanged
        -- lobby went "stale" after 150 s and the box fell to ~30 (the user 12-25; VoidDev minute log: lcnt missing some minutes)
        if joinedTo(name) and self.lobby.count and self.lobby.channel == name then self.lobbyAt = time() end
    end
    -- the lobby a leader sits in beside its random channel, while its list is fresh and we're still in it: the box
    -- counts its members too (the user 12-24: "a couple days ago we had hundreds, are we not part of that channel
    -- anymore": a leader on a random channel showed only its own channel, 1 member, and the players heard from)
    function C:LiveLobby()
        local lb = self.lobby
        -- (why it does or doesn't count, logged each time that changes: the user 12-25 saw 214 drop to ~30 after a /reload)
        local why
        if not lb then why = "no lobby"
        elseif not self.secretOn then why = "no random channel"
        elseif not self.lobbyName then why = "no lobby name"
        elseif lb.channel ~= self.lobbyName then why = "other channel"
        elseif lb.channel == self.channel then why = "lobby is main"
        elseif not lb.count then why = "no count"
        elseif time() - (self.lobbyAt or 0) > VN.LOBBY_FRESH then why = "stale " .. (time() - (self.lobbyAt or 0))
        elseif not joinedTo(lb.channel) then why = "not joined" end
        if why ~= self.lobbyWhy then
            self.lobbyWhy = why
            -- (its own short log, so the main one stays as other checks read it)
            local ll = self.state.lobbyLog
            if type(ll) ~= "table" then ll = {}; self.state.lobbyLog = ll end
            ll[#ll + 1] = { t = time(), a = why or ("live " .. tostring(lb.count)), ch = self.channel }
            while #ll > 30 do table.remove(ll, 1) end
        end
        if why then return nil end
        return lb
    end
    -- a channel on trial: its owner turned out trusted (ok) or not
    function C:EndTrial(ok, why)
        local rec = self.trial
        if not rec then return end
        self.trial, rec.trial = nil, nil
        if ok then
            rec.strong = true   -- (its owner is trusted)
            log("SECRET_TRIAL_OK", self.owner)
            if self.secretOn == rec then self.state.secret = { hour = rec.hour, k = self.shard, name = rec.name, pw = rec.pw, gen = rec.gen, by = rec.by } end
            self:Spread(rec, VN.SPREAD_RELAY)
            return
        end
        log("SECRET_TRIAL_FAILED", why)
        -- the pause doubles with each failed trial this hour (2, 4, 8, 16, 20 min) and its sender is ignored for the hour: a
        -- stream of fakes from alts can't keep players joining and leaving (griefer #12, 12-24)
        if self.trialFailHour ~= self.hour then self.trialFailHour, self.trialFails, self.liars = self.hour, 0, {} end
        self.trialFails = self.trialFails + 1
        if rec.by then self.liars[rec.by] = true end
        self.trialUntil = time() + math.min(1200, 120 * 2 ^ (self.trialFails - 1))
        if self.secrets[rec.hour] == rec then self.secrets[rec.hour] = nil end
        if self.secretOn == rec then self:SwitchTo(self.hour, 0) end
    end
    -- a /reload keeps the channel: no hand-over then (PLAYER_LOGOUT fires for both)
    local function reloading() C.reloading = true end
    if hooksecurefunc then
        if ReloadUI then pcall(hooksecurefunc, "ReloadUI", reloading) end
        if C_UI and C_UI.Reload then pcall(hooksecurefunc, C_UI, "Reload", reloading) end
    end

    -- Mark a player hostile ourselves; share = tell the network ("H", the 3-witness rule applies on their side)
    -- A SOFT mark from what we only infer (a moderator made by hand, a refusal right after someone gained power): on
    -- this client only. It isn't shared, never moves us off a channel and never gets anyone banned; it only means we
    -- don't trust that player (no answers, no hand-over). The user, 2026-12-07: our own race + the game keeping a
    -- refused channel dead for the session explained most of the day, and a missed OWNER_CHANGED could make the
    -- moderator rule hit an innocent player. Hard marks (the game naming a kick / ban / password change) do the rest.
    function C:MarkSoft(who, why)
        who = Net.Canon(who)
        if not validName(who) or who == self.me or self:Suspect(who) then return end
        self.state.hostile[who] = { t = time(), why = why, own = true, soft = true }
        log("SUSPECT", who, why)
    end
    -- a mark that acts: the game named the act (Witness) or 3 Void players did (OnHostileReport)
    function C:HardHostile(name) return self:Hostile(name) end

    -- We own the channel: ban the marked hijackers in it (the user, 2026-12-07: "do both"), so they can't take it over
    -- or put Void players out. One every 2 s, each once per channel, never ourselves. Whether the game lets an addon
    -- ban on WoW Forever is checked live (BANNED_HOSTILE in the log says if the call failed).
    C.banned = {}
    function C:BanHostiles()
        if self.owner ~= self.me or self.banning or chatLocked() or type(ChannelBan) ~= "function" then return end
        local ch = self.channel
        for _, name in ipairs(self.main.roster or {}) do
            local key = ch .. "|" .. name
            -- never a Void player we have heard from this hour: banning one by mistake costs the network a member
            if name ~= self.me and self:HardHostile(name) and not self:Fresh(name) and not self.banned[key] then
                self.banned[key] = true
                self.banning = true
                local ok = pcall(ChannelBan, ch, name)
                log("BANNED_HOSTILE", name, ok and "asked" or "failed")
                C_Timer.After(2, function()
                    self.banning = nil
                    if self.channel == ch then self:BanHostiles() end
                end)
                return
            end
        end
    end

    -- Who gained power in our channel lately (owner or a moderator): a refusal soon after points at them
    C.power = nil   -- { name, at }
    C.ownerAt = {}  -- [name] = time() of its OWNER_CHANGED
    -- SET_MODERATOR names only a first name. The server makes the NEW OWNER a moderator itself (same second as
    -- OWNER_CHANGED), and VoidNet never names moderators: anyone else made one was made by hand, by the owner, against
    -- the network (2026-12-07, live: "Burnie" made moderator at 18:00:31 with no owner change; the user was refused
    -- 21 s later). The owner gets a SOFT mark (this client only, see MarkSoft). CAREFUL (VoidBounty 0.3.4 -> 0.3.5, 11-14): when an owner leaves, the server
    -- sends SET_MODERATOR <first name> THEN OWNER_CHANGED <full name>; reading SET_MODERATOR alone as hostile split
    -- the network every hour. So: checked 10 s later, never the owner by then, never a Void player we've heard from
    -- (Void clients never name moderators: on one of them it's the server's own doing).
    -- Only the OWNER who did it is marked (Sol 12-07): a hijacker can promote any innocent member, so the moderator
    -- itself is just remembered (self.power: a refusal soon after points at it, here only). The owner is the one at
    -- the time of the notice, not 10 s later (ownership can pass meanwhile).
    function C:ModeratorSet(first)
        local ch, ownerThen = self.channel, self.owner
        C_Timer.After(10, function()
            if self.channel ~= ch then return end
            local full = self:ByFirstName(first)
            if not full or full == self.me or self:Fresh(full) then return end
            if full == self.owner or time() - (self.ownerAt[full] or -100) <= 15 then return end   -- the new owner
            if ownerThen and ownerThen ~= self.me and ownerThen ~= full and not self:Fresh(ownerThen) then
                self:MarkSoft(ownerThen, "made someone moderator")
            end
            self.power = { name = full, at = time(), ch = ch }
        end)
    end

    -- a hostile act we saw ourselves (the game names who): marked at once, and the network is told
    function C:Witness(kind, a2, a5)
        local who, why
        if kind == "PLAYER_BANNED" or kind == "PLAYER_KICKED" then
            who, why = a5, kind == "PLAYER_BANNED" and "banned a player" or "kicked a player"
            -- a Void owner banning a marked hijacker (BanHostiles) is the network defending itself, not an attack (Sol
            -- 12-07): not when the one put out is marked here, nor when a Void player we've heard from did it
            local target = Net.Canon(a2)
            if (target and self:Hostile(target)) or (Net.Canon(a5) and self:Fresh(Net.Canon(a5))) then return end
        elseif kind == "PASSWORD_CHANGED" then
            who, why = a2, "changed the password"
        end
        -- NOT SET_MODERATOR: the server names a moderator itself when an owner leaves (VoidBounty 0.3.5)
        who = Net.Canon(who)
        if not validName(who) or who == self.me or self:HardHostile(who) then return end
        -- Ask first (the user, 2026-12-07: "make sure we are not marking or banning people innocently"): a Void
        -- client answers this check by itself, and Void clients only ban marked hijackers (BanHostiles). One we
        -- haven't heard from this hour could be a Void owner defending the channel; no answer in 3 minutes = not one.
        self.asking = self.asking or {}
        if self.asking[who] then return end
        self.asking[who] = { at = time() }
        log("ASKED", who, why)
        self:Send(who, "O:0")
        -- 10 minutes to answer; while whispers are held back (a fight, a busy queue) asked again and waited longer
        -- (Sol: a boss fight outlasted 3 minutes). Any answer counts, member list or not (OnMessage).
        local function decide(tries)
            local a = self.asking[who]
            if not a then return end
            if a.answered or self:Fresh(who) then
                self.asking[who] = nil
                log("NOT_HOSTILE", who, "answered: a Void player")
                return
            end
            -- asked again every 5 minutes, ~30 minutes in all: THEIR whispers can be held back for a long boss fight
            -- too, which we can't see (Sol 12-07); a mark that comes half an hour late still lasts its 24 hours
            if tries < 4 then
                self:Send(who, "O:0")
                return C_Timer.After(300, function() decide(tries + 1) end)
            end
            self.asking[who] = nil
            self:MarkHard(who, why, kind)
        end
        C_Timer.After(600, function() decide(0) end)
    end

    function C:MarkHard(who, why, kind)
        if not validName(who) or who == self.me or self:HardHostile(who) or self:Fresh(who) then return end
        self.state.hostile[who] = { t = time(), why = why, own = true }
        log("HOSTILE", who, why)
        local told = {}
        for _, n in ipairs(self:FreshList()) do
            if #told >= VN.SPREAD then break end
            told[#told + 1] = n
        end
        for _, n in ipairs(told) do self:Send(n, ("H:%s:%s:%d"):format(who, kind, self.hour)) end
        C_Timer.After(1, function() self:Guard() end)
    end

    -- another Void player saw it: counts once VN.WITNESSES different ones did (within the hour)
    function C:OnHostileReport(sender, who, kind, h)
        if not (validName(who) and kind and (kind == "PLAYER_BANNED" or kind == "PLAYER_KICKED" or kind == "PASSWORD_CHANGED")) then return end
        if tonumber(h) ~= self.hour and tonumber(h) ~= self.hour - 1 then return end
        -- a Void player we've heard from this hour is never marked from reports (only Void clients answer checks)
        if who == self.me or self:HardHostile(who) or self:Fresh(who) then return end
        -- nor a founder or a player we trust: only our own eyes mark them (3 alts could otherwise mark an offline founder
        -- ahead of time and its picks would be ignored for a day; griefer #15, 12-24)
        if VN.FOUNDERS[who] or self:Trusted(who) then return end
        local w = self.witness[who] or {}
        self.witness[who] = w
        w[sender] = time()
        -- only this hour's reports count toward the 3 (Sol 12-07: expired ones waiting for the next prune counted)
        local n = 0
        for s, t in pairs(w) do
            if time() - t <= 3600 then n = n + 1 else w[s] = nil end
        end
        if n >= VN.WITNESSES then
            self.state.hostile[who] = { t = time(), why = "reported by " .. n .. " Void players" }
            log("HOSTILE_REPORTED", who, tostring(n))
            self:Guard()
        end
    end

    function C:OnMessage(msg, sender)
        -- an answer from a player we asked before marking (Witness): a Void client, whatever list it is or isn't on
        if msg == "o" and self.asking and self.asking[sender] then self.asking[sender].answered = true end
        local knew = self:Fresh(sender)
        local tag = msg:match("^(%a):")
        if not tag and msg ~= "o" then return end
        self:Peer(sender)
        if tag == "O" then
            -- "are you a Void client?": answer, at most every 30 s each
            local now = time()
            if #self.queue > 150 then return end   -- (a whisper flood from many alts can't pile up our send queue: griefer #17)
            if self.answered[sender] and now - self.answered[sender] < 30 then return end
            self.answered[sender] = now
            self:Send(sender, "o")
        elseif tag == "M" then
            local s, h = msg:match("^M:(%d):(%d+)$")
            s, h = tonumber(s), tonumber(h)
            if not (s and h) or h ~= self.hour or s <= self.slot or s > VN.MAX_SLOT then return end
            if self.lastResort == self.hour then return end   -- back on the main channel for the hour: stay
            if self.secretOn then return end   -- (a random channel has no backups: only a leader replaces it, with S)
            -- only from a player who was in our channel at the last read; to move, also heard from before this message
            local mate = false
            for _, n in ipairs(self.main.roster or {}) do if n == sender then mate = true break end end
            if not mate then return end
            local o = self.owner
            if not knew then self:CheckSoon(o) return end   -- a channel-mate we don't know: only a reason to look
            -- and only with proof (Sol, 2026-11-17: one griefer running the addon could otherwise push everyone
            -- to the last backup and use them all up): our own guard already doubts the owner (pinged and
            -- not answered, or marked hostile), or 2 different Void players say so. Every client sees a ban or
            -- a silent owner itself, so this only makes the network follow faster, never slower.
            -- doubt = our ping has gone unanswered for PING_EVERY s (not merely sent: one member's "we moved" pulls our
            -- check forward, and its second one must not move us before the owner could answer; Sol review 11-26)
            local pp = o and self.pinged[o]
            local doubt = o and o ~= self.me and ((pp and not pp.offline and pp.n > 0 and pp.first and time() - pp.first >= VN.PING_EVERY) or self:HardHostile(o))
            if not (doubt and s == self.slot + 1) then   -- one voice moves us one step at most (Sol re-check)
                self.votes = (self.votes and self.votes.h == h and self.votes.s0 == self.slot) and self.votes
                    or { h = h, s0 = self.slot, by = {} }
                self.votes.by[sender] = s
                local n = 0
                for _, vs in pairs(self.votes.by) do if vs >= s then n = n + 1 end end
                if n < 2 then self:CheckSoon(o) return end   -- one voice can't move us: but we look ourselves now
            end
            log("FOLLOWED", sender, tostring(s))
            self:TellMoved(s)
            self:SwitchTo(self.hour, s)
        elseif tag == "W" then
            -- "you own the channel now": only from the player we know owns it, for this channel (a griefer can't
            -- make us think we own it; the game never tells the new owner itself, live 11-17)
            local s, h = msg:match("^W:(%d):(%d+)$")
            if sender ~= self.owner or tonumber(s) ~= self.slot or tonumber(h) ~= self.hour then return end
            log("GOT_OWNER", sender)
            self.owner, self.ownerSure = self.me, true
            self:ReadySuccessor()
        elseif tag == "H" then
            local who, kind, h = msg:match("^H:([^:]+):(%u[%u_]+):(%d+)$")
            if not knew then return end   -- only Void players we already knew can vouch
            self:OnHostileReport(sender, who, kind, h)
        elseif tag == "Q" then
            -- "are you in channel (slot, hour), and who owns it?" (a Void player the channel refuses: AskInside)
            -- ("Q:slot:hour" = half 0, as older versions ask; "Q:slot:hour:half" from half 1)
            local s, h, k = msg:match("^Q:(%d):(%d+)$")
            if not s then s, h, k = msg:match("^Q:(%d):(%d+):(%d)$") end
            k = tonumber(k) or 0
            if not (s and h) or not knew or k >= VN.SHARDS then return end
            local now = time()
            if #self.queue > 150 then return end   -- (griefer #17)
            self.answeredQ = self.answeredQ or {}
            if self.answeredQ[sender] and now - self.answeredQ[sender] < 30 then return end
            self.answeredQ[sender] = now
            local ch = channelFor(tonumber(h), tonumber(s), k)
            local inside = joinedTo(ch) and not Net.Blocked(ch)
            local here = inside and ch == self.channel
            local owner = here and self.owner or nil
            self:Send(sender, ("q:%s:%s:%d:%s:%d"):format(s, h, inside and 1 or 0, validName(owner) and owner or "-", here and (tonumber(self.main.count) or 0) or 0))
        elseif tag == "q" then
            local s, h, inside, owner, count = msg:match("^q:(%d):(%d+):([01]):([^:]+):(%d+)$")
            if s then self:OnInsideAnswer(sender, s, h, inside, owner, count) end
        elseif tag == "N" then
            -- "how many are on half k, and who?" (AskNames). Answered for anyone not marked hostile: a player of the
            -- other half can't be on our list, and the answer is no more than joining the channel shows
            local k = tonumber(msg:match("^N:(%d)$"))
            if not k or k >= VN.SHARDS then return end
            local now = time()
            self.answeredN = self.answeredN or {}
            if self.answeredN[sender] and now - self.answeredN[sender] < 30 then return end
            self.answeredN[sender] = now
            self:Send(sender, self:NamesAnswer(k, sender))
        elseif tag == "n" then
            local k, count, list = msg:match("^n:(%d):(%d+):(.*)$")
            if k then self:OnNames(sender, tonumber(k), tonumber(count), list) end
        elseif tag == "S" then
            -- "the channel of hour h (half k, generation gen) is name / pw"
            local h, k, gen, name, pw = msg:match("^S:(%d+):(%d):(%d+):([%w]+):([%w]+)$")
            if h then self:OnSecret(sender, tonumber(h), tonumber(k), tonumber(gen), name, pw) end
        elseif tag == "s" then
            -- "which channel this hour?": answered for anyone not marked hostile (the name is no secret worth keeping any
            -- more: every player checks the owner before staying; vnet-hour-sim 12-23: players in the lobby were never
            -- answered by players they knew who had moved on)
            local h, k = msg:match("^s:(%d+):(%d)$")
            h, k = tonumber(h), tonumber(k)
            if not h or k ~= self.shard then return end
            local now = time()
            self.answeredS = self.answeredS or {}
            if #self.queue > 150 then return end   -- (griefer #17)
            if self.answeredS[sender] and now - self.answeredS[sender] < 30 then return end
            self.answeredS[sender] = now
            local rec = self.secrets[h]
            if rec and not rec.trial then   -- (never one still on trial: Codex Astra)
                rec.told[sender] = true
                self:Send(sender, self:SecretMsg(rec))
            end
        end
    end

    -- THE OTHER HALF (VN.SHARDS). We can only read our own half's member list, so now and then we ask one Void player
    -- we know about the other half: one OF that half answers with its channel's count and some names from its list
    -- (the box counts them, Pick can send to them, and they count as members when they talk to us); one of our half
    -- answers with names of that half it has heard from (no count: a count passed along could go stale in a loop).
    function C:OtherHalf() return (self.shard + 1) % VN.SHARDS end
    -- the other half's players we can ask: heard from (of that half) or told of
    function C:OtherContacts()
        local k, out, used = self:OtherHalf(), {}, {}
        for _, n in ipairs(self:FreshList()) do if shardOf(n) == k then used[n] = true; out[#out + 1] = n end end
        for _, n in ipairs(self:VouchedList()) do if not used[n] then out[#out + 1] = n end end
        return out
    end
    function C:AskNames()
        if VN.SHARDS < 2 then return end
        self.askedNamesAt = time()
        local k = self:OtherHalf()
        local pool = self:OtherContacts()
        if #pool == 0 then   -- nobody of that half known: ask one of ours who may know some
            for _, n in ipairs(self:FreshList()) do if shardOf(n) ~= k then pool[#pool + 1] = n end end
        end
        if #pool == 0 then return end
        local to = pool[math.random(#pool)]
        self.askedNames = self.askedNames or {}
        self.askedNames[to] = time()
        self:Send(to, "N:" .. k)
    end
    -- Nobody on our half knows the other half (a quiet night, everyone's memory of it gone): an occasional client
    -- joins the other half's channel for a moment, reads its list and leaves (VN.PEEK_ODDS of our half each 5
    -- minutes, so a few per half). What it learns reaches the rest through "N" asked of our own half.
    function C:Peek()
        if VN.SHARDS < 2 or self.peeking or self.peekLeave or chatLocked() then return end
        local k = self:OtherHalf()
        -- the main channel first; a peek that found nobody tries the next slot next time (that half may sit on a
        -- backup: Codex Astra 12-23)
        if self.peekHour ~= self.hour then self.peekHour, self.peekSlot = self.hour, 0 end
        local ch, pw = channelFor(self.hour, self.peekSlot or 0, k)
        if ch == self.channel or joinedTo(ch) or listed(ch) then return end
        self.peeking, self.peekFound = ch, nil
        self.peek = self.peek or Net.New(ch, function()
            local p = self.peek
            if not (self.peeking and p.channel == self.peeking) then return end
            if (p.count or 0) > 1 and #(p.roster or {}) > 0 then
                -- only a real crowd ends the search: a channel left to its owner and a straggler or two (the half moved
                -- to a backup, maybe because that owner took it) has the next slot tried next time (Codex Sol 12-23)
                self.peekFound = p.count - 1 >= VN.PEEK_CROWD
                -- (the count includes us while we're in it: Codex Astra 12-23)
                self.otherCount = { n = p.count - 1, at = time() }
                local now, got = time(), 0
                for _, n in ipairs(p.roster) do
                    if got >= VN.PEEK_NAMES then break end
                    if validName(n) and n ~= self.me and not self:Hostile(n) then self.vouched[n] = now; got = got + 1 end
                end
                log("PEEKED", tostring(p.count), tostring(got))
                self:EndPeek(self.peeking)
                self:Notify()
            end
        end, {})
        self.peek:SetChannel(ch)
        JoinTemporaryChannel(ch, pw)
        hideFromChat(ch)
        C_Timer.After(4, function() if self.peeking == ch then self.peek:RequestRoster(true) end end)
        C_Timer.After(20, function() self:EndPeek(ch) end)   -- (no list by then: leave all the same)
    end
    function C:EndPeek(ch)
        if not ch or self.peeking ~= ch then return end
        self.peeking = nil
        if not self.peekFound then self.peekSlot = ((self.peekSlot or 0) + 1) % (VN.MAX_SLOT + 1) end
        self:LeavePeek(ch)
    end
    -- leave the channel we peeked into; while chat is locked (a fight) the 15 s check leaves it later (Codex Astra 12-23:
    -- it stayed joined, a chat slot, until the next hour)
    function C:LeavePeek(ch)
        if not ch or ch == self.channel then self.peekLeave = nil return end
        if not (joinedTo(ch) or listed(ch)) then self.peekLeave = nil return end
        if chatLocked() then self.peekLeave = ch return end
        LeaveChannelByName(ch)
        self.peekLeave = nil
    end
    -- the 5-minute check of the other half: no fresh count from it = maybe peek. (Not "no contact": contacts on an
    -- older version never answer N, and they kept the count from ever coming back: Codex Astra 12-23)
    function C:CheckOtherHalf()
        if VN.SHARDS < 2 then return end
        self:AskNames()
        if self:OtherCount() > 0 then return end
        if time() - (self.joinedAt or time()) < 300 or self.bannedFrom == self.channel then return end
        local mine = math.max(1, tonumber(self.main.count) or 1)
        if math.random() < math.min(1, VN.PEEK_ODDS / mine) then self:Peek() end
    end
    function C:NamesAnswer(k, asker)
        local names, count = {}, 0
        if k == self.shard then
            count = tonumber(self.main.count) or 0
            local seen = {}
            for _, n in ipairs(self.main.roster or {}) do seen[n] = true; names[#names + 1] = n end
            -- a leader on a random channel: the lobby it sits in is our half too (else it would tell "1")
            local lb = self:LiveLobby()
            if lb then
                count = math.max(count, tonumber(lb.count) or 0)
                for _, n in ipairs(lb.roster or {}) do if not seen[n] then seen[n] = true; names[#names + 1] = n end end
                count = math.max(count, #names + 1)   -- (both lists' distinct names, us included)
            end
        else
            for _, n in ipairs(self:OtherContacts()) do names[#names + 1] = n end
        end
        local msg, used = ("n:%d:%d:"):format(k, count), 0
        local first = true
        while #names > 0 and used < VN.NAMES_MAX do
            local n = table.remove(names, math.random(#names))
            if n ~= self.me and n ~= asker and validName(n) and not n:find(",", 1, true) and not self:Hostile(n) then
                if #msg + #n + 1 > 250 then break end
                msg = msg .. (first and "" or ",") .. n
                first, used = false, used + 1
            end
        end
        return msg
    end
    function C:OnNames(sender, k, count, list)
        local asked = self.askedNames and self.askedNames[sender]
        if not (asked and time() - asked <= 60) or k ~= self:OtherHalf() then return end   -- only answers we asked for
        self.askedNames[sender] = nil
        -- a count only from a player OF that half (its own channel's number, fresh)
        if count and count > 0 and shardOf(sender) == k then self.otherCount = { n = count, at = time() } end
        local now, got = time(), 0
        for n in tostring(list or ""):gmatch("[^,]+") do
            if got >= VN.NAMES_MAX then break end
            n = Net.Canon(n)
            -- (from a player of that half: its own list, older versions of any name included; passed on by one of
            -- ours: only names that belong to that half)
            if validName(n) and n ~= self.me and (shardOf(sender) == k or shardOf(n) == k) and not self:Hostile(n) then
                self.vouched[n] = now
                got = got + 1
            end
        end
        for n, t in pairs(self.vouched) do if now - t >= VN.PEER_FRESH then self.vouched[n] = nil end end
        self:Notify()
    end
    -- the other half's count while it's fresh (else 0)
    function C:OtherCount()
        local o = self.otherCount
        if o and time() - o.at <= VN.OTHER_FRESH then return o.n end
        return 0
    end
    -- other-half players we were told of lately (Pick can send to them)
    function C:VouchedList()
        local out, now = {}, time()
        for n, t in pairs(self.vouched) do
            if now - t < VN.PEER_FRESH and not self:Hostile(n) and self.main:Reachable(n) then out[#out + 1] = n end
        end
        return out
    end

    -- counts and state for a /net command (never names a hostile player)
    function C:Report()
        local lines = {}
        local hostile = 0
        for n in pairs(self.state.hostile) do if self:Hostile(n) then hostile = hostile + 1 end end
        lines[#lines + 1] = ("VoidNet: half %d of %d, %s%s, owner %s; %d Void player%s heard in the last hour; %d hostile marked (24 h)."):format(
            self.shard + 1, VN.SHARDS,
            self.slot > 0 and "backup " or "main channel", self.slot > 0 and tostring(self.slot) or "",
            self.owner and (self.owner == self.me and "you" or (self:Fresh(self.owner) and "a Void player" or "not heard from yet")) or "not seen yet",
            #self:FreshList(), #self:FreshList() == 1 and "" or "s", hostile)
        if self.G.stuck then lines[#lines + 1] = "VoidNet: every backup of this hour was taken; still sharing with players heard from." end
        local b = self.G.bannedMe
        if b and b.ch == self.channel then lines[#lines + 1] = "VoidNet: the game won't let you into this hour's channel (it says \"not allowed\"; it may be full). Still sharing with players heard from; trying again every 5 minutes." end
        local sec = self.secretOn
        if sec and sec.hour == self.hour then
            lines[#lines + 1] = ("VoidNet: this hour's channel is a random one, picked by %s%s; only a trusted player can own it."):format(
                sec.by == self.me and "you" or (self:Trusted(sec.by) and "a trusted player" or "players who agree on it"), sec.gen > 0 and " (replaced)" or "")
        elseif not sec then
            lines[#lines + 1] = "VoidNet: no random channel this hour yet (no trusted player online to pick one): the usual channel."
        end
        local tn = 0
        for n in pairs(type(self.state.trust) == "table" and self.state.trust or {}) do if self:Trusted(n) then tn = tn + 1 end end
        local mine = self.state.mine
        lines[#lines + 1] = ("VoidNet: %d trusted player%s known (a month of confirmed data); you have shared data on %d day%s."):format(
            tn, tn == 1 and "" or "s", type(mine) == "table" and tonumber(mine.d) or 0, (type(mine) == "table" and tonumber(mine.d) == 1) and "" or "s")
        local lb = self:LiveLobby()
        if lb then lines[#lines + 1] = ("VoidNet: %d in the lobby (your half's usual channel), counted too."):format(math.max(0, (tonumber(lb.count) or 1) - 1)) end
        local oc = self:OtherCount()
        if oc > 0 then lines[#lines + 1] = ("VoidNet: %d on the other half's channel (told %d min ago)."):format(oc, math.floor((time() - self.otherCount.at) / 60)) end
        local why = Net.BlockReason(self.channel)
        if why and not (b and b.ch == self.channel) then lines[#lines + 1] = why end   -- (said just above)
        return lines
    end

    -- the game's notices on our channels, our own messages, logout, the hour
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    local function hideNotice(_, _, notice, _, _, full, _, _, _, _, base)
        if secret(notice) or secret(full) or secret(base) then return false end
        local name = type(base) == "string" and base ~= "" and base or type(full) == "string" and full:match("^%d+%.%s*(.+)$") or full
        return C:Ours(name)
    end
    -- "You aren't in a party." while nobody else is in the group (2026-12-16): after a layer hop's helper leaves,
    -- Forever keeps IsInGroup() true with 1 member for a while, and any addon's party message in that gap (DBM's
    -- ChatThrottleLib in half the VoidDev noParty records) gets this line back. Alone = nothing to tell you; with
    -- someone really in the group it still shows.
    local function hideNoParty(_, _, msg)
        if secret(msg) or type(msg) ~= "string" or not ERR_NOT_IN_GROUP or msg ~= ERR_NOT_IN_GROUP then return false end
        return (GetNumGroupMembers and GetNumGroupMembers() or 0) < 2
    end
    if addFilter then
        addFilter("CHAT_MSG_CHANNEL_NOTICE", hideNotice)
        addFilter("CHAT_MSG_CHANNEL_NOTICE_USER", hideNotice)
        addFilter("CHAT_MSG_SYSTEM", hideNoParty)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_LOGOUT", "CHAT_MSG_ADDON", "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4, a5, _, _, _, a9)
        if e == "CHAT_MSG_CHANNEL_NOTICE_USER" then
            -- arg1 = what, arg2 = the player it names, arg5 = the second one ("x banned y"), arg9 = the channel
            if secret(a1) or secret(a2) or secret(a5) or secret(a9) or type(a1) ~= "string" or not C:Ours(a9) then return end
            -- (not the "invalid name" each knock on a channel that keeps us out leaves behind: 50 lines are kept)
            local knocking = C.bannedFrom and type(a9) == "string" and a9:lower() == C.bannedFrom:lower()
            if not (knocking and a1 == "INVALID_NAME") then
                log(a1, type(a2) == "string" and a2 or nil, type(a5) == "string" and a5 ~= "" and a5 or nil)
            end
            if type(a9) == "string" and a9:lower() == C.channel:lower() then
                if a1 == "OWNER_CHANGED" then
                    local full = Net.Canon(a2)
                    if full then
                        C.ownerAt[full] = time()
                        if full ~= C.me then C.power = { name = full, at = time(), ch = C.channel } end
                    end
                    C:SetOwner(a2, true)
                elseif a1 == "SET_MODERATOR" and type(a2) == "string" then
                    C:ModeratorSet(a2)
                elseif a1 == "CHANNEL_OWNER" then
                    -- "Channel owner is X" names only the FIRST name (live 11-17: "Ana", not "Ana Brightwood"):
                    -- taken only when exactly one member of our list has it, else a /owner typed by anyone could
                    -- make us chase a player who doesn't exist and move to a backup for nothing
                    local full = C:ByFirstName(a2)
                    if full then C:SetOwner(full, true) end
                end
                C:Witness(a1, type(a2) == "string" and a2 or nil, type(a5) == "string" and a5 ~= "" and a5 or nil)
            end
        elseif e == "CHAT_MSG_CHANNEL_NOTICE" then
            -- refused at the door (banned / other password): on to the backup
            if secret(a1) or secret(a9) then return end
            if a1 == "NOT_ALLOWED_IN_CHANNEL" or a1 == "WRONG_PASSWORD" or a1 == "BANNED" then
                -- which refusal it was, in the saved log (2026-12-08: only another addon's log could tell)
                local nm = type(a9) == "string" and a9 ~= "" and a9 or (type(a4) == "string" and not secret(a4) and a4:match("^%d+%.%s*(.+)$"))
                -- (each knock on a channel that keeps us out is refused again: logged once, as KEPT_OUT)
                local knocking = C.bannedFrom and type(nm) == "string" and nm:lower() == C.bannedFrom:lower()
                if C:Ours(nm) and not knocking then
                    -- the channel's last member count we read (a full channel may be why: 12-22, the game never said
                    -- "banned", only "not allowed")
                    local on, off = channelCounts()
                    local members = (type(nm) == "string" and nm:lower() == tostring(C.channel):lower()) and tonumber(C.main.count) or nil
                    log("REFUSED", a1, ("%s in %d off %d members %s"):format(tostring(nm), on, off, members and tostring(members) or "?"))
                end
            end
            if a1 == "NOT_ALLOWED_IN_CHANNEL" then C_Timer.After(2, function() C:Guard() end) return end
            if type(a9) == "string" and a9:lower() == C.channel:lower() and (a1 == "WRONG_PASSWORD" or a1 == "BANNED") then
                C_Timer.After(1, function() C:Guard() end)
            end
        elseif e == "PLAYER_LOGOUT" then
            C:HandOver()
            C:Prune()
            -- the names whispered in the last 30 s, for the next session's bounce filter (see Attach)
            local recent, gt, now = {}, GetTime(), time()
            for n, t in pairs(C.main.whispered or {}) do
                if type(n) == "string" and type(t) == "number" and gt - t <= 30 then recent[n] = now - math.floor(gt - t) end
            end
            C.state.recentWhispers = next(recent) and recent or nil
        elseif e == "CHAT_MSG_ADDON" then
            if a1 ~= VN.PREFIX or a3 ~= "WHISPER" or type(a2) ~= "string" or secret(a2) or #a2 > 255 then return end
            local who = Net.Canon(a4)
            if not validName(who) or who == C.me or C:Hostile(who) then return end
            pcall(C.OnMessage, C, a2, who)
        end
    end)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(VN.PREFIX) end

    function C:RefreshMe()
        local m = Net.Me()
        if not validName(m) or m == self.me then return false end
        log("ME", m, self.me)
        self.me = m
        local k = shardOf(m)
        if k ~= self.shard then
            self.shard = k
            self.secrets, self.secretVotes, self.secretOn, self.trial = {}, {}, nil, nil
            self.state.secret, self.state.slot, self.state.nextSecret = nil, nil, nil
            if self.started then self:SwitchTo(self.hour, 0) else self.channel, self.pw = channelFor(self.hour, 0) end
        end
        return true
    end
    -- start: the hour's saved backup (after a /reload), join a little after login, read members
    function C:Start()
        if self.started then return end
        self.started = true
        -- the lobby list read again soon after a /reload (a leader on a random channel), not at the next minute check
        C_Timer.After(12, function() if self.secretOn and time() - (self.beaconAt or 0) >= 10 then self:Beacon() end end)
        C_Timer.After(9, function()
            self:RefreshMe()   -- (safety net: our name read again)
            if self.main.channel ~= self.channel then self.main:SetChannel(self.channel) end
            -- the hour's saved backup (after a /reload), read now: every Void addon's saved copy has merged by
            -- then (Sol release review: at the first addon's start a newer copy could still be on its way)
            -- only our half's (a save from before the halves is half 0's: a half-1 player updating mid-hour would
            -- otherwise sit alone on half 1's backup: Codex Astra 12-23)
            local k = self.state.slot
            local s0 = type(k) == "table" and tonumber(k.hour) == self.hour and (tonumber(k.k) or 0) == self.shard and tonumber(k.slot) or 0
            if s0 ~= math.floor(s0) or s0 < 0 or s0 > VN.MAX_SLOT then s0 = 0 end
            -- fell back this hour (FALLBACK): stay on the channel we fell back to (its slot is the saved one)
            if tonumber(self.state.lastResort) == self.hour and (tonumber(self.state.lastResortK) or 0) == self.shard then self.lastResort = self.hour end
            -- (v9 saved "kept out" for a /reload and the reload never tried; a reload is a fresh try now: 12-23)
            self.state.banned = nil
            -- this hour's random channel (a /reload): straight back to it
            local sec = self.state.secret
            -- (a /reload across the hour: the channel picked at :55 is this hour's now, saved as the next one: Codex Sol 12-24)
            local nx0 = self.state.nextSecret
            if not (type(sec) == "table" and tonumber(sec.hour) == self.hour) and type(nx0) == "table" and tonumber(nx0.hour) == self.hour then
                sec = nx0
            end
            -- (the next-hour save has done its job once the hour is here: an abandoned channel never comes back: Codex Sol)
            if type(nx0) == "table" and (tonumber(nx0.hour) or 0) <= self.hour then self.state.nextSecret = nil end
            if self:SecretLive() and type(sec) == "table" and tonumber(sec.hour) == self.hour and (tonumber(sec.k) or 0) == self.shard
                and type(sec.name) == "string" and sec.name:match(SECRET_NAME) and type(sec.pw) == "string" and hourNow() == self.hour then
                local rec = { hour = self.hour, gen = tonumber(sec.gen) or 0, name = sec.name, pw = sec.pw, by = sec.by, told = {}, strong = true }
                self.secrets[self.hour] = rec
                self.secretOn = rec
                self.state.secret = sec   -- (kept as this hour's, also when it came from the next-hour save)
                self.channel, self.pw, self.slot = rec.name, rec.pw, 0
                self.main:SetChannel(rec.name)
                s0 = 0
            end
            self:RestoreNext()
            if s0 > 0 and self.slot == 0 and hourNow() == self.hour then
                self.slot = s0
                self.channel, self.pw = channelFor(self.hour, s0)
                self.main:SetChannel(self.channel)
            end
            self:Join()
            C_Timer.After(3, function() self.main:RequestRoster(true) end)
            -- not on a random channel: ask the players we know which one this hour is
            if not self.secretOn then C_Timer.After(20, function() self:AskSecret() end) end
            -- the other half: its count and some names, once we've heard from a few Void players
            C_Timer.After(60, function() self:AskNames() end)
        end)
        -- on the hour (server time) everyone moves to the new hour's main channel together; every 15 s
        C_Timer.NewTicker(15, function()
            self:RefreshMe()
            local h = hourNow()
            if h ~= self.hour then
                self.G.stuck, self.G.stuckAt = nil, nil
                self.bannedFrom, self.G.bannedMe = nil, nil   -- (a new channel: a new try)
                self.G.secretWait, self.G.secretWaitAt = nil, nil
                for hh in pairs(self.secrets) do if hh < h then self.secrets[hh] = nil end end
                local nx = self.state.nextSecret   -- (the hour is here: the next-hour save is done; Codex Sol 12-24)
                if type(nx) == "table" and (tonumber(nx.hour) or 0) <= h then self.state.nextSecret = nil end
                self.trialUntil = nil   -- (a new hour: the trial pause starts over; liars are per hour already: Codex Sol 12-24)
                for hh in pairs(self.secretVotes) do if hh < h then self.secretVotes[hh] = nil end end
                -- the hour's random channel if we were told it; else the formula channel (the lobby), and ask
                local rec = self.secrets[h]
                if rec then
                    self.hour = h
                    self:SwitchToSecret(rec)
                else
                    self:SwitchTo(h, 0)
                    C_Timer.After(20 + math.random() * 20, function() self:AskSecret() end)
                end
                C_Timer.After(90 + math.random() * 60, function() self:AskNames() end)
                return
            end
            -- RANDOM CHANNELS: a leader picks the next hour's at :55, and this hour's when there is none yet (a minute
            -- after the hour, so one picked before the hour has had time to reach us)
            local into = ((GetServerTime and GetServerTime()) or time()) % 3600
            -- (each leader waits its own 0-90 s more: a second founder online then mostly hears the first's pick and keeps quiet)
            self.pickDelay = self.pickDelay or math.random(0, 90)
            if self:LeaderNow() and not chatLocked() then
                if into >= VN.ANNOUNCE_AT + self.pickDelay and not self.secrets[self.hour + 1] then
                    self:Announce(self.hour + 1, 0)
                elseif not self.secrets[self.hour] and into >= 60 + self.pickDelay and into < VN.ANNOUNCE_AT - 60 then
                    self:Announce(self.hour, 0)
                end
            end
            -- a follower whose random channel went wrong and no leader replaced it: the lobby after VN.SECRET_WAIT
            if self.G.secretWait and time() - (self.G.secretWaitAt or 0) >= VN.SECRET_WAIT then
                self.G.secretWait, self.G.secretWaitAt = nil, nil
                log("SECRET_LOBBY", "no new channel came")
                self.secrets[self.hour] = nil
                self:SwitchTo(self.hour, 0)
            end
            -- in the lobby: ask now and then which channel this hour is
            if not self.secretOn and time() - (self.askedSecretAt or 0) >= VN.ASK_SECRET then self:AskSecret() end
            -- a leader on a random channel: the lobby beacon, once a minute
            if self.secretOn and time() - (self.beaconAt or 0) >= 60 then self:Beacon() end
            -- kept out of our channel (full, most likely): knock again every 5 minutes
            if self.bannedFrom == self.channel and time() - (self.bannedAt or 0) >= VN.KNOCK_EVERY and not chatLocked() then
                self:Knock()
            end
            if self.peekLeave and not chatLocked() then self:LeavePeek(self.peekLeave) end   -- (a peek a fight held)
            -- nothing known of the other half yet: ask our half for names every minute (not every 5), so what one
            -- client learns spreads quickly
            if VN.SHARDS > 1 and self.askedNamesAt and time() - self.askedNamesAt >= VN.ASK_COLD
                and self:OtherCount() == 0 and #self:OtherContacts() == 0 then
                self:AskNames()
            end
            -- every backup refused: try the last one again every 5 minutes instead of waiting for the hour (or a
            -- /reload: 2026-12-07); a real ban just refuses again
            -- (only while the channel really refuses us: a hostile or quiet owner is no reason to leave and rejoin, Sol)
            if self.G.stuck and time() - (self.G.stuckAt or 0) >= 300 and not chatLocked()
                and (Net.Blocked(self.channel) or Net.Refused(self.channel)) then
                self.G.stuckAt = time()
                self.retried = {}
                self.joinedAt = time()
                self.recovering = true
                self:RetryJoin()
            end
        end)
        C_Timer.NewTicker(300, function() self.main:RequestRoster(false); self:Prune(); self:CheckOtherHalf() end)
        -- the owner re-reads members every minute: it must know who can take the channel when it logs out
        C_Timer.NewTicker(60, function()
            if self.owner ~= self.me then return end
            self.main:RequestRoster(true)
            C_Timer.After(3, function() self:BanHostiles() end)   -- marked hijackers who joined meanwhile
        end)
    end
    return C
end

----------------------------------------------------------------------
-- The per-addon side: its prefix, its old channel, who runs it
----------------------------------------------------------------------
local Obj = {}
-- vn.roster is worked out each time it's read (both lists merged), so it's never stale between reads
Obj.__index = function(t, k)
    if k == "roster" then return t:Merge() end
    if k == "bounces" then return t.bounceCount or 0 end   -- this addon's own (see C.main.onBounce)
    return Obj[k]
end

local function legacyName(spec)
    local Net = ns.WhisperNet
    local l = spec.legacy
    if l.hourly then return Net.DailyChannel(l.tag, l.salt, hourNow()) end
    return Net.DailyChannel(l.tag, l.salt)
end

function VN.New(spec)
    local Net = ns.WhisperNet
    local core = VN.Core()
    local o = setmetatable({ prefix = spec.prefix, spec = spec, heard = {}, sharedSeen = {}, sharedReads = {},
                             core = core, halves = true }, Obj)   -- (halves: this copy counts and picks both halves itself)
    o.db = type(spec.db) == "table" and spec.db or {}
    o.db.vnet = type(o.db.vnet) == "table" and o.db.vnet or {}
    local today = Net.Day()
    local lt = spec.legacy and spec.legacy.tag
    if lt then
        local rec = type(o.db.vnet[lt]) == "table" and o.db.vnet[lt] or {}
        rec.since = tonumber(rec.since) or today
        o.db.vnet[lt] = rec
        o.leg = rec
        o.lname, o.lpw = legacyName(spec)
        o.legacy = Net.New(o.lname, function()
            o:CheckLegacy()
            if spec.onRoster then pcall(spec.onRoster) end
        end, {})
        -- (no onBounce here: every whisper is noted on the shared list too, which counts it once)
    end
    core:Attach(o, o.db)
    o.lastChannel = core.channel
    core:Start()
    return o
end

-- the one channel's members, read by the core: remembered here to tell old versions from new
function Obj:NoteShared()
    local now = GetTime()
    for _, n in ipairs(self.core.main.roster or {}) do self.sharedSeen[n] = now end
    self.sharedReads[#self.sharedReads + 1] = now
    while #self.sharedReads > 20 do table.remove(self.sharedReads, 1) end
end

function Obj:LegacyKept()
    if not self.legacy then return false end
    local Net = ns.WhisperNet
    if Net.Day() >= VN.LEGACY_END then return false end   -- (cut-over day: every old channel goes)
    local from = math.max(tonumber(self.leg.lastOld) or 0, tonumber(self.leg.since) or Net.Day())
    return Net.Day() - from < VN.OLD_DAYS
end

function Obj:LegacyInfo()
    if not self.legacy then return nil end
    local Net = ns.WhisperNet
    local from = math.max(tonumber(self.leg.lastOld) or 0, tonumber(self.leg.since) or Net.Day())
    return { channel = self.lname, kept = self:LegacyKept(), lastOld = self.leg.lastOld,
             daysLeft = math.max(0, math.min(VN.OLD_DAYS - (Net.Day() - from), VN.LEGACY_END - Net.Day())), old = self.oldNow }
end

-- An old-version player = on the old channel, never on the one channel. Only decided when the one
-- channel's list is known well enough: read whole (up to 300), or in windows 3+ times in the last hour.
function Obj:CheckLegacy()
    if not (self.legacy and self:LegacyKept()) then return end
    local sh = self.core.main
    if not sh.count or not self.legacy.count then return end
    local now = GetTime()
    local whole = sh.count <= 300 and #(sh.roster or {}) >= sh.count - 1
    local recent = 0
    for _, t in ipairs(self.sharedReads) do if now - t <= 3600 then recent = recent + 1 end end
    if not whole and recent < 3 then return end
    local old = 0
    for _, n in ipairs(self.legacy.roster or {}) do
        local seen = self.sharedSeen[n]
        if not (seen and now - seen <= VN.SEEN_LIVE) and self:Reachable(n) then old = old + 1 end
    end
    self.oldNow = old
    if old > 0 then self.leg.lastOld = ns.WhisperNet.Day() end
end

function Obj:Hostile(name) return self.core:Hostile(name) end

-- The trust record (VERSION 11). Call Confirmed(name) when a value this player sent you was CONFIRMED (another player
-- sent the same, or you saw it yourself): only confirmed data counts toward trust. Call SharedData() when you send
-- your own data to others (your own record: whether you may pick the hour's channel). Older cores lack them: no-op.
function Obj:Confirmed(name)
    if type(name) == "table" then for _, n in ipairs(name) do self:Confirmed(n) end return end
    if self.core.Contributed then self.core:Contributed(name) end
end
function Obj:SharedData() if self.core.SharedData then self.core:SharedData() end end

-- runs this addon: on the old channel (everyone there does), or heard from lately
function Obj:Runs(name)
    local t = self.heard[name]
    if t and GetTime() - t <= VN.HEARD_LIVE then return true end
    if self.legacy and self:LegacyKept() then
        for _, n in ipairs(self.legacy.roster or {}) do if n == name then return true end end
    end
    return false
end

-- false = a hostile sender: drop its message
function Obj:Heard(name)
    if not validName(name) then return nil end
    if self.core:Hostile(name) then return false end
    local member = self.core:IsMember(name)
    if not member and self.legacy and self:LegacyKept() then
        for _, n in ipairs(self.legacy.roster or {}) do if n == name then member = true break end end
    end
    if not member then
        -- a Void player the swarm heard from first hand: their DATA counts like a member's (it runs this addon, true =
        -- the addon takes the message), but they never become a trusted peer: hostile reports, owner checks and the
        -- channel guard stay with channel members (Codex Astra 12-26: three swarm-only names could mark a victim)
        if swarmSpoke(name) then self.heard[name] = GetTime(); return true end
        return nil   -- not on our lists: the addon's own sender check decides
    end
    self.heard[name] = GetTime()
    self.core:Peer(name, true)
    return true
end

-- everyone on either list (the addons check senders against this), less hostile ones
function Obj:Merge()
    local out, used = {}, {}
    local core = self.core
    local function add(list)
        for _, n in ipairs(list or {}) do
            if not used[n] and not core:Hostile(n) then used[n] = true; out[#out + 1] = n end
        end
    end
    if self.legacy and self:LegacyKept() then add(self.legacy.roster) end
    add(core.main.roster)
    add(swarmNames(KIND_OF[self.prefix] or "?"))   -- (the swarm's contacts that share THIS addon's data, 12-26)
    return out
end

function Obj:Reachable(name)
    if self.core:Hostile(name) or not self.core.main:Reachable(name) then return false end
    return not self.legacy or self.legacy:Reachable(name)
end

-- k recipients: players known to run this addon, filled up (or, now and then, mixed) with other members
function Obj:Pick(k)
    local known, other, used = {}, {}, {}
    local now = GetTime()
    local function consider(n)
        if used[n] or not self:Reachable(n) then return end
        used[n] = true
        if self:Runs(n) then known[#known + 1] = n else other[#other + 1] = n end
    end
    for _, n in ipairs(self:Merge()) do consider(n) end
    -- sharing without the channel: Void players heard in the last hour can still be sent to
    for _, n in ipairs(self.core:FreshList()) do consider(n) end
    -- the swarm's live contacts: data reaches them with no channel at all (12-26)
    -- the other half's players we were told of (we can't read that list): sharing crosses over
    for _, n in ipairs(self.core:VouchedList()) do consider(n) end
    -- heard lately but outside the window read this time: still online, still a user
    for n, t in pairs(self.heard) do
        if now - t <= VN.HEARD_LIVE then consider(n) else self.heard[n] = nil end
    end
    local function take(list, m, out)
        for _ = 1, m do
            if #list == 0 then return end
            out[#out + 1] = table.remove(list, math.random(#list))
        end
    end
    -- players heard in the last few minutes first: one heard 2 hours ago has often logged off, and every whisper to them
    -- comes back "No player named ... is currently playing" (12-22 chat log: 25 of those in 9 minutes; the server counts them)
    local function age(n)
        local t, p = self.heard[n], self.core.state.peers[n]
        local a = t and (now - t) or math.huge
        if p then a = math.min(a, time() - p) end
        return a
    end
    local recent, older = {}, {}
    for _, n in ipairs(known) do if age(n) <= VN.RECENT_HEARD then recent[#recent + 1] = n else older[#older + 1] = n end end
    local out = {}
    take(recent, k, out)
    if #out < k then take(older, k - #out, out) end
    if #out < k then
        take(other, k - #out, out)
    elseif #other > 0 and k > 1 and math.random() < VN.EXPLORE then
        out[#out] = table.remove(other, math.random(#other))
    end
    return out
end

-- players running this addon online: the old channel's count while it's kept, or the users heard lately
function Obj:Others()
    local n = 0
    local now = GetTime()
    for name, t in pairs(self.heard) do if now - t <= VN.HEARD_LIVE and self:Reachable(name) then n = n + 1 end end
    if self.legacy and self:LegacyKept() then
        local lo = self.legacy:Others()
        if lo then return math.max(lo, n) end
    end
    if self.core.main.count == nil and n == 0 then return nil end
    return n
end

-- other Void players online, each ONCE: the one channel's members, every Void addon's old channel while it's kept
-- (players on older versions), and the Void players heard this hour (the user, 11-17: "it is suppose to be all 5
-- addons merged into 1"; it showed 7 = only the new channel + players heard). Offline-marked and hostile players
-- don't count. A list read only in part (a big channel) never counts below that channel's own number.
function Obj:Void()
    local core = self.core
    local seen, n, floor, known = {}, 0, 0, false
    local function add(list, net)
        for _, name in ipairs(list or {}) do
            if not seen[name] and name ~= core.me and not core:Hostile(name) and core.main:Reachable(name)
                and (not net or net:Reachable(name)) then
                seen[name] = true
                n = n + 1
            end
        end
    end
    local mine = core.main:Others() or 0
    if core.main.count then
        known = true
        add(core.main.roster)
    end
    -- a leader on a random channel also sits in the lobby (our half's usual channel): its members count too. Our half =
    -- the distinct names of both lists (n so far), never less than either channel's own number (a big list is read only
    -- in part); the two numbers aren't added (a leader and the players already moved can be in both)
    local lb = core:LiveLobby()
    if lb then
        known = true
        add(lb.roster)
        mine = math.max(mine, lb:Others() or 0, n)
    end
    -- (+ the other half's channel, as one of its members told us: a list we can't read)
    if core.main.count or lb then floor = math.max(floor, mine + core:OtherCount()) end
    for _, f in ipairs(core.facades) do
        local l = f.legacy
        if l and l.count and f:LegacyKept() then
            known = true
            add(l.roster, l)
            floor = math.max(floor, l:Others() or 0)
        end
    end
    -- right after a /reload, before the lobby list is read again: the lobby count from before it (same hour, under 10 min)
    local ls = core.state and core.state.lobbySeen
    -- (only until this session reads the lobby itself: a stale or left lobby must stop counting, vnet-test 12-24)
    if type(ls) == "table" and not lb and not core.lobbyAt and tonumber(ls.hour) == core.hour and time() - (tonumber(ls.at) or 0) < 600 then
        known = true
        floor = math.max(floor, (tonumber(ls.n) or 0) + core:OtherCount())
    end
    add(core:FreshList())
    -- the swarm: its live contacts, and its own count of the Void players out in the world (12-26), when higher
    local sw = swarm()
    if sw then
        add(swarmNames())
        local okC, c = pcall(function() return sw.Count and sw:Count() end)
        if okC and type(c) == "table" and tonumber(c.n) then floor = math.max(floor, tonumber(c.n)); known = true end
    end
    if not known and n == 0 then return nil end
    return math.max(n, floor)
end
function Obj:Channel() return self.core.channel end

function Obj:RequestRoster(force)
    self.core.main:RequestRoster(force)
    if self.legacy and self:LegacyKept() then self.legacy:RequestRoster(force) end
end

function Obj:Noted(name)
    if type(name) == "string" then
        local now = GetTime()
        self.noted = self.noted or {}
        self.noted[name:lower()] = now
        self.notedN = (self.notedN or 0) + 1
        if self.notedN % 200 == 0 then for k, t in pairs(self.noted) do if now - t > 60 then self.noted[k] = nil end end end
    end
    self.core.main:Noted(name)
    if self.legacy then self.legacy:Noted(name) end
end

function Obj:Sent(name, result)
    self.core.main:Sent(name, result)
    if self.legacy then self.legacy:Sent(name, result) end
end

function Obj:Join()
    self.core:Join()
    self:JoinLegacy()
end

-- this addon's old channel: joined while it's kept, left after 30 days with nobody old on it
function Obj:JoinLegacy()
    if not self.legacy then return end
    if chatLocked() then return end   -- the core's retry (after the lockdown) calls this again
    local Net = ns.WhisperNet
    local l = self.spec.legacy
    for _, old in ipairs(l.hourly and Net.OldDailyChannels(l.tag, l.salt, hourNow()) or Net.OldDailyChannels(l.tag, l.salt)) do
        if joinedTo(old) then LeaveChannelByName(old) end
    end
    if self:LegacyKept() then
        if not joinedTo(self.lname) then JoinTemporaryChannel(self.lname, self.lpw) end
        hideFromChat(self.lname)
    elseif joinedTo(self.lname) then
        LeaveChannelByName(self.lname)   -- 30 days with nobody old: the old channel goes
    end
end

-- the 60 s check: true when this addon's channels changed (the one channel's hour / backup, the old
-- channel's day or hour); the old channel is left once it's no longer needed
function Obj:Day()
    local changedNow = false
    if self.core.channel ~= self.lastChannel then
        -- (not wiping sharedSeen / sharedReads: the new channel's list may already be read into them, and a
        -- player seen on the one channel within 2 h is a new version either way; Sol release review)
        self.lastChannel = self.core.channel
        changedNow = true
    end
    if self.legacy then
        local l2, lp2 = legacyName(self.spec)
        if l2 ~= self.lname then
            if not chatLocked() and joinedTo(self.lname) then LeaveChannelByName(self.lname) end
            self.lname, self.lpw = l2, lp2
            self.legacy:SetChannel(l2)
            changedNow = true
            C_Timer.After(5 + math.random() * 5, function()
                self:Join()
                C_Timer.After(4, function() self:RequestRoster(true) end)
            end)
        elseif not self:LegacyKept() and joinedTo(self.lname) and not chatLocked() then
            LeaveChannelByName(self.lname)
        end
    end
    return changedNow
end

----------------------------------------------------------------------
-- Channel numbers (the user, 2026-12-09: "they overwrite the default channel numbers, i have asked guildies what
-- chanel is general and they tell em and mines not the same cause our addons tool the lower numbers"). Every Void
-- channel is a tag + 6 code letters (Net.DailyChannel: Vn VoidNet, Vl VoidLayer, Vg VoidGather, Vb Bounty, Vq
-- VoidQuest/swarm, Vs VoidSweep; Vdx = VoidDev's test channel). Joined at login before the game's own channels, they
-- took /1, /2... So: out of combat and outside the chat lock, each Void channel is moved one place down past the next
-- channel that isn't ours (C_ChatInfo.SwapChatChannelsByChannelIndex, Forever docs 71346, no restriction), one swap
-- per half second, until every other channel comes first in its own order. General / Trade then get the numbers
-- everyone else has. Only the first copy loaded runs it (each addon carries this file).
----------------------------------------------------------------------
if not rawget(_G, "VoidChannelTidy") then
    local CODE_SET = "[bcdfghjkmnpqrstvwxz2-9]"
    local function ours(name)
        if type(name) ~= "string" or secret(name) then return false end
        if name:match("^V[nlgbqs]" .. CODE_SET:rep(6) .. "$") then return true end
        return name:match("^Vdx%w+$") ~= nil
    end
    local T = { swaps = 0 }
    rawset(_G, "VoidChannelTidy", T)
    local busy
    -- occupied channel slots in order: { {i, ours}, ... }
    local function slots()
        local out = {}
        for i = 1, 20 do
            local id, name = GetChannelName(i)
            if type(id) == "number" and id > 0 and type(name) == "string" then out[#out + 1] = { i = id, ours = ours(name), name = name } end
        end
        return out
    end
    local function step()
        busy = nil
        local swap = C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex
        if not swap or InCombatLockdown() or chatLocked() then return end
        if T.stopped or T.swaps >= 200 then return end   -- a session's cap (20 slots need at most 100: Codex)
        local s = slots()
        for k = 1, #s - 1 do
            if s[k].ours and not s[k + 1].ours then
                -- the same pair still unswapped = the game didn't take the last swap (refused, maybe with its
                -- "blocked" warning): stop for this session, never try again and again
                if T.last == s[k].name .. "\n" .. s[k + 1].name then
                    T.stopped = true
                    local core = rawget(_G, "VoidNetCore")
                    if core and core.Log then core.Log("TIDY", "swap didn't stick, stopped") end
                    return
                end
                T.last = s[k].name .. "\n" .. s[k + 1].name
                local ok = pcall(swap, s[k].i, s[k + 1].i)
                T.swaps = T.swaps + 1
                local core = rawget(_G, "VoidNetCore")
                if core and core.Log then core.Log("TIDY", s[k + 1].name .. " -> /" .. s[k].i, (not ok) and "failed" or nil) end
                if ok then busy = true; C_Timer.After(0.5, step) end
                return
            end
        end
    end
    local function soon()
        if busy then return end
        busy = true
        C_Timer.After(2, step)
    end
    T.Run = soon
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "CHANNEL_UI_UPDATE", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(e) end
    f:SetScript("OnEvent", soon)
end
