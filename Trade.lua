local _, F = ...
local pending, generation, open = nil, 0, false
local staged

local function guid(unit)
    local v = UnitGUID(unit)
    if F.public(v) then return v end
end

local function slotState()
    for i = 1, 7 do
        local a, b = GetTradePlayerItemLink(i), GetTradeTargetItemLink(i)
        if not F.public(a) or not F.public(b) then return "wait" end
        if a or b then return "occupied" end
        local own,ownTexture=GetTradePlayerItemInfo(i)
        local other,otherTexture=GetTradeTargetItemInfo(i)
        if not F.public(own) or not F.public(other) or not F.public(ownTexture) or not F.public(otherTexture) then return "wait" end
        if own or other or ownTexture or otherTexture then return "occupied" end
    end
    local a, b = GetPlayerTradeMoney(), GetTargetTradeMoney()
    if not F.public(a) or not F.public(b) or a == nil or b == nil then return "wait" end
    return a == 0 and b == 0 and "empty" or "occupied"
end

local function findStone(level)
    local found = {}
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if F.public(info) and info and F.public(info.itemID) and info.itemID and
                F.public(info.isLocked) and not info.isLocked and F.public(info.stackCount) and info.stackCount and info.stackCount>0 then
                found[info.itemID]={bag,slot,info.stackCount}
            end
        end
    end
    for _, id in ipairs(F.health) do
        if found[id] then
            local _, _, _, _, required = C_Item.GetItemInfo(id)
            if not required then
                C_Item.RequestLoadItemDataByID(id)
                return nil, "wait"
            end
            if level >= required then return found[id], id end
        end
    end
end

local function verifyOffer()
    if not staged then return end
    local link=GetTradePlayerItemLink(1)
    if F.public(link) and type(link)=="string" and tonumber(link:match("item:(%d+)"))==staged then
        staged=nil
        F.say("Healthstone offered. Confirm in the trade window.")
    end
end

local function offer(wanted, version, attempt)
    if version ~= generation or not open or InCombatLockdown() then return end
    local partner = guid("npc")
    if partner and partner ~= wanted then return F.say("Trade partner changed. Click Give for this player.") end
    if GetCursorInfo() then return F.say("Empty your cursor, then click Give.") end
    local state = slotState()
    if state == "occupied" then return F.say("This trade already contains an offer.") end
    local level = UnitLevel("npc")
    local location, id
    if partner and state == "empty" and F.public(level) and level and level > 0 then
        location, id = findStone(level)
        if not location and id ~= "wait" then return F.say("No unlocked Healthstone this player can use.") end
    end
    if not location then
        if attempt >= 20 then return F.say("Trade details unavailable. Click Give to try again.") end
        C_Timer.After(.2, function() offer(wanted, version, attempt + 1) end)
        return
    end
    generation = generation + 1
    if location[3] > 1 then C_Container.SplitContainerItem(location[1], location[2], 1)
    else C_Container.PickupContainerItem(location[1], location[2]) end
    local kind, picked = GetCursorInfo()
    if kind ~= "item" or picked ~= id then
        if kind then ClearCursor() end
        return F.say("Healthstone pickup failed. Check your bags.")
    end
    staged=id
    local placedGeneration=generation
    local ok = pcall(ClickTradeButton, 1)
    if not ok or GetCursorInfo() then
        staged=nil
        ClearCursor()
        F.say("Place the Healthstone in the trade window manually.")
    else
        verifyOffer()
        C_Timer.After(2,function()
            if generation~=placedGeneration or not staged then return end
            verifyOffer()
            if staged then
                staged=nil
                F.say("Check your trade slot. If empty, click Give to retry.")
            end
        end)
    end
end

function F.give()
    if InCombatLockdown() then return F.say("Give a Healthstone after combat.") end
    if staged then return F.say("Waiting for the trade slot to update.") end
    if F.inventory(F.health) == 0 then return F.say("Create a Healthstone first.") end
    if GetCursorInfo() then return F.say("Empty your cursor first.") end
    generation = generation + 1
    pending = nil
    if open then
        local partner = guid("npc")
        if partner then offer(partner, generation, 1) else F.say("Waiting for trade partner. Click Give again.") end
        return
    end
    local target = guid("target")
    if not target or not UnitIsPlayer("target") or UnitIsUnit("target","player") or not UnitCanCooperate("player","target") then
        return F.say("Target a friendly player nearby, then click Give.")
    end
    pending = target
    local version = generation
    C_Timer.After(12, function()
        if generation == version and pending then pending = nil F.say("Trade did not open. Move closer and click Give.") end
    end)
    local beginTrade=InitiateTrade or (C_TradeInfo and C_TradeInfo.InitiateTrade)
    if not beginTrade or not pcall(beginTrade,"target") then
        pending=nil
        F.say("Open a trade with your target, then click Give.")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("TRADE_SHOW")
events:RegisterEvent("TRADE_CLOSED")
events:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event)
    if event=="TRADE_PLAYER_ITEM_CHANGED" then verifyOffer() return end
    staged=nil
    generation = generation + 1
    local wanted = pending
    pending = nil
    open = event == "TRADE_SHOW"
    if open and wanted then offer(wanted, generation, 1) end
end)
