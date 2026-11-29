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
    frame.defaultTitle=title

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
    local health=makeAlert(db,2,"YOU HAVE NO HEALTHSTONE",{.65,1,.18})
    local armor=makeAlert(db,4,"DEMON ARMOR IS MISSING",{.93,.46,.93})
    local order={{armor,"armor"},{shards,"shards"},{health,"health"}}
    if type(db.alertStack)~="table" then
        local top
        if type(db.alertPositions)=="table" then
            for _,entry in ipairs(order) do
                local saved=db.alertPositions[entry[2]]
                if type(saved)=="table" and type(saved.y)=="number"
                    and (not top or saved.y>top.y) then top=saved end
            end
        end
        db.alertStack={x=top and top.x or 0,y=top and top.y or 125}
    end
    local stack=CreateFrame("Frame",nil,UIParent)
    local function alertScale()
        local value=tonumber(db.alertSize) or 100
        return math.max(65,math.min(160,value))/100
    end
    local scale=alertScale()
    stack:SetSize(390*scale,54*scale)
    stack:SetMovable(true)
    stack:SetClampedToScreen(true)
    stack:SetPoint("CENTER",UIParent,"CENTER",
        tonumber(db.alertStack.x) or 0,tonumber(db.alertStack.y) or 125)
    local unlocked=false
    local last={0,false,0,false,false,"Unlearned",nil,nil}
    local slots={}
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
    local function remember()
        local x,y=stack:GetCenter()
        local cx,cy=UIParent:GetCenter()
        if x and y and cx and cy then db.alertStack.x,db.alertStack.y=x-cx,y-cy end
    end
    for _,entry in ipairs(order) do
        local frame=entry[1]
        frame.row=CreateFrame("Frame",nil,UIParent)
        frame.row:SetSize(1,1)
        frame:SetScript("OnDragStart",function()
            if unlocked and not InCombatLockdown() then stack:StartMoving() end
        end)
        frame:SetScript("OnDragStop",function()
            stack:StopMovingOrSizing()
            if unlocked then remember() end
        end)
    end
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
            for _,entry in ipairs(order) do
                entry[1].heading:SetText(entry[1].defaultTitle)
                entry[1].detail:SetText("DRAG TO MOVE THE WHOLE STACK")
            end
        end
        local active={[armor]=unarmored,[shards]=low,[health]=missing}
        if not combat then
            slots={}
            for _,entry in ipairs(order) do
                if unlocked or active[entry[1]] then slots[#slots+1]=entry end
            end
        else
            for _,entry in ipairs(order) do
                if active[entry[1]] then
                    local found=false
                    for _,slot in ipairs(slots) do
                        if slot[1]==entry[1] then found=true break end
                    end
                    if not found then slots[#slots+1]=entry end
                end
            end
        end
        local shown={}
        local x,y=stack:GetCenter()
        local cx,cy=UIParent:GetCenter()
        for i,entry in ipairs(slots) do
            local frame=entry[1]
            shown[frame]=true
            local stale=not unlocked and not active[frame]
            frame.row:ClearAllPoints()
            frame.row:SetPoint("CENTER",stack,"CENTER",0,-(i-1)*60*scale)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER",frame.row,"CENTER")
            if stale then
                frame.heading:SetText(frame==armor and "ARMOR BUFF RESTORED"
                    or frame==shards and "SOUL SHARDS RESTORED" or "HEALTHSTONE RESTORED")
                frame.detail:SetText("ACTION CLEARS AFTER COMBAT")
            end
            frame:SetAlpha(stale and .45 or 1)
            frame:Show()
            if not combat and x and y and cx and cy then
                frame.action:ClearAllPoints()
                frame.action:SetPoint("CENTER",UIParent,"CENTER",x-cx,y-cy-(i-1)*60*scale)
            end
        end
        for _,entry in ipairs(order) do
            if not shown[entry[1]] then entry[1]:Hide() end
        end
        if not combat then
            setAction(shards,drainSpell,"target",low)
            setAction(health,healthKnown,"player",missing)
            setAction(armor,armorSpell,"player",unarmored)
        end
    end
    local function setUnlocked(value)
        if value and InCombatLockdown() then return end
        if not value and unlocked and InCombatLockdown() then slots={} end
        unlocked=value and true or false
        shards:EnableMouse(unlocked)
        health:EnableMouse(unlocked)
        armor:EnableMouse(unlocked)
        update(unpack(last,1,8))
    end
    local function setSize()
        if InCombatLockdown() then return end
        scale=alertScale()
        stack:SetSize(390*scale,54*scale)
        for _,entry in ipairs(order) do
            entry[1]:SetScale(scale)
            entry[1].action:SetSize(390*scale,54*scale)
        end
        update(unpack(last,1,8))
    end
    setSize()
    return update,setUnlocked,setSize
end
