local _, F = ...
local _, class = UnitClass("player")
if class ~= "WARLOCK" then return end
local db, bar, refresh, settings, applyLayout, setAlertsUnlocked, setAlertSize
local sectionNames={"Soul Shards","Healthstone","Soulstone","Demon Armor","Summon","Unending Breath","Firestone","Spellstone"}
local function iconTipsOff(owner)
    return db.iconTooltips==false and owner and owner.felCovenantCompactIcon
end

local function sectionShown(name)
    return db.hiddenSections[name]~=true
end
local art = "Interface\\AddOns\\FelCovenant\\Art\\"
local themes={
    {name="Shadow",base={.047,.028,.069},button={.16,.10,.22},edge={.61,.36,.79}},
    {name="Felfire",base={.018,.058,.034},button={.075,.19,.10},edge={.48,.85,.24}},
    {name="Hellfire",base={.079,.029,.020},button={.235,.085,.044},edge={.97,.42,.20}}
}
local surfaces={}
local function surface(texture,role)
    surfaces[#surfaces+1]={texture=texture,role=role}
end
local function appearance()
    local theme=themes[db.theme] or themes[1]
    local alpha=(db.barOpacity or 96)/100
    for _,s in ipairs(surfaces) do
        local c=theme[s.role]
        s.texture:SetColorTexture(c[1],c[2],c[3],alpha)
    end
    if not InCombatLockdown() then bar:SetScale((db.barSize or 100)/100) end
end
local function fill(parent, layer, r,g,b,a)
    local t = parent:CreateTexture(nil,layer)
    t:SetColorTexture(r,g,b,a or 1)
    return t
end
local function label(parent, font, text, x, y)
    local f = parent:CreateFontString(nil,"OVERLAY",font)
    f:SetPoint("TOPLEFT",x,y)
    f:SetText(text)
    return f
end
local function section(x, title, icon, rgb)
    local panel = CreateFrame("Frame",nil,bar)
    panel:SetPoint("TOPLEFT",x,0)
    panel:SetSize(147,68)
    local line = fill(panel,"ARTWORK",unpack(rgb))
    line:SetPoint("TOPLEFT",1,-1)
    line:SetSize(145,2)
    local image = panel:CreateTexture(nil,"ARTWORK")
    panel.iconTexture=icon
    panel.image=image
    image:SetTexture(icon)
    image:SetTexCoord(.08,.92,.08,.92)
    image:SetPoint("TOPLEFT",7,-9)
    image:SetSize(27,27)
    label(panel,"GameFontNormalSmall",title,40,-7):SetTextColor(unpack(rgb))
    panel.value = label(panel,"GameFontHighlightSmall","",40,-22)
    panel.value:SetWidth(102)
    panel.value:SetJustifyH("LEFT")
    panel.value:SetWordWrap(false)
    return panel
end

local function button(parent,x,w,title,tip,onClick)
    local b = CreateFrame("Button",nil,parent,not onClick and "SecureActionButtonTemplate" or nil)
    b:SetPoint("BOTTOMLEFT",x,5)
    b:SetSize(w,22)
    local background=fill(b,"BACKGROUND",.16,.10,.22)
    background:SetAllPoints()
    if parent~=settings then surface(background,"button") end
    b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2","ADD")
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetText(title)
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(self:GetText())
        GameTooltip:AddLine(tip,.85,.82,.90,true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",GameTooltip_Hide)
    if onClick then b:SetScript("OnClick",onClick)
    else b:RegisterForClicks("AnyDown","AnyUp") end
    return b
end

local function position()
    local p = db.stoneBar
    bar:ClearAllPoints()
    bar:SetPoint("CENTER",UIParent,"CENTER",p.x or 0,p.y or -165)
end

local breathIDs = {5697}
local breathButton, breathSpell, breathBuff, breathReadable
local function drawBreath()
    local swimming=IsSwimming()
    local needed=breathSpell and breathReadable and not breathBuff and F.public(swimming) and swimming
    if needed then
        breathButton.alert:Show()
        if not breathButton.pulse:IsPlaying() then breathButton.pulse:Play() end
    else
        breathButton.pulse:Stop()
        breathButton.alert:Hide()
    end
end

local function updateBreath()
    if not InCombatLockdown() then
        local spell=F.known(breathIDs)
        if spell~=breathSpell then
            breathButton:SetAttribute("spell1",spell)
            breathSpell=spell
        end
        breathButton.image:SetDesaturated(not spell)
    end
    local aura,readable=F.aura("player",breathIDs,"HELPFUL")
    breathBuff,breathReadable=aura~=nil,readable
    drawBreath()
end

local function buildBreath()
    breathButton = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    breathButton:Hide()
    breathButton:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 4)
    breathButton:SetSize(123, 28)
    breathButton:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    breathButton:SetAttribute("type1", "spell")
    breathButton:SetAttribute("unit", "player")
    local bg = fill(breathButton, "BACKGROUND", .06, .035, .10, .94)
    bg:SetAllPoints()
    surface(bg, "base")
    local icon = breathButton:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\Spell_Shadow_DemonBreath")
    icon:SetTexCoord(.08,.92,.08,.92)
    icon:SetSize(24,24)
    icon:SetPoint("LEFT",2,0)
    breathButton.image=icon
    breathButton.bg=bg
    breathButton.caption=label(breathButton, "GameFontHighlightSmall", "Unending Breath", 31, -8)
    breathButton:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    local rim=breathButton:CreateTexture(nil,"BACKGROUND",nil,1)
    rim:SetPoint("CENTER",icon)
    rim:SetSize(40,40)
    rim:SetTexture(art.."FelRim")
    rim:SetVertexColor(.27,.73,1)
    rim:SetBlendMode("ADD")
    breathButton.rim=rim
    local alert=breathButton:CreateTexture(nil,"OVERLAY")
    alert:SetPoint("TOPLEFT",icon,"TOPLEFT",-3,3)
    alert:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",3,-3)
    alert:SetTexture(art.."FelRim")
    alert:SetVertexColor(.50,.95,1)
    alert:SetBlendMode("ADD")
    local pulse=alert:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade=pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(.18)
    fade:SetToAlpha(1)
    fade:SetDuration(.65)
    breathButton.pulse=pulse
    alert:Hide()
    breathButton.alert=alert
    breathButton:SetScript("OnEnter",function(self)
        if db.iconsOnly and db.iconTooltips==false then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText("Unending Breath")
        GameTooltip:AddLine(breathSpell and "Left-click to cast on yourself." or "Spell not learned.")
        GameTooltip:Show()
    end)
    breathButton:SetScript("OnLeave",GameTooltip_Hide)
    updateBreath()
end

local function build()
    bar = CreateFrame("Frame","FelCovenantStoneBar",UIParent)
    bar:SetSize(608,68)
    bar:SetClampedToScreen(true)
    bar:HookScript("OnHide",F.closeSummon)
    bar:SetMovable(true)
    local background=fill(bar,"BACKGROUND",.047,.028,.069,.96)
    background:SetAllPoints()
    surface(background,"base")
    local edge=fill(bar,"ARTWORK",.61,.36,.79)
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(2)
    surface(edge,"edge")
    local grip = CreateFrame("Frame",nil,bar)
    grip:SetPoint("LEFT")
    grip:SetSize(20,68)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    local crest = grip:CreateTexture(nil,"ARTWORK")
    crest:SetTexture(art.."CovenantSeal")
    crest:SetSize(20,20)
    crest:SetPoint("CENTER")
    grip:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP") GameTooltip:SetText("Drag to move the bar") GameTooltip:Show() end)
    grip:SetScript("OnLeave",GameTooltip_Hide)
    grip:SetScript("OnDragStart",function() if not InCombatLockdown() then bar:StartMoving() end end)
    grip:SetScript("OnDragStop",function()
        bar:StopMovingOrSizing()
        local x,y = bar:GetCenter()
        local cx,cy = UIParent:GetCenter()
        db.stoneBar.x,db.stoneBar.y = x-cx/bar:GetScale(),y-cy/bar:GetScale()
        applyLayout()
    end)
    position()
    local sh = section(20,"Soul Shards","Interface\\Icons\\INV_Misc_Gem_Amethyst_02",{.80,.63,1})
    local glow = fill(sh,"BACKGROUND",.83,.18,.34)
    glow:SetPoint("TOPLEFT",1,-3)
    glow:SetPoint("BOTTOMRIGHT",-1,1)
    glow:Hide()
    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(.12)
    fade:SetToAlpha(.56)
    fade:SetDuration(.95)
    fade:SetSmoothing("IN_OUT")
    local hs = section(167,"Healthstone","Interface\\Icons\\INV_Stone_04",{.51,.93,.66})
    local ss = section(314,"Soulstone","Interface\\Icons\\Spell_Shadow_SoulGem",{.64,.76,1})
    local armorRanks={27260,11735,11734,11733,1086,706}
    local skinRanks={696,687}
    local armorPanel=section(461,"Demon Armor",C_Spell.GetSpellTexture(706) or "Interface\\Icons\\Spell_Shadow_RagingScream",{.93,.69,.48})
    local armorButton=button(armorPanel,6,134,"Cast armor","Cast your highest learned Demon Armor, or Demon Skin until you learn it.")
    local armorSpell, armorIds, armorUntil, armorState
    local drainSpell
    local function readArmor()
        if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
            armorState,armorUntil="Check buff",nil
            return
        end
        local aura,readable
        if armorSpell then aura,readable=F.aura("player",armorIds,"HELPFUL") end
        if readable==false then armorState,armorUntil="Check buff",nil return end
        armorUntil=aura and F.public(aura.expirationTime) and aura.expirationTime or nil
        armorState=not armorSpell and "Unlearned" or aura and "Active" or "Missing"
    end
    local function drawArmor()
        local left=armorUntil and armorUntil>0 and armorUntil-GetTime()
        local warn=armorState=="Missing" or (left and left<=60)
        local status=armorState
        if left and left>0 then status=left<=60 and ("Renew Â· "..math.ceil(left).."s") or (math.ceil(left/60).."m left")
        elseif left then status="Missing" end
        armorPanel.value:SetText(status or "")
        if warn then armorPanel.value:SetTextColor(1,.49,.31) else armorPanel.value:SetTextColor(.91,.89,.96) end
    end
    button(sh,6,65,"Reserve","Choose how many shards to keep.",function()
        StaticPopup_Show("FELCOVENANT_RESERVE")
    end)
    local trimButton=button(sh,75,65,"Trim","Review and destroy shards above your reserve.",function()
        if InCombatLockdown() then return F.say("Trim after combat.") end
        local n = C_Item.GetItemCount(6265)-db.keep
        if n <= 0 then return F.say("No shards above your reserve.") end
        StaticPopup_Show("FELCOVENANT_TRIM",n,db.keep,{max=n,keep=db.keep})
    end)
    local h = button(hs,6,65,"Create","Create a Healthstone when empty. Use it to heal yourself when stocked.")
    button(hs,75,65,"Give","Target a nearby friendly player to offer one Healthstone, or click during an empty trade. Both players confirm in the trade window.",F.give)
    local s = button(ss,6,134,"Create","Create a Soulstone when empty. To apply it, select a living friendly player, including yourself.")
    local portalArt=art.."SummonPortal"
    local summonPanel=section(608,"Summon",portalArt,{.43,.94,.87})
    summonPanel.value:SetText("Summon desk")
    button(summonPanel,6,134,"Open desk","Open the summon request queue and group roster.",function(self) F.toggleSummon(self,bar) end)
    local panels={sh,hs,ss,armorPanel,summonPanel}
    local icons={}
    local rimColors={{1,.22,.81},{.56,1,.16},{.65,.34,.96},{.86,.44,.79},{.67,.36,1}}
    local function compactButton(i,title,leftTip,rightTip,primary,secondary)
        local b=CreateFrame("Button",nil,bar,"SecureActionButtonTemplate")
        icons[i]=b
        b.felCovenantCompactIcon=true
        b:SetSize(36,36)
        b:SetPoint("TOPLEFT",(i-1)*40+2,-2)
        local rim=b:CreateTexture(nil,"BACKGROUND")
        rim:SetPoint("CENTER")
        rim:SetSize(40,40)
        rim:SetTexture(art.."FelRim")
        rim:SetVertexColor(unpack(rimColors[i]))
        rim:SetBlendMode("ADD")
        local icon=b:CreateTexture(nil,"ARTWORK")
        icon:SetAllPoints(b)
        b.image=icon
        b.rim=rim
        b:SetPushedTexture(art.."SpellStyles")
        b:GetPushedTexture():SetVertexColor(.7,.7,.7)
        b:SetHighlightTexture(art.."SpellStyles","ADD")
        b:GetHighlightTexture():SetAlpha(.32)
        b.badge=b:CreateFontString(nil,"OVERLAY","NumberFontNormal")
        b.badge:SetPoint("TOP",b,"BOTTOM",0,-1)
        b.badge:SetTextColor(1,.98,.93)
        b.badge:SetShadowColor(.025,.016,.04,1)
        b.badge:SetShadowOffset(1,-1)
        b:RegisterForClicks("AnyDown","AnyUp")
        b:SetAttribute("shift-type1","none")
        b:SetScript("PostClick",function(_,key,down)
            if down or (key=="LeftButton" and IsShiftKeyDown()) then return end
            if key=="RightButton" and secondary then secondary()
            elseif key=="LeftButton" and type(primary)=="function" then primary(b) end
        end)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",function()
            if IsShiftKeyDown() and not InCombatLockdown() then bar:StartMoving() b.moving=true end
        end)
        b:SetScript("OnDragStop",function()
            if b.moving then b.moving=nil grip:GetScript("OnDragStop")() end
        end)
        b:SetScript("OnEnter",function(self)
            if iconTipsOff(self) then return end
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(panels[i].value:GetText() or "",1,.85,.45)
            GameTooltip:AddLine("Left-click: "..leftTip,.9,.9,.9)
            GameTooltip:AddLine("Right-click: "..rightTip,.9,.9,.9)
            GameTooltip:AddLine("Shift-drag to move.",.65,.65,.65)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",GameTooltip_Hide)
        return b
    end
    local shardIcon=compactButton(1,"Soul Shards","Set reserve","Review excess to trim",function() StaticPopup_Show("FELCOVENANT_RESERVE") end,trimButton:GetScript("OnClick"))
    local healthIcon=compactButton(2,"Healthstone","Create or use","Give one Healthstone",h,F.give)
    local soulIcon=compactButton(3,"Soulstone","Create or apply to target","Apply a carried stone to yourself",s)
    local armorIcon=compactButton(4,"Demon Armor","Cast armor","Open settings",armorButton,function() settings:Show() end)
    local summonIcon=compactButton(5,"Summon","Open Summon Desk","Edit summon announcement",
        function(self) F.toggleSummon(self,bar) end,F.openSummonEditor)
    F.bindSummonIndicators(summonIcon.badge,summonPanel.value)
    local weaponStones={
        {id=7,items={13701,13700,13699,1254},spells={17953,17952,17951,6366},color={1,.42,.12}},
        {id=8,items={13603,13602,5522},spells={17728,17727,2362},color={.35,.68,1}}
    }
    for _,stone in ipairs(weaponStones) do
        local i=stone.id
        local name=sectionNames[i]
        local panel=section(0,name,C_Spell.GetSpellTexture(stone.spells[#stone.spells]),stone.color)
        panels[i]=panel
        rimColors[i]=stone.color
        stone.button=button(panel,6,134,"Create","Create a stone when empty, or apply a carried stone to your main-hand weapon.")
        stone.icon=compactButton(i,name,"Create or apply to main hand","Open settings",stone.button,function() settings:Show() end)
    end
    local timeText
    local function warning(icon,panel,r,g,b)
        local layers={}
        for _,target in ipairs({icon,panel}) do
            local glow=target:CreateTexture(nil,"OVERLAY")
            local anchor=target==panel and panel.image or icon
            glow:SetPoint("TOPLEFT",anchor,"TOPLEFT",-4,4)
            glow:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT",4,-4)
            glow:SetTexture(art.."FelRim")
            glow:SetVertexColor(r,g,b)
            glow:SetBlendMode("ADD")
            local animation=glow:CreateAnimationGroup()
            animation:SetLooping("BOUNCE")
            local fade=animation:CreateAnimation("Alpha")
            fade:SetFromAlpha(.2)
            fade:SetToAlpha(1)
            fade:SetDuration(.43)
            layers[#layers+1]={glow,animation}
            glow:Hide()
        end
        return function(active)
            for _,layer in ipairs(layers) do
                if active then
                    layer[1]:Show()
                    if not layer[2]:IsPlaying() then layer[2]:Play() end
                else
                    layer[2]:Stop()
                    layer[1]:Hide()
                end
            end
        end
    end
    local healthWarning=warning(healthIcon,hs,.35,1,.12)
    local soulWarning=warning(soulIcon,ss,1,.24,.18)
    local armorWarning=warning(armorIcon,armorPanel,1,.17,.07)
    for _,stone in ipairs(weaponStones) do
        stone.warn=warning(stone.icon,panels[stone.id],unpack(stone.color))
        stone.clock=stone.icon:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        stone.clock:SetPoint("CENTER",stone.icon,"CENTER",0,1)
        stone.clock:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE")
        stone.clock:SetTextColor(1,1,1)
    end
    local function weaponEnchant()
        if not GetWeaponEnchantInfo then return nil,nil,false end
        local has,ms=GetWeaponEnchantInfo()
        if not F.public(has) then return nil,nil,false end
        if not has then return nil,nil,true end
        if not F.public(ms) then return nil,nil,false end
        local kind
        if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
            local ok,data=pcall(C_TooltipInfo.GetInventoryItem,"player",16)
            if ok and F.public(data) and data and F.public(data.lines) and type(data.lines)=="table" then
                for _,line in ipairs(data.lines) do
                    local value=line.leftText
                    if F.public(value) and type(value)=="string" then
                        local lower=value:lower()
                        if lower:find("firestone",1,true) then kind=7
                        elseif lower:find("spellstone",1,true) then kind=8 end
                    end
                end
            end
        end
        return kind,type(ms)=="number" and ms/1000 or nil,true
    end
    local function drawWeaponStones()
        local kind,left,readable=weaponEnchant()
        for _,stone in ipairs(weaponStones) do
            local active=kind==stone.id
            local remaining=active and left and math.max(0,left) or nil
            stone.clock:SetText(remaining and timeText(remaining) or "")
            local panel=panels[stone.id]
            local count=stone.count
            local status=active and (remaining and (timeText(remaining).." on weapon") or "On weapon")
                or kind and "Other stone on weapon"
                or readable and "No tracked stone on weapon" or "Check weapon"
            panel.value:SetText((count and count.." in bags  ·  " or "")..status)
            stone.warn(stone.learned and readable and not kind or
                active and remaining and remaining<=60 or false)
        end
    end
    local function refreshWeaponStones()
        local combat=InCombatLockdown()
        for _,stone in ipairs(weaponStones) do
            local count,item,readable=F.inventory(stone.items)
            local spell=not combat and F.known(stone.spells)
            stone.count=readable and count or nil
            if not combat then stone.learned=spell~=nil end
            stone.icon.badge:SetText(readable and count or "?")
            stone.button:SetText(combat and "After combat" or not readable and "Check bags" or item and "Apply" or spell and "Create" or "Unlearned")
            if not combat then
                local macro=readable and item and ("/use [nocombat] item:"..item.."\n/use [nocombat] 16") or nil
                local createSpell=readable and not item and spell or nil
                local kind=macro and "macro" or createSpell and "spell" or "nil"
                for _,b in ipairs({stone.button,stone.icon}) do
                    b:SetAttribute("spell1",createSpell)
                    b:SetAttribute("macrotext1",macro)
                    if b.stoneAction~=kind then
                        RegisterAttributeDriver(b,"type1","[combat] nil; "..kind)
                        b.stoneAction=kind
                    end
                end
            end
        end
        drawWeaponStones()
    end
    local function emptyShardRim(parent,anchor)
        local rim=parent:CreateTexture(nil,"OVERLAY",nil,4)
        rim:SetPoint("TOPLEFT",anchor,"TOPLEFT",-3,3)
        rim:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT",3,-3)
        rim:SetTexture(art.."FelRim")
        rim:SetVertexColor(1,.07,.025)
        rim:SetBlendMode("ADD")
        rim:Hide()
        return rim
    end
    local compactEmpty=emptyShardRim(shardIcon,shardIcon)
    local fullEmpty=emptyShardRim(sh,sh.image)
    local shardWarning
    local function drawShards(count)
        local state="normal"
        if db.flashShards~=false then
            if count==0 then state="empty"
            elseif count<db.keep then state="low" end
        end
        local empty=state=="empty"
        shardIcon.badge:SetText(empty and "|cffff654f0!|r" or count)
        sh.value:SetText(empty and "|cffff654fOUT OF SHARDS|r" or ("%d / keep %d"):format(count,db.keep))
        if state==shardWarning then return end
        shardWarning=state
        pulse:Stop()
        compactEmpty:SetShown(empty)
        fullEmpty:SetShown(empty)
        glow:SetVertexColor(1,empty and .15 or 1,empty and .09 or 1)
        glow:SetDesaturated(empty)
        glow:SetShown(state~="normal")
        if state~="normal" then
            fade:SetFromAlpha(empty and .18 or .12)
            fade:SetToAlpha(empty and 1 or .56)
            fade:SetDuration(empty and .42 or .95)
            pulse:Play()
        end
    end
    local function soulClock(parent,anchor,compact)
        local flare=parent:CreateTexture(nil,"ARTWORK",nil,5)
        flare:SetAllPoints(anchor)
        parent.soulFlare=flare
        flare:SetDesaturated(true)
        flare:SetVertexColor(1,.035,.035)
        local rim=parent:CreateTexture(nil,"ARTWORK",nil,6)
        rim:SetPoint("TOPLEFT",anchor,"TOPLEFT",-2,2)
        rim:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT",2,-2)
        rim:SetTexture(art.."FelRim")
        rim:SetVertexColor(1,.05,.03)
        rim:SetBlendMode("ADD")
        local pulse=flare:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local fade=pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(.12)
        fade:SetToAlpha(1)
        fade:SetDuration(.48)
        fade:SetSmoothing("IN_OUT")
        -- Keep the countdown readable over every selectable Soulstone illustration.
        local plate=parent:CreateTexture(nil,"OVERLAY",nil,1)
        plate:SetPoint("BOTTOMLEFT",anchor,"BOTTOMLEFT",1,1)
        plate:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT",-1,1)
        plate:SetHeight(compact and 17 or 13)
        local accent=parent:CreateTexture(nil,"OVERLAY",nil,2)
        accent:SetPoint("TOPLEFT",plate,"TOPLEFT")
        accent:SetPoint("TOPRIGHT",plate,"TOPRIGHT")
        accent:SetHeight(1)
        local text=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall",3)
        text:SetAllPoints(plate)
        text:SetJustifyH("CENTER")
        text:SetJustifyV("MIDDLE")
        text:SetFont(STANDARD_TEXT_FONT,compact and 12 or 9,"OUTLINE")
        text:SetShadowColor(0,0,0,1)
        text:SetShadowOffset(1,-1)
        return function(value,urgent)
            text:SetText(value)
            plate:SetShown(value~="")
            accent:SetShown(value~="")
            plate:SetColorTexture(urgent and .24 or .045,urgent and .012 or .018,urgent and .025 or .085,.94)
            accent:SetColorTexture(urgent and 1 or .74,urgent and .18 or .4,urgent and .12 or 1,.95)
            text:SetTextColor(1,urgent and .78 or .98,urgent and .67 or 1)
            rim:SetShown(urgent)
            flare:SetShown(urgent)
            if urgent then
                if not pulse:IsPlaying() then pulse:Play() end
            elseif pulse:IsPlaying() then pulse:Stop() end
        end
    end
    local drawCompactClock=soulClock(soulIcon,soulIcon,true)
    local drawFullClock=soulClock(ss,ss.image,false)
    local soulCaption=soulIcon:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    soulCaption:SetPoint("TOP",soulIcon,"BOTTOM",0,-16)
    soulCaption:SetWidth(112)
    soulCaption:SetHeight(16)
    soulCaption:SetJustifyH("CENTER")
    soulCaption:SetJustifyV("TOP")
    soulCaption:SetWordWrap(false)
    soulCaption:SetShadowOffset(1,-1)
    local mark=soulIcon:CreateFontString(nil,"OVERLAY","NumberFontNormal")
    mark:SetPoint("TOP",soulIcon,"BOTTOM",0,-1)
    mark:SetText("|cffffb544!|r")
    applyLayout=function()
        if InCombatLockdown() then return end
        F.closeSummon()
        local compact=db.iconsOnly==true
        local count=0
        local soulCenter
        local columns=db.gridColumns
        local vertical=columns==1
        local cellWidth=compact and 40 or 147
        local rowStep=compact and (vertical and 40 or (db.soulCaption~=false and sectionShown("Soulstone") and 72 or 54)) or 68
        local visibleCount=0
        for _,id in ipairs(db.buttonOrder) do
            if (id==6 and db.waterBreath~=false) or (id~=6 and sectionShown(sectionNames[id])) then
                visibleCount=visibleCount+1
            end
        end
        local rows=math.ceil(visibleCount/columns)
        local expectedHeight=rows>0 and (rows-1)*rowStep+(compact and 40 or 68) or 1
        local oldBottom=bar:GetBottom()
        local nextBottom=oldBottom and oldBottom+(bar:GetHeight()-expectedHeight)/2
        local above=compact and not vertical and db.autoFlipIndicators~=false and nextBottom and nextBottom<25
        local height=0
        local width=0
        for _,i in ipairs(db.buttonOrder) do
            local column=count%columns
            local row=math.floor(count/columns)
            local x=column*cellWidth
            local y=-row*rowStep
            local visible
            local style=db.iconStyles[i]
            if i==6 then
                visible=db.waterBreath~=false
                breathButton:SetShown(visible)
                breathButton.rim:SetShown(compact)
                breathButton:ClearAllPoints()
                breathButton:SetPoint("TOPLEFT",compact and x+2 or x+20,compact and y-2 or y-17)
                breathButton:SetSize(compact and 36 or 143,compact and 36 or 32)
                breathButton.image:SetSize(compact and 36 or 24,compact and 36 or 24)
                breathButton.image:ClearAllPoints()
                breathButton.image:SetPoint("LEFT",compact and 0 or 2,0)
                breathButton.bg:SetShown(not compact)
                breathButton.caption:SetShown(not compact)
                F.paintIcon(breathButton.image,i,style)
            else
                local panel,icon=panels[i],icons[i]
                visible=sectionShown(sectionNames[i])
                panel:SetShown(visible and not compact)
                icon:SetShown(visible and compact)
                for _,texture in ipairs({panel.image,icon.image,icon:GetPushedTexture(),icon:GetHighlightTexture()}) do
                    F.paintIcon(texture,i,style)
                end
                panel:ClearAllPoints()
                panel:SetPoint("TOPLEFT",20+x,y)
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT",2+x,y-2)
                icon.badge:ClearAllPoints()
                if not vertical then
                    if above then icon.badge:SetPoint("BOTTOM",icon,"TOP",0,2)
                    else icon.badge:SetPoint("TOP",icon,"BOTTOM",0,-1) end
                else icon.badge:SetPoint("LEFT",icon,"RIGHT",1,0) end
            end
            if visible then
                if i==3 then soulCenter=x+20 end
                count=count+1
                height=math.max(height,row*rowStep+(compact and 40 or 68))
                width=math.max(width,(column+1)*cellWidth+(compact and 0 or 20))
            end
        end
        F.paintIcon(soulIcon.soulFlare,3,db.iconStyles[3])
        F.paintIcon(ss.soulFlare,3,db.iconStyles[3])
        local captionVisible=compact and soulCenter~=nil and db.soulCaption~=false
        soulCaption:SetShown(captionVisible)
        bar:SetSize(math.max(1,width),math.max(1,height))
        -- Include an overhanging recipient name when clamping a short row to the screen.
        mark:ClearAllPoints()
        soulCaption:ClearAllPoints()
        soulCaption.offset=nil
        if not vertical then
            if above then mark:SetPoint("BOTTOM",soulIcon,"TOP",0,2)
            else mark:SetPoint("TOP",soulIcon,"BOTTOM",0,-1) end
            soulCaption:SetJustifyH("CENTER")
            if above then soulCaption:SetPoint("BOTTOM",soulIcon,"TOP",0,16)
            else soulCaption:SetPoint("TOP",soulIcon,"BOTTOM",0,-16) end
        else
            mark:SetPoint("LEFT",soulIcon,"RIGHT",1,0)
            soulCaption:SetJustifyH("LEFT")
            soulCaption:SetPoint("LEFT",soulIcon,"RIGHT",12,0)
        end
        local halfCaption=soulCaption:GetWidth()/2
        bar:SetClampRectInsets(captionVisible and not vertical and math.min(0,soulCenter-halfCaption) or 0,
            compact and vertical and (captionVisible and 12+2*halfCaption or 24) or (captionVisible and math.max(0,soulCenter+halfCaption-width) or 0),0,0)
        local showFrame=count>0 and not compact
        grip:SetShown(showFrame)
        background:SetShown(showFrame)
        edge:SetShown(showFrame)
        glow:SetParent(compact and shardIcon or sh)
        glow:SetDrawLayer(compact and "OVERLAY" or "BACKGROUND",-1)
        glow:ClearAllPoints()
        if compact then
            F.paintIcon(glow,1,db.iconStyles[1])
            glow:SetBlendMode("ADD")
            glow:SetAllPoints(shardIcon)
        else
            glow:SetColorTexture(.83,.18,.34)
            glow:SetTexCoord(0,1,0,1)
            glow:SetBlendMode("BLEND")
            glow:SetPoint("TOPLEFT",sh,"TOPLEFT",1,-3)
            glow:SetPoint("BOTTOMRIGHT",sh,"BOTTOMRIGHT",-1,1)
        end
    end
    buildBreath()
    applyLayout()
    local updateResourceAlerts
    updateResourceAlerts,setAlertsUnlocked,setAlertSize=F.buildResourceAlerts(db)
    local holder, expiry, cooldown = nil,nil,0
    local holderUnit
    local remembered=db.soulProtection
    local confirmed, learned, missingSince, notified, needsStone
    local remainingShards=0
    local shardsReadable,healthReadableNow=false,false
    local healthCount,healthID,healthUntil,healthKnown=0,nil,0,nil
    local function createLabel(spell)
        if not spell then return "Unlearned" end
        return remainingShards>0 and "Create" or "Need shard"
    end
    if remembered and type(remembered.endsAt)=="number" and remembered.endsAt>GetServerTime() then
        holder=remembered.name
        expiry=GetTime()+remembered.endsAt-GetServerTime()
    end
    local function healthTip(owner)
        if iconTipsOff(owner) then return end
        GameTooltip:SetOwner(owner,"ANCHOR_TOP")
        GameTooltip:SetText("Healthstone")
        GameTooltip:AddLine(hs.value:GetText() or "")
        if healthID and InCombatLockdown() and h.boundItem~=healthID then GameTooltip:AddLine("Available on the bar after combat.")
        elseif healthID then
            GameTooltip:AddLine(healthUntil>GetTime() and "Healing is on cooldown." or "Left-click to heal yourself.")
        elseif InCombatLockdown() then GameTooltip:AddLine("Create a Healthstone after combat.")
        elseif not healthKnown then GameTooltip:AddLine("Learn Create Healthstone to craft one.")
        elseif remainingShards<=0 then GameTooltip:AddLine("Collect a Soul Shard to create a Healthstone.")
        else GameTooltip:AddLine("Left-click to create a Healthstone.") end
        if owner==healthIcon then
            GameTooltip:AddLine("Right-click: give one Healthstone")
            GameTooltip:AddLine("Shift-drag to move.")
        end
        GameTooltip:Show()
    end
    for _,widget in ipairs({h,healthIcon}) do widget:SetScript("OnEnter",healthTip) end
    timeText=function(seconds)
        seconds=math.max(0,math.ceil(seconds))
        return ("%d:%02d"):format(math.floor(seconds/60),seconds%60)
    end
    local function soulTip(owner)
        if iconTipsOff(owner) then return end
        GameTooltip:SetOwner(owner,"ANCHOR_TOP")
        GameTooltip:SetText("Soulstone")
        if holder then
            GameTooltip:AddDoubleLine(confirmed and "Protected" or "Last seen on",holder,1,.85,.5,1,1,1)
            GameTooltip:AddDoubleLine("Time remaining",expiry and timeText(expiry-GetTime()) or "Unknown")
        else GameTooltip:AddLine("No tracked recipient",1,.85,.5) end
        GameTooltip:AddLine(s.stock and "Soulstone in bags" or "No Soulstone in bags",.88,.88,.88)
        if not s.stock and not learned then GameTooltip:AddLine("Learn Create Soulstone to craft one.") end
        if needsStone then
            GameTooltip:AddLine(remainingShards>0 and "Create a replacement Soulstone." or "Collect a Soul Shard to create a Soulstone.",1,.63,.25)
        end
        if owner==soulIcon then
            if s.stock then
                GameTooltip:AddLine("Left-click: apply to target")
                GameTooltip:AddLine("Right-click: apply to yourself")
            elseif learned then GameTooltip:AddLine("Left-click: create a Soulstone") end
            GameTooltip:AddLine("Shift-drag to move.")
        elseif owner==s and (s.stock or learned) then
            GameTooltip:AddLine(s.stock and "Click to apply to your friendly target." or "Click to create a Soulstone.")
        end
        GameTooltip:Show()
    end
    ss:EnableMouse(true)
    for _,widget in ipairs({ss,s,soulIcon}) do
        widget:SetScript("OnEnter",soulTip)
        widget:SetScript("OnLeave",GameTooltip_Hide)
    end
    local function timer()
        drawArmor()
        local expiring=armorState=="Active" and armorUntil and armorUntil>0 and armorUntil-GetTime()<=60
        local missing=armorState=="Missing" or (armorState=="Active" and expiring)
        armorWarning(missing and true or false)
        armorIcon.badge:SetText(missing and "|cffff4835!|r" or "")
        local now=GetTime()
        local healthLeft=healthUntil-now
        hs.value:SetText(healthLeft>0 and (healthCount.." · "..timeText(healthLeft)) or (healthCount==0 and "Empty" or healthCount.." in bags"))
        local combat=InCombatLockdown()
        local canUse=healthID and (not combat or healthID==h.boundItem)
        local hAction=canUse and (healthLeft>0 and "Cooldown" or "Use") or (combat and (healthID and "After combat" or "Empty") or createLabel(healthKnown))
        h:SetText(hAction)
        local color=hAction=="Use" or hAction=="Create"
        h:GetFontString():SetTextColor(color and 1 or .70,color and 1 or .70,color and 1 or .70)
        healthIcon.badge:SetText(healthCount)
        healthWarning(healthCount==0 and healthKnown~=nil)
        updateResourceAlerts(remainingShards,shardsReadable,healthCount,healthReadableNow,healthKnown,armorState,drainSpell,armorSpell)
        if expiry and expiry<=now then
            holder,expiry,db.soulProtection=nil,nil,nil
        end
        local left=expiry and expiry-now
        local hasTime=holder and left and left>0
        local clock=hasTime and timeText(left) or ""
        local urgent=hasTime and left<(db.soulFlashMinutes or 2)*60 or false
        drawCompactClock(clock,urgent and db.iconsOnly==true and sectionShown("Soulstone"))
        drawFullClock(clock,urgent and db.iconsOnly~=true and sectionShown("Soulstone"))
        if db.iconsOnly and db.soulCaption~=false then
            if holder then
                local shortName=holder:match("^[^-]+") or holder
                soulCaption:SetText((confirmed and "" or "~")..shortName)
            else soulCaption:SetText("") end
        end
        needsStone=db.soulReminder~=false and learned and not s.stock and (not holder or (left and left<=120))
        mark:SetShown(needsStone and true or false)
        soulWarning(needsStone)
        local offset=needsStone and -16 or -2
        if db.gridColumns>1 and not (db.autoFlipIndicators~=false and bar:GetBottom() and bar:GetBottom()<25) and soulCaption.offset~=offset then
            soulCaption.offset=offset
            soulCaption:ClearAllPoints()
            soulCaption:SetPoint("TOP",soulIcon,"BOTTOM",0,offset)
        end
        if holder then
            ss.value:SetText((confirmed and "" or "~")..(left and timeText(left).." " or "")..holder)
            soulIcon.badge:SetText("")
        elseif needsStone then
            ss.value:SetText(remainingShards>0 and "|cffffb544Create Soulstone|r" or "|cffffb544Need a shard|r")
            soulIcon.badge:SetText("")
        elseif cooldown>now then
            ss.value:SetText(timeText(cooldown-now).." cooldown")
            soulIcon.badge:SetText(s.stock and "1" or "0")
        else
            ss.value:SetText(s.stock and "1 in bags" or "Empty")
            soulIcon.badge:SetText(s.stock and "1" or "0")
        end
        if needsStone then
            missingSince=missingSince or now
            if not notified and now-missingSince>=3 and not InCombatLockdown() then
                F.say((holder and ("Soulstone on "..holder.." expires in "..timeText(left)..". ") or "")..
                    (remainingShards>0 and "Create a Soulstone." or "Collect a Soul Shard to create a Soulstone."))
                notified=true
            end
        else missingSince,notified=nil,nil end
        local owner=GameTooltip:GetOwner()
        if GameTooltip:IsShown() then
            if owner==ss or owner==s or owner==soulIcon then soulTip(owner)
            elseif owner==h or owner==healthIcon then healthTip(owner) end
        end
    end
    local function action(b,id,spells,macro)
        local kind = id and "macro" or "spell"
        b:SetAttribute("type",kind)
        if id then b:SetAttribute("macrotext",macro..id)
        else b:SetAttribute("spell",F.known(spells)) end
    end
    refresh = function()
        refreshWeaponStones()
        local count = C_Item.GetItemCount(6265)
        shardsReadable=F.public(count) and type(count)=="number"
        if shardsReadable then
            remainingShards=count
            drawShards(count)
        end
        if settings and settings:IsShown() then settings.sync() end
        local count,hid,healthReadable=F.inventory(F.health)
        healthReadableNow=healthReadable
        if healthReadable then healthCount,healthID=count,hid end
        local _,sid,soulReadable=F.inventory(F.soul)
        if soulReadable then s.stock=sid end
        local start,duration=C_Item.GetItemCooldown(healthID or h.lastItem or F.health[#F.health])
        if F.public(start) and F.public(duration) and type(start)=="number" and type(duration)=="number" then
            healthUntil=duration>2 and start+duration or 0
        end
        if healthID then h.lastItem=healthID end
        if InCombatLockdown() then
            s:SetText(s.stock and "After combat" or "Empty")
            confirmed=false
            if holder and holderUnit and not (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret())
                and F.fullName(holderUnit)==holder then
                local name,ending,absent=F.soulHolder({[holder]=holderUnit},holder)
                if name then
                    confirmed=true
                    if ending and ending>0 then expiry=ending end
                elseif absent and GetTime()>(s.castGrace or 0) then
                    holder,holderUnit,expiry,db.soulProtection=nil,nil,nil,nil
                end
            end
            readArmor()
            timer()
            return
        end
        drainSpell=F.known(F.drainSoul)
        armorSpell=F.known(armorRanks)
        armorIds=armorSpell and armorRanks or skinRanks
        armorSpell=armorSpell or F.known(skinRanks)
        armorButton:SetText(armorSpell or "Unlearned")
        armorButton:SetAttribute("type",armorSpell and "spell" or nil)
        armorButton:SetAttribute("spell",armorSpell)
        armorButton:SetAttribute("unit","player")
        armorIcon:SetAttribute("type1",armorSpell and "spell" or nil)
        armorIcon:SetAttribute("spell1",armorSpell)
        armorIcon:SetAttribute("unit1","player")
        readArmor()
        healthKnown=F.known(F.createHealth)
        learned=F.known(F.createSoul)
        s:SetText(s.stock and "Apply to target" or createLabel(learned))
        h.boundItem=healthID
        action(h,healthID,F.createHealth,"/use [@player] item:")
        action(s,s.stock,F.createSoul,"/use [@target,help,nodead] item:")
        for _,pair in ipairs({{healthIcon,h},{soulIcon,s}}) do
            local icon,source=pair[1],pair[2]
            icon:SetAttribute("type1",source:GetAttribute("type"))
            icon:SetAttribute("spell1",source:GetAttribute("spell"))
            icon:SetAttribute("macrotext1",source:GetAttribute("macrotext"))
        end
        soulIcon:SetAttribute("type2",s.stock and "macro" or nil)
        soulIcon:SetAttribute("macrotext2",s.stock and "/use [@player] item:"..s.stock or nil)
        local members = F.roster()
        if UnitExists("target") and UnitIsPlayer("target") and UnitCanCooperate("player","target") then
            local name = F.fullName("target")
            if name then members[name]="target" end
        end
        confirmed=false
        if not (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then
            local name,ending,absent=F.soulHolder(members,holder)
            if name then
                holderUnit=members[name]
                holder,expiry,confirmed=name,ending and ending>0 and ending or (holder==name and expiry or nil),true
                db.soulProtection=expiry and {name=name,endsAt=GetServerTime()+math.ceil(expiry-GetTime())} or nil
            elseif absent and GetTime()>(s.castGrace or 0) then
                holder,expiry,db.soulProtection=nil,nil,nil
            end
        end
        local start,duration=C_Item.GetItemCooldown(sid or F.soul[1])
        if F.public(start) and F.public(duration) and start and duration and duration>2 then cooldown=start+duration end
        timer()
    end
    -- The player may change target before the delayed bag or aura event arrives.
    local casts=CreateFrame("Frame")
    local pending
    for _,event in ipairs({"UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}) do
        casts:RegisterUnitEvent(event,"player")
    end
    casts:SetScript("OnEvent",function(_,event,unit,a,b,c)
        if unit~="player" then return end
        if event=="UNIT_SPELLCAST_SUCCEEDED" and F.public(b) and b then
            local spell=C_Spell.GetSpellName(b)
            if F.public(spell) and spell and (spell==armorSpell or spell==healthKnown) then
                -- The cast can succeed before the aura or the bag count updates.
                C_Timer.After(.15,refresh)
                C_Timer.After(.75,refresh)
            end
        end
        if event=="UNIT_SPELLCAST_SENT" then
            if not F.isSoulApplication(c) or not F.public(b) or not b or not F.public(a) or type(a)~="string" or a=="" then return end
            local name=a
            for _,token in ipairs({"target","player","focus","mouseover"}) do
                local full=F.fullName(token)
                if full and (full==a or full:match("^[^-]+")==a) then name=full break end
            end
            pending={id=b,name=name}
        elseif pending and F.public(a) and pending.id==a then
            if event=="UNIT_SPELLCAST_SUCCEEDED" then
                holder,holderUnit,confirmed=pending.name,nil,false
                -- Forever Soulstone Resurrection lasts 30 minutes; the observed aura supersedes this estimate.
                expiry=GetTime()+1800
                s.castGrace=GetTime()+3
                db.soulProtection={name=holder,endsAt=GetServerTime()+1800}
                timer()
                C_Timer.After(.3,refresh)
            end
            pending=nil
        end
    end)
    local elapsed = 0
    bar:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=1 then elapsed=0 timer() drawBreath() drawWeaponStones() end
    end)
    refresh()
end
local function editBox(p) return p.EditBox or p.editBox end
StaticPopupDialogs["FELCOVENANT_SS_FLASH"]={
    text="Flash red below how many minutes? (0-30; 0 turns it off)",button1=ACCEPT,button2=CANCEL,
    hasEditBox=true,maxLetters=2,timeout=0,whileDead=true,hideOnEscape=true,
    OnShow=function(p)
        local e=editBox(p)
        e:SetNumeric(true) e:SetText(tostring(db.soulFlashMinutes or 2)) e:HighlightText() e:SetFocus()
    end,
    OnAccept=function(p)
        local n=tonumber(editBox(p):GetText())
        if n and n>=0 and n<=30 then db.soulFlashMinutes=math.floor(n) refresh()
        else F.say("Enter a number from 0 to 30 minutes.") end
    end,
    OnHide=function(p) editBox(p):SetNumeric(false) end
}
StaticPopupDialogs["FELCOVENANT_RESERVE"]={
    text="How many Soul Shards should you keep? (0â€“999)",button1=ACCEPT,button2=CANCEL,
    hasEditBox=true,maxLetters=3,timeout=0,whileDead=true,hideOnEscape=true,
    OnShow=function(p)
        local e=editBox(p)
        e:SetNumeric(true) e:SetText(tostring(db.keep)) e:HighlightText() e:SetFocus()
    end,
    OnAccept=function(p)
        local n=tonumber(editBox(p):GetText())
        if n and n>=0 and n<=999 then db.keep=math.floor(n) refresh() end
    end,
    OnHide=function(p) editBox(p):SetNumeric(false) end
}
StaticPopupDialogs["FELCOVENANT_TRIM"]={
    text="Destroy up to %d excess Soul Shards? Keep at least %d.",button1="Destroy excess",button2=CANCEL,
    timeout=0,whileDead=false,hideOnEscape=true,
    OnAccept=function(_,snapshot)
        if snapshot and snapshot.keep==db.keep and not InCombatLockdown() then
            local now=C_Item.GetItemCount(6265)
            F.trim(math.max(db.keep,now-snapshot.max))
            refresh()
        end
    end
}

local function anySections()
    if db.waterBreath~=false then return true end
    for _,name in ipairs(sectionNames) do if name~="Unending Breath" and sectionShown(name) then return true end end
    return false
end
local function toggleBar()
    if InCombatLockdown() then return F.say("Toggle the bar after combat.") end
    if not anySections() then
        db.hiddenSections={}
        db.waterBreath=true
        if settings.syncRows then settings.syncRows() end
        applyLayout()
        bar:Show()
    else bar:SetShown(not bar:IsShown()) end
    db.stoneBar.hidden=not bar:IsShown()
    settings.sync()
end

local function resetBar()
    if InCombatLockdown() then return F.say("Move the bar after combat.") end
    db.stoneBar={}
    position()
    bar:Show()
    settings.sync()
end

local function setupWindow(frame)
    db.settingsWindow=db.settingsWindow or {}
    local saved=db.settingsWindow
    local function fit(scale)
        local limit=math.min(1.6,(UIParent:GetWidth()-16)/784,(UIParent:GetHeight()-16)/744)
        return math.min(limit,math.max(.60,scale))
    end
    local function restore()
        local scale=fit(saved.scale or 1)
        frame:SetScale(scale)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",UIParent,"CENTER",(saved.x or 0)/scale,(saved.y or 0)/scale)
    end
    local function remember()
        local scale=frame:GetScale()
        local x,y=frame:GetCenter()
        local cx,cy=UIParent:GetCenter()
        saved.x,saved.y=x*scale-cx,y*scale-cy
    end
    frame:SetMovable(true)
    local header=CreateFrame("Frame",nil,frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT",-35,0)
    header:SetHeight(36)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() frame:StartMoving() end)
    local function stopMove()
        frame:StopMovingOrSizing()
        remember()
    end
    header:SetScript("OnDragStop",stopMove)
    local grip=CreateFrame("Button",nil,frame)
    grip:SetSize(24,24)
    grip:SetPoint("BOTTOMRIGHT",-2,2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:RegisterForDrag("LeftButton")
    local function stopResize()
        grip:SetScript("OnUpdate",nil)
        saved.scale=frame:GetScale()
        remember()
    end
    grip:SetScript("OnDragStart",function()
        local parentScale=UIParent:GetEffectiveScale()
        local initial=frame:GetScale()
        local x0,y0=GetCursorPosition()
        local left,top=frame:GetLeft()*initial,frame:GetTop()*initial
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left/initial,top/initial)
        grip:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local delta=((x-x0)*784+(y0-y)*744)/(784*784+744*744)/parentScale
            local scale=fit(initial+delta)
            frame:SetScale(scale)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left/scale,top/scale)
        end)
    end)
    grip:SetScript("OnDragStop",stopResize)
    frame:HookScript("OnHide",function()
        if grip:GetScript("OnUpdate") then stopResize() end
        frame:StopMovingOrSizing()
    end)
    return restore
end

local function buildSettings()
    settings=CreateFrame("Frame","FelCovenantSettings",UIParent,"BackdropTemplate")
    settings:SetFrameStrata("DIALOG")
    settings:SetSize(784,744)
    settings:SetClampedToScreen(true)
    settings:SetPoint("CENTER")
    settings:EnableMouse(true)
    settings:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    settings:SetBackdropColor(.05,.03,.075,.98)
    settings:SetBackdropBorderColor(.54,.34,.68,1)
    label(settings,"GameFontNormalLarge","Fel Covenant",14,-13)
    local close=CreateFrame("Button",nil,settings,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",0,0)
    close:SetScript("OnClick",function() settings:Hide() end)
    local divider=fill(settings,"ARTWORK",.37,.24,.46,.8)
    divider:SetSize(1,418)
    divider:SetPoint("TOPLEFT",293,-48)
    local spellPane=CreateFrame("Frame",nil,settings)
    spellPane:SetAllPoints(settings)
    local demonPane=CreateFrame("Frame",nil,settings)
    demonPane:SetAllPoints(settings)
    settings.demonPane=demonPane
    local summonPane=CreateFrame("Frame",nil,settings)
    summonPane:SetAllPoints(settings)
    settings.summonPane=summonPane
    local spellTab=button(settings,310,96,"Spells","Arrange the stone bar and spell icons.",function() end)
    spellTab:ClearAllPoints()
    spellTab:SetPoint("TOPLEFT",310,-8)
    local demonTab=button(settings,414,96,"Demons","Arrange the demon flyout and its icons.",function() end)
    demonTab:ClearAllPoints()
    demonTab:SetPoint("TOPLEFT",414,-8)
    local summonTab=button(settings,518,96,"Summons","Configure request capture and announcements.",function() end)
    summonTab:ClearAllPoints()
    summonTab:SetPoint("TOPLEFT",518,-8)
    local function showTab(which)
        which=(which=="demons" or which=="summons") and which or "spells"
        db.settingsTab=which
        spellPane:SetShown(which=="spells")
        demonPane:SetShown(which=="demons")
        summonPane:SetShown(which=="summons")
        spellTab:SetText(which=="spells" and "[ Spells ]" or "Spells")
        demonTab:SetText(which=="demons" and "[ Demons ]" or "Demons")
        summonTab:SetText(which=="summons" and "[ Summons ]" or "Summons")
        spellTab:SetButtonState(which=="spells" and "PUSHED" or "NORMAL",which=="spells")
        demonTab:SetButtonState(which=="demons" and "PUSHED" or "NORMAL",which=="demons")
        summonTab:SetButtonState(which=="summons" and "PUSHED" or "NORMAL",which=="summons")
    end
    spellTab:SetScript("OnClick",function() showTab("spells") end)
    demonTab:SetScript("OnClick",function() showTab("demons") end)
    summonTab:SetScript("OnClick",function() showTab("summons") end)
    settings.showTab=showTab
    showTab(db.settingsTab)
    local syncRows=F.buildLayoutControls(spellPane,db,function()
        updateBreath()
        applyLayout()
        refresh()
    end)
    settings.syncRows=syncRows
    label(settings,"GameFontNormal","Stone bar",16,-52)
    label(settings,"GameFontHighlightSmall","Hover a stone for its create, use or trade actions.",16,-80)
    label(settings,"GameFontNormal","Appearance",16,-284)
    label(settings,"GameFontNormal","Resource reminders",16,-143)
    local function numberField(title,y,key,default,max)
        label(settings,"GameFontHighlightSmall",title,16,-y-6)
        local field=CreateFrame("EditBox",nil,settings,"InputBoxTemplate")
        field:SetSize(46,22)
        field:SetPoint("TOPLEFT",219,-y)
        field:SetAutoFocus(false)
        field:SetNumeric(true)
        field:SetMaxLetters(#tostring(max))
        local function sync()
            if not field:HasFocus() then field:SetText(tostring(db[key] or default)) end
        end
        field:SetScript("OnEditFocusLost",function()
            local value=tonumber(field:GetText())
            if value and value<=max and value>=0 then db[key]=value end
            sync()
            refresh()
        end)
        field:SetScript("OnEnterPressed",function() field:ClearFocus() end)
        field:SetScript("OnEscapePressed",function()
            field:SetText(tostring(db[key] or default))
            field:ClearFocus()
        end)
        return sync
    end
    local syncReserve=numberField("Shard reserve",168,"keep",20,999)
    local syncExpiry=numberField("Soulstone flash (min, 0 = off)",224,"soulFlashMinutes",2,30)
    local check=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    check:SetPoint("TOPLEFT",11,-192)
    check:SetSize(28,28)
    local caption=label(settings,"GameFontHighlight","Flash when low or out of shards",43,-200)
    check:SetHitRectInsets(0,-caption:GetStringWidth()-8,0,0)
    check:SetScript("OnClick",function(self) db.flashShards=self:GetChecked() and true or false refresh() end)
    local function slider(title,key,y,lo,hi,step,default,onChanged)
        local titleText=label(settings,"GameFontHighlight",title,16,-y)
        local control=CreateFrame("Slider",nil,settings,"OptionsSliderTemplate")
        for _,part in ipairs({"Low","High","Text"}) do if control[part] then control[part]:Hide() end end
        control:SetSize(246,16)
        control:SetPoint("TOPLEFT",18,-y-19)
        control:SetMinMaxValues(lo,hi)
        control:SetValueStep(step)
        control:SetObeyStepOnDrag(true)
        local function valueText(v) titleText:SetText(title.."   "..v.."%") end
        local initial=db[key] or default
        control:SetValue(initial)
        valueText(initial)
        control:SetScript("OnValueChanged",function(self,value)
            local n=math.floor(value+.5)
            db[key]=n
            valueText(n)
            if onChanged then onChanged() else appearance() end
        end)
        return control
    end
    slider("Background opacity","barOpacity",359,0,100,1,96)
    local size=slider("Bar size","barSize",309,65,160,5,100)
    local layout=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    layout:SetPoint("TOPLEFT",11,-404)
    layout:SetSize(28,28)
    local layoutLabel=label(settings,"GameFontHighlight","Icons only",43,-412)
    layout:SetHitRectInsets(0,-layoutLabel:GetStringWidth()-8,0,0)
    layout:SetScript("OnClick",function(self)
        if InCombatLockdown() then return end
        db.iconsOnly=self:GetChecked() and true or false
        applyLayout()
        refresh()
    end)
    local tips=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    tips:SetPoint("TOPLEFT",130,-404)
    tips:SetSize(28,28)
    local tipsLabel=label(settings,"GameFontHighlight","Show icon tooltips",161,-412)
    tips:SetHitRectInsets(0,-tipsLabel:GetStringWidth()-6,0,0)
    tips:SetScript("OnClick",function(self)
        db.iconTooltips=self:GetChecked() and true or false
        if iconTipsOff(GameTooltip:GetOwner()) then GameTooltip:Hide() end
    end)
    local remind=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    remind:SetPoint("TOPLEFT",11,-246)
    remind:SetSize(28,28)
    local remindLabel=label(settings,"GameFontHighlight","Remind me to create a Soulstone",43,-254)
    remind:SetHitRectInsets(0,-remindLabel:GetStringWidth()-8,0,0)
    remind:SetScript("OnClick",function(self) db.soulReminder=self:GetChecked() and true or false refresh() end)
    local captionCheck=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    captionCheck:SetPoint("TOPLEFT",11,-433)
    captionCheck:SetSize(28,28)
    local captionTitle=label(settings,"GameFontHighlight","Show Soulstone recipient",43,-441)
    captionCheck:SetHitRectInsets(0,-captionTitle:GetStringWidth()-8,0,0)
    captionCheck:SetScript("OnClick",function(self)
        if InCombatLockdown() then return end
        db.soulCaption=self:GetChecked() and true or false
        applyLayout()
        refresh()
    end)
    local flip=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    flip:SetPoint("TOPLEFT",11,-460)
    flip:SetSize(28,28)
    local flipLabel=label(settings,"GameFontHighlight","Move indicators above near screen bottom",43,-468)
    flip:SetHitRectInsets(0,-flipLabel:GetStringWidth()-8,0,0)
    flip:SetScript("OnClick",function(self)
        db.autoFlipIndicators=self:GetChecked() and true or false
        applyLayout()
        refresh()
    end)
    label(settings,"GameFontNormal","Screen alerts",16,-495)
    local shardScreen=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    shardScreen:SetPoint("TOPLEFT",11,-509)
    shardScreen:SetSize(26,26)
    local shardScreenLabel=label(settings,"GameFontHighlightSmall","Large low-shard warning",42,-516)
    shardScreen:SetHitRectInsets(0,-shardScreenLabel:GetStringWidth()-8,0,0)
    shardScreen:SetScript("OnClick",function(self)
        db.screenShardAlert=self:GetChecked() and true or false
        refresh()
    end)
    local healthScreen=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    healthScreen:SetPoint("TOPLEFT",11,-534)
    healthScreen:SetSize(26,26)
    local healthScreenLabel=label(settings,"GameFontHighlightSmall","Large no-Healthstone warning",42,-541)
    healthScreen:SetHitRectInsets(0,-healthScreenLabel:GetStringWidth()-8,0,0)
    healthScreen:SetScript("OnClick",function(self)
        db.screenHealthAlert=self:GetChecked() and true or false
        refresh()
    end)
    local armorScreen=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    armorScreen:SetPoint("TOPLEFT",11,-559)
    armorScreen:SetSize(26,26)
    local armorScreenLabel=label(settings,"GameFontHighlightSmall","Large missing-armor warning",42,-566)
    armorScreen:SetHitRectInsets(0,-armorScreenLabel:GetStringWidth()-8,0,0)
    armorScreen:SetScript("OnClick",function(self)
        db.screenArmorAlert=self:GetChecked() and true or false
        refresh()
    end)
    local moveAlerts=button(settings,174,108,"Move stack","Show all alerts; drag any one to move the stack, then lock it.",function(self)
        local unlocked=self:GetText()=="Move stack"
        setAlertsUnlocked(unlocked)
        self:SetText(unlocked and "Lock stack" or "Move stack")
    end)
    moveAlerts:ClearAllPoints()
    moveAlerts:SetPoint("TOPLEFT",174,-493)
    local alertSize=slider("Alert size","alertSize",590,65,160,5,100,setAlertSize)
    F.buildSummonSettings(summonPane)
    local show=button(settings,14,122,"","Show or hide the stone bar.",toggleBar)
    show:ClearAllPoints()
    show:SetPoint("TOPLEFT",16,-102)
    button(settings,14,124,"Reset position","Return the bar to its original position.",resetBar)
    settings.sync=function()
        syncReserve()
        syncExpiry()
        captionCheck:SetChecked(db.soulCaption~=false)
        captionCheck:SetEnabled(db.iconsOnly==true and sectionShown("Soulstone") and not InCombatLockdown())
        remind:SetChecked(db.soulReminder~=false)
        layout:SetEnabled(not InCombatLockdown())
        layout:SetChecked(db.iconsOnly==true)
        tips:SetChecked(db.iconTooltips~=false)
        tips:SetEnabled(db.iconsOnly==true)
        size:SetEnabled(not InCombatLockdown())
        check:SetChecked(db.flashShards~=false)
        flip:SetChecked(db.autoFlipIndicators~=false)
        shardScreen:SetChecked(db.screenShardAlert~=false)
        healthScreen:SetChecked(db.screenHealthAlert==true)
        armorScreen:SetChecked(db.screenArmorAlert~=false)
        moveAlerts:SetEnabled(not InCombatLockdown())
        alertSize:SetEnabled(not InCombatLockdown())
        show:SetText(not anySections() and "Show all sections" or (bar:IsShown() and "Hide bar" or "Show bar"))
    end
    local restoreWindow=setupWindow(settings)
    settings:SetScript("OnShow",function()
        restoreWindow()
        showTab(db.settingsTab)
        settings.sync()
        syncRows()
    end)
    settings:HookScript("OnHide",function()
        setAlertsUnlocked(false)
        moveAlerts:SetText("Move stack")
    end)
    settings:Hide()
    table.insert(UISpecialFrames,"FelCovenantSettings")

    local icon=CreateFrame("Button","FelCovenantMinimapButton",Minimap)
    icon:SetFrameStrata("MEDIUM")
    icon:SetFrameLevel(Minimap:GetFrameLevel()+8)
    icon:SetSize(30,30)
    icon:SetNormalTexture(art.."CovenantSeal")
    icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    icon:RegisterForClicks("LeftButtonUp","RightButtonUp")
    icon:RegisterForDrag("LeftButton")
    local function place()
        local a=db.minimapAngle or 2.5
        icon:ClearAllPoints()
        icon:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*Minimap:GetWidth()/2,math.sin(a)*Minimap:GetHeight()/2)
    end
    place()
    icon:SetScript("OnDragStart",function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local mx,my=Minimap:GetCenter()
            local scale=Minimap:GetEffectiveScale()
            db.minimapAngle=math.atan2(y/scale-my,x/scale-mx)
            place()
        end)
    end)
    icon:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    icon:SetScript("OnClick",function(_,key)
        if key=="RightButton" then toggleBar() else settings:SetShown(not settings:IsShown()) end
    end)
    icon:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("Fel Covenant")
        GameTooltip:AddLine("Manage Warlock stones, shards and summons.")
        GameTooltip:AddLine("Left-click: settings  |  Right-click: toggle stone bar")
        GameTooltip:AddLine("Drag: move minimap button  |  /fel settings")
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave",GameTooltip_Hide)
end

local events = CreateFrame("Frame")
local queued = false
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event,unit)
    if event=="PLAYER_LOGIN" then
        FelCovenantDB = FelCovenantDB or {}
        db=FelCovenantDB
        if db.iconsOnly == nil then db.iconsOnly = true end
        db.keep=tonumber(db.keep) or 20
        db.stoneBar=db.stoneBar or {}
        db.hiddenSections=db.hiddenSections or {}
        if not db.weaponStonesInitialized then
            db.hiddenSections.Firestone=true
            db.hiddenSections.Spellstone=true
            db.weaponStonesInitialized=true
        end
        F.prepareLayout(db)
        build()
        if db.stoneBar.hidden then bar:Hide() end
        appearance()
        buildSettings()
        F.buildDemonButton(settings,db,bar,settings.demonPane)
        SLASH_FELCOVENANT1="/fel"
        SlashCmdList.FELCOVENANT=function(msg)
            if msg=="icons" then settings:Show()
            elseif msg=="settings" then settings:SetShown(not settings:IsShown())
            elseif msg=="reset" then resetBar()
            else toggleBar() end
        end
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","GROUP_ROSTER_UPDATE","PLAYER_TARGET_CHANGED","SPELLS_CHANGED","BAG_UPDATE_COOLDOWN","UNIT_AURA"}) do self:RegisterEvent(e) end
    end
    if event=="PLAYER_LOGIN" then return end
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" or event=="SPELLS_CHANGED" or (event=="UNIT_AURA" and unit=="player") then
        updateBreath()
    end
    if event=="PLAYER_REGEN_ENABLED" then applyLayout() end
    if event=="PLAYER_REGEN_DISABLED" then
        refresh()
    elseif not queued and (event=="BAG_UPDATE_DELAYED" or event=="BAG_UPDATE_COOLDOWN" or event=="UNIT_AURA" or not InCombatLockdown()) then
        queued=true
        C_Timer.After(.15,function() queued=false refresh() end)
    end
end)




