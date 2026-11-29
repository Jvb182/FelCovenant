local _,F=...
local art="Interface\\AddOns\\FelCovenant\\Art\\"

local function makeAlert(db,iconID,title,color)
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:SetSize(390,54)
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(false)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    local action=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
    action:SetSize(390,54)
    action:SetFrameStrata("DIALOG")
    action:RegisterForClicks("AnyDown","AnyUp")
    action:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2","ADD")
    action:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(self.tip or "Fel Covenant")
        GameTooltip:Show()
    end)
    action:SetScript("OnLeave",GameTooltip_Hide)
    action:Hide()
    frame.action=action

    local backdrop=frame:CreateTexture(nil,"BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetColorTexture(.035,.015,.055,.94)
    local glow=frame:CreateTexture(nil,"BORDER")
    glow:SetAllPoints()
    glow:SetColorTexture(color[1],color[2],color[3],.35)
    glow:SetBlendMode("ADD")
    local pulse=glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade=pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(.12)
    fade:SetToAlpha(.82)
    fade:SetDuration(.55)
    fade:SetSmoothing("IN_OUT")

    local stripe=frame:CreateTexture(nil,"ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(5)
    stripe:SetColorTexture(color[1],color[2],color[3],1)
    local top=frame:CreateTexture(nil,"ARTWORK")
    top:SetPoint("TOPLEFT",5,0)
    top:SetPoint("TOPRIGHT")
    top:SetHeight(2)
    top:SetColorTexture(color[1],color[2],color[3],.9)

    local rim=frame:CreateTexture(nil,"ARTWORK")
    rim:SetSize(49,49)
    rim:SetPoint("LEFT",6,0)
    rim:SetTexture(art.."FelRim")
    rim:SetVertexColor(color[1],color[2],color[3])
    rim:SetBlendMode("ADD")
    local icon=frame:CreateTexture(nil,"ARTWORK",nil,1)
    icon:SetSize(42,42)
    icon:SetPoint("CENTER",rim)
    F.paintIcon(icon,iconID,db.iconStyles[iconID])
    frame.icon=icon

    local heading=frame:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    heading:SetPoint("TOPLEFT",58,-7)
    heading:SetWidth(322)
    heading:SetJustifyH("LEFT")
    heading:SetWordWrap(false)
    heading:SetFont(STANDARD_TEXT_FONT,18,"OUTLINE")
    heading:SetTextColor(color[1],color[2],color[3])
    heading:SetShadowColor(0,0,0,1)
    heading:SetShadowOffset(2,-2)
    heading:SetText(title)
    frame.heading=heading

    local detail=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    detail:SetPoint("TOPLEFT",59,-33)
    detail:SetWidth(315)
    detail:SetJustifyH("LEFT")
    detail:SetWordWrap(false)
    detail:SetTextColor(1,.94,.86)
    detail:SetText("")
    frame.detail=detail

    frame:SetScript("OnShow",function() if not pulse:IsPlaying() then pulse:Play() end end)
    frame:SetScript("OnHide",function() pulse:Stop() end)
    frame:Hide()
    return frame
end

function F.buildResourceAlerts(db)
    local shards=makeAlert(db,1,"YOU'RE LOW ON SHARDS",{1,.22,.12})
    local health=makeAlert(db,2,"YOU DON'T HAVE A HEALTHSTONE",{.65,1,.18})
    local armor=makeAlert(db,4,"DEMON ARMOR IS MISSING",{.93,.46,.93})
    health.detail:SetText("CREATE A HEALTHSTONE TO KEEP READY")
    armor.detail:SetText("CAST YOUR ARMOR SPELL NOW")
    db.alertPositions=db.alertPositions or {}
    local unlocked=false
    local last={0,false,0,false,false,"Unlearned",nil,nil}
    local function place(frame,key,defaultY)
        local saved=db.alertPositions[key]
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",UIParent,"CENTER",saved and saved.x or 0,saved and saved.y or defaultY)
        if not InCombatLockdown() then
            frame.action:ClearAllPoints()
            frame.action:SetPoint("CENTER",UIParent,"CENTER",saved and saved.x or 0,saved and saved.y or defaultY)
        end
    end
    local function setAction(frame,spell,unit,active)
        if frame.actionSpell~=spell then
            frame.action:SetAttribute("type1",spell and "spell" or nil)
            frame.action:SetAttribute("spell1",spell)
            frame.action:SetAttribute("unit1",unit)
            frame.actionSpell=spell
        end
        frame.action.tip=spell and ("Click to cast "..spell) or "Spell not learned"
        frame.action:SetShown(active and spell and not unlocked and true or false)
    end
    local function remember(frame,key)
        local x,y=frame:GetCenter()
        local cx,cy=UIParent:GetCenter()
        if x and y and cx and cy then
            db.alertPositions[key]={x=x-cx,y=y-cy}
        end
    end
    for _,entry in ipairs({{shards,"shards"},{health,"health"},{armor,"armor"}}) do
        local frame,key=entry[1],entry[2]
        frame:SetScript("OnDragStart",function(self)
            if unlocked then self:StartMoving() end
        end)
        frame:SetScript("OnDragStop",function(self)
            self:StopMovingOrSizing()
            if unlocked then remember(self,key) end
        end)
    end
    place(shards,"shards",187)
    place(health,"health",125)
    place(armor,"armor",63)
    local function update(shardCount,shardsReadable,healthCount,healthReadable,healthKnown,armorState,drainSpell,armorSpell)
        last={shardCount,shardsReadable,healthCount,healthReadable,healthKnown,armorState,drainSpell,armorSpell}
        local combat=InCombatLockdown()
        local reserve=math.max(0,tonumber(db.keep) or 20)
        local low=db.screenShardAlert~=false and shardsReadable and shardCount<reserve
        local missing=db.screenHealthAlert==true and healthReadable and healthKnown and healthCount==0
        local unarmored=db.screenArmorAlert~=false and armorState=="Missing"
        local shardClick=drainSpell and (not combat or shards.action:IsShown())
        local healthClick=healthKnown and (not combat or health.action:IsShown())
        local armorClick=armorSpell and (not combat or armor.action:IsShown())
        if low then
            shards.heading:SetText(shardCount==0 and "OUT OF SOUL SHARDS" or "YOU'RE LOW ON SHARDS")
            shards.detail:SetText(("%d / %d SHARDS - %s"):format(shardCount,reserve,
                shardClick and "CLICK TO DRAIN SOUL" or drainSpell and "USE DRAIN SOUL" or "LEARN DRAIN SOUL"))
            F.paintIcon(shards.icon,1,db.iconStyles[1])
        end
        if missing then
            health.detail:SetText(healthClick and "CLICK TO CREATE A HEALTHSTONE" or "CREATE A HEALTHSTONE AFTER COMBAT")
            F.paintIcon(health.icon,2,db.iconStyles[2])
        end
        if unarmored then
            armor.detail:SetText(armorClick and ("CLICK TO CAST "..armorSpell) or "USE YOUR ARMOR SPELL")
            F.paintIcon(armor.icon,4,db.iconStyles[4])
        end
        if unlocked then
            if not low then shards.detail:SetText("DRAG TO POSITION - SHARD ALERT") end
            if not missing then health.detail:SetText("DRAG TO POSITION - HEALTHSTONE ALERT") end
            if not unarmored then armor.detail:SetText("DRAG TO POSITION - ARMOR ALERT") end
        end
        local staleShards=combat and shards.action:IsShown() and not low
        local staleHealth=combat and health.action:IsShown() and not missing
        local staleArmor=combat and armor.action:IsShown() and not unarmored
        if staleShards then shards.heading:SetText("SOUL SHARDS RESTORED") shards.detail:SetText("ACTION CLEARS AFTER COMBAT") end
        if staleHealth then health.heading:SetText("HEALTHSTONE RESTORED") health.detail:SetText("ACTION CLEARS AFTER COMBAT") end
        if staleArmor then armor.heading:SetText("ARMOR BUFF RESTORED") armor.detail:SetText("ACTION CLEARS AFTER COMBAT") end
        shards:SetAlpha(staleShards and .45 or 1)
        health:SetAlpha(staleHealth and .45 or 1)
        armor:SetAlpha(staleArmor and .45 or 1)
        shards:SetShown(unlocked or low or staleShards)
        health:SetShown(unlocked or missing or staleHealth)
        armor:SetShown(unlocked or unarmored or staleArmor)
        if not unlocked and not combat then
            local visible={}
            if low then visible[#visible+1]={shards,"shards"} end
            if missing then visible[#visible+1]={health,"health"} end
            if unarmored then visible[#visible+1]={armor,"armor"} end
            for i,entry in ipairs(visible) do
                place(entry[1],entry[2],125+(#visible+1-2*i)*31)
            end
        end
        if not combat then
            setAction(shards,drainSpell,"target",low)
            setAction(health,healthKnown,"player",missing)
            setAction(armor,armorSpell,"player",unarmored)
        end
    end
    local function setUnlocked(value)
        if value and InCombatLockdown() then return end
        unlocked=value and true or false
        if unlocked then
            place(shards,"shards",187)
            place(health,"health",125)
            place(armor,"armor",63)
        end
        shards:EnableMouse(unlocked)
        health:EnableMouse(unlocked)
        armor:EnableMouse(unlocked)
        update(unpack(last,1,8))
    end
    return update,setUnlocked
end
