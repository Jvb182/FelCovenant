local _, F = ...

F.health = {22105,22104,22103,19013,19012,9421,19011,19010,5510,19009,19008,5509,19007,19006,5511,19005,19004,5512}
F.soul = {22116,16896,16895,16893,16892,5232}
F.createHealth = {27230,11730,11729,5699,6202,6201}
F.createSoul = {27239,20757,20756,20755,20752,693}
F.drainSoul = {11675,8289,8288,1120}
F.armor = {28189,28176,11735,11734,11733,1086,706,696,687}
local soulAuras = {27240,20765,20764,20763,20762,20707}
local function public(v)
    return not issecretvalue or not issecretvalue(v)
end
F.public = public

function F.say(s)
    DEFAULT_CHAT_FRAME:AddMessage("|cffbc8affFel Covenant|r  " .. s)
end

function F.known(ids)
    local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell
    for _, id in ipairs(ids) do
        if known and known(id) then return C_Spell.GetSpellName(id) end
    end
end

function F.inventory(ids)
    local n, best, readable = 0, nil, true
    for _, id in ipairs(ids) do
        local qty = C_Item.GetItemCount(id)
        if not public(qty) or type(qty) ~= "number" then
            readable=false
        elseif qty > 0 then
            n = n + qty
            best = best or id
        end
    end
    return n, best, readable
end

-- Each click takes a fresh snapshot. The original excess is a hard upper
-- bound even if the client updates its item-count cache after the callback.
function F.trim(keep)
    if InCombatLockdown() then return F.say("Trim after combat.") end
    if GetCursorInfo() then return F.say("Empty your cursor first.") end
    local count = C_Item.GetItemCount(6265)
    if not public(count) or not count then return end
    local excess = math.max(count - keep, 0)
    local removed = 0
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if excess <= 0 then break end
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == 6265 and not info.isLocked and not GetCursorInfo() then
                local take = math.min(excess, info.stackCount)
                if take < info.stackCount then
                    C_Container.SplitContainerItem(bag, slot, take)
                else
                    C_Container.PickupContainerItem(bag, slot)
                end
                local kind, id = GetCursorInfo()
                if kind ~= "item" or id ~= 6265 then
                    if kind then ClearCursor() end
                    return F.say("Trim stopped. Check your bags.")
                end
                local ok = pcall(DeleteCursorItem)
                if not ok or GetCursorInfo() then
                    ClearCursor()
                    return F.say("The client stopped the trim. Check your bags.")
                end
                removed, excess = removed + take, excess - take
            end
        end
    end
    F.say(("Trimmed %d shard(s). Reserve %d."):format(removed, keep))
end

function F.fullName(unit)
    local name, realm = UnitFullName(unit)
    if not public(name) or not name or not public(realm) then return end
    return realm and realm ~= "" and name .. "-" .. realm or name
end

function F.roster()
    local members = {}
    local function add(unit)
        local name = F.fullName(unit)
        if name then members[name] = unit end
    end
    add("player")
    local raid = IsInRaid()
    for i = 1, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
        add((raid and "raid" or "party") .. i)
    end
    return members
end

function F.aura(unit, ids, filter)
    local api=C_UnitAuras
    if not api then return nil,false end
    local byID=unit=="player" and api.GetPlayerAuraBySpellID or api.GetUnitAuraBySpellID
    if byID then
        for _,id in ipairs(ids) do
            local ok,a
            if unit=="player" then ok,a=pcall(byID,id)
            else ok,a=pcall(byID,unit,id) end
            if not ok or not public(a) then return nil,false end
            if a then return a,true end
        end
    end
    local names,queried={},{}
    local byName=api.GetAuraDataBySpellName
    for _,id in ipairs(ids) do
        local name=C_Spell.GetSpellName(id)
        if public(name) and name then
            names[name]=true
            if byName and not queried[name] then
                queried[name]=true
                local ok,a=pcall(byName,unit,name,filter)
                if not ok or not public(a) then return nil,false end
                if a then return a,true end
            end
        end
    end
    local byIndex=api.GetAuraDataByIndex
    if byIndex then
        local wanted={}
        for _,id in ipairs(ids) do wanted[id]=true end
        for index=1,80 do
            local ok,a=pcall(byIndex,unit,index,filter)
            if not ok or not public(a) then return nil,false end
            if not a then return nil,true end
            if public(a.spellId) and wanted[a.spellId] then return a,true end
            if public(a.name) and names[a.name] then return a,true end
        end
        return nil,false
    end
    return nil,byID~=nil or next(queried)~=nil
end

function F.soulHolder(members,previous)
    local checkedPrevious=false
    for name,unit in pairs(members) do
        if UnitIsConnected(unit) and UnitIsVisible(unit) then
            local a,readable=F.aura(unit,soulAuras,"HELPFUL|PLAYER")
            if a and public(a.sourceUnit) and (a.sourceUnit=="player" or
                (a.sourceUnit and UnitIsUnit(a.sourceUnit,"player"))) then
                return name,public(a.expirationTime) and a.expirationTime or nil,false
            end
            if name==previous and readable and not a then checkedPrevious=true end
        end
    end
    return nil,nil,checkedPrevious
end

function F.isSoulApplication(spellID)
    if not public(spellID) or not spellID then return false end
    for _,id in ipairs(soulAuras) do if id==spellID then return true end end
    if C_Item.GetItemSpell then
        for _,id in ipairs(F.soul) do
            local _,castID=C_Item.GetItemSpell(id)
            if public(castID) and castID==spellID then return true end
        end
    end
    return false
end
function F.requester(members, sender, guid)
    if public(guid) and guid and guid~="" then
        for name,unit in pairs(members) do
            local id=UnitGUID(unit)
            if public(id) and id==guid then return name end
        end
        return
    end
    if not public(sender) or not sender then return end
    if members[sender] then return sender end
    local full=sender:gsub("%s+","-")
    if members[full] then return full end
    local short,realm=sender:match("^([^%-]+)%-(.+)$")
    if realm==GetNormalizedRealmName() and members[short] then return short end
end
