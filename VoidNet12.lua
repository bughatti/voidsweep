----------------------------------------------------------------------
-- VoidNet12: VoidNet version 12, STAGE 1 (2026-12-25). The "phone book by whisper" design measured in
-- tools/cmd/vnet-gossip-sim and research_notes/voidnet-gossip-design.md, running BESIDE today's VoidNet (v11, the
-- channel network), never touching it.
--
-- STAGE 2 (12-26): on for EVERY player on WoW Forever (zone keepers, the user: "Swarm on for everyone: OK"). Stage 1 was:
-- The user, 12-25: "Whatever you need to do, let's start building it." Stage 1 = on for the founders' characters (and
-- friends added to VS.FRIENDS) only; everyone else loads this file and does nothing. Stage 2 (everyone, certified
-- notaries, the ledger, signed counts) comes after stage 1 holds up live.
--
-- PART A (this file so far): the phone book.
--   * one paced sender for every VoidNet12 message: at most 2 at once and ~1.5 a second (measured 12-25: the game takes
--     ~3 at once then ~2/s per prefix and refuses the rest with code 3, never losing them silently), and a hard cap
--     a minute. A refused send waits and goes again; nothing ever bursts.
--   * the book: players heard from first hand (and names they passed on, second hand), kept 15 min (second hand 5).
--   * saved contacts: up to 20 first-hand names kept 1 hour over a reload / relog (the user 12-25: "ok so we just save
--     names"); never sent anywhere, never shown.
--   * bootstrap: saved contacts first, then one guild addon broadcast (free, a few guildmates answer), then founders.
--   * gossip: every ~60 s one note to one contact: up to 8 fresh first-hand names + up to 3 "gone" names (players a
--     whisper bounced off: the bounce is news, passed on free inside the note; 12-25 sim).
--   * "No player named X" from OUR whisper to X in the last 30 s is hidden from chat (only that exact name).
--   * silent in dungeons, raids, battlegrounds and arenas (the user 12-25: "raids and dungeons should not be
--     involved") and in combat: nothing sent, nothing answered.
-- PART B: counting (tokens, notaries, slices, tables). PART C: the players box line. PART D (stage 2 layer 2, 12-26): the
-- ledger: root-granted masters check in once a day and certify the notaries (see PART D).
--
-- Diagnostics: VoidNet12DB.log (last 200 events), VoidNet12DB.minutes (per-minute counts, last 120), read from disk.
-- Copied as-is into each addon that carries it (source: wow-addons/_shared/VoidNet12.lua). The newest copy builds
-- the one core (_G.VoidNet12Core) for every addon on this PC.
----------------------------------------------------------------------
if (select(4, GetBuildInfo()) or 0) >= 100000 then return end   -- WoW Forever only
if (select(2, ...) or {}).netOff then return end   -- the addon carrying it says nothing here uses the network (VoidMap Dungeon/Gate.lua; VoidBags Parts.lua: VoidCraft off)
local ADDON, ns = ...
local VERSION = 3   -- (3 = PART E, zone keepers for layer finding; 2 = PART D, the ledger; both 2026-12-26)

local VS = {}
ns.VoidNet12 = VS
VS.PREFIX = "VNET12"
-- the founders: the user's characters (the same list as VoidNet's VN.FOUNDERS); friends join stage 1 here
VS.FOUNDERS = {
    ["Vede Tinkerline"] = true, ["Amorae Tinkerline"] = true, ["Mirathel Tinkerline"] = true, ["Murrath Tinkerline"] = true, ["Murrathe Tinkerline"] = true,   -- (Murrathe: the Alliance collector on the laptop, 12-26)
    ["Vedi Tinkerline"] = true, ["Vediathon Tinkerline"] = true, ["Twelve Seventeight"] = true, ["Tinkerline Bankalt"] = true,
    ["Vede Datasets"] = true, ["Death Bobb"] = true, ["Felecia Tinkerline"] = true, ["Shammy Tinkerline"] = true,
    ["Stratosphere Tinkerline"] = true, ["Warden Chai"] = true,
}
VS.FRIENDS = {}
VS.Sig = ns.VoidSig   -- (_shared/VoidSig.lua, loaded before this file by the TOC; without it the ledger stays off)

-- LEDGER BEGIN (written by tools/cmd/vledger: the root's PUBLIC key + what it signed; every client checks them)
VS.ROOT = "By7qSMBMi6DDCONAGUCUv3v8.8"
VS.GRANTS = {
    { msg = "VG1|m1|D7njq8CFG7CyCAbkXRCn7sqm.8|20813|21067", sig = "AAACo7KQjCy5owPDJBYS9BAmMsVAdvqKwC1PcQqCXbCjcAwPvCDDgUkfmDcZlYbAoOeGqCO7voYAvYR5pCttDaIBFlMVjD4IZtzCHyb6cDBVfhDB3xI2CBvfIb3CCdd/YDQ5KPYBwd7eRCGEfZGCCjbiUD57fzmBocyXPD28SaACx/Gm5BipVKlAROEbNC7RVVkAZXQy+AeITtxAH4rr7D2lF3w" },
    { msg = "VG1|m2|D486urAI/J9vCi5lLwCYtnMC.8|20813|21067", sig = "AABDZsKR9AzmnjqBKNlF5CDPDkzAcm284CRPv1QAjxhb8A/C2+/BdSO1nBaLxtzAk0d/2CcO31OBttbZADm8h3HCkmgeGCHqc8gCGlzmfAxS2vSDFDQPcD3z3OlBjbEEnCiMB1EBwd7eRCGEfZGCCjbiUD57fzmBocyXPD28SaACx/Gm5BipVKlAROEbNC7RVVkAZXQy+AeITtxAH4rr7D2lF3w" },
}
-- LEDGER END

VS.BOOK_MAX      = 40      -- names in the book
VS.EXPIRE        = 900     -- a first-hand name unheard this long leaves the book (s)
VS.EXPIRE2       = 300     -- a second-hand name (never heard from that player) leaves sooner (s)
VS.LIST_N        = 8       -- names in one note
VS.GONE_N        = 3       -- "gone" names in one note
VS.GONE_KEEP     = 600     -- a gone name is passed on / second-hand mentions of it ignored this long (s)
VS.GONE_SHARE    = 300     -- our own bounces are passed on this long (s)
VS.GOSSIP_EVERY  = 60      -- one note to one contact this often (s, +-25%)
VS.SAVE_N        = 20      -- saved contacts
VS.SAVE_KEEP     = 3600    -- saved contacts are used this long after the save (s)
VS.RATE          = 1.5     -- messages a second (sustained)
VS.BURST         = 2       -- messages at once
VS.MINUTE_CAP    = 40      -- hard cap a minute, whatever is queued
VS.QUEUE_MAX     = 60      -- queued messages beyond this are dropped (oldest low-priority first)
VS.HIDE_FOR      = 30      -- "No player named X" hidden this long after our whisper to X (s)
VS.LIVE          = 3       -- connected = this many fresh first-hand names
VS.SETTLE        = 10      -- quiet seconds after a loading screen, a fight or a dungeon before anything is sent
VS.WINDOW        = 300     -- counting window (s): one token per player per window
VS.SLOTS         = 4096    -- fingerprint slots (HyperLogLog registers)
VS.TOKEN_SPREAD  = 30      -- a token goes out at a random moment this many seconds either side of the window start
VS.SYNC_EVERY    = 30      -- a notary hands one other notary what it hasn't had from it this often (s)
VS.SYNC_MAX      = 80      -- fingerprint entries in one whisper (3 characters each)
VS.TOLD_KEEP     = 900     -- safety net: what a notary has had from us is forgotten after this long (s); the main way back is "B|"
-- the ledger (PART D)
VS.LEDGER_VALID  = 14      -- a master's check-in counts this many days
VS.WIRE_MAX_H    = 8       -- a master key taller than this can't send its signature in one whisper (241 bytes at 8): refused
VS.MASTER_H      = 8       -- a master key = 2^8 one-time keys = one check-in a day for 256 days (then the root grants a new one)
VS.MASTER_KEYGEN = true    -- a founder's account makes its master key by itself (a little each frame, out of fights / dungeons)
VS.HASH_BUDGET   = 60      -- signature hashes a frame (measured 12-25: ~25 us each = ~1.5 ms)
VS.CHECKIN_AFTER = 120     -- a master checks in this long after login (s), once a day
VS.HEADS_EVERY   = 300     -- "which check-ins I hold" goes with a gossip note this often (s)
VS.PART_MAX      = 40      -- whispers in one check-in at most
VS.NOTARY_MAX    = 150     -- notaries one check-in names at most (and its body fits PART_MAX whispers: see S:CertList)
VS.TRUST_DAYS    = 30      -- = VoidNet 11's VN.TRUST_DAYS / TRUST_MIN: a month of confirmed contributions
VS.TRUST_MIN     = 8

local function secret(v) return issecretvalue and issecretvalue(v) or false end
local function now() return GetTime() end

-- registry: every carrier's copy adds itself; the newest builds the one core at login
local REG = rawget(_G, "VoidNet12Reg")
if type(REG) ~= "table" then REG = { list = {} }; rawset(_G, "VoidNet12Reg", REG) end
table.insert(REG.list, { v = VERSION, VS = VS })
-- the master key record each carrier's OWN saved file held (2026-12-26): VoidNet12DB is saved by every carrier, and the
-- game keeps whichever file loads last. A carrier that was off when the master checked in loads a stale record; if it
-- loaded last, the master would sign today again. Each copy notes what its file held (at load, and at its
-- ADDON_LOADED); the core keeps the newest per key (VS.Build).
REG.seenMasters = type(REG.seenMasters) == "table" and REG.seenMasters or {}
local function noteMaster()
    local db = rawget(_G, "VoidNet12DB")
    local m = type(db) == "table" and db.master
    if type(m) ~= "table" then return end
    for _, x in ipairs(REG.seenMasters) do if x == m then return end end
    table.insert(REG.seenMasters, m)
end
noteMaster()   -- (LoadSavedVariablesFirst: the file is loaded already)
if CreateFrame then
    local lf = CreateFrame("Frame")
    lf:RegisterEvent("ADDON_LOADED")
    lf:SetScript("OnEvent", function(_, _, name)
        if name == ADDON then noteMaster(); lf:UnregisterEvent("ADDON_LOADED") end
    end)
end

function VS.Me()
    if not UnitName then return nil end
    local n, s = UnitName("player")   -- (Forever names are "First Surname": both returns; never "UnitName and UnitName()")
    if type(n) ~= "string" or secret(n) then return nil end
    if type(s) == "string" and not secret(s) and s ~= "" then return n .. " " .. s end
    return n
end
local function short(name)
    if type(name) ~= "string" or secret(name) then return nil end
    return Ambiguate and Ambiguate(name, "none") or name
end
-- dungeons, raids, battlegrounds, arenas, scenarios: the swarm stays out; combat too
function VS.Quiet()
    if InCombatLockdown and InCombatLockdown() then return "combat" end
    local inside = IsInInstance and IsInInstance()
    if inside then return "instance" end
    return nil
end

function VS.Build()
    -- tomb[name] = when we learned they left (our bounce or someone's note); mine[name] = our own bounce (passed on)
    local S = { version = VERSION, book = {}, tomb = {}, mine = {}, whispered = {}, queue = {}, budget = VS.BURST, minute = 0, minuteN = 0 }
    S.me = VS.Me()
    -- STAGE 2 (the user 12-26: "Swarm on for everyone: OK", with the zone keepers): every player on WoW Forever, not just
    -- the founders. S.founder keeps the founders' own parts (the master key, the test count line, hello every founder).
    S.founder = (S.me and (VS.FOUNDERS[S.me] or VS.FRIENDS[S.me])) and true or false
    S.on = (S.me and rawget(_G, "VoidNet12Off") ~= true) and true or false
    VoidNet12DB = type(VoidNet12DB) == "table" and VoidNet12DB or {}
    local db = VoidNet12DB
    db.log = type(db.log) == "table" and db.log or {}
    db.minutes = type(db.minutes) == "table" and db.minutes or {}
    -- whispers from just before a /reload (S:Save): still hide their "No player named" answers
    if type(db.recentWhispers) == "table" then
        for n, t in pairs(db.recentWhispers) do
            local ago = type(n) == "string" and type(t) == "number" and time() - t
            if ago and ago >= 0 and ago <= VS.HIDE_FOR then S.whispered[n] = now() - ago end
        end
        db.recentWhispers = nil
    end

    -- ---------------- diagnostics ----------------
    function S:Log(e, a, b)
        local l = db.log
        l[#l + 1] = { t = time(), e = e, a = a, b = b }
        while #l > 200 do table.remove(l, 1) end
    end
    local stat = { sent = 0, throttled = 0, bounces = 0, got = 0, dropped = 0 }
    local function flushMinute()
        local m = math.floor(time() / 60)
        if S.statMin and S.statMin ~= m then
            local c = S.Count and S:Count()
            local r = { m = S.statMin, live = S:Live(), book = S:BookSize(), cnt = c and c.n or nil }
            for k, v in pairs(stat) do r[k] = v; stat[k] = 0 end
            db.minutes[#db.minutes + 1] = r
            while #db.minutes > 120 do table.remove(db.minutes, 1) end
        end
        S.statMin = m
    end

    -- ---------------- the paced sender ----------------
    -- prio 1 = answers (a list to someone who asked), 2 = gossip / pings; never more than VS.BURST at once, ~VS.RATE a
    -- second, VS.MINUTE_CAP a minute; a refused send (code 3) goes back to the front and waits a second
    function S:Send(to, msg, prio)
        if not S.on or VS.Quiet() or type(to) ~= "string" or to == S.me or #msg > 255 then return false end
        if S.tomb[to] and now() - S.tomb[to] < VS.GONE_KEEP then return false end   -- (known gone: don't bounce again)
        local q = S.queue
        if #q >= VS.QUEUE_MAX then
            -- full: drop the oldest low-priority message (never an answer for a low one)
            local drop
            for i, j in ipairs(q) do if j.prio >= 2 then drop = i; break end end
            if not drop then stat.dropped = stat.dropped + 1; return false end
            table.remove(q, drop); stat.dropped = stat.dropped + 1
        end
        local j = { to = to, msg = msg, prio = prio or 2 }
        local at = #q + 1
        for i, x in ipairs(q) do if x.prio > j.prio then at = i; break end end
        table.insert(q, at, j)
        return true
    end
    local wait = 0
    local function gone(name) return S.tomb[name] and now() - S.tomb[name] < VS.GONE_KEEP end
    -- a fight / dungeon empties the queue (nothing bursts out after); a token that was still waiting goes again later
    function S:DropQueue()
        for _, j in ipairs(S.queue) do
            local m = type(j.msg) == "string" and j.msg:match("^T|(%d+)$")   -- (match gives no value on a miss: tonumber() errors)
            local w = m and tonumber(m)
            if w and S.tokenSent then S.tokenSent[w] = nil end
            if type(j.msg) == "string" and j.msg:sub(1, 2) == "Z|" then S.presenceDropped = true end   -- (resent after the fight: Codex 12-26)
            if type(j.msg) == "string" and j.msg:sub(1, 2) == "Y|" then S.askDropped = true end        -- (those asks end cleanly, no keeper blamed)
        end
        wipe(S.queue)
    end
    local function pump(dt)
        -- a fight or a dungeon: what waited is dropped, nothing piles up to burst out after (checked first, whatever the
        -- budget, the cap or a throttle wait)
        if VS.Quiet() then S:DropQueue(); return end
        S.budget = math.min(S.budget + dt * VS.RATE, VS.BURST)
        if wait > 0 then wait = wait - dt; return end
        local m = math.floor(time() / 60)
        if S.minute ~= m then S.minute, S.minuteN = m, 0 end
        while S.budget >= 1 and #S.queue > 0 and S.minuteN < VS.MINUTE_CAP do
            local j = table.remove(S.queue, 1)
            local ok, res
            if j.guild then
                if IsInGuild and IsInGuild() then ok, res = pcall(C_ChatInfo.SendAddonMessage, VS.PREFIX, j.msg, "GUILD") else ok, res = true, "noguild" end
            elseif gone(j.to) then
                ok, res = true, "gone"   -- (went offline while it waited: dropped, no bounce)
            else
                ok, res = pcall(C_ChatInfo.SendAddonMessage, VS.PREFIX, j.msg, "WHISPER", j.to)
            end
            if res == "gone" or res == "noguild" then
                stat.dropped = stat.dropped + 1
            elseif ok and (res == nil or res == 0 or res == true or (Enum and Enum.SendAddonMessageResult and res == Enum.SendAddonMessageResult.Success)) then
                S.budget = S.budget - 1
                S.minuteN = S.minuteN + 1
                if not j.guild then S.whispered[j.to] = now() end
                stat.sent = stat.sent + 1
            elseif ok and res == 3 then
                -- throttled by the game: back to the front, a second's rest
                table.insert(S.queue, 1, j)
                stat.throttled = stat.throttled + 1
                wait, S.budget = 1, 0
                return
            elseif ok and res == 9 and not j.retried then
                -- "general error": live 12-25, all 9 of them in the second after leaving a dungeon (still zoning).
                -- Once more a few seconds later, at the back of the queue
                j.retried = true
                table.insert(S.queue, j)
                wait = 3
                return
            else
                S:Log("sendfail", j.to, tostring(res))
            end
        end
    end
    -- the guild broadcast (one message reaches every guildmate online; the game's GUILD addon channel), through the
    -- same paced queue (a refused one waits and goes again like a whisper)
    function S:Guild(msg)
        if not S.on or VS.Quiet() or not (IsInGuild and IsInGuild()) then return false end
        table.insert(S.queue, { guild = true, msg = msg, prio = 2 })
        return true
    end

    -- ---------------- the book ----------------
    function S:Hear(name, first, when)
        if type(name) ~= "string" or name == "" or name == S.me then return end
        local t = S.tomb[name]
        if t then
            if first then S.tomb[name], S.mine[name] = nil, nil   -- they spoke: back online
            elseif now() - t < VS.GONE_KEEP then return end
        end
        local e = S.book[name]
        if not e then
            local n = 0
            for _ in pairs(S.book) do n = n + 1 end
            if n >= VS.BOOK_MAX then
                local old, ot
                for k, v in pairs(S.book) do if not ot or v.heard < ot then old, ot = k, v.heard end end
                if old then S.book[old] = nil end
            end
            S.book[name] = { heard = when or now(), first = first or false, spoke = first and (when or now()) or nil }
            return
        end
        -- heard = the newest sign of life, mentions included: it keeps the name in the book and in the lists (as the
        -- simulator measured; one who left is cleared by the first bounce + gone notes). spoke = only when THEY whispered
        -- us: "connected" and the saved contacts go by that, so mentions can't make a player who left look connected
        if (when or now()) > e.heard then e.heard = when or now() end
        if first then e.first = true; e.spoke = when or now() end
    end
    function S:Expire()
        local t = now()
        for k, e in pairs(S.kindsOf or {}) do if not S.book[k] and t - e.t > VS.EXPIRE then S.kindsOf[k] = nil end end
        for k, v in pairs(S.book) do
            if t - v.heard > VS.EXPIRE or (not v.first and t - v.heard > VS.EXPIRE2) then S.book[k] = nil end
        end
        for k, v in pairs(S.tomb) do if t - v > VS.GONE_KEEP then S.tomb[k] = nil end end
        for k, v in pairs(S.mine) do if t - v > VS.GONE_KEEP then S.mine[k] = nil end end
    end
    function S:BookSize() local n = 0 for _ in pairs(S.book) do n = n + 1 end return n end
    -- a player who whispered us on this prefix lately (the game proves the sender): the layer engine takes their hop request
    function S:Spoke(name)
        local e = type(name) == "string" and S.book[name]
        return (e and e.spoke and now() - e.spoke < VS.EXPIRE and not gone(name)) and true or false
    end
    -- fresh first-hand names (connected = VS.LIVE of them)
    function S:Live()
        local n, t = 0, now()
        for _, v in pairs(S.book) do if v.spoke and t - v.spoke < VS.EXPIRE then n = n + 1 end end
        return n
    end
    -- up to VS.LIST_N names heard first hand lately, newest first, never `not`
    function S:List(notName)
        local c, t = {}, now()
        for k, v in pairs(S.book) do if v.first and k ~= notName and t - v.heard < VS.EXPIRE then c[#c + 1] = { k, v.heard } end end
        table.sort(c, function(a, b) return a[2] > b[2] end)
        local out = {}
        for i = 1, math.min(#c, VS.LIST_N) do out[i] = c[i][1] end
        return out
    end
    -- passed on: only players OUR whisper bounced off, a few minutes ago (a gone note heard from someone else is used,
    -- never passed on: otherwise an old note goes round and round, 12-25 review)
    -- each as "Name~seconds ago", so a receiver who heard that player SINCE the bounce keeps them (12-25 review)
    function S:Gone()
        local c, t = {}, now()
        for k, v in pairs(S.mine) do if t - v < VS.GONE_SHARE and S.tomb[k] then c[#c + 1] = { k, v } end end
        table.sort(c, function(a, b) return a[2] > b[2] end)
        local out = {}
        for i = 1, math.min(#c, VS.GONE_N) do out[i] = c[i][1] .. "~" .. math.floor(t - c[i][2]) end
        return out
    end
    function S:Random()
        local c = {}
        for k in pairs(S.book) do c[#c + 1] = k end
        if #c == 0 then return nil end
        return c[math.random(#c)]
    end
    -- a note: "G|name;name;...|gone;gone" (names have spaces: ';' separates), cut to fit 255
    -- WHAT WE SHARE (the user 12-26: "we don't want somebody ... sending quest data ... flooding people that don't have the
    -- void quest add-on"): one letter per Void message type this PC runs (VoidNet facades' prefixes), first in every note
    -- and hello as "#LGQ". Every addon then picks swarm contacts only among those who share ITS type (VoidNet.lua).
    VS.KIND_OF = { VLAYER = "L", VGATHER = "G", VBNTY = "H", VQUEST = "Q", VSWEEP = "S", VCraftN = "C" }
    S.kindsOf = {}   -- [name] = { k = "LGQ", t = GetTime() }
    local kindsAt, kindsMine = -1e9, ""
    function S:MyKinds()
        if now() - kindsAt < 60 then return kindsMine end
        kindsAt = now()
        local set, v11 = {}, rawget(_G, "VoidNetCore")
        for _, f in ipairs(type(v11) == "table" and type(v11.facades) == "table" and v11.facades or {}) do
            local l = type(f) == "table" and VS.KIND_OF[f.prefix]
            if l then set[l] = true end
        end
        local out = {}
        for _, l in ipairs({ "L", "G", "H", "Q", "S", "C" }) do if set[l] then out[#out + 1] = l end end
        kindsMine = table.concat(out)
        return kindsMine
    end
    function S:Handles(name, letter)
        local e = S.kindsOf[name]
        return e and e.k:find(letter, 1, true) and true or false
    end
    local function noteKinds(from, item)
        local k = type(item) == "string" and item:match("^#(%u+)$")
        if not k or #k > 12 then return false end
        S.kindsOf[from] = { k = k, t = now() }
        return true
    end
    S.NoteKinds = noteKinds
    local function note(kind, names, gone)
        local tag = "#" .. S:MyKinds()
        local function build() return kind .. "|" .. tag .. (#names > 0 and (";" .. table.concat(names, ";")) or "") .. "|" .. table.concat(gone, ";") end
        local m = build()
        while #m > 255 and #names > 0 do table.remove(names); m = build() end
        return m
    end
    local function names(s)
        local out = {}
        if type(s) ~= "string" then return out end
        for n in s:gmatch("[^;]+") do if #n <= 40 then out[#out + 1] = n end end
        return out
    end

    -- ---------------- saved contacts ----------------
    function S:Save()
        local c, t = {}, now()
        for k, v in pairs(S.book) do if v.spoke then c[#c + 1] = { k, v.spoke } end end
        table.sort(c, function(a, b) return a[2] > b[2] end)
        local out = {}
        for i = 1, math.min(#c, VS.SAVE_N) do out[i] = c[i][1] end
        db.saved = { t = time(), names = out }
        -- names whispered in the last VS.HIDE_FOR seconds: their "No player named" can arrive after a /reload, when
        -- nothing remembers the whisper and it showed in chat (12-25 test; VoidNet 11 had the same fix 12-14)
        local recent, at = {}, now()
        for n, w in pairs(S.whispered) do if at - w <= VS.HIDE_FOR then recent[n] = time() - math.floor(at - w) end end
        db.recentWhispers = recent
    end

    -- ---------------- bootstrap ----------------
    function S:Boot(why)
        if not S.on or VS.Quiet() then return end
        S:Log("boot", why, S:Live())
        local sv = db.saved
        local pinged = 0
        -- one hello per name per try, and none to a name we whispered in the last 30 s (12-25 review: the passes below
        -- overlapped, and each extra hello costs an answer too)
        local asked = {}
        local function hello(n)
            if asked[n] or n == S.me or (S.whispered[n] and now() - S.whispered[n] < 30) then return false end
            asked[n] = true
            return S:Send(n, "H|#" .. S:MyKinds(), 2)
        end
        if type(sv) == "table" and type(sv.names) == "table" and time() - (sv.t or 0) <= VS.SAVE_KEEP then
            for _, n in ipairs(sv.names) do if type(n) == "string" then S:Hear(n, false, now() - 120) end end
            for _, n in ipairs(sv.names) do
                if pinged >= 3 then break end
                if type(n) == "string" and hello(n) then pinged = pinged + 1 end
            end
        end
        if not S.guildSaid then S.guildSaid = true; S:Guild("h|") end   -- (once a session: "anyone here?")
        -- founders online are the swarm's first contacts in stage 1 (two at random; a bounce marks the offline ones gone)
        local t = now()
        local function connected(n) local e = S.book[n]; return e and e.spoke and t - e.spoke < VS.EXPIRE end
        local f = {}
        -- founders / friends today's VoidNet (v11) heard from in the last 10 minutes come first: they're online
        local v11 = rawget(_G, "VoidNetCore")
        local peers = type(v11) == "table" and type(v11.state) == "table" and type(v11.state.peers) == "table" and v11.state.peers
        -- (stage 2: a regular player also says hello to up to 3 of ANY Void players VoidNet 11 heard in the last 10 minutes:
        -- they're online and run a Void addon, so the founders aren't everyone's first contact)
        local recentAny = {}
        if peers then
            for n, at in pairs(peers) do
                if type(n) == "string" and type(at) == "number" and time() - at < 600 and n ~= S.me and not connected(n) and not gone(n) then
                    if S.founder and (VS.FOUNDERS[n] or VS.FRIENDS[n]) then hello(n) else recentAny[#recentAny + 1] = n end   -- (a regular player: founders are just more names, Codex 12-26)
                end
            end
        end
        if not S.founder then
            for _ = 1, math.min(3, #recentAny) do hello(table.remove(recentAny, math.random(#recentAny))) end
        end
        for n in pairs(VS.FOUNDERS) do
            if n ~= S.me and not connected(n) and not gone(n) and not (peers and type(peers[n]) == "number" and time() - peers[n] < 600) then f[#f + 1] = n end
        end
        -- names others told us about but who never whispered us: a hello makes them a first-hand contact (else a small
        -- swarm settles into a thin ring that two logoffs split for good, 12-25 test)
        local s = {}
        for n in pairs(S.book) do if not connected(n) and not gone(n) then s[#s + 1] = n end end
        -- founders: at login, knowing nobody, or with NO new name to try (12-25 test: 6 players split into two groups of
        -- three, each knowing only its own; the second-hand route can't cross between them, so a split never healed).
        -- 3 a try, IN TURN from a random start: random picks left two founders missing each other for 20 min (12-25
        -- test); in turn every founder is asked within ~4 tries, and one found offline isn't asked again for 10 min
        -- At login: EVERY founder once (live 12-25: 3 in turn with growing waits left Vede and Death Bobb, the only two
        -- online, unconnected for 30+ min; at most ~13 hidden whispers, paced, once per login; stage 1 only)
        if why == "login" and S.founder then
            for _, n in ipairs(f) do hello(n) end   -- (founders: every founder once, stage 1; regular players never all of them)
        elseif (S.founder and (S:Live() == 0 or #s == 0)) or (not S.founder and why ~= "login" and S:Live() == 0 and #recentAny == 0) then
            -- founders: 3 founders a try, in turn (stage 1). A regular player only when cut off from everyone, and ONE
            -- founder a try (stage 2: thousands of players must never knock on the founders' doors; test 2)
            table.sort(f)
            local per = S.founder and 3 or 1
            S.fturn = S.fturn or math.random(math.max(#f, 1))
            for i = 1, math.min(per, #f) do hello(f[(S.fturn + i - 2) % #f + 1]) end
            S.fturn = S.fturn + per
        end
        for _ = 1, math.min(2, #s) do hello(table.remove(s, math.random(#s))) end
    end

    -- ---------------- receiving ----------------
    function S:OnMessage(msg, sender, channel)
        -- in a fight we still TAKE what arrives (it sends nothing and costs nothing; dropping it lost tokens and counts
        -- every fight, 12-25 review); answers are refused by S:Send. Dungeons, raids, battlegrounds: nothing at all.
        if not S.on or VS.Quiet() == "instance" then return end
        local from = short(sender)
        if not from or from == S.me or type(msg) ~= "string" or secret(msg) or #msg > 255 then return end
        stat.got = stat.got + 1
        local kind, a, b = msg:match("^(%a)|([^|]*)|?(.*)$")
        if not kind then return end
        if kind == "h" and channel == "GUILD" then
            -- a guildmate came on: about 3 of us answer, whatever the guild size (Codex 12-26: stage 2 made ~35% of a big guild
            -- answer), and a guildmate's hello is answered at most once per 10 minutes
            S.guildAns = S.guildAns or {}
            local onlineG = 1
            if GetNumGuildMembers then local _, o = GetNumGuildMembers(); onlineG = tonumber(o) or 1 end   -- (not "X and X()": one value only)
            if next(S.guildAns) and math.random() < 0.02 then for k, t in pairs(S.guildAns) do if now() - t > 600 then S.guildAns[k] = nil end end end
            local answer = not (S.guildAns[from] and now() - S.guildAns[from] < 600) and math.random() < math.min(1, 3 / math.max(onlineG - 1, 1))
            if answer then
                S.guildAns[from] = now()
                C_Timer.After(1 + math.random() * 4, function() S:Send(from, note("L", S:List(from), S:Gone()), 1) end)
            end
            S:Hear(from, true)
            return
        end
        if channel ~= "WHISPER" then return end
        S:Hear(from, true)
        if kind == "T" then
            S:TokenFrom(from, a)
        elseif kind == "R" then
            S:RegsFrom(from, a, b)
        elseif kind == "V" then
            S:HeadsFrom(from, a)
        elseif kind == "Q" then
            S:Serve(from, a)
        elseif kind == "W" then
            S:Part(from, msg)
        elseif kind == "Z" then
            S:PresenceFrom(from, a, b)   -- (PART E: zone keepers)
        elseif kind == "Y" then
            S:AskFrom(from, a, b)
        elseif kind == "A" then
            S:AnswerFrom(from, a, b)
        elseif kind == "B" then
            S:Forget(from)   -- (a notary back from a dungeon / long fight: it gets everything again)
        elseif kind == "H" then
            noteKinds(from, a)   -- (a hello says what it shares: "H|#LGQ")
            S:Forget(from)
            S:Send(from, note("L", S:List(from), S:Gone()), 1)
        elseif kind == "L" or kind == "G" then
            -- the "#LGQ" first: what the sender shares, never a name
            for _, n in ipairs(names(a)) do if not noteKinds(from, n) and n:sub(1, 1) ~= "#" then S:Hear(n, false, now() - 30) end end
            for _, item in ipairs(names(b)) do
                -- someone's whisper bounced off g `ago` seconds ago: used here (not passed on, see S:Gone), unless g
                -- whispered us since then
                local g, ago = item:match("^(.-)~(%d+)$")
                ago = tonumber(ago)
                if g and g ~= "" and g ~= S.me and ago and ago < VS.GONE_KEEP then
                    local at, e = now() - ago, S.book[g]
                    if not (e and e.spoke and e.spoke >= at) then
                        S.book[g] = nil
                        if not S.tomb[g] or S.tomb[g] < at then S.tomb[g] = at end
                    end
                end
            end
        end
    end

    -- "No player named X is currently playing." for OUR whisper to X a moment ago: hidden, and X is gone (news)
    local pattern
    if ERR_CHAT_PLAYER_NOT_FOUND_S then
        pattern = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    end
    -- the name in such a line when OUR whisper went to it in the last VS.HIDE_FOR seconds, else nil. No side effects:
    -- the chat filter asks once per chat window
    function S:Ours(msg)
        if not pattern or type(msg) ~= "string" or secret(msg) then return nil end
        local who = msg:match(pattern)
        who = who and short(who)
        if not who then return nil end
        local at = S.whispered[who]
        if not at or now() - at > VS.HIDE_FOR then return nil end
        return who
    end
    -- the bookkeeping, once per line (from our own CHAT_MSG_SYSTEM event: it runs whatever other chat filters do)
    function S:Bounced(msg)
        local who = S:Ours(msg)
        if not who then return false end
        if S.mine[who] and now() - S.mine[who] < 2 then return true end   -- (the same bounce again)
        S.book[who] = nil
        S.tomb[who], S.mine[who] = now(), now()
        stat.bounces = stat.bounces + 1
        return true
    end

    -- ---------------- PART B: counting (stage 1, 2026-12-25) ----------------
    -- Each player has ONE token per 5-minute window, worked out from its name and the window: a slot (of 4,096) and a
    -- rank. The token message is just "T|window": the counter (a notary) works the token out from the SENDER's name,
    -- which the game proves, so nobody can send a token for someone else. Notaries keep the highest rank per slot
    -- (a HyperLogLog fingerprint) and hand each other only what the other hasn't had from them yet ("R|window|..."), so
    -- once they agree the traffic stops. The count of a window = the fingerprint's estimate. Notaries in stage 1 =
    -- founders / friends (trusted: only they may hand over fingerprints); signed counts that travel hand to hand come in
    -- stage 2. A player in a dungeon, a raid or a fight sends nothing: the count is "Void players out in the world".
    local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local B64I = {}
    for i = 1, 64 do B64I[B64:sub(i, i)] = i - 1 end
    local M = VS.SLOTS
    local ALPHA = 0.7213 / (1 + 1.079 / M)
    -- 32-bit FNV-1a + MurmurHash3's finalizer (12-25: plain modular steps were too weak: the estimate read 10-67% off).
    -- The game's bit library does the xor/shift; products are split so they stay below 2^53.
    local U = 4294967296
    local BIT = rawget(_G, "bit")
    local function bxor(a, b)
        if BIT and BIT.bxor then return BIT.bxor(a, b) % U end
        local r, p = 0, 1
        for _ = 1, 32 do
            local x, y = a % 2, b % 2
            if x ~= y then r = r + p end
            a, b, p = (a - x) / 2, (b - y) / 2, p * 2
        end
        return r
    end
    local function shr(a, n) return math.floor(a / 2 ^ n) end
    local function mul32(a, b)
        local lo, hi = b % 65536, math.floor(b / 65536)
        return (a * lo + (a * hi % 65536) * 65536) % U
    end
    local function hash(s, seed)
        local h = bxor(2166136261, seed % U)
        for i = 1, #s do h = mul32(bxor(h, s:byte(i)), 16777619) end
        h = bxor(h, shr(h, 16)); h = mul32(h, 0x85EBCA6B)
        h = bxor(h, shr(h, 13)); h = mul32(h, 0xC2B2AE35)
        return bxor(h, shr(h, 16))
    end
    VS.hash = hash
    -- a player's token in window w: slot 0..M-1 and rank 1..20 (1 + trailing zero bits) from ONE hash: its low 12 bits
    -- pick the slot, the rest gives the rank. (Two hashes with different seeds were linked: these steps carry the seed
    -- straight through, and the estimate read 10-67% off at 500-8,000 players; 12-25 test.)
    function VS.Token(name, w)
        local h = hash(name .. "|" .. w, 7919)
        local slot = h % M
        local rest, rank = math.floor(h / M), 1
        while rest % 2 == 0 and rank < 20 do rest = rest / 2; rank = rank + 1 end
        return slot, rank
    end
    local function serverNow() return (GetServerTime and GetServerTime()) or time() end
    local function windowOf(t) return math.floor(t / VS.WINDOW) end
    -- founders / friends (stage 1), and players a master's check-in certified (PART D); a master's ban beats its
    -- certificate (founders can only be dropped by a release)
    local function isNotary(n)
        if VS.FOUNDERS[n] or VS.FRIENDS[n] then return true end
        local L = S.L
        return (L and L.cert[n] and not L.ban[n]) and true or false
    end
    S.isNotary = isNotary
    S.notary = isNotary(S.me) and true or false
    S.regs = {}       -- [window] = { [slot] = rank }
    S.told = {}       -- [window] = { [notary] = { [slot] = rank } }: what that notary has had from us / sent us
    S.tokenAt = {}    -- [window] = server time our token goes out (30 s either side of the window start)
    S.tokenSent = {}  -- [window] = true
    local function addToken(name, w)
        local slot, rank = VS.Token(name, w)
        local r = S.regs[w] or {}
        S.regs[w] = r
        if (r[slot] or 0) < rank then r[slot] = rank; return true end
        return false
    end
    S.addToken = addToken
    -- notaries online: in the book and heard first hand lately, plus ourselves
    function S:Notaries()
        local out, t = {}, now()
        if S.notary then out[#out + 1] = S.me end
        for n, e in pairs(S.book) do
            if isNotary(n) and e.spoke and t - e.spoke < VS.EXPIRE and not gone(n) then out[#out + 1] = n end
        end
        table.sort(out)
        return out
    end
    -- the two notaries that take our token in window w (rendezvous hashing: the same two for everyone with the same list)
    function S:Owners(w)
        local list = S:Notaries()
        table.sort(list, function(a, b)
            local x, y = hash(a .. "|" .. w, 31337), hash(b .. "|" .. w, 31337)
            if x ~= y then return x > y end
            return a < b
        end)
        return { list[1], list[2] }
    end
    function S:Estimate(w)
        local r = S.regs[w]
        if not r then return nil end
        local zeros, sum, used = M, 0, 0
        for _, rank in pairs(r) do zeros = zeros - 1; used = used + 1; sum = sum + 2 ^ -rank end
        sum = sum + zeros
        local e = ALPHA * M * M / sum
        if e <= 2.5 * M and zeros > 0 then e = M * math.log(M / zeros) end   -- (small counts: linear counting)
        return e, used
    end
    -- the latest complete window's count: { n, window } (the window that started before the current one), or nil
    function S:Count()
        local w = windowOf(serverNow()) - 1
        local e = S:Estimate(w)
        if not e then return nil end
        return { n = math.floor(e + 0.5), window = w }
    end
    local function encode(slot, rank)
        local hi, lo = math.floor(slot / 64), slot % 64
        return B64:sub(hi + 1, hi + 1) .. B64:sub(lo + 1, lo + 1) .. B64:sub(rank + 1, rank + 1)
    end
    local nextSync = now() + math.random() * VS.SYNC_EVERY
    function S:CountTick()
        local t = serverNow()
        local cur = windowOf(t)
        -- our token: once per window, at a random moment 30 s either side of its start
        local function sendToken(w)
            local owners = S:Owners(w)
            if #owners == 0 then return end   -- (no notary known yet: try again next tick, 12-25 review)
            S.tokenSent[w] = true
            for _, o in ipairs(owners) do
                if o == S.me then addToken(S.me, w) else S:Send(o, "T|" .. w, 1) end
            end
        end
        local wn = math.floor((t + VS.WINDOW / 2) / VS.WINDOW)
        if not S.tokenAt[wn] then S.tokenAt[wn] = wn * VS.WINDOW - VS.TOKEN_SPREAD + math.random() * 2 * VS.TOKEN_SPREAD end
        if not S.tokenSent[wn] and t >= S.tokenAt[wn] then sendToken(wn) end
        -- the window we're in, if its token never went out (back from a fight / dungeon after its first minutes): late,
        -- but still this window's (12-25 review: it was skipped for the whole window)
        if not S.tokenSent[cur] and t > cur * VS.WINDOW + VS.TOKEN_SPREAD then sendToken(cur) end
        -- notaries: hand one other notary what it hasn't had from us (this window and the last two)
        if S.notary and now() >= nextSync then
            nextSync = now() + VS.SYNC_EVERY * (0.75 + math.random() * 0.5)
            local peers = {}
            for _, n in ipairs(S:Notaries()) do if n ~= S.me then peers[#peers + 1] = n end end
            local to = #peers > 0 and peers[math.random(#peers)]
            local msgs = 0
            for w = cur - 2, cur + 1 do
                local r = S.regs[w]
                if to and r and msgs < 2 then
                    S.told[w] = S.told[w] or {}
                    local had = S.told[w][to]
                    -- forgotten after VS.TOLD_KEEP s: a message can be dropped unseen (the notary was in a fight / dungeon:
                    -- it ignores everything), so each notary gets the whole window again now and then (12-25 review)
                    if not had or now() - (had.at or 0) > VS.TOLD_KEEP then had = { at = now() } end
                    S.told[w][to] = had
                    local parts, n = {}, 0
                    for slot, rank in pairs(r) do
                        if (had[slot] or 0) < rank then
                            n = n + 1
                            parts[n] = encode(slot, rank)
                            had[slot] = rank
                            if n >= VS.SYNC_MAX then
                                S:Send(to, "R|" .. w .. "|" .. table.concat(parts), 2)
                                msgs, parts, n = msgs + 1, {}, 0
                                if msgs >= 2 then break end
                            end
                        end
                    end
                    if n > 0 and msgs < 2 then S:Send(to, "R|" .. w .. "|" .. table.concat(parts), 2); msgs = msgs + 1 end
                end
            end
        end
        -- old windows go
        for w in pairs(S.regs) do if w < cur - 2 then S.regs[w], S.told[w] = nil, nil end end
        for w in pairs(S.tokenAt) do if w < cur - 2 then S.tokenAt[w] = nil end end
        for w in pairs(S.tokenSent) do if w < cur - 2 then S.tokenSent[w] = nil end end
    end
    -- "T|window" from a player: their token (worked out from THEIR name), current window +-1 only
    function S:TokenFrom(from, ws)
        local w = tonumber(ws)
        -- stage 2 (12-26): every Void player sends one; a token is worked out from the SENDER's name (the game proves it),
        -- so anyone can only ever count themselves, once a window
        if not (S.notary and w and w == math.floor(w)) then return end
        local cur = windowOf(serverNow())
        if w < cur - 1 or w > cur + 1 then return end
        addToken(from, w)
    end
    -- "R|window|entries" from a NOTARY: merge, and remember it has these (never sent back)
    function S:RegsFrom(from, ws, data)
        local w = tonumber(ws)
        if not (S.notary and w and w == math.floor(w) and isNotary(from) and type(data) == "string") then return end
        local cur = windowOf(serverNow())
        if w < cur - 2 or w > cur + 1 then return end
        local r = S.regs[w] or {}
        S.regs[w] = r
        S.told[w] = S.told[w] or {}
        local had = S.told[w][from] or { at = now() }
        S.told[w][from] = had
        for i = 1, #data - 2, 3 do
            local hi, lo, rk = B64I[data:sub(i, i)], B64I[data:sub(i + 1, i + 1)], B64I[data:sub(i + 2, i + 2)]
            if hi and lo and rk and rk >= 1 and rk <= 20 then
                local slot = hi * 64 + lo
                if (r[slot] or 0) < rk then r[slot] = rk end
                if (had[slot] or 0) < rk then had[slot] = rk end
            end
        end
    end
    -- a notary said hello (it just logged in / reloaded): it lost what we told it, so it gets everything again
    function S:Forget(from)
        for _, byPeer in pairs(S.told) do byPeer[from] = nil end
    end

    -- ---------------- PART D: the ledger (stage 2, layer 2; 2026-12-26) ----------------
    -- WHO may be a notary, decided without anyone online 24/7 (the user 12-25, memory project-voidnet-ledger):
    --   * the ROOT key lives only on the user's PC (tools/cmd/vledger). It signs, rarely, a GRANT naming a MASTER (that
    --     master's public key, valid for up to 256 days) or a REVOKE; they ship in this file (LEDGER BEGIN / END) and
    --     every client checks the root's signature itself.
    --   * a MASTER key is made by the addon on a founder's account (64 frames of timing noise for the seed, then the
    --     256 one-time keys, a little each frame) and saved in VoidNet12DB.master; its public text goes to the root tool.
    --   * once a day a master CHECKS IN: it signs a block naming the notaries (founders + players with a month of
    --     confirmed contributions in VoidNet 11's trust record), valid 14 days, chained to its previous block. The
    --     one-time key is the day's (day - the grant's first day), and the block is built ONLY from what was saved at
    --     login and the day: a crash before the save signs the very same message again, never a different one with the
    --     same one-time key (two different messages under one key would let anyone forge a third).
    --   * blocks travel by word of mouth: a gossip note now and then carries "V|which blocks I hold"; whoever holds an
    --     older one asks ("Q|m1") and gets it in a few whispers ("W|..."), checks the body's hash, then the signature a
    --     little each frame. A bad one marks the sender as a liar for an hour.
    -- Notaries = founders / friends + every name a valid (granted, not revoked, not expired) block certifies.
    local VSIG = VS.Sig
    local L = { masters = {}, blocks = {}, cert = {}, ban = {}, jobs = {}, parts = {}, bad = {}, asked = {}, served = {}, heardHeads = {} }
    S.L = L
    db.ledger = type(db.ledger) == "table" and db.ledger or {}
    db.ledger.blocks = type(db.ledger.blocks) == "table" and db.ledger.blocks or {}
    local TAG_BODY, TAG_HEAD = 0x424f4459, 0x48454144
    local function today() return math.floor(serverNow() / 86400) end
    local function deepcopy(t)
        if type(t) ~= "table" then return t end
        local o = {}
        for k, v in pairs(t) do o[k] = deepcopy(v) end
        return o
    end
    -- the master records the carriers' files held (REG.seenMasters, at the top of this file), newest per key: a stale file
    -- that loaded last must not hide that we checked in today
    local cands = {}
    local function consider(m)
        if type(m) ~= "table" or type(m.pub) ~= "string" or type(m.leaves) ~= "table" then return end
        local c = cands[m.pub]
        if not c or (tonumber(m.signedDay) or 0) > (tonumber(c.signedDay) or 0) then cands[m.pub] = m end
    end
    consider(db.master)
    for _, m in ipairs(REG.seenMasters or {}) do consider(m) end
    if type(db.master) == "table" and cands[db.master.pub] then db.master = cands[db.master.pub]
    elseif not db.master then local _, m = next(cands); if m then db.master = m end end
    L.cands = cands
    -- what the check-in may use: the master record as it was LOADED (see above)
    local snap = deepcopy(type(db.master) == "table" and db.master or nil)
    S.snapMaster = function() return snap end

    -- jobs: hashing work, one job at a time, VS.HASH_BUDGET hashes a frame (each job is a coroutine that calls spend)
    local spent = 0
    local function spend(n)
        spent = spent + n
        if spent >= VS.HASH_BUDGET then coroutine.yield() end
    end
    function S:Job(name, fn)
        if not VSIG then return false end
        for _, j in ipairs(L.jobs) do if j.name == name then return false end end
        if #L.jobs >= 8 then return false end
        L.jobs[#L.jobs + 1] = { name = name, co = coroutine.create(fn) }
        return true
    end
    function S:RunJobs()
        local j = L.jobs[1]
        if not j then return end
        spent = 0
        local ok, err = coroutine.resume(j.co)
        if not ok then
            S:Log("jobfail", j.name, tostring(err))
            table.remove(L.jobs, 1)
        elseif coroutine.status(j.co) == "dead" then
            table.remove(L.jobs, 1)
        end
    end
    -- inside a job: a signature check, VS.HASH_BUDGET hashes a frame
    local function verifyIn(key, msg, sig)
        local v = VSIG.Verifier(key.rootHi, key.rootLo, key.P, key.h, msg, sig)
        while true do
            local r = v(math.max(1, VS.HASH_BUDGET - spent))
            if r ~= nil then return r end
            spent = VS.HASH_BUDGET
            coroutine.yield()
        end
    end
    local function chainIn(hi, lo, P, keyID, c, from, to)
        local s = from
        while s < to do
            local e = math.min(to, s + 30)
            hi, lo = VSIG.Chain(hi, lo, P, keyID, c, s, e)
            spend(e - s)
            s = e
        end
        return hi, lo
    end
    local function leafIn(m, i)
        local ends = {}
        for c = 0, VSIG.CHAINS - 1 do
            local shi, slo = VSIG.Secret(m.seedHi, m.seedLo, i, c)
            ends[2 * c + 1], ends[2 * c + 2] = chainIn(shi, slo, { m.p1, m.p2 }, i, c, 0, 255)
        end
        spend(1)
        return VSIG.LeafOf(ends, { m.p1, m.p2 }, i)
    end
    -- the tree's levels from the saved leaves (a node a hash)
    local function treeIn(m)
        local P, levels = { m.p1, m.p2 }, { [0] = m.leaves }
        for lv = 1, m.h do
            local prev, cur = levels[lv - 1], {}
            for i = 0, #prev / 4 - 1 do
                cur[2 * i + 1], cur[2 * i + 2] = VSIG.Node(P, lv, i, prev[4 * i + 1], prev[4 * i + 2], prev[4 * i + 3], prev[4 * i + 4])
                spend(1)
            end
            levels[lv] = cur
        end
        return { h = m.h, P = P, levels = levels, rootHi = levels[m.h][1], rootLo = levels[m.h][2] }
    end
    -- the same signature VSIG.Sign makes, spread over frames
    local function signIn(m, t, keyID, msg)
        spend(1)
        local dg = VSIG.Digits(VSIG.Digest(msg, t.rootLo))
        local vals = {}
        for c = 0, VSIG.CHAINS - 1 do
            local shi, slo = VSIG.Secret(m.seedHi, m.seedLo, keyID, c)
            vals[2 * c + 1], vals[2 * c + 2] = chainIn(shi, slo, t.P, keyID, c, 0, dg[c + 1])
        end
        return { key = keyID, vals = vals, path = VSIG.Path(t, keyID) }
    end
    S.signIn, S.treeIn = signIn, treeIn

    -- ---- blocks ----
    -- header "VL1|m1|day|expires|seq|prev|bodyhash|entries"; body "N:name:-;N:name:-;X:name" (sorted; "-" = the
    -- notary's own key, filled by layer 3); prev / bodyhash = 64-bit hashes as 12 characters ("0" = the first block)
    local function bodyHash(b) return VSIG.Encode64(VSIG.H(TAG_BODY, 0, b)) end
    local function headHash(h) return VSIG.Encode64(VSIG.H(TAG_HEAD, 0, h)) end
    S.bodyHash, S.headHash = bodyHash, headHash
    local function parseHeader(h)
        if type(h) ~= "string" then return nil end
        local id, d, e, seq, prev, bh, n = h:match("^VL1|(m%d%d?)|(%d+)|(%d+)|(%d+)|([%w+/]+)|([%w+/]+)|(%d+)$")
        if not id then return nil end
        return { id = id, day = tonumber(d), exp = tonumber(e), seq = tonumber(seq), prev = prev, bh = bh, n = tonumber(n) }
    end
    local function parseBody(b)
        local certs, bans, n = {}, {}, 0
        if type(b) ~= "string" then return nil end
        for item in b:gmatch("[^;]+") do
            n = n + 1
            local kind, name = item:match("^(%u):([^:]+)")
            if not kind or #name > 40 then return nil end
            if kind == "N" then certs[name] = item:match("^N:[^:]+:(.*)$") or "-"
            elseif kind == "X" then bans[name] = true
            else return nil end
        end
        return certs, bans, n
    end
    -- everything but the signature: granted master, inside its grant, the right lifetime, not expired, not from the future
    local function blockOK(hd, d)
        local g = L.masters[hd.id]
        if not g then return false, "no grant" end
        if hd.day < g.from or hd.day > g.till or hd.day - g.from >= 2 ^ g.key.h then return false, "outside its grant" end
        if hd.exp ~= hd.day + VS.LEDGER_VALID then return false, "wrong lifetime" end
        if d > hd.exp then return false, "expired" end
        if hd.day > d + 1 then return false, "from the future" end
        return true
    end
    local function newer(hd, held) return not held or hd.day > held.hd.day or (hd.day == held.hd.day and hd.seq > held.hd.seq) end
    -- (ks = the master key the block was checked against: a block counts only while the grant names that same key)
    local function store(id, h, s, b, hd, certs, bans, ks)
        L.blocks[id] = { h = h, s = s, b = b, hd = hd, certs = certs, bans = bans, ks = ks }
        db.ledger.blocks[id] = { h = h, s = s, b = b, ks = ks }
    end
    -- blocks saved before (checked when they came in; a master the grants no longer name is left out by Recompute)
    for id, x in pairs(db.ledger.blocks) do
        local hd = type(x) == "table" and parseHeader(x.h)
        local certs, bans
        if hd then certs, bans = parseBody(x.b) end   -- (not "hd and parseBody()": that keeps only the first value)
        if hd and hd.id == id and certs and type(x.ks) == "string" then L.blocks[id] = { h = x.h, s = x.s, b = x.b, hd = hd, certs = certs, bans = bans, ks = x.ks } end
    end
    function S:Recompute()
        local cert, ban, d = {}, {}, today()
        -- (once the grants are checked: a block under a key the grants no longer name is dropped here, so it can neither
        -- count, be passed on, nor stand in the way of the real newer one; the saved copy stays on disk)
        if L.grantsDone then
            for id, blk in pairs(L.blocks) do
                local g = L.masters[id]
                if not g or blk.ks ~= g.ks then L.blocks[id] = nil end
            end
        end
        for id, blk in pairs(L.blocks) do
            local g = L.masters[id]
            if blockOK(blk.hd, d) and g and blk.ks == g.ks then
                for n, k in pairs(blk.certs) do cert[n] = k end
                for n in pairs(blk.bans) do ban[n] = true end
            end
        end
        L.cert, L.ban = cert, ban
        S.notary = isNotary(S.me) and true or false
        -- certified (not a founder): once per account a line saying so and how to stop (the user 12-26: on, with a notice)
        if S.notary and not (VS.FOUNDERS[S.me] or VS.FRIENDS[S.me]) and not db.keeperNoticed then
            db.keeperNoticed = true
            C_Timer.After(8, function()
                print("|cff00c7ffVoid network|r: thank you! You've shared a lot with other Void players, so your addon now also helps them find a Void player on another layer of their zone (a few short whispers, never in fights or dungeons). To stop, turn off \"Help others change layer\" in your Void addon's settings.")
            end)
        end
    end

    -- ---- the root's grants (shipped in this file) ----
    function S:CheckGrants()
        local root = VSIG and VSIG.ParseKey(VS.ROOT)
        if not root then L.grantsDone = true; return end
        S:Job("grants", function()
            local grants, revoked = {}, {}
            for _, g in ipairs(VS.GRANTS or {}) do
                local sig = type(g) == "table" and VSIG.DecodeSig(g.sig, root.h)
                if sig and type(g.msg) == "string" and verifyIn(root, g.msg, sig) then
                    local id, ks, from, till = g.msg:match("^VG1|(m%d%d?)|([^|]+)|(%d+)|(%d+)$")
                    local key = ks and VSIG.ParseKey(ks)
                    from, till = tonumber(from), tonumber(till)
                    if key and key.h <= VS.WIRE_MAX_H and from and till and till >= from and till - from < 2 ^ key.h then
                        -- (one id, two different keys: neither counts; the root tool never does this)
                        if grants[id] and grants[id].ks ~= ks then revoked[id] = true end
                        grants[id] = { key = key, ks = ks, from = from, till = till }
                    else
                        local rid = g.msg:match("^VR1|(m%d%d?)|%d+$")
                        if rid then revoked[rid] = true end
                    end
                else
                    S:Log("badgrant", type(g) == "table" and tostring(g.msg) or "?")
                end
            end
            for id in pairs(revoked) do grants[id] = nil end
            L.masters, L.grantsDone = grants, true
            L.myId = nil
            -- a granted key among the carriers' records (two keys on one account: a session that ran with only some
            -- carriers made a second one): that one is ours
            for pub, c in pairs(L.cands or {}) do
                for id, g in pairs(grants) do
                    if g.ks == pub and db.master ~= c then db.master = c; snap = deepcopy(c) end
                end
            end
            local m = db.master
            if type(m) == "table" and m.pub then
                for id, g in pairs(grants) do if g.ks == m.pub then L.myId = id end end
            end
            S:Recompute()
        end)
    end

    -- ---- our master key ----
    function S:MasterKeygen()
        if not VSIG or db.master or not (VS.MASTER_KEYGEN and VS.FOUNDERS[S.me]) then return end
        S:Job("keygen", function()
            -- the seed: 64 frames of timing noise (the frame clock to the microsecond, memory, the cursor, the game's
            -- random numbers), folded through the hash
            local a, b = VSIG.H(0x5345454e, 0x44000001, tostring(time()) .. "|" .. tostring(GetTime()) .. "|" .. tostring(S.me))
            local function v(f, ...)   -- (any of them may be missing: "0")
                if type(f) ~= "function" then return "0" end
                local ok, x, y = pcall(f, ...)
                return ok and (tostring(x) .. "," .. tostring(y)) or "0"
            end
            for i = 1, 64 do
                local s = table.concat({ v(debugprofilestop), v(GetTime), v(collectgarbage, "count"), v(math.random),
                    v(GetCursorPosition), tostring(i) }, "|")
                a, b = VSIG.H(a, b, s)
                spent = VS.HASH_BUDGET
                coroutine.yield()
            end
            local p1, p2 = VSIG.H(b, a, "public seed")
            local m = { v = 1, seedHi = a, seedLo = b, p1 = p1, p2 = p2, h = VS.MASTER_H, leaves = {} }
            for i = 0, 2 ^ m.h - 1 do
                m.leaves[2 * i + 1], m.leaves[2 * i + 2] = leafIn(m, i)
            end
            local t = treeIn(m)
            m.pub = VSIG.KeyString(t.P, t.rootHi, t.rootLo, m.h)
            m.made = today()
            db.master = m
            L.tree = t
            S:Log("masterkey", m.pub)
        end)
    end

    -- ---- the daily check-in ----
    -- the notaries a check-in names: founders + players whose VoidNet 11 trust record qualified YESTERDAY (a
    -- contribution counted today is left out, so the list is the same before and after a crash), at most NOTARY_MAX
    function S:CertList(d)
        local names, seen = {}, {}
        local function add(n)
            if type(n) == "string" and not seen[n] and #n <= 40 and not n:find("[:;|]") then seen[n] = true; names[#names + 1] = n end
        end
        for n in pairs(VS.FOUNDERS) do add(n) end
        -- notaries SEEDED FROM HISTORY (the user 12-26: players who shared with us for a month before the trust record
        -- began, from VoidGather's saved node finders; approved by name): a private file on the founders' PC only
        -- (VoidDev/NotarySeed.lua, never uploaded). Counted only when made BEFORE the day signed (seed.from < d): an
        -- edit today counts tomorrow, so a re-sign after a crash today signs the very same list (one-time keys).
        -- Per name (Codex 12-26: changing seed.from on the day dropped names from a same-day re-sign): a name counts from the
        -- day after its own `since` (default seed.from) until the day before its `untilDay`; to remove one, set untilDay to
        -- tomorrow, never delete the line that day. So no edit ever changes the list of the day it's made.
        -- each faction its own list (whispers never cross factions, the user 12-26: Murrathe checks in for the Alliance):
        -- seed.names = Horde, seed.alliance = { from = .., names = { .. } }
        local seed = rawget(_G, "VoidNetSeed")
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        if type(seed) == "table" and faction == "Alliance" then seed = type(seed.alliance) == "table" and seed.alliance or nil end
        if type(seed) == "table" and type(seed.names) == "table" then
            for _, e in ipairs(seed.names) do
                local n, since, untilDay = e, tonumber(seed.from), nil
                if type(e) == "table" then n, since, untilDay = e[1] or e.n, tonumber(e.since) or since, tonumber(e.untilDay) end
                -- (60 days after its seed a name stays only while still contributing: active in the last 30 days, as of
                -- yesterday; the user 12-26: "I don't want to rely on these 8 notary people")
                local tr = (rawget(_G, "VoidNetCore") or {}).state
                tr = type(tr) == "table" and type(tr.trust) == "table" and tr.trust[n]
                local lastY = type(tr) == "table" and tonumber(tr[tonumber(tr.l) == d and "p" or "l"]) or nil   -- (no p: nil, never today)
                local active = since and (d - since <= 60 or (lastY and d - lastY <= 30))
                if since and since < d and not (untilDay and d >= untilDay) and active then add(n) end
            end
        end
        local v11 = rawget(_G, "VoidNetCore")
        local t = type(v11) == "table" and type(v11.state) == "table" and type(v11.state.trust) == "table" and v11.state.trust
        for n, r in pairs(t or {}) do
            -- (names only: records from before 12-26 were kept under 6-character codes that name nobody)
            if type(r) == "table" and type(n) == "string" and not (#n == 6 and n:match("^[0-9a-f]+$")) then
                local f, days, last = tonumber(r.f), tonumber(r.d) or 0, tonumber(r.l)
                if last == d then days = days - 1 end
                if f and (d - 1) - f >= VS.TRUST_DAYS and days >= VS.TRUST_MIN then add(n) end
            end
        end
        -- founders first, then the rest by name; cut at NOTARY_MAX and at what fits PART_MAX - 2 whispers of ~196 bytes
        -- (a piece is never cut inside a character, so it can be a few bytes short of 200)
        table.sort(names, function(a, b)
            local fa, fb = VS.FOUNDERS[a] and 0 or 1, VS.FOUNDERS[b] and 0 or 1
            if fa ~= fb then return fa < fb end
            return a < b
        end)
        local out, bytes, room = {}, 0, (VS.PART_MAX - 2) * 196
        for i = 1, math.min(#names, VS.NOTARY_MAX) do
            local e = "N:" .. names[i] .. ":-"
            if bytes + #e + 1 > room then break end
            out[#out + 1], bytes = e, bytes + #e + 1
        end
        return out
    end
    function S:CheckIn()
        local m, id = db.master, L.myId
        if not (VSIG and type(m) == "table" and m.leaves and id and L.grantsDone and not L.signing) then return end
        local d = today()
        if m.signedDay == d then return end
        -- only on the day we logged in (Codex Sol 12-26): past midnight, a contribution counted before midnight in this
        -- session is not saved yet; a crash would lose it and the next login would sign a different list today
        if d ~= L.loginDay then return end
        local held = L.blocks[id]
        if held and held.hd.day >= d then m.signedDay = held.hd.day; return end   -- (today's came back to us: never sign again)
        local g = L.masters[id]
        local leaf = d - g.from
        if leaf < 0 or leaf >= 2 ^ m.h or d > g.till then return end
        local last = snap and snap.last
        local seq = (type(last) == "table" and tonumber(last.seq) or 0) + 1
        local prev = (type(last) == "table" and type(last.h) == "string") and headHash(last.h) or "0"
        local entries = S:CertList(d)
        local body = table.concat(entries, ";")
        local header = ("VL1|%s|%d|%d|%d|%s|%s|%d"):format(id, d, d + VS.LEDGER_VALID, seq, prev, bodyHash(body), #entries)
        L.signing = true
        local queued = S:Job("checkin", function()
            local t = L.tree or treeIn(m)
            L.tree = t
            local sig = signIn(m, t, leaf, header)
            L.signing = false
            local s = VSIG.EncodeSig(sig, m.h)
            m.signedDay, m.last = d, { h = header, s = s, b = body, seq = seq }
            local hd = parseHeader(header)
            local certs, bans = parseBody(body)
            store(id, header, s, body, hd, certs, bans, g.ks)
            S:Recompute()
            S:Log("checkin", id, header)
            S:Announce()
        end)
        if not queued then L.signing = false end   -- (a full job queue: try again on the next tick, Codex Astra 12-26)
    end

    -- ---- spreading ----
    function S:Heads()
        local out, d = {}, today()
        for id, blk in pairs(L.blocks) do
            if blockOK(blk.hd, d) then out[#out + 1] = id .. "." .. blk.hd.day .. "." .. blk.hd.seq end
        end
        table.sort(out)
        -- (one whisper: "V|" + heads, at most 255 bytes; masters are few, but never more than fits)
        local s = ""
        for _, h in ipairs(out) do
            local t = s == "" and h or (s .. ";" .. h)
            if #t > 250 then break end
            s = t
        end
        return s
    end
    -- a new block: tell two first-hand contacts (they pass it on the same way)
    function S:Announce()
        local h = S:Heads()
        if h == "" then return end
        local c, t = {}, now()
        for n, e in pairs(S.book) do if e.spoke and t - e.spoke < VS.EXPIRE and not gone(n) then c[#c + 1] = n end end
        for _ = 1, math.min(2, #c) do S:Send(table.remove(c, math.random(#c)), "V|" .. h, 2) end
    end
    local function liar(from) return L.bad[from] and now() - L.bad[from] < 3600 end
    function S:HeadsFrom(from, s)
        if liar(from) or type(s) ~= "string" then return end
        local theirs = {}
        for id, d, seq in s:gmatch("(m%d%d?)%.(%d+)%.(%d+)") do
            d, seq = tonumber(d), tonumber(seq)
            theirs[id] = { day = d, seq = seq }
            local held = L.blocks[id]
            if L.masters[id] and newer({ day = d, seq = seq }, held) and now() - (L.asked[id] or -1e9) > 60 then
                L.asked[id] = now()
                S:Send(from, "Q|" .. id, 2)
            end
        end
        -- they're behind on a block we hold: our heads go back (once per 5 min per player), they ask
        local behind = false
        for id, blk in pairs(L.blocks) do
            local th = theirs[id]
            if blockOK(blk.hd, today()) and newer(blk.hd, th and { hd = th } or nil) then behind = true end
        end
        if behind and now() - (L.heardHeads[from] or -1e9) > 300 then
            L.heardHeads[from] = now()
            S:Send(from, "V|" .. S:Heads(), 2)
        end
    end
    -- a text in pieces of up to n bytes, never cut inside a character (a name like "Vedé": its second byte would
    -- start the next whisper)
    function S.Pieces(b, n)
        local out, i = {}, 1
        while i <= #b do
            local e = math.min(#b, i + n - 1)
            while e > i and e < #b do
                local nb = b:byte(e + 1)
                if nb < 128 or nb >= 192 then break end
                e = e - 1
            end
            out[#out + 1] = b:sub(i, e)
            i = e + 1
        end
        return out
    end
    -- "Q|m1": they ask for our block of master m1 (once per 5 min per player and block)
    function S:Serve(from, id)
        local blk = L.blocks[id]
        if not (blk and L.masters[id] and blockOK(blk.hd, today())) or liar(from) then return end
        local k = from .. "|" .. id
        if now() - (L.served[k] or -1e9) < 300 then return end
        L.served[k] = now()
        local parts = { blk.h, blk.s }
        for _, p in ipairs(S.Pieces(blk.b, 200)) do parts[#parts + 1] = p end
        if #parts > VS.PART_MAX then return end
        for i, p in ipairs(parts) do
            S:Send(from, ("W|%s|%d|%d|%d|%d|%s"):format(id, blk.hd.day, blk.hd.seq, i, #parts, p), 2)
        end
    end
    -- "W|m1|day|seq|i|n|text": a part of a block; all n in = check it
    function S:Part(from, msg)
        if liar(from) then return end
        local id, d, seq, i, n, text = msg:match("^W|(m%d%d?)|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
        d, seq, i, n = tonumber(d), tonumber(seq), tonumber(i), tonumber(n)
        if not (id and n and n >= 3 and n <= VS.PART_MAX and i >= 1 and i <= n and text ~= "") then return end
        if not (L.masters[id] and newer({ day = d, seq = seq }, L.blocks[id])) then return end
        local k = from .. "|" .. id
        local a = L.parts[k]
        if not a or a.day ~= d or a.seq ~= seq or a.n ~= n or now() - a.at > 120 then
            a = { day = d, seq = seq, n = n, got = {}, count = 0, at = now() }
            L.parts[k] = a
        end
        if not a.got[i] then a.got[i], a.count = text, a.count + 1 end
        if a.count < n then return end
        L.parts[k] = nil
        local h, s = a.got[1], a.got[2]
        local b = table.concat(a.got, "", 3, n)
        S:Take(from, id, h, s, b)
    end
    function S:Take(from, id, h, s, b)
        local hd = parseHeader(h)
        local why
        local certs, bans, cnt = parseBody(b)
        if not hd or hd.id ~= id then why = "header"
        elseif not newer(hd, L.blocks[id]) then return
        else
            local ok, w = blockOK(hd, today())
            if not ok then why = w
            elseif not certs or cnt ~= hd.n or cnt > VS.NOTARY_MAX + 30 then why = "body"
            elseif bodyHash(b) ~= hd.bh then why = "body hash" end
        end
        local g = L.masters[id]
        local sig = not why and VSIG.DecodeSig(s, g.key.h)
        if not why and (not sig or sig.key ~= hd.day - g.from) then why = "signature form" end
        if why then
            L.bad[from] = now()
            S:Log("badblock", from, id .. " " .. why)
            return
        end
        S:Job("verify " .. id .. " " .. from, function()
            if verifyIn(g.key, h, sig) then
                if newer(hd, L.blocks[id]) and L.masters[id] then
                    store(id, h, s, b, hd, certs, bans, g.ks)
                    S:Recompute()
                    S:Log("block", from, h)
                    S:Announce()
                end
            else
                L.bad[from] = now()
                S:Log("badblock", from, id .. " signature")
            end
        end)
    end
    local nextHeads, nextLedger = now() + 30 + math.random() * 60, now() + 5
    S.loginAt = now()
    L.loginDay = today()
    -- the ledger's share of the clock (called from Tick when nothing is quiet)
    function S:LedgerTick()
        S:RunJobs()
        if now() < nextLedger then return end
        nextLedger = now() + 30
        if not L.started then
            L.started = true
            S:CheckGrants()
            S:MasterKeygen()
        end
        for k, a in pairs(L.parts) do if now() - a.at > 120 then L.parts[k] = nil end end
        -- the per-player notes: kept only as long as they matter (an hour for liars, 5 min for the rest)
        for k, t in pairs(L.served) do if now() - t > 300 then L.served[k] = nil end end
        for k, t in pairs(L.heardHeads) do if now() - t > 300 then L.heardHeads[k] = nil end end
        for k, t in pairs(L.asked) do if now() - t > 300 then L.asked[k] = nil end end
        for k, t in pairs(L.bad) do if now() - t > 3600 then L.bad[k] = nil end end
        if L.grantsDone then
            S:Recompute()
            if now() - S.loginAt >= VS.CHECKIN_AFTER then S:CheckIn() end
        end
    end
    -- "which blocks I hold", with a gossip note now and then (to the same contact)
    function S:MaybeHeads(to)
        if not to or now() < nextHeads then return end
        nextHeads = now() + VS.HEADS_EVERY * (0.75 + math.random() * 0.5)
        S:Send(to, "V|" .. S:Heads(), 2)
    end

    -- ---------------- PART E: zone keepers (layer finding, 2026-12-26) ----------------
    do   -- (its own block: its locals stay out of the rest of VS.Build)
    -- The user, 12-26: Fresh layer never found the mage standing in Orgrimmar on another layer (the old layer question
    -- reaches ~50 random players of 244). Every client ranks the ONLINE notaries for a zone by a hash of zone + name (the
    -- same order everywhere) and uses the first 2 (4 in a capital) as that zone's keepers:
    --   "Z|zone|pair:free[:srv]" presence (srv = our backend server, the GUID number): after 60 s in a zone, again on a new layer / free change (30 s apart at most
    --                          every), refreshed every 15 min. Only with Help others on (the layer engine says so); in a
    --                          capital to 2 of the 4 keepers (picked by our name). free = solo + can bring someone over.
    --   "Y|zone|nonce"         an ask (Fresh layer, Refresh, Hop there): one keeper, 3 s without an answer = the next
    --   "A|zone:nonce:i:n|pair~count~name,name;..."   the answer in n parts: per layer how many told us they're there,
    --                          and up to 5 free ones (freshest first). Replies capped at VS.KEEP_REPLY whispers a minute.
    -- Measured first (tools/cmd/vkeeper-sim, research_notes/voidnet-zone-keepers-design.md section 11): at 250 online a
    -- helper was found on 94-97% of asks where one existed (the old question: 55% in the sim, ~1 in 8 live), ~0.24
    -- whispers a minute per player. A keeper stores what it hears even in a fight; it only answers outside fights and
    -- dungeons (S:Send refuses there), and the asker walks on.
    VS.KEEP_K, VS.KEEP_K_CAPITAL = 2, 4
    VS.CAPITALS = { [1454] = true, [1458] = true, [1456] = true, [1453] = true, [1455] = true, [1457] = true }
    VS.KEEP_SETTLE  = 60      -- seconds in a zone before the first presence
    VS.KEEP_REFRESH = 900     -- presence refreshed this often
    VS.KEEP_LIVE    = 1020    -- a keeper keeps an entry this long (refresh + 2 min)
    VS.KEEP_GAP     = 30      -- presence at most this often (a layer / free change)
    VS.KEEP_WAIT    = 3       -- seconds an asker waits for a keeper's first part
    VS.KEEP_SILENT  = 300     -- a keeper that didn't answer is skipped this long
    VS.KEEP_REPLY   = 20      -- answer whispers a minute per keeper
    VS.KEEP_FREE    = 5       -- free players named per layer
    VS.KEEP_ZONE_MAX, VS.KEEP_ZONES_MAX = 400, 200   -- entries per zone / zones a keeper holds
    local Z = { dir = {}, where = {}, silent = {}, cache = {}, asks = {}, lastFrom = {}, replyMin = 0, replyN = 0 }
    S.Z = Z
    local function validPair(p) return type(p) == "string" and #p <= 20 and p:match("^%d+%-%d+$") ~= nil end
    local function validZone(z) z = tonumber(z); return z and z > 0 and z < 100000 and z == math.floor(z) and z or nil end
    -- our backend server (the number in our GUID): told with our presence, so askers can pick a helper on their own server
    -- (a hop to another server only lasts while grouped, live 12-26)
    local function mySrv()
        local g = UnitGUID and UnitGUID("player")
        local s = type(g) == "string" and not secret(g) and g:match("^Player%-(%d+)%-")
        return s and tonumber(s) or nil
    end
    -- the zone's keepers in our view: online notaries (S:Notaries: in the book, heard lately, + us), ranked for the zone,
    -- frozen per 5-minute window, less the ones that went silent on us
    function S:Keepers(zone)
        local w = windowOf(serverNow())
        local c = Z.cache[zone]
        if not (c and c.w == w) then
            local list = S:Notaries()
            local key = {}
            for _, n in ipairs(list) do key[n] = hash(zone .. "|" .. n, 4242) end
            table.sort(list, function(a, b) if key[a] ~= key[b] then return key[a] > key[b] end return a < b end)
            c = { w = w, list = list }
            Z.cache[zone] = c
        end
        local k = VS.CAPITALS[zone] and VS.KEEP_K_CAPITAL or VS.KEEP_K
        local out, skipped = {}, false
        for i, n in ipairs(c.list) do
            if #out >= k then break end
            if n == S.me or not ((Z.silent[n] or -1e9) > now() or gone(n)) then out[#out + 1] = n
            elseif i <= k then skipped = true end   -- (one of the zone's own top keepers is missing: a stand-in moved up)
        end
        return out, skipped
    end
    -- where our presence goes: both keepers; in a capital 2 of the 4, picked by our name (each holds about half the city)
    function S:PresenceTo(zone)
        local ks = S:Keepers(zone)
        if #ks == 4 then
            local i = hash(S.me or "", 77) % 4
            return { ks[i + 1], ks[(i + 1) % 4 + 1] }
        end
        return ks
    end
    local function store(from, zone, pair, free, srv)
        -- one zone per player: a new zone drops the old entry
        local old = Z.where[from]
        if old and old ~= zone and Z.dir[old] then Z.dir[old][from] = nil end
        local zt = Z.dir[zone]
        if not zt then
            local nz = 0
            for _ in pairs(Z.dir) do nz = nz + 1 end
            if nz >= VS.KEEP_ZONES_MAX then return end
            zt = {}
            Z.dir[zone] = zt
        end
        if not zt[from] then
            local n, oldest, ot = 0, nil, nil
            for k, e in pairs(zt) do n = n + 1; if not ot or e.t < ot then oldest, ot = k, e.t end end
            if n >= VS.KEEP_ZONE_MAX and oldest then zt[oldest] = nil; if Z.where[oldest] == zone then Z.where[oldest] = nil end end
        end
        zt[from] = { pair = pair, free = free, t = now(), srv = srv }
        Z.where[from] = zone
    end
    -- presence from a player (only a notary keeps it); the game proves the sender, so nobody can place someone else
    function S:PresenceFrom(from, zoneS, rest)
        if not S.notary or Z.help == false then return end   -- (a keeper with Help others off keeps nothing)
        local zone = validZone(zoneS)
        local pair, free, srv = tostring(rest or ""):match("^([%d%-]+):([01]):?(%d*)$")
        srv = tonumber(srv)
        if srv and srv > 99999 then srv = nil end
        if not (zone and validPair(pair)) then return end
        if Z.lastFrom[from] and now() - Z.lastFrom[from] < 10 then return end   -- (more often than the client sends: flood)
        Z.lastFrom[from] = now()
        store(from, zone, pair, free == "1", srv)
    end
    -- the answer groups for a zone: { { pair, n, names } } (the asker left out)
    local function groupsFor(zone, asker)
        local zt = Z.dir[zone]
        local by, order = {}, {}
        for who, e in pairs(zt or {}) do
            if now() - e.t > VS.KEEP_LIVE then
                zt[who] = nil
                if Z.where[who] == zone then Z.where[who] = nil end
            elseif who ~= asker then
                local g = by[e.pair]
                if not g then g = { pair = e.pair, n = 0, free = {}, srv = {} }; by[e.pair] = g; order[#order + 1] = g end
                g.n = g.n + 1
                if e.free then g.free[#g.free + 1] = { who, e.t }; g.srv[who] = e.srv end
            end
        end
        table.sort(order, function(a, b) return a.pair < b.pair end)
        for _, g in ipairs(order) do
            table.sort(g.free, function(a, b) return a[2] > b[2] end)
            local names = {}
            for i = 1, math.min(#g.free, VS.KEEP_FREE) do names[i] = g.free[i][1] end
            g.names = names
            g.free = nil
        end
        return order
    end
    S.ZoneGroups = groupsFor
    -- an ask from a player: the groups in as few whispers as fit (each <= 255 bytes)
    function S:AskFrom(from, zoneS, nonce)
        if not S.notary or Z.help == false or VS.Quiet() then return end
        -- one ask per player per 20 s (Codex 12-26: one sender could use up the whole reply allowance)
        Z.askAt = Z.askAt or {}
        if Z.askAt[from] and now() - Z.askAt[from] < 20 then return end
        Z.askAt[from] = now()
        local zone = validZone(zoneS)
        if not (zone and type(nonce) == "string" and nonce:match("^%d+$") and #nonce <= 9) then return end
        local m = math.floor(time() / 60)
        if Z.replyMin ~= m then Z.replyMin, Z.replyN = m, 0 end
        local parts, cur = {}, {}
        local head = ("A|%d:%s:%%d:%%d|"):format(zone, nonce)
        local function size(list) return #head + 6 + #table.concat(list, ";") end
        for _, g in ipairs(groupsFor(zone, from)) do
            local named = {}
            for i, nm in ipairs(g.names) do named[i] = g.srv[nm] and (nm .. "@" .. g.srv[nm]) or nm end   -- (Name@server)
            local txt = ("%s~%d~%s"):format(g.pair, g.n, table.concat(named, ","))
            while #txt > 200 and #named > 0 do table.remove(named); txt = ("%s~%d~%s"):format(g.pair, g.n, table.concat(named, ",")) end
            cur[#cur + 1] = txt
            if size(cur) > 250 then table.remove(cur); parts[#parts + 1] = cur; cur = { txt } end
        end
        parts[#parts + 1] = cur
        while #parts > 8 do table.remove(parts) end   -- (an asker takes 8 parts at most: Codex 12-26)
        if Z.replyN + #parts > VS.KEEP_REPLY then return end   -- (over the cap: silent, the asker walks on)
        Z.replyN = Z.replyN + #parts
        for i, p in ipairs(parts) do S:Send(from, head:format(i, #parts) .. table.concat(p, ";"), 1) end
    end
    local function parseGroups(s)
        local out = {}
        for item in tostring(s or ""):gmatch("[^;]+") do
            local pair, n, names = item:match("^([%d%-]+)~(%d+)~(.*)$")
            n = tonumber(n)
            if validPair(pair) and n and n <= 999 then
                local list, srv = {}, {}
                for nm in names:gmatch("[^,]+") do
                    local bare, s = nm:match("^(.-)@(%d+)$")
                    if bare then nm = bare end
                    if #nm <= 48 and #list < VS.KEEP_FREE and nm ~= S.me then list[#list + 1] = nm; srv[nm] = tonumber(s) end
                end
                out[#out + 1] = { pair = pair, n = n, names = list, srv = srv }
            end
        end
        return out
    end
    -- An ask: a.order = keepers to try in turn; in a capital the first two are OPPOSITE in the ranking (1+3 or 2+4).
    -- Presence goes to two NEIGHBOURS (S:PresenceTo), so every player sits with exactly one of two opposite keepers:
    -- their two answers together are the whole city, counts added (12-26 test: one keeper held half of Orgrimmar and
    -- missed the only helper). A keeper that stays silent is replaced by the next; then counts can overlap: the larger is kept.
    local function finishAsk(nonce, a)
        Z.asks[nonce] = nil
        do   -- (diagnostics: what came back, from whom; live 12-26 "nobody free" puzzle)
            local sm = {}
            for _, groups in ipairs(a.got) do for _, g in ipairs(groups) do sm[#sm + 1] = ("%s:%d:%d"):format(g.pair, g.n, #g.names) end end
            S:Log("zask", a.zone .. " " .. table.concat(a.keepers, ","), table.concat(sm, " "))
        end
        if not a.cb then return end
        if #a.got == 0 then pcall(a.cb, nil, nil) return end
        local sum = a.opposite and #a.got == 2 and not a.swapped   -- (2 keepers of a capital both hold everyone: no adding, Codex 12-26)
        local by, order, seen = {}, {}, {}
        for _, groups in ipairs(a.got) do
            for _, g in ipairs(groups) do
                local m = by[g.pair]
                if not m then m = { pair = g.pair, n = 0, names = {}, srv = {} }; by[g.pair] = m; order[#order + 1] = m end
                for nm, s in pairs(g.srv or {}) do m.srv[nm] = s end
                m.n = sum and (m.n + g.n) or math.max(m.n, g.n)
                for _, nm in ipairs(g.names) do
                    if not seen[nm] and #m.names < 2 * VS.KEEP_FREE then seen[nm] = true; m.names[#m.names + 1] = nm end
                end
            end
        end
        pcall(a.cb, order, a.keepers)
    end
    -- ask keepers until `need` answers are in or on the way; none left and none waiting = done
    local function stepAsk(nonce, a)
        local waiting = 0
        for _ in pairs(a.wait) do waiting = waiting + 1 end
        while #a.got + waiting < a.need and a.next <= #a.order do
            local k = a.order[a.next]
            a.next = a.next + 1
            if a.next > a.need + 1 then a.swapped = true end   -- (a stand-in for a silent one)
            if k == S.me then
                a.got[#a.got + 1] = groupsFor(a.zone, S.me)   -- (we keep this zone ourselves: no whisper)
                a.keepers[#a.keepers + 1] = k
            elseif S:Send(k, ("Y|%d|%s"):format(a.zone, nonce), 1) then
                a.wait[k] = { deadline = now() + VS.KEEP_WAIT + 1, parts = {}, msg = ("Y|%d|%s"):format(a.zone, nonce) }
                waiting = waiting + 1
            end
        end
        if waiting == 0 and #a.got >= a.need and a.next <= #a.order and not a.extra then
            local any = false
            for _, groups in ipairs(a.got) do if #groups > 0 then any = true end end
            if not any then a.extra, a.need = true, a.need + 1; return stepAsk(nonce, a) end
        end
        if waiting == 0 and (#a.got >= a.need or a.next > #a.order) then finishAsk(nonce, a) end
    end
    function S:AnswerFrom(from, head, body)
        local zoneS, nonce, i, n = tostring(head or ""):match("^(%d+):(%d+):(%d+):(%d+)$")
        local a = nonce and Z.asks[nonce]
        local w = a and a.wait[from]
        i, n = tonumber(i), tonumber(n)
        if not (w and tonumber(zoneS) == a.zone and i and n and n >= 1 and n <= 8 and i >= 1 and i <= n) then return end
        w.n = n
        if not w.parts[i] then w.parts[i] = parseGroups(body) end
        local have = 0
        for _ in pairs(w.parts) do have = have + 1 end
        if have < n then w.deadline = now() + VS.KEEP_WAIT; return end   -- (more parts on the way)
        local all = {}
        for j = 1, n do for _, g in ipairs(w.parts[j] or {}) do all[#all + 1] = g end end
        a.wait[from] = nil
        a.got[#a.got + 1] = all
        a.keepers[#a.keepers + 1] = from
        stepAsk(nonce, a)
    end
    -- Ask the zone's keepers who's on which layer. cb(groups, keepers) once, groups = { { pair, n, names } }, or
    -- cb(nil) when no keeper answered. Returns false (cb never called) when there's no keeper to ask: use the old question.
    function S:ZoneAsk(zone, cb)
        zone = validZone(zone)
        if not (S.on and zone) or VS.Quiet() then return false end
        local ks, skipped = S:Keepers(zone)
        if #ks == 0 then return false end
        -- only ourselves and nobody connected (just after a reload): asking ourselves tells nothing (live 12-26)
        if #ks == 1 and ks[1] == S.me and S:Live() == 0 then return false end
        local s = hash(S.me or "", 99) % #ks
        local order = {}
        if #ks == 4 then
            for _, j in ipairs({ 0, 2, 1, 3 }) do order[#order + 1] = ks[(s + j) % 4 + 1] end
        else
            for j = 0, #ks - 1 do order[#order + 1] = ks[(s + j) % #ks + 1] end
        end
        local nonce = tostring(math.random(100000, 999999999))
        -- need: 2 opposite keepers of a full capital; every keeper in view of a capital that's short of some (a silent one
        -- splits the halves: test 27b); 1 elsewhere (both keepers hold everyone). Plus, anywhere, an empty answer while a
        -- keeper is left asks one more (a stand-in may not have the reports yet).
        -- (a stand-in among a capital's 4 breaks the opposite-pair cover: ask all of them, no adding, Codex 12-26)
        local opposite = (#ks == 4) and not skipped
        local need = opposite and 2 or (VS.CAPITALS[zone] and #ks or 1)
        local a = { zone = zone, cb = cb, order = order, next = 1, need = need, opposite = opposite, wait = {}, got = {}, keepers = {} }
        Z.asks[nonce] = a
        stepAsk(nonce, a)
        return true
    end
    -- the clock's part: our presence, and asks that timed out
    local zs = { zone = nil, since = 0, sent = 0, pair = nil, free = nil }
    local nextZone = 0
    function S:ZoneTick()
        -- a fight dropped queued asks: they end now with no answer (the layer engine asks the old way), no keeper blamed
        if S.askDropped then
            S.askDropped = nil
            for nonce, a in pairs(Z.asks) do
                local dropped = false
                for _, w in pairs(a.wait) do
                    local inQ = false
                    for _, j in ipairs(S.queue) do if j.msg == w.msg then inQ = true end end
                    if not inQ then dropped = true end
                end
                if dropped then Z.asks[nonce] = nil; if a.cb then pcall(a.cb, nil, nil) end end
            end
        end
        for nonce, a in pairs(Z.asks) do
            local late = false
            for k, w in pairs(a.wait) do
                if now() > w.deadline then
                    -- still waiting in our own queue (pacing, the minute cap): not the keeper's fault, give it time (Codex 12-26)
                    local inQ = false
                    for _, j in ipairs(S.queue) do if j.to == k and j.msg == w.msg then inQ = true end end
                    if inQ then w.deadline = now() + VS.KEEP_WAIT + 1
                    else a.wait[k] = nil; Z.silent[k] = now() + VS.KEEP_SILENT; late = true end
                end
            end
            if late then stepAsk(nonce, a) end
        end
        if now() < nextZone then return end
        nextZone = now() + 5
        if S.presenceDropped then S.presenceDropped = nil; zs.sent = 0 end   -- (a fight dropped our presence: send it again)
        if now() >= (Z.cleanAt or 0) then
            -- expired entries, empty zones, the reverse index and old ask times go (Codex 12-26: a sender cycling zones
            -- could fill the 200-zone cap with empty tables for good)
            Z.cleanAt = now() + 60
            for z, zt in pairs(Z.dir) do
                for who, e in pairs(zt) do if now() - e.t > VS.KEEP_LIVE then zt[who] = nil end end
                if not next(zt) then Z.dir[z] = nil end
            end
            for who, z in pairs(Z.where) do if not (Z.dir[z] and Z.dir[z][who]) then Z.where[who] = nil end end
            for who, t in pairs(Z.askAt or {}) do if now() - t > 60 then Z.askAt[who] = nil end end
        end
        for n, t in pairs(Z.silent) do if t < now() then Z.silent[n] = nil end end
        for n, t in pairs(Z.lastFrom) do if now() - t > 60 then Z.lastFrom[n] = nil end end
        -- what the layer engine says: zone, our layer's name there, Help others on, free right now
        local src = rawget(_G, "VoidLayerZoneSource")
        local ok, zone, pair, help, free = false, nil, nil, nil, nil
        if type(src) == "function" then ok, zone, pair, help, free = pcall(src) end
        -- (Help others: also the switch for keeping, the user 12-26; read whatever the zone: Codex 12-26)
        if ok and help ~= nil then Z.help = help and true or false end
        zone = ok and validZone(zone) or nil
        if zone ~= zs.zone then zs.zone, zs.since, zs.sent, zs.pair, zs.free = zone, now(), 0, nil, nil end
        -- Help others turned back on: tell the keepers again now (it waited for the 15-minute refresh, test 27b)
        if zone and help and zs.helpWas == false then zs.sent = 0 end
        if zone then zs.helpWas = help and true or false end
        if not (zone and validPair(pair) and help) or now() - zs.since < VS.KEEP_SETTLE then return end
        free = free and true or false
        -- (keepers that showed up since the last one count as a change too: just after a reload we only know ourselves,
        -- live 12-26, and the others would wait 15 minutes for us)
        local to = S:PresenceTo(zone)
        local toS = table.concat(to, ",")
        local due = zs.sent == 0 or now() - zs.sent >= VS.KEEP_REFRESH
            or ((pair ~= zs.pair or free ~= zs.free or toS ~= zs.to) and now() - zs.sent >= VS.KEEP_GAP)
        if not due then return end
        zs.sent, zs.pair, zs.free, zs.to = now(), pair, free, toS
        local srv = mySrv()
        S:Log("zpres", ("%d %s %d %s"):format(zone, pair, free and 1 or 0, tostring(srv)), toS)
        for _, k in ipairs(to) do
            if k == S.me then store(S.me, zone, pair, free, srv)
            else S:Send(k, ("Z|%d|%s:%d%s"):format(zone, pair, free and 1 or 0, srv and (":" .. srv) or ""), 2) end
        end
    end
    function S:ZoneLine()
        local n, z = 0, 0
        for _, zt in pairs(Z.dir) do z = z + 1; for _ in pairs(zt) do n = n + 1 end end
        local zone = zs.zone
        local ks = zone and S:Keepers(zone) or {}
        return ("zone keepers: this zone's %d (%s); holding %d players in %d zones"):format(#ks, table.concat(ks, ", "), n, z)
    end
    end   -- (PART E)

    -- ---------------- the clock ----------------
    local nextGossip = now() + math.random() * VS.GOSSIP_EVERY
    local wasQuiet = true
    -- looking for more of the swarm (fewer than VS.LIVE connected): 1 min, then 2, 4, 8, 15 at most; reset once connected
    local bootGap, nextBoot = 120, now() + 60   -- (the login timer makes the first try)
    local function seek(why)
        if S:Live() >= VS.LIVE then bootGap, nextBoot = 60, 0; return end
        if now() < nextBoot then return end
        S:Boot(why)
        nextBoot = now() + bootGap
        bootGap = math.min(bootGap * 2, 900)
    end
    -- after a loading screen, a fight or a dungeon: VS.SETTLE seconds before anything goes out (live 12-25: whispers
    -- sent the moment a dungeon was left all failed with "general error")
    S.settleUntil = now() + VS.SETTLE
    -- PART C (stage 1): the count as a line in the "Players online" box (PresenceBox), every 10 s, beside today's
    -- VoidNet line so the two can be compared. "dungeon" inside one (nothing counted there), "—" until a count exists.
    local nextShow = 0
    function S:ShowCount()
        local P = rawget(_G, "VoidPresence")
        if not (P and P.Set) then return end
        local c = S:Count()
        local inside = VS.Quiet() == "instance"
        P:Set("VoidNet12", "Swarm (test)", c and c.n or 0, false, (c ~= nil) and not inside, inside and "dungeon" or nil)
    end
    function S:Tick(dt)
        if not S.on then return end
        flushMinute()
        if S.founder and now() >= nextShow then nextShow = now() + 10; pcall(S.ShowCount, S) end   -- (the test line: founders only)
        local q = VS.Quiet()
        if q then
            if not wasQuiet then S.quietSince = now() end
            wasQuiet = true; S:DropQueue(); return
        end
        S:LedgerTick()   -- (signature work: out of fights and dungeons only, a little each frame)
        if wasQuiet then
            wasQuiet = false
            S.settleUntil = math.max(S.settleUntil or 0, now() + VS.SETTLE)
            S.quietFor = S.quietSince and (now() - S.quietSince) or 0
        end
        if now() < (S.settleUntil or 0) then return end
        pump(dt)
        pcall(S.ZoneTick, S)   -- (PART E: presence + ask timeouts; out of fights, dungeons and the settle time)
        if S.settleUntil then
            -- settled after a fight / dungeon / loading screen (or the login): find the swarm again if the book went stale
            S.settleUntil = nil
            S:Expire()
            seek("back")
            -- a notary back from over a minute of quiet (a dungeon, a long fight) ignored what other notaries sent it:
            -- "B|" tells them to send it everything again (at most once per 2 min; 12-25 review)
            if S.notary and (S.quietFor or 0) > 60 and now() - (S.backSaid or -1e9) > 120 then
                S.backSaid = now()
                for _, n in ipairs(S:Notaries()) do if n ~= S.me then S:Send(n, "B|", 2) end end
            end
            S.quietFor = 0
        end
        if now() >= nextGossip then
            nextGossip = now() + VS.GOSSIP_EVERY * (0.75 + math.random() * 0.5)
            S:Expire()
            local to = S:Random()
            if to then S:Send(to, note("G", S:List(to), S:Gone()), 2) end
            S:MaybeHeads(to)
            seek("low")
        end
        S:CountTick()
    end

    function S:LedgerLine()
        local nm, nb, nc = 0, 0, 0
        for _ in pairs(L.masters) do nm = nm + 1 end
        for _ in pairs(L.blocks) do nb = nb + 1 end
        for _ in pairs(L.cert) do nc = nc + 1 end
        local m = db.master
        local mine = type(m) == "table" and m.pub and (L.myId and ("master " .. L.myId .. (m.signedDay == today() and ", checked in today" or "")) or "master key made, not granted yet") or (L.jobs[1] and L.jobs[1].name == "keygen" and "making a master key" or "no master key")
        return ("ledger: %s; %d masters, %d check-ins held, %d notaries certified; %s; %d jobs"):format(VSIG and (VS.ROOT and "root set" or "no root yet") or "off (no VoidSig)", nm, nb, nc, mine, #L.jobs)
    end
    function S:Report()
        local tombs = 0
        for _ in pairs(S.tomb) do tombs = tombs + 1 end
        return {
            ("VoidNet12 v%d (stage 2): %s, me %s%s"):format(VERSION, S.on and "ON" or "off", tostring(S.me), S.founder and " (founder)" or ""),
            ("book %d names, %d fresh first-hand, %d gone; queue %d, sent this minute %d"):format(S:BookSize(), S:Live(), tombs, #S.queue, S.minuteN),
            ("count: %s (notary: %s, %d online)"):format(S:Count() and tostring(S:Count().n) or "none yet", S.notary and "yes" or "no", #S:Notaries()),
            S:LedgerLine(),
            S:ZoneLine(),
        }
    end
    return S
end

-- ---------------- start: the newest copy builds the one core ----------------
local function core()
    local have = rawget(_G, "VoidNet12Core")
    if have then return have end
    local best
    for _, c in ipairs(REG.list) do if not best or c.v > best.v then best = c end end
    local S = best.VS.Build()
    rawset(_G, "VoidNet12Core", S)
    return S
end
VS.Core = core

if not rawget(_G, "VoidNet12Frame") then
    local f = CreateFrame("Frame")
    rawset(_G, "VoidNet12Frame", f)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(VS.PREFIX) end
    f:RegisterEvent("PLAYER_LOGIN")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:RegisterEvent("PLAYER_LOGOUT")
    f:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
        if e == "PLAYER_LOGIN" then
            local S = core()
            if not S.on then return end   -- (not in stage 1: no clock, no log, nothing saved)
            S:Log("start", "on", S.me)
            C_Timer.After(5 + math.random() * 5, function() S:Boot("login") end)
            f:SetScript("OnUpdate", function(_, dt) S:Tick(dt) end)
            f:RegisterEvent("CHAT_MSG_SYSTEM")
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
        elseif e == "PLAYER_ENTERING_WORLD" then
            -- any loading screen (a portal, a boat, another continent): settle before sending again
            local S = rawget(_G, "VoidNet12Core")
            if S and S.on then S.settleUntil = math.max(S.settleUntil or 0, GetTime() + VS.SETTLE) end
        elseif e == "CHAT_MSG_SYSTEM" then
            local S = rawget(_G, "VoidNet12Core")
            if S and S.on then S:Bounced(a1) end   -- (the bookkeeping: once per line, whatever the chat filters do)
        elseif e == "PLAYER_LOGOUT" then
            local S = rawget(_G, "VoidNet12Core")
            if S and S.on then S:Save() end
        elseif e == "CHAT_MSG_ADDON" then
            if a1 ~= VS.PREFIX then return end
            local S = rawget(_G, "VoidNet12Core")
            if S then S:OnMessage(a2, a4, a3) end
        end
    end)
    -- hide our own bounces (only names we whispered in the last VS.HIDE_FOR seconds)
    if ChatFrame_AddMessageEventFilter then
        ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
            local S = rawget(_G, "VoidNet12Core")
            if S and S.on and S:Ours(msg) then return true end
            return false
        end)
    end
end
