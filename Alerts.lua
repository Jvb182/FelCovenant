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
    local last={0,false,0,false,false,"Unlearned"}
    local function place(frame,key,defaultY)
        local saved=db.alertPositions[key]
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",UIParent,"CENTER",saved and saved.x or 0,saved and saved.y or defaultY)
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
    local function update(shardCount,shardsReadable,healthCount,healthReadable,healthKnown,armorState)
        last={shardCount,shardsReadable,healthCount,healthReadable,healthKnown,armorState}
        local reserve=math.max(0,tonumber(db.keep) or 20)
        local low=db.screenShardAlert~=false and shardsReadable and shardCount<reserve
        local missing=db.screenHealthAlert==true and healthReadable and healthKnown and healthCount==0
        local unarmored=db.screenArmorAlert~=false and armorState=="Missing"
        if low then
            shards.heading:SetText(shardCount==0 and "OUT OF SOUL SHARDS" or "YOU'RE LOW ON SHARDS")
            shards.detail:SetText(("%d / %d SHARDS - COLLECT MORE"):format(shardCount,reserve))
            F.paintIcon(shards.icon,1,db.iconStyles[1])
        end
        if missing then
            health.detail:SetText("CREATE A HEALTHSTONE TO KEEP READY")
            F.paintIcon(health.icon,2,db.iconStyles[2])
        end
        if unarmored then
            armor.detail:SetText("CAST YOUR ARMOR SPELL NOW")
            F.paintIcon(armor.icon,4,db.iconStyles[4])
        end
        if unlocked then
            if not low then shards.detail:SetText("DRAG TO POSITION - SHARD ALERT") end
            if not missing then health.detail:SetText("DRAG TO POSITION - HEALTHSTONE ALERT") end
            if not unarmored then armor.detail:SetText("DRAG TO POSITION - ARMOR ALERT") end
        end
        shards:SetShown(unlocked or low)
        health:SetShown(unlocked or missing)
        armor:SetShown(unlocked or unarmored)
        if not unlocked then
            local visible={}
            if low then visible[#visible+1]={shards,"shards"} end
            if missing then visible[#visible+1]={health,"health"} end
            if unarmored then visible[#visible+1]={armor,"armor"} end
            for i,entry in ipairs(visible) do
                place(entry[1],entry[2],125+(#visible+1-2*i)*31)
            end
        end
    end
    local function setUnlocked(value)
        unlocked=value and true or false
        if unlocked then
            place(shards,"shards",187)
            place(health,"health",125)
            place(armor,"armor",63)
        end
        shards:EnableMouse(unlocked)
        health:EnableMouse(unlocked)
        armor:EnableMouse(unlocked)
        update(unpack(last))
    end
    return update,setUnlocked
end
