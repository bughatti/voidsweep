----------------------------------------------------------------------
-- VoidSig: hash-based signatures for VoidNet12 stage 2 (signed counts, the ledger). 2026-12-25.
-- The Go twin is tools/internal/voidsig; tools/cmd/vsig-test checks both give the SAME bits, both ways.
--
--   H   HalfSipHash-2-4, 64-bit result, keyed (k0, k1): 32-bit words, what WoW's bit library does natively
--       (measured live 12-25: 22-27 us a hash in plain Lua)
--   F   one chain step: H over one 64-bit value; the key says which one-time key, chain and step
--   W-OTS (w = 256): a 64-bit digest = 8 digits + 2 checksum digits = 10 chains of up to 255 steps
--   Merkle tree of 2^h one-time keys: a signature = key index + 10 chain values + the path to the root
-- A 64-bit value is two numbers (hi, lo), each 0..2^32-1. Checking one signature costs ~1,300 hashes on average
-- (2,550 at most): VSIG.Verifier spreads it over frames so no frame takes long.
--
-- Copied as-is into each addon that carries it (source: wow-addons/_shared/VoidSig.lua).
----------------------------------------------------------------------
local _, ns = ...
local VSIG = {}
if ns then ns.VoidSig = VSIG end

local M32 = 4294967296
local BIT = rawget(_G, "bit")
local bxor, bor, band
if BIT and BIT.bxor then
    bxor = function(a, b) return BIT.bxor(a, b) % M32 end
    bor = function(a, b) return BIT.bor(a, b) % M32 end
    band = function(a, b) return BIT.band(a, b) % M32 end
else
    -- (no bit library: plain arithmetic, slow; the game always has one)
    local function op(a, b, f)
        local r, p = 0, 1
        for _ = 1, 32 do
            local x, y = a % 2, b % 2
            if f(x, y) then r = r + p end
            a, b, p = (a - x) / 2, (b - y) / 2, p * 2
        end
        return r
    end
    bxor = function(a, b) return op(a, b, function(x, y) return x ~= y end) end
    bor = function(a, b) return op(a, b, function(x, y) return x == 1 or y == 1 end) end
    band = function(a, b) return op(a, b, function(x, y) return x == 1 and y == 1 end) end
end
local floor = math.floor
local function add(a, b) return (a + b) % M32 end
local function rotl(x, n) return (x * 2 ^ n) % M32 + floor(x / 2 ^ (32 - n)) end

local function round(v0, v1, v2, v3)
    v0 = add(v0, v1); v1 = rotl(v1, 5); v1 = bxor(v1, v0); v0 = rotl(v0, 16)
    v2 = add(v2, v3); v3 = rotl(v3, 8); v3 = bxor(v3, v2)
    v0 = add(v0, v3); v3 = rotl(v3, 7); v3 = bxor(v3, v0)
    v2 = add(v2, v1); v1 = rotl(v1, 13); v1 = bxor(v1, v2); v2 = rotl(v2, 16)
    return v0, v1, v2, v3
end

-- H over a list of 32-bit little-endian words; nbytes = the message length (the last word may be partial)
local function Hwords(k0, k1, words, nbytes)
    local v0, v1, v2, v3 = k0, k1, bxor(0x6c796765, k0), bxor(0x74656462, k1)
    v1 = bxor(v1, 0xee)
    local full = floor(nbytes / 4)
    for i = 1, full do
        local m = words[i]
        v3 = bxor(v3, m)
        v0, v1, v2, v3 = round(v0, v1, v2, v3)
        v0, v1, v2, v3 = round(v0, v1, v2, v3)
        v0 = bxor(v0, m)
    end
    local b = (nbytes % 256) * 16777216
    if nbytes % 4 ~= 0 then b = b + (words[full + 1] % 16777216) end
    v3 = bxor(v3, b)
    v0, v1, v2, v3 = round(v0, v1, v2, v3)
    v0, v1, v2, v3 = round(v0, v1, v2, v3)
    v0 = bxor(v0, b)
    v2 = bxor(v2, 0xee)
    for _ = 1, 4 do v0, v1, v2, v3 = round(v0, v1, v2, v3) end
    local out0 = bxor(v1, v3)
    v1 = bxor(v1, 0xdd)
    for _ = 1, 4 do v0, v1, v2, v3 = round(v0, v1, v2, v3) end
    return out0, bxor(v1, v3)
end
VSIG.Hwords = Hwords

