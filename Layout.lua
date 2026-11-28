local _, F = ...
local names={"Soul Shards","Healthstone","Soulstone","Demon Armor","Summon","Unending Breath","Firestone","Spellstone"}
local styles={"Classic","Clean","Relic","Sigil","Spectral"}
local classic={"INV_Misc_Gem_Amethyst_02","INV_Stone_04","INV_Misc_Orb_04","Spell_Shadow_RagingScream","Spell_Shadow_Twilight","Spell_Shadow_DemonBreath"}

function F.prepareLayout(db)
    local order,seen={},{}
    local function add(id)
        if names[id] and type(id)=="number" and not seen[id] then
            order[#order+1]=id
            seen[id]=true
        end
    end
    if type(db.buttonOrder)=="table" then
        for _,id in ipairs(db.buttonOrder) do add(id) end
    end
    for id in ipairs(names) do add(id) end
    db.buttonOrder=order
    if type(db.gridColumns)~="number" then db.gridColumns=db.vertical and 1 or #names end
    db.gridColumns=math.max(1,math.min(#names,math.floor(db.gridColumns)))
    if type(db.iconStyles)~="table" then db.iconStyles={} end
end

function F.paintIcon(texture,id,style)
    style=styles[style] and style or 3
    if style==1 and id>=7 then
        texture:SetTexture(C_Spell.GetSpellTexture(id==7 and 6366 or 2362))
        texture:SetTexCoord(.08,.92,.08,.92)
    elseif style==1 then
        texture:SetTexture("Interface\\Icons\\"..classic[id])
        texture:SetTexCoord(.08,.92,.08,.92)
    else
        texture:SetTexture("Interface\\AddOns\\FelCovenant\\Art\\SpellStyles")
        texture:SetTexCoord((id-1)/8,id/8,(style-2)/4,(style-1)/4)
    end
end

function F.buildLayoutControls(parent,db,apply)
    local editor=CreateFrame("Frame",nil,parent)
    editor:SetSize(490,354)
    editor:SetPoint("TOPLEFT",296,-38)
    local function caption(font,text,x,y)
        local title=editor:CreateFontString(nil,"OVERLAY",font)
        title:SetPoint("TOPLEFT",x,-y)
        title:SetText(text)
        return title
    end
    local function control(title,x,y,w,callback)
        local b=CreateFrame("Button",nil,editor,"UIPanelButtonTemplate")
        b:SetSize(w,23)
        b:SetPoint("TOPLEFT",x,-y)
        b:SetText(title)
        b:SetScript("OnClick",callback)
        return b
    end
    caption("GameFontNormal","Choose spells and their order",14,15)
    caption("GameFontHighlightSmall","Columns",280,16)
    local sync
    local function change()
        apply()
        sync()
    end
    local fewer=control("-",356,9,30,function()
        if InCombatLockdown() then return end
        db.gridColumns=math.max(1,db.gridColumns-1)
        change()
    end)
    local columnCount=caption("GameFontHighlight", "",398,16)
    local more=control("+",438,9,30,function()
        if InCombatLockdown() then return end
        db.gridColumns=math.min(#names,db.gridColumns+1)
        change()
    end)
    local hint=caption("GameFontHighlightSmall","",14,34)
    caption("GameFontNormalSmall","Show",14,52)
    caption("GameFontNormalSmall","Order",150,52)
    for i,name in ipairs(styles) do caption("GameFontNormalSmall",name,225+(i-1)*48,52) end
    local rows={}
    local dropLine=editor:CreateTexture(nil,"OVERLAY",nil,7)
    dropLine:SetColorTexture(.87,.42,1,1)
    dropLine:SetSize(208,3)
    dropLine:Hide()
    local activeDrag
    local function slotAtCursor()
        local x,y=GetCursorPosition()
        local scale=UIParent:GetEffectiveScale()
        x,y=x/scale,y/scale
        if x<editor:GetLeft() or x>editor:GetRight() then return nil end
        local first,last=rows[1].handle,rows[#rows].handle
        if y>first:GetTop()+6 or y<last:GetBottom()-6 then return nil end
        local nearest,distance
        for slot,row in ipairs(rows) do
            local middle=(row.handle:GetTop()+row.handle:GetBottom())/2
            local delta=math.abs(y-middle)
            if not distance or delta<distance then nearest,distance=slot,delta end
        end
        return nearest
    end
    local function updateDrop(source)
        local target=slotAtCursor()
        if not target or target==source then dropLine:Hide() return end
        local y=72+(target-1)*36+(target>source and 30 or -3)
        dropLine:ClearAllPoints()
        dropLine:SetPoint("TOPLEFT",editor,"TOPLEFT",12,-y)
        dropLine:Show()
    end
    local function beginDrag(widget,slot)
        if InCombatLockdown() then return end
        activeDrag=widget
        rows[slot].name:SetTextColor(1,.68,1)
        GameTooltip:Hide()
        widget:SetScript("OnUpdate",function() updateDrop(slot) end)
    end
    local function endDrag(widget,slot)
        if activeDrag~=widget then return end
        widget:SetScript("OnUpdate",nil)
        activeDrag=nil
        rows[slot].name:SetTextColor(1,1,1)
        dropLine:Hide()
        if InCombatLockdown() then return end
        local target=slotAtCursor()
        if not target or target==slot then return end
        local id=table.remove(db.buttonOrder,slot)
        table.insert(db.buttonOrder,target,id)
        change()
    end
    for slot=1,#names do
        local row={choices={}}
        rows[slot]=row
        local y=72+(slot-1)*36
        row.name=caption("GameFontHighlightSmall","",43,y+7)
        row.show=CreateFrame("CheckButton",nil,editor,"UICheckButtonTemplate")
        row.show:SetSize(26,26)
        row.show:SetPoint("TOPLEFT",12,-y)
        row.show:SetScript("OnClick",function(self)
            if InCombatLockdown() then return end
            local id=db.buttonOrder[slot]
            if id==6 then db.waterBreath=self:GetChecked() and true or false
            elseif self:GetChecked() then db.hiddenSections[names[id]]=nil
            else db.hiddenSections[names[id]]=true end
            change()
        end)
        row.handle=control("Drag",133,y,87,function() end)
        row.dragName=CreateFrame("Button",nil,editor)
        row.dragName:SetPoint("TOPLEFT",41,-y)
        row.dragName:SetSize(87,26)
        for _,widget in ipairs({row.handle,row.dragName}) do
            widget:RegisterForDrag("LeftButton")
            widget:SetScript("OnDragStart",function(self) beginDrag(self,slot) end)
            widget:SetScript("OnDragStop",function(self) endDrag(self,slot) end)
            widget:SetScript("OnEnter",function(self)
                if self==row.dragName then row.name:SetTextColor(1,.68,1) end
                GameTooltip:SetOwner(self,"ANCHOR_TOP")
                GameTooltip:SetText("Drag to reorder")
                GameTooltip:Show()
            end)
            widget:SetScript("OnLeave",function()
                row.name:SetTextColor(1,1,1)
                GameTooltip:Hide()
            end)
        end
        for style=1,#styles do
            local b=CreateFrame("Button",nil,editor)
            b:SetPoint("TOPLEFT",229+(style-1)*48,-y+3)
            b:SetSize(31,31)
            b.edge=b:CreateTexture(nil,"BACKGROUND")
            b.edge:SetAllPoints()
            b.edge:SetColorTexture(.78,.56,1,1)
            local bg=b:CreateTexture(nil,"BORDER")
            bg:SetPoint("TOPLEFT",2,-2)
            bg:SetPoint("BOTTOMRIGHT",-2,2)
            bg:SetColorTexture(.08,.055,.10,1)
            b.art=b:CreateTexture(nil,"ARTWORK")
            b.art:SetAllPoints(bg)
            b.check=b:CreateTexture(nil,"OVERLAY")
            b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            b.check:SetSize(18,18)
            b.check:SetPoint("BOTTOMRIGHT",4,-3)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
            b:SetScript("OnClick",function()
                if InCombatLockdown() then return end
                db.iconStyles[db.buttonOrder[slot]]=style
                change()
            end)
            row.choices[style]=b
        end
    end
    sync=function()
        local edit=not InCombatLockdown()
        columnCount:SetText(db.gridColumns)
        fewer:SetEnabled(edit and db.gridColumns>1)
        more:SetEnabled(edit and db.gridColumns<#names)
        hint:SetText(edit and "Drag a spell name or handle to reorder. Columns wrap into rows." or "Arrange the bar after combat.")
        for slot,row in ipairs(rows) do
            local id=db.buttonOrder[slot]
            row.name:SetText(names[id])
            local shown
            if id==6 then shown=db.waterBreath~=false else shown=not db.hiddenSections[names[id]] end
            row.show:SetChecked(shown)
            row.show:SetEnabled(edit)
            row.handle:SetEnabled(edit)
            row.dragName:SetEnabled(edit)
            for style,b in ipairs(row.choices) do
                F.paintIcon(b.art,id,style)
                local selected=style==(styles[db.iconStyles[id]] and db.iconStyles[id] or 3)
                b.edge:SetShown(selected)
                b.check:SetShown(selected)
                b:SetEnabled(edit)
            end
        end
    end
    editor:RegisterEvent("PLAYER_REGEN_ENABLED")
    editor:RegisterEvent("PLAYER_REGEN_DISABLED")
    editor:SetScript("OnEvent",function()
        if InCombatLockdown() and activeDrag then
            activeDrag:SetScript("OnUpdate",nil)
            activeDrag=nil
            dropLine:Hide()
            for _,row in ipairs(rows) do row.name:SetTextColor(1,1,1) end
        end
        if editor:IsVisible() then sync() end
    end)
    editor:SetScript("OnHide",function()
        if activeDrag then activeDrag:SetScript("OnUpdate",nil) activeDrag=nil end
        dropLine:Hide()
        for _,row in ipairs(rows) do row.name:SetTextColor(1,1,1) end
    end)
    editor:SetScript("OnShow",sync)
    return sync
end
