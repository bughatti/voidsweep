----------------------------------------------------------------------
-- VoidSweep 1.0: a stub. Treasures & camps moved into VoidLayer (the VoidLayer grouping, 2026-12-30: "combining = one
-- real addon"). This addon runs nothing; it only keeps VoidSweep's saved data (VoidSweepDB, VoidSweepCharDB) loadable.
-- VoidLayer lists it in OptionalDeps, so it loads first and VoidLayer takes that data over while VoidLayer loads
-- (VoidLayer\Parts.lua), once per account and once per character. VoidLayer stands its copy down only for VoidSweep
-- versions before 1.
----------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    local P = _G.VoidLayerParts
    if not (P and P.PART_INSIDE and P.PART_INSIDE.sweep) then
        print("|cff00c7ffVoidSweep|r: treasures and camps are part of |cff00c7ffVoidLayer|r now (0.7 or newer). Install, update or turn on VoidLayer to get them back; your data waits here until then.")
    elseif P.sweepHandedOver then
        C_Timer.After(8, function()
            print("|cff00c7ffVoidSweep|r: your treasure data (chests, rares, camps you've seen) is in |cff00c7ffVoidLayer|r now. Keep VoidSweep installed until each character that used it has logged in once: their own settings move over then.")
        end)
    end
end)
