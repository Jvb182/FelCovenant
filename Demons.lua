local _, F = ...
local demons = {
    {688, "Imp"}, {697, "Voidwalker"}, {712, "Succubus"},
    {691, "Felhunter"}, {30146, "Felguard"}, {713, "Incubus"},
    {126, "Eye of Kilrogg"}
}
local styleNames = {"Classic","Clean","Relic","Sigil","Spectral"}
local atlas = "Interface\\AddOns\\FelCovenant\\Art\\DemonStyles"
local eyeAtlas = "Interface\\AddOns\\FelCovenant\\Art\\EyeStyles"

local function paint(texture, index, style)
    style = styleNames[style] and style or 3
    if index == 7 and style ~= 1 then
        local tile=style-2
        local col=tile%2
        local row=math.floor(tile/2)
        texture:SetTexture(eyeAtlas)
        texture:SetTexCoord(col/2+.005,(col+1)/2-.005,row/2+.005,(row+1)/2-.005)
    elseif style == 1 and C_Spell.GetSpellTexture(demons[index][1]) then
        texture:SetTexture(C_Spell.GetSpellTexture(demons[index][1]))
        texture:SetTexCoord(.08,.92,.08,.92)
    else
        local row = (styleNames[style] and style ~= 1) and style-2 or 1
        texture:SetTexture(atlas)
        texture:SetTexCoord((index-1)/8,index/8,row/4,(row+1)/4)
    end
end