-- a string -> little-endian words
local function words(s)
    local w, n = {}, #s
    for i = 1, n, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        w[#w + 1] = (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
    end
    return w, n
end
function VSIG.H(k0, k1, s) local w, n = words(s); return Hwords(k0, k1, w, n) end

local W2, W4 = {}, {}
local function H2(k0, k1, hi, lo) W2[1], W2[2] = hi, lo; return Hwords(k0, k1, W2, 8) end
local function H4(k0, k1, ahi, alo, bhi, blo) W4[1], W4[2], W4[3], W4[4] = ahi, alo, bhi, blo; return Hwords(k0, k1, W4, 16) end
VSIG.H2, VSIG.H4 = H2, H4

local TAG_CHAIN, TAG_SECRET, TAG_LEAF, TAG_NODE, TAG_MSG = 0x43484149, 0x53454352, 0x4c454146, 0x4e4f4445, 0x4d534721
local CHAINS = 10
VSIG.CHAINS = CHAINS
-- limits (Codex Astra 12-25): one whisper a message; tree height 0..16 (the 16-bit key / index fields)
VSIG.MAX_MSG, VSIG.MAX_HEIGHT = 255, 16

-- pub = a signer's PUBLIC seed { hi, lo }: mixed into every chain step, leaf and node, so each signer's hashes are
-- its own targets (without it a forger could aim at every signer's published values at once; XMSS does the same)
local function F(hi, lo, P, keyID, c, step)
    return H2(bxor(TAG_CHAIN, P[1]), bxor(keyID * 65536 + c * 256 + step, P[2]), hi, lo)
end
local function chain(hi, lo, P, keyID, c, from, to)
    for s = from, to - 1 do hi, lo = F(hi, lo, P, keyID, c, s) end
    return hi, lo
end
VSIG.Chain = chain

function VSIG.Secret(seedHi, seedLo, keyID, c)
    return H2(bxor(TAG_SECRET, seedHi), bxor(keyID * 256 + c, seedLo), keyID, c)
end

-- the 8 bytes of a digest (hi word's top byte first) + the checksum in 2 base-256 digits
function VSIG.Digits(hi, lo)
    local d, sum = {}, 0
    for i = 0, 3 do
        d[i + 1] = floor(hi / 2 ^ (24 - 8 * i)) % 256
        d[i + 5] = floor(lo / 2 ^ (24 - 8 * i)) % 256
    end
    for i = 1, 8 do sum = sum + 255 - d[i] end
    d[9], d[10] = floor(sum / 256), sum % 256
    return d
end

local LW = {}
function VSIG.LeafOf(ends, P, keyID)   -- ends = { hi1, lo1, hi2, lo2, ... } (20 numbers)
    for i = 1, 2 * CHAINS do LW[i] = ends[i] end
    return Hwords(bxor(TAG_LEAF, P[1]), bxor(keyID, P[2]), LW, 8 * CHAINS)
end
function VSIG.Node(P, level, index, lhi, llo, rhi, rlo)
    return H4(bxor(TAG_NODE, P[1]), bxor(level * 65536 + index, P[2]), lhi, llo, rhi, rlo)
end
function VSIG.Digest(msg, rootLo) return VSIG.H(TAG_MSG, rootLo, msg) end

function VSIG.RootFrom(P, hi, lo, i, path)   -- path = { hi1, lo1, ... } (2 numbers a level)
    for lv = 1, #path / 2 do
        local shi, slo = path[2 * lv - 1], path[2 * lv]
        if i % 2 == 0 then hi, lo = VSIG.Node(P, lv, floor(i / 2), hi, lo, shi, slo)
        else hi, lo = VSIG.Node(P, lv, floor(i / 2), shi, slo, hi, lo) end
        i = floor(i / 2)
    end
    return hi, lo
end

-- signing (a notary / master): sig = { key = keyID, vals = { 20 numbers }, path = { 2h numbers } }
function VSIG.PublicLeaf(seedHi, seedLo, P, keyID)
    local ends = {}
    for c = 0, CHAINS - 1 do
        local shi, slo = VSIG.Secret(seedHi, seedLo, keyID, c)
        ends[2 * c + 1], ends[2 * c + 2] = chain(shi, slo, P, keyID, c, 0, 255)
    end
    return VSIG.LeafOf(ends, P, keyID)
end
-- tree.levels[0] = leaves { hi, lo, hi, lo, ... }, ..., tree.levels[h] = { rootHi, rootLo }; leaves may be given
-- (built earlier, a few per frame)
function VSIG.BuildTree(seedHi, seedLo, P, h, leaves)
    assert(type(h) == "number" and h >= 0 and h <= VSIG.MAX_HEIGHT and h == floor(h), "VoidSig: tree height out of range")
    local t = { h = h, P = P, levels = {} }
    t.levels[0] = leaves or {}
    if not leaves then
        for i = 0, 2 ^ h - 1 do
            local hi, lo = VSIG.PublicLeaf(seedHi, seedLo, P, i)
            t.levels[0][2 * i + 1], t.levels[0][2 * i + 2] = hi, lo
        end
    end
    for lv = 1, h do
        local prev, cur = t.levels[lv - 1], {}
        for i = 0, #prev / 4 - 1 do
            cur[2 * i + 1], cur[2 * i + 2] = VSIG.Node(P, lv, i, prev[4 * i + 1], prev[4 * i + 2], prev[4 * i + 3], prev[4 * i + 4])
        end
        t.levels[lv] = cur
    end
    t.rootHi, t.rootLo = t.levels[h][1], t.levels[h][2]
    return t
end
function VSIG.Path(t, i)
    local p = {}
    for lv = 0, t.h - 1 do
        local sib = (i % 2 == 0) and i + 1 or i - 1
        p[#p + 1], p[#p + 2] = t.levels[lv][2 * sib + 1], t.levels[lv][2 * sib + 2]
        i = floor(i / 2)
    end
    return p
end
function VSIG.Sign(seedHi, seedLo, t, keyID, msg)
    assert(type(msg) == "string" and #msg <= VSIG.MAX_MSG, "VoidSig: message over 255 bytes")
    assert(type(keyID) == "number" and keyID >= 0 and keyID < 2 ^ t.h and keyID == floor(keyID), "VoidSig: key out of range")
    local dg = VSIG.Digits(VSIG.Digest(msg, t.rootLo))
    local vals = {}
    for c = 0, CHAINS - 1 do
        local shi, slo = VSIG.Secret(seedHi, seedLo, keyID, c)
        vals[2 * c + 1], vals[2 * c + 2] = chain(shi, slo, t.P, keyID, c, 0, dg[c + 1])
    end
    return { key = keyID, vals = vals, path = VSIG.Path(t, keyID) }
end

-- a 32-bit word: a whole number 0..2^32-1 (not a string, NaN, fraction or out of range)
local function word(x) return type(x) == "number" and x == x and x >= 0 and x < M32 and x == floor(x) end
-- Codex Astra 12-25: everything checked BEFORE any hashing; malformed = false, never an error
function VSIG.WellFormed(rootHi, rootLo, P, h, msg, sig)
    if not (word(rootHi) and word(rootLo) and type(P) == "table" and word(P[1]) and word(P[2])) then return false end
    if type(h) ~= "number" or h ~= floor(h) or h < 0 or h > VSIG.MAX_HEIGHT then return false end
    if type(msg) ~= "string" or #msg > VSIG.MAX_MSG then return false end
    if type(sig) ~= "table" or type(sig.vals) ~= "table" or type(sig.path) ~= "table" then return false end
    local k = sig.key
    if type(k) ~= "number" or k ~= k or k ~= floor(k) or k < 0 or k >= 2 ^ h then return false end
    for i = 1, 2 * CHAINS do if not word(sig.vals[i]) then return false end end
    if sig.vals[2 * CHAINS + 1] ~= nil then return false end
    for i = 1, 2 * h do if not word(sig.path[i]) then return false end end
    if sig.path[2 * h + 1] ~= nil then return false end
    return true
end

-- checking: Verify at once (tools, tests), or Verifier: a step function to call each frame with a hash budget; it
-- returns nil while working, then true / false (kept: calling it again after the end does no more work). Every hash
-- counts against the budget: the chain steps, the leaf and each node of the path (Codex Astra 12-25)
function VSIG.Verify(rootHi, rootLo, P, h, msg, sig)
    local v = VSIG.Verifier(rootHi, rootLo, P, h, msg, sig)
    local r
    repeat r = v(1e9) until r ~= nil
    return r
end
function VSIG.Verifier(rootHi, rootLo, P, h, msg, sig)
    if not VSIG.WellFormed(rootHi, rootLo, P, h, msg, sig) then return function() return false end end
    local dg   -- (the message digest: the first budgeted hash, Codex Astra 2nd review)
    local ends, c, s, lv, idx, result = {}, 0, nil, nil, sig.key, nil
    local hi, lo
    return function(budget)
        if result ~= nil then return result end
        if not dg then
            if budget <= 0 then return nil end
            dg, budget = VSIG.Digits(VSIG.Digest(msg, rootLo)), budget - 1
        end
        while c < CHAINS do
            if not s then s = dg[c + 1]; hi, lo = sig.vals[2 * c + 1], sig.vals[2 * c + 2] end
            while s < 255 do
                if budget <= 0 then return nil end
                hi, lo = F(hi, lo, P, sig.key, c, s)
                s, budget = s + 1, budget - 1
            end
            ends[2 * c + 1], ends[2 * c + 2] = hi, lo
            c, s = c + 1, nil
        end
        if not lv then
            if budget <= 0 then return nil end
            hi, lo = VSIG.LeafOf(ends, P, sig.key)
            lv, budget = 1, budget - 1
        end
        while lv <= h do
            if budget <= 0 then return nil end
            local shi, slo = sig.path[2 * lv - 1], sig.path[2 * lv]
            if idx % 2 == 0 then hi, lo = VSIG.Node(P, lv, floor(idx / 2), hi, lo, shi, slo)
            else hi, lo = VSIG.Node(P, lv, floor(idx / 2), shi, slo, hi, lo) end
            idx, lv, budget = floor(idx / 2), lv + 1, budget - 1
        end
        result = (hi == rootHi and lo == rootLo)
        return result
    end
end

-- ---------------- text forms (2026-12-26: the ledger sends keys and signatures in whispers) ----------------
-- A 32-bit word = 6 characters of B64 (big end first; the first one is 0..15). A public key = P hi, P lo, root hi,
-- root lo (24 characters) + "." + the tree height: "AbCdEf...xyz.8". A signature = the key index in 3 characters + the
-- 10 chain values + the path (6 characters a word): 3 + 120 + 12h characters (h = 8: 219, one whisper).
-- No ':' ';' '|' or spaces in either, so they sit inside our messages as they are. The Go twin has the same.
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64I = {}
for i = 1, 64 do B64I[B64:byte(i)] = i - 1 end
VSIG.B64 = B64
local function encWord(x, n)
    local out = {}
    for i = n, 1, -1 do
        local d = x % 64
        out[i] = B64:sub(d + 1, d + 1)
        x = floor(x / 64)
    end
    return table.concat(out)
end
-- n characters at position at -> a number, or nil (a character outside B64, or a word over 2^32 - 1)
local function decWord(s, at, n)
    local x = 0
    for i = at, at + n - 1 do
        local d = B64I[s:byte(i) or 0]
        if not d then return nil end
        x = x * 64 + d
    end
    if n == 6 and x >= M32 then return nil end
    return x
end
function VSIG.EncodeWord(x) return encWord(x, 6) end
function VSIG.DecodeWord(s, at) return decWord(s, at or 1, 6) end
-- a 64-bit value (hi, lo) -> 12 characters
function VSIG.Encode64(hi, lo) return encWord(hi, 6) .. encWord(lo, 6) end

function VSIG.KeyString(P, rootHi, rootLo, h)
    return encWord(P[1], 6) .. encWord(P[2], 6) .. encWord(rootHi, 6) .. encWord(rootLo, 6) .. "." .. h
end
-- "...24 chars...h" -> { P = { hi, lo }, rootHi, rootLo, h } or nil
function VSIG.ParseKey(s)
    if type(s) ~= "string" then return nil end
    local body, hs = s:match("^([%w+/]+)%.(%d%d?)$")
    local h = tonumber(hs)
    if not body or #body ~= 24 or not h or tostring(h) ~= hs or h > VSIG.MAX_HEIGHT then return nil end
    local a, b, c, d = decWord(body, 1, 6), decWord(body, 7, 6), decWord(body, 13, 6), decWord(body, 19, 6)
    if not (a and b and c and d) then return nil end
    return { P = { a, b }, rootHi = c, rootLo = d, h = h }
end

function VSIG.EncodeSig(sig, h)
    local out = { encWord(sig.key, 3) }
    for i = 1, 2 * CHAINS do out[#out + 1] = encWord(sig.vals[i], 6) end
    for i = 1, 2 * h do out[#out + 1] = encWord(sig.path[i], 6) end
    return table.concat(out)
end
-- the text form for a tree of height h -> { key, vals, path } or nil (wrong length or characters)
function VSIG.DecodeSig(s, h)
    if type(s) ~= "string" or type(h) ~= "number" or h < 0 or h > VSIG.MAX_HEIGHT or h ~= floor(h) then return nil end
    if #s ~= 3 + 6 * (2 * CHAINS + 2 * h) then return nil end
    local key = decWord(s, 1, 3)
    if not key or key >= 2 ^ h then return nil end
    local vals, path, at = {}, {}, 4
    for i = 1, 2 * CHAINS do vals[i] = decWord(s, at, 6); at = at + 6; if not vals[i] then return nil end end
    for i = 1, 2 * h do path[i] = decWord(s, at, 6); at = at + 6; if not path[i] then return nil end end
    return { key = key, vals = vals, path = path }
end
