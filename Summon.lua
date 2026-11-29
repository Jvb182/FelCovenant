local _,F=...
local spellID=698
local pageSize=8
local defaultMessage="Click to summon {name}!"
local pending
local menu,anchor
local page,rows,members=1,{},{}

function F.summonMessage()
    local value=FelCovenantDB.summonMessage
    if value==nil then return defaultMessage end
    return value
end

function F.renderSummonMessage(template,name)
    local msg=template:gsub("{name}",function() return name end):gsub("[%c|]"," ")
    if #msg>255 then
        local limit=255
        while msg:byte(limit+1)>=128 and msg:byte(limit+1)<192 do limit=limit-1 end
        msg=msg:sub(1,limit)
    end
    return msg:match("^%s*(.-)%s*$")
end

local messageField
function F.openSummonEditor()
    FelCovenantSettings:Show()
    if FelCovenantSettings.showTab then FelCovenantSettings.showTab("summons") end
    messageField:SetFocus()
    messageField:SetCursorPosition(#messageField:GetText())
end

function F.buildSummonField(parent,y)
    local field=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    field:SetPoint("TOPLEFT",310,-(y or 446))
    field:SetSize(454,68)
    field:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    field:SetBackdropColor(.025,.017,.035,1)
    field:SetBackdropBorderColor(.48,.38,.55,1)
    local edit=CreateFrame("EditBox",nil,field)
    messageField=edit
    edit:SetAllPoints()
    edit:SetTextInsets(9,9,6,6)
    edit:SetFontObject(ChatFontNormal)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(200)
    edit:SetAutoFocus(false)
    local save=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    save:SetSize(100,23)
    save:SetPoint("TOPRIGHT",field,"BOTTOMRIGHT",0,-5)
    save:SetText("Save message")
    local function reset()
        edit:SetText(F.summonMessage())
        edit:ClearFocus()
        save:Disable()
    end
    local function commit()
        FelCovenantDB.summonMessage=edit:GetText()
        reset()
    end
    edit:SetScript("OnTextChanged",function() save:SetEnabled(edit:GetText()~=F.summonMessage()) end)
    edit:SetScript("OnEscapePressed",reset)
    edit:SetScript("OnEnterPressed",commit)
    save:SetScript("OnClick",commit)
    parent:HookScript("OnHide",reset)
    reset()
end

local function render()
    if InCombatLockdown() then return end
    members={}
    for name,unit in pairs(F.roster()) do
        if not UnitIsUnit(unit,"player") then
            members[#members+1]={name=name,unit=unit,guid=UnitGUID(unit)}
        end
    end
    table.sort(members,function(a,b) return a.name<b.name end)
    local pages=math.max(1,math.ceil(#members/pageSize))
    page=math.min(page,pages)
    local learned=F.known({spellID})
    for i,row in ipairs(rows) do
        local member=members[(page-1)*pageSize+i]
        row.member=member
        row:SetAttribute("type",nil)
        if member then
            local online=UnitIsConnected(member.unit)
            local dead=UnitIsDeadOrGhost(member.unit)
            row:SetText(member.name..(not online and " (offline)" or dead and " (dead)" or ""))
            local usable=learned and online and not dead
            row:SetEnabled(usable and true or false)
            if usable then
                row:SetAttribute("macrotext","/cast [nocombat,@"..member.unit..",exists,help,nodead] "..learned)
                row:SetAttribute("type","macro")
            end
        end
        row:SetShown(member~=nil)
    end
    menu.status:SetText(#members==0 and "Join a party or raid" or not learned and "Learn Ritual of Summoning" or ("Choose a player   %d/%d"):format(page,pages))
    menu.prev:SetEnabled(page>1)
    menu.next:SetEnabled(page<pages)
    menu:SetHeight(68+math.min(pageSize,math.max(0,#members-(page-1)*pageSize))*24)
end

function F.prepareSummon(name,guid,unit)
    if not F.public(guid) or not guid or not unit then return false end
    local current=UnitGUID(unit)
    if not F.public(current) or current~=guid then return false end
    if not pending or pending.guid~=guid or pending.untilTime<GetTime() then
        pending={name=name,guid=guid,unit=unit,untilTime=GetTime()+4}
    end
    return true
end

local function makeMenu(parent)
    menu=CreateFrame("Frame","FelCovenantSummonMenu",parent,"SecureHandlerStateTemplate,BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:SetWidth(211)
    menu:EnableMouse(true)
    menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    menu:SetBackdropColor(.04,.04,.075,.98) menu:SetBackdropBorderColor(.26,.71,.69)
    menu:Hide()
    menu:SetAttribute("_onstate-combat","if newstate == 'yes' then self:Hide() end")
    RegisterStateDriver(menu,"combat","[combat] yes; no")
    local title=menu:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("TOPLEFT",9,-8) title:SetText("Ritual of Summoning")
    local close=CreateFrame("Button",nil,menu,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",2,2) close:SetScript("OnClick",function() menu:Hide() end)
    menu.status=menu:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    menu.status:SetPoint("TOPLEFT",9,-28)
    for i=1,pageSize do
        local row=CreateFrame("Button",nil,menu,"SecureActionButtonTemplate,UIPanelButtonTemplate")
        row:SetPoint("TOPLEFT",7,-44-(i-1)*24) row:SetSize(197,23)
        row:RegisterForClicks("AnyUp")
        row:SetScript("PreClick",function(self)
            if InCombatLockdown() then return end
            local m=self.member
            if not m or not m.guid or UnitGUID(m.unit)~=m.guid or not UnitIsConnected(m.unit) then
                self:SetAttribute("type",nil) pending=nil return
            end
            F.prepareSummon(m.name,m.guid,m.unit)
        end)
        rows[i]=row
    end
    for i,key in ipairs({"prev","next"}) do
        local b=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
        b:SetPoint("BOTTOM",i==1 and -22 or 22,3) b:SetSize(38,19)
        b:SetText(i==1 and "<" or ">")
        local delta=i==1 and -1 or 1
        b:SetScript("OnClick",function() page=page+delta render() end)
        menu[key]=b
    end
end

function F.toggleSummon(launcher,parent)
    if InCombatLockdown() then return F.say("Open the summon roster after combat.") end
    if not menu then makeMenu(parent) end
    if menu:IsShown() and launcher==anchor then menu:Hide() return end
    page,anchor=1,launcher
    render()
    menu:ClearAllPoints()
    if launcher:GetBottom() and launcher:GetBottom()*launcher:GetEffectiveScale()>menu:GetHeight()*menu:GetEffectiveScale()+8 then
        menu:SetPoint("TOP",launcher,"BOTTOM",0,-5)
    else menu:SetPoint("BOTTOM",launcher,"TOP",0,5) end
    menu:Show()
end

function F.closeSummon()
    if menu and not InCombatLockdown() then menu:Hide() end
end

local events=CreateFrame("Frame")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
for _,event in ipairs({"UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}) do
    events:RegisterUnitEvent(event,"player")
end
local function complete(ref,success)
    if pending~=ref then return end
    if success then
        if F.onSummonCastSuccess then F.onSummonCastSuccess(ref.name,ref.guid) end
    elseif F.onSummonCastFailed then F.onSummonCastFailed(ref.name,ref.guid) end
    pending=nil
end
events:SetScript("OnEvent",function(_,event,unit,a,b,c)
    if event=="GROUP_ROSTER_UPDATE" then
        if menu and menu:IsVisible() then render() end
        return
    elseif event=="PLAYER_ENTERING_WORLD" then pending=nil F.closeSummon() return end
    if not pending or not F.public(a) or not F.public(b) then return end
    if GetTime()>pending.untilTime then pending=nil return end
    if event=="UNIT_SPELLCAST_SENT" then
        if not F.public(c) or c~=spellID or not b then return end
        if type(a)=="string" and a~="" and a~=pending.name and a~=pending.name:match("^[^-]+") then pending=nil return end
        pending.cast=b
        pending.untilTime=GetTime()+15
        if F.onSummonCastStart then F.onSummonCastStart(pending.name,pending.guid) end
    elseif pending.cast and pending.cast==a and b==spellID then
        if event=="UNIT_SPELLCAST_CHANNEL_START" or event=="UNIT_SPELLCAST_SUCCEEDED" then
            F.closeSummon()
            if event=="UNIT_SPELLCAST_CHANNEL_START" then
                pending.channeled=true
                pending.channelStart=GetTime()
                if UnitChannelInfo then
                    local _,_,_,_,ending=UnitChannelInfo("player")
                    if F.public(ending) and type(ending)=="number" then pending.channelEnd=ending/1000 end
                end
            end
            if not pending.announced then
                pending.announced=true
                local msg=F.renderSummonMessage(F.summonMessage(),pending.name)
                if msg~="" then
                    local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
                    if not send or not pcall(send,msg,"SAY") then F.say("The client could not send the summon announcement.") end
                end
            end
        end
        if event=="UNIT_SPELLCAST_SUCCEEDED" then
            local ref=pending
            ref.succeeded=true
            if not ref.channeled then
                C_Timer.After(.25,function()
                    if pending==ref and not ref.channeled then complete(ref,true) end
                end)
            end
        elseif event=="UNIT_SPELLCAST_CHANNEL_STOP" and pending.channeled then
            local ref=pending
            if not F.public(c) or c then complete(ref,false)
            else
                local finished=ref.channelEnd and GetTime()>=ref.channelEnd-.35
                    or not ref.channelEnd and GetTime()-(ref.channelStart or GetTime())>=4
                C_Timer.After(.25,function()
                    if pending==ref then complete(ref,finished and ref.succeeded) end
                end)
            end
        elseif event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" then
            complete(pending,false)
        end
    end
end)