function F.buildDemonButton(settings, db, bar, demonPane)
    db.demonButton = db.demonButton or {}
    local prefs = db.demonButton
    if prefs.show == nil then prefs.show = false end
    prefs.styles = prefs.styles or {}
    if type(prefs.hidden) ~= "table" then prefs.hidden = {} end
    if prefs.hidden[7] == nil then prefs.hidden[7] = true end
    local ordered,seen={},{}
    if type(prefs.order) == "table" then
        for _,index in ipairs(prefs.order) do
            if type(index)=="number" and demons[index] and not seen[index] then
                ordered[#ordered+1]=index
                seen[index]=true
            end
        end
    end
    for index=1,#demons do
        if not seen[index] then ordered[#ordered+1]=index end
    end
    prefs.order=ordered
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
        local scouting=active==7
        if scouting then active=nil end
        local index=active or preferred or 1
        if hasPet and not active and not scouting then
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
        row:SetAttribute("scout",i==7)
        row.image=row:CreateTexture(nil,"ARTWORK")
        row.image:SetSize(30,30)
        row.image:SetPoint("LEFT")
        row.title=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.title:SetPoint("LEFT",row.image,"RIGHT",5,0)
        row:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2","ADD")
        SecureHandlerWrapScript(row,"OnClick",main,[[return button, not down]], [[
            if message then
                if not self:GetAttribute("scout") then
                    control:SetAttribute("spell1",self:GetAttribute("spell1"))
                end
                control:GetFrameRef("flyout"):Hide()
            end
        ]])
        row:HookScript("PostClick",function(_,_,down)
            if not down and i~=7 then preferred=i prefs.preferred=d[1] draw() end
        end)
    end
    local function refresh()
        if not InCombatLockdown() then
            local first,selected,n=nil,nil,0
            for _,i in ipairs(prefs.order) do
                local d=demons[i]
                local spell=F.known({d[1]})
                learned[i]=spell
                local row=rows[i]
                row:SetShown(spell~=nil and not prefs.hidden[i])
                row:SetAttribute("spell1",spell)
                if spell and not prefs.hidden[i] then
                    row.title:SetText(spell)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT",4,-4-n*32)
                    n=n+1
                    if i~=7 then
                        first=first or i
                        if d[1]==prefs.preferred then selected=i end
                    end
                end
            end
            local pet=current()
            preferred=selected or (pet and pet~=7 and learned[pet] and not prefs.hidden[pet] and pet) or first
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
    local function demonCaption(font,text,x,y)
        local title=demonPane:CreateFontString(nil,"OVERLAY",font)
        title:SetPoint("TOPLEFT",x,-y)
        title:SetText(text)
        return title
    end
    demonCaption("GameFontNormal","Choose demons and scout order",310,54)
    local hint=demonCaption("GameFontHighlightSmall","Drag a demon name or handle to reorder the flyout.",310,78)
    demonCaption("GameFontNormalSmall","Show",310,112)
    demonCaption("GameFontNormalSmall","Demon",342,112)
    demonCaption("GameFontNormalSmall","Order",425,112)
    for style,name in ipairs(styleNames) do
        demonCaption("GameFontNormalSmall",name,521+(style-1)*48,112)
    end
    demonCaption("GameFontHighlightSmall","Eye of Kilrogg is an optional scout; it never changes your preferred demon.",310,482)
    demonCaption("GameFontHighlightSmall","Right-click the companion to choose a demon. Shift-drag it to move.",310,505)
    local editorRows={}
    local dropLine=demonPane:CreateTexture(nil,"OVERLAY",nil,7)
    dropLine:SetColorTexture(.87,.42,1,1)
    dropLine:SetSize(195,3)
    dropLine:Hide()
    local activeDrag
    local function slotAtCursor()
        local x,y=GetCursorPosition()
        local scale=UIParent:GetEffectiveScale()
        x,y=x/scale,y/scale
        local first,last=editorRows[1].handle,editorRows[#editorRows].handle
        if x<first:GetLeft()-85 or x>first:GetRight()+5
            or y>first:GetTop()+6 or y<last:GetBottom()-6 then return nil end
        local nearest,distance
        for slot,row in ipairs(editorRows) do
            local middle=(row.handle:GetTop()+row.handle:GetBottom())/2
            local delta=math.abs(y-middle)
            if not distance or delta<distance then nearest,distance=slot,delta end
        end
        return nearest
    end
    local function updateDrop(source)
        local target=slotAtCursor()
        if not target or target==source then dropLine:Hide() return end
        local y=135+(target-1)*46+(target>source and 39 or -3)
        dropLine:ClearAllPoints()
        dropLine:SetPoint("TOPLEFT",demonPane,"TOPLEFT",337,-y)
        dropLine:Show()
    end
    local function sync()
        local edit=not InCombatLockdown()
        show:SetChecked(prefs.show~=false)
        show:SetEnabled(edit)
        reset:SetEnabled(edit)
        hint:SetText(edit and "Drag a demon name or handle to reorder the flyout." or "Arrange demons after combat.")
        for slot,row in ipairs(editorRows) do
            local index=prefs.order[slot]
            row.name:SetText(demons[index][2])
            local known=F.known({demons[index][1]})~=nil
            row.name:SetTextColor(known and 1 or .55,known and 1 or .55,known and 1 or .55)
            row.show:SetChecked(not prefs.hidden[index])
            row.show:SetEnabled(edit)
            row.handle:SetEnabled(edit)
            row.dragName:SetEnabled(edit)
            for style,choice in ipairs(row.choices) do
                paint(choice.image,index,style)
                local selected=style==(styleNames[prefs.styles[index]] and prefs.styles[index] or 3)
                choice.check:SetShown(selected)
                choice.edge:SetShown(selected)
                choice:SetEnabled(edit)
            end
        end
    end
    local function beginDrag(widget,slot)
        if InCombatLockdown() then return end
        activeDrag=widget
        editorRows[slot].name:SetTextColor(1,.68,1)
        GameTooltip:Hide()
        widget:SetScript("OnUpdate",function() updateDrop(slot) end)
    end
    local function endDrag(widget,slot)
        if activeDrag~=widget then return end
        widget:SetScript("OnUpdate",nil)
        activeDrag=nil
        dropLine:Hide()
        if InCombatLockdown() then sync() return end
        local target=slotAtCursor()
        if target and target~=slot then
            local index=table.remove(prefs.order,slot)
            table.insert(prefs.order,target,index)
            refresh()
        end
        sync()
    end
    for slot=1,#demons do
        local y=133+(slot-1)*46
        local row={choices={}}
        editorRows[slot]=row
        row.name=demonCaption("GameFontHighlightSmall","",342,y+8)
        row.show=CreateFrame("CheckButton",nil,demonPane,"UICheckButtonTemplate")
        row.show:SetSize(26,26)
        row.show:SetPoint("TOPLEFT",307,-y)
        row.show:SetScript("OnClick",function(self)
            if InCombatLockdown() then sync() return end
            prefs.hidden[prefs.order[slot]]=not self:GetChecked()
            refresh()
            sync()
        end)
        row.handle=CreateFrame("Button",nil,demonPane,"UIPanelButtonTemplate")
        row.handle:SetSize(87,23)
        row.handle:SetPoint("TOPLEFT",425,-y)
        row.handle:SetText("Drag")
        row.dragName=CreateFrame("Button",nil,demonPane)
        row.dragName:SetPoint("TOPLEFT",341,-y)
        row.dragName:SetSize(81,26)
        for _,widget in ipairs({row.handle,row.dragName}) do
            widget:RegisterForDrag("LeftButton")
            widget:SetScript("OnDragStart",function(self) beginDrag(self,slot) end)
            widget:SetScript("OnDragStop",function(self) endDrag(self,slot) end)
            widget:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_TOP")
                GameTooltip:SetText("Drag to reorder")
                GameTooltip:Show()
            end)
            widget:SetScript("OnLeave",GameTooltip_Hide)
        end
        for style=1,#styleNames do
            local choice=CreateFrame("Button",nil,demonPane)
            choice:SetSize(32,32)
            choice:SetPoint("TOPLEFT",525+(style-1)*48,-y+2)
            choice.edge=choice:CreateTexture(nil,"BACKGROUND")
            choice.edge:SetAllPoints()
            choice.edge:SetColorTexture(.78,.56,1,1)
            choice.image=choice:CreateTexture(nil,"ARTWORK")
            choice.image:SetPoint("TOPLEFT",2,-2)
            choice.image:SetPoint("BOTTOMRIGHT",-2,2)
            choice.check=choice:CreateTexture(nil,"OVERLAY")
            choice.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            choice.check:SetSize(18,18)
            choice.check:SetPoint("BOTTOMRIGHT",4,-3)
            choice:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
            choice:SetScript("OnClick",function()
                if InCombatLockdown() then return end
                prefs.styles[prefs.order[slot]]=style
                draw()
                sync()
            end)
            row.choices[style]=choice
        end
    end
    show:SetScript("OnClick",function(self)
        if not InCombatLockdown() then prefs.show=self:GetChecked() and true or false refresh() end
        sync()
    end)
    demonPane:RegisterEvent("PLAYER_REGEN_ENABLED")
    demonPane:RegisterEvent("PLAYER_REGEN_DISABLED")
    demonPane:SetScript("OnEvent",function()
        if activeDrag and InCombatLockdown() then
            activeDrag:SetScript("OnUpdate",nil)
            activeDrag=nil
            dropLine:Hide()
        end
        if demonPane:IsVisible() then sync() end
    end)
    demonPane:SetScript("OnHide",function()
        if activeDrag then activeDrag:SetScript("OnUpdate",nil) activeDrag=nil end
        dropLine:Hide()
    end)
    demonPane:SetScript("OnShow",sync)
    refresh()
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
