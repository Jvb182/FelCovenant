local _, F = ...
local demons = {
    {688, "Imp"}, {697, "Voidwalker"}, {712, "Succubus"},
    {691, "Felhunter"}, {30146, "Felguard"}, {713, "Incubus"}
}
local styleNames = {"Classic","Clean","Relic","Sigil","Spectral"}
local atlas = "Interface\\AddOns\\FelCovenant\\Art\\DemonStyles"

local function paint(texture, index, style)
    if style == 1 and C_Spell.GetSpellTexture(demons[index][1]) then
        texture:SetTexture(C_Spell.GetSpellTexture(demons[index][1]))
        texture:SetTexCoord(.08,.92,.08,.92)
    else
        local row = (styleNames[style] and style ~= 1) and style-2 or 1
        texture:SetTexture(atlas)
        texture:SetTexCoord((index-1)/8,index/8,row/4,(row+1)/4)
    end
end

function F.buildDemonButton(settings, db, bar)
    db.demonButton = db.demonButton or {}
    local prefs = db.demonButton
    if prefs.show == nil then prefs.show = false end
    prefs.styles = prefs.styles or {}
    local main = CreateFrame("Button","FelCovenantDemonButton",UIParent,"SecureActionButtonTemplate,SecureHandlerBaseTemplate")
    main:Hide()
    main:SetSize(40,40)
    main:SetMovable(true)
    main:SetClampedToScreen(true)
    main:RegisterForClicks("LeftButtonDown","LeftButtonUp","RightButtonUp")
    main:RegisterForDrag("LeftButton")
    main:SetAttribute("type1","spell")
    main:SetAttribute("shift-type1","none")
    local rim = main:CreateTexture(nil,"BACKGROUND")
    rim:SetPoint("CENTER")
    rim:SetSize(44,44)
    rim:SetTexture("Interface\\AddOns\\FelCovenant\\Art\\FelRim")
    rim:SetVertexColor(.78,.42,1)
    rim:SetBlendMode("ADD")
    local image = main:CreateTexture(nil,"ARTWORK")
    image:SetAllPoints()
    main:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    local fly = CreateFrame("Frame",nil,main,"SecureHandlerStateTemplate,BackdropTemplate")
    fly:SetFrameLevel(main:GetFrameLevel()+3)
    fly:SetClampedToScreen(true)
    fly:EnableMouse(true)
    fly:SetSize(168,40)
    fly:SetPoint("BOTTOMLEFT",main,"TOPLEFT",0,4)
    fly:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    fly:SetBackdropColor(.055,.03,.08,.98)
    fly:SetBackdropBorderColor(.53,.32,.68,1)
    fly:Hide()
    main:SetFrameRef("flyout",fly)
    fly:SetAttribute("_onstate-combat", [[
        if newstate=="1" and self:IsShown() then
            self:RegisterAutoHide(.25)
            self:AddToAutoHide(self:GetParent())
        else
            self:UnregisterAutoHide()
        end
    ]])
    RegisterStateDriver(fly,"combat","[combat] 1; 0")
    fly:HookScript("OnEvent",function(self,event,button)
        if event=="GLOBAL_MOUSE_DOWN" and not InCombatLockdown() and not self:IsMouseOver() then
            if button~="RightButton" or not main:IsMouseOver() then self:Hide() end
        end
    end)
    fly:HookScript("OnShow",function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    fly:HookScript("OnHide",function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    SecureHandlerWrapScript(main,"OnClick",main,[[
        local fly=self:GetFrameRef("flyout")
        if button=="RightButton" and self:GetAttribute("hasDemons") then
            if fly:IsShown() then
                fly:Hide()
            else
                fly:Show()
                if fly:GetAttribute("state-combat")=="1" then
                    fly:RegisterAutoHide(.25)
                    fly:AddToAutoHide(self)
                end
            end
        elseif fly:IsShown() then
            fly:Hide()
        end
    ]])
    local rows, learned = {}, {}
    local preferred, active
    local function current()
        local family=UnitCreatureFamily("pet")
        if F.public(family) and type(family)=="string" and family~="" then
            for i,d in ipairs(demons) do
                if family==d[2] or (learned[i] and learned[i]:lower():find(family:lower(),1,true)) then return i end
            end
        end
    end
    local function draw()
        local hasPet=UnitExists("pet")
        active=hasPet and current() or nil
        local index=active or preferred or 1
        if hasPet and not active then
            SetPortraitTexture(image,"pet")
            image:SetTexCoord(.08,.92,.08,.92)
        else
            paint(image,index,prefs.styles[index])
        end
        local dead=hasPet and UnitIsDeadOrGhost("pet")
        local missing=not hasPet or (F.public(dead) and dead)
        image:SetDesaturated(missing and true or false)
        image:SetAlpha(missing and .66 or 1)
        for i,row in ipairs(rows) do paint(row.image,i,prefs.styles[i]) end
    end
    for i,d in ipairs(demons) do
        local row=CreateFrame("Button",nil,fly,"SecureActionButtonTemplate")
        rows[i]=row
        row:SetSize(160,31)
        row:RegisterForClicks("LeftButtonDown","LeftButtonUp")
        row:SetAttribute("type1","spell")
        row.image=row:CreateTexture(nil,"ARTWORK")
        row.image:SetSize(30,30)
        row.image:SetPoint("LEFT")
        row.title=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.title:SetPoint("LEFT",row.image,"RIGHT",5,0)
        row:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2","ADD")
        SecureHandlerWrapScript(row,"OnClick",main,[[return button, not down]], [[
            if message then
                control:SetAttribute("spell1",self:GetAttribute("spell1"))
                control:GetFrameRef("flyout"):Hide()
            end
        ]])
        row:HookScript("PostClick",function(_,_,down)
            if not down then preferred=i prefs.preferred=d[1] draw() end
        end)
    end
    local function refresh()
        if not InCombatLockdown() then
            local first,selected,n=nil,nil,0
            for i,d in ipairs(demons) do
                local spell=F.known({d[1]})
                learned[i]=spell
                local row=rows[i]
                row:SetShown(spell~=nil)
                row:SetAttribute("spell1",spell)
                if spell then
                    row.title:SetText(spell)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT",4,-4-n*32)
                    n=n+1
                    first=first or i
                    if d[1]==prefs.preferred then selected=i end
                end
            end
            local pet=current()
            preferred=selected or (learned[pet] and pet) or first
            main:SetAttribute("spell1",learned[preferred])
            main:SetAttribute("hasDemons",n>0)
            fly:SetHeight(8+32*math.max(1,n))
            if n==0 or prefs.show==false then fly:Hide() end
            main:SetShown(prefs.show~=false)
        end
        draw()
    end
    main:SetScript("OnEnter",function(self)
        if db.iconTooltips==false then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(active and demons[active][2] or "Demon companion")
        GameTooltip:AddLine(preferred and ("Left-click: "..learned[preferred]) or "Learn a summon spell to call a demon.",1,.9,.65)
        GameTooltip:AddLine("Right-click to choose a demon. Shift-drag to move.",.8,.8,.8,true)
        GameTooltip:Show()
    end)
    main:SetScript("OnLeave",GameTooltip_Hide)
    local function position(reset)
        local cx,cy=UIParent:GetCenter()
        local x,y=prefs.x,prefs.y
        if reset or not x or not y then
            local bx,by=bar:GetCenter()
            local ratio=bar:GetEffectiveScale()/UIParent:GetEffectiveScale()
            x=(bx and bx*ratio or cx)-cx
            y=(by and (by+bar:GetHeight()/2)*ratio or cy)-cy+36
        end
        main:ClearAllPoints()
        main:SetPoint("CENTER",UIParent,"CENTER",x,y)
        prefs.x,prefs.y=x,y
    end
    position(false)
    main:SetScript("OnDragStart",function()
        if IsShiftKeyDown() and not InCombatLockdown() then fly:Hide() main:StartMoving() main.moving=true end
    end)
    main:SetScript("OnDragStop",function()
        if main.moving then
            main:StopMovingOrSizing()
            main.moving=nil
            local x,y=main:GetCenter()
            local cx,cy=UIParent:GetCenter()
            prefs.x,prefs.y=x-cx,y-cy
        end
    end)
    local function caption(font,title,x,y)
        local t=settings:CreateFontString(nil,"OVERLAY",font)
        t:SetPoint("TOPLEFT",x,-y)
        t:SetText(title)
        return t
    end
    caption("GameFontNormal","Demon companion",16,635)
    local show=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
    show:SetPoint("TOPLEFT",11,-657)
    show:SetSize(26,26)
    caption("GameFontHighlightSmall","Show standalone demon button",42,664)
    show:SetHitRectInsets(0,-130,0,0)
    local function button(title,x,y,width)
        local b=CreateFrame("Button",nil,settings,"UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT",x,-y)
        b:SetSize(width,23)
        b:SetText(title)
        return b
    end
    local reset=button("Reset demon position",16,689,155)
    reset:SetScript("OnClick",function() if not InCombatLockdown() then position(true) end end)
    caption("GameFontHighlightSmall","Choose a demon to style",310,550)
    local picker=button("",310,574,134)
    local previews={}
    local viewed=1
    local function sync()
        show:SetChecked(prefs.show~=false)
        show:SetEnabled(not InCombatLockdown())
        reset:SetEnabled(not InCombatLockdown())
        picker:SetText(demons[viewed][2].."  >")
        for style,b in ipairs(previews) do
            paint(b.image,viewed,style)
            b.check:SetShown(style==(prefs.styles[viewed] or 3))
        end
    end
    show:SetScript("OnClick",function(self)
        if not InCombatLockdown() then prefs.show=self:GetChecked() and true or false refresh() end
        sync()
    end)
    picker:SetScript("OnClick",function() viewed=viewed%#demons+1 sync() end)
    for style,name in ipairs(styleNames) do
        local x=468+(style-1)*60
        caption("GameFontNormalSmall",name,x,550)
        local b=CreateFrame("Button",nil,settings)
        previews[style]=b
        b:SetSize(36,36)
        b:SetPoint("TOPLEFT",x,-572)
        b.image=b:CreateTexture(nil,"ARTWORK")
        b.image:SetAllPoints()
        b.check=b:CreateTexture(nil,"OVERLAY")
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetSize(18,18)
        b.check:SetPoint("BOTTOMRIGHT",4,-3)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
        b:SetScript("OnClick",function() prefs.styles[viewed]=style draw() sync() end)
    end
    caption("GameFontHighlightSmall","Right-click the companion to summon and remember a demon.",310,619)
    refresh()
    viewed=preferred or 1
    settings:HookScript("OnShow",sync)
    local events=CreateFrame("Frame")
    for _,event in ipairs({"UNIT_PET","UNIT_HEALTH","SPELLS_CHANGED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do events:RegisterEvent(event) end
    events:SetScript("OnEvent",function(_,event,unit)
        if event=="UNIT_HEALTH" then
            if unit=="pet" then draw() end
        elseif event~="UNIT_PET" or unit=="player" then
            refresh()
            if settings:IsShown() then sync() end
        end
    end)
end
