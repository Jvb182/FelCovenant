local _,F=...
local ritualID=698
local pageSize=8
local defaultKeywords="1\n123\nsum\nsumm\nsummon\nsummon pls\nsummon please"
local queue={}
local menu,launcher,badge,panelValue
local page=1
local chatUnavailable={}

local function prefs()
    FelCovenantDB=FelCovenantDB or {}
    FelCovenantDB.summonDesk=FelCovenantDB.summonDesk or {}
    local db=FelCovenantDB.summonDesk
    if db.keywords==nil then db.keywords=defaultKeywords end
    if db.party==nil then db.party=true end
    if db.raid==nil then db.raid=true end
    if db.whisper==nil then db.whisper=true end
    if db.autoClear==nil then db.autoClear=true end
    db.arrival=math.max(30,math.min(300,tonumber(db.arrival) or 90))
    db.size=math.max(80,math.min(140,tonumber(db.size) or 100))
    return db
end

local function clean(text)
    return text:lower():gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," "):gsub("[!?.]+$",""):gsub("%s+$","")
end

function F.summonRequestMatches(message,keywords)
    if not F.public(message) or type(message)~="string" then return false end
    local wanted=clean(message)
    if wanted=="" then return false end
    if type(keywords)~="string" then keywords=defaultKeywords end
    for line in keywords:gmatch("[^\r\n]+") do
        if clean(line)==wanted then return true end
    end
    return false
end

local function find(name,guid)
    for _,item in ipairs(queue) do
        if guid and item.guid==guid or item.name==name then return item end
    end
end

local function retryRemaining(item,now,timeout)
    return math.max(0,math.ceil(timeout-(now-item.arrivalAt)))
end

local function counts()
    local waiting,awaiting,retries=0,0,0
    local now,timeout=GetTime(),prefs().arrival
    for _,item in ipairs(queue) do
        if item.state=="awaiting" then
            if retryRemaining(item,now,timeout)==0 then retries=retries+1
            else awaiting=awaiting+1 end
        elseif item.state~="casting" then waiting=waiting+1 end
    end
    return waiting,awaiting,retries
end

local function memberFor(item,members)
    local unit=members[item.name]
    if unit then
        local guid=UnitGUID(unit)
        if F.public(guid) and (not item.guid or guid==item.guid) then return unit end
    end
    if item.guid then
        for name,candidate in pairs(members) do
            local guid=UnitGUID(candidate)
            if F.public(guid) and guid==item.guid then item.name=name return candidate end
        end
    end
end

local function availability(unit)
    if not unit then return "Unavailable" end
    local online,dead=UnitIsConnected(unit),UnitIsDeadOrGhost(unit)
    if not F.public(online) or not F.public(dead) then return "Unavailable" end
    if not online then return "Offline" end
    if dead then return "Dead" end
end

local function updateIndicators()
    local waiting,awaiting,retries=counts()
    local ready=0
    local combat=InCombatLockdown()
    if not combat and waiting+retries>0 and F.known({ritualID}) then
        local members,now,timeout=F.roster(),GetTime(),prefs().arrival
        for _,item in ipairs(queue) do
            if item.state~="casting" and (item.state~="awaiting" or retryRemaining(item,now,timeout)==0)
                and not availability(memberFor(item,members)) then ready=ready+1 end
        end
    end
    if badge then badge:SetText(ready>0 and tostring(ready) or "") end
    if panelValue then
        panelValue:SetText(combat and #queue>0 and "Summons paused"
            or ready>0 and (ready.." to summon") or waiting>0 and (waiting.." waiting")
            or awaiting+retries>0 and ((awaiting+retries).." awaiting") or "Summon desk")
    end
end

function F.bindSummonIndicators(iconBadge,fullValue)
    badge,panelValue=iconBadge,fullValue
    updateIndicators()
end

local function rosterReadable(members)
    local raid=IsInRaid()
    local expected=raid and GetNumGroupMembers() or GetNumSubgroupMembers()+1
    if not F.public(expected) or type(expected)~="number" then return false end
    local count=0
    for _,unit in pairs(members) do
        local guid=UnitGUID(unit)
        if not F.public(guid) or not guid then return false end
        count=count+1
    end
    return count>=expected
end

local function remove(item)
    for i,candidate in ipairs(queue) do
        if candidate==item then table.remove(queue,i) break end
    end
    updateIndicators()
end

local function nearby(unit)
    if not unit or not UnitDistanceSquared then return nil end
    local ok,distance,checked=pcall(UnitDistanceSquared,unit)
    if not ok or not F.public(distance) or not F.public(checked)
        or not checked or type(distance)~="number" then return nil end
    return distance<=1600
end

local render
local function add(name,unit)
    if not unit or UnitIsUnit(unit,"player") then return end
    local guid=UnitGUID(unit)
    if not F.public(guid) then return end
    if find(name,guid) then return end
    if #queue>=40 then F.say("Summon Desk is full (40 requests).") return end
    local close=nearby(unit)
    queue[#queue+1]={name=name,guid=guid,requested=GetTime(),state="waiting",wasFar=close==false,nearChecks=0}
    updateIndicators()
    if render then render() end
end

function F.onSummonCastStart(name,guid)
    local item=find(name,guid)
    if item then
        item.state="casting"
        item.castAt=GetTime()
        item.nearChecks=0
        updateIndicators()
        if render then render() end
    end
end

function F.onSummonCastSuccess(name,guid)
    local item=find(name,guid)
    if item then
        item.state="awaiting"
        item.arrivalAt=GetTime()
        item.nearChecks=0
        updateIndicators()
        if render then render() end
    end
end

function F.onSummonCastFailed(name,guid)
    local item=find(name,guid)
    if item and item.state=="casting" then
        item.state="waiting"
        item.interrupted=true
        item.nearChecks=0
        updateIndicators()
        if render then render() end
    end
end

local function age(seconds)
    seconds=math.max(0,math.floor(seconds))
    return seconds>=60 and (math.floor(seconds/60).."m") or (seconds.."s")
end

local function ordered()
    local active,awaiting={},{}
    for _,item in ipairs(queue) do
        if item.state=="awaiting" then awaiting[#awaiting+1]=item
        else active[#active+1]=item end
    end
    for _,item in ipairs(awaiting) do active[#active+1]=item end
    return active
end

local function rememberPosition()
    local x,y=menu:GetCenter()
    local cx,cy=UIParent:GetCenter()
    if x and y and cx and cy then
        local db=prefs()
        local scale=menu:GetScale()
        db.x,db.y=x*scale-cx,y*scale-cy
    end
end

local function makeMenu()
    menu=CreateFrame("Frame","FelCovenantSummonDesk",UIParent,"BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:SetSize(500,398)
    menu:SetScale(prefs().size/100)
    menu:SetMovable(true)
    menu:EnableMouse(true)
    menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    menu:SetBackdropColor(.025,.016,.045,.97)
    menu:SetBackdropBorderColor(.56,.32,.72,1)
    menu:Hide()
    local header=CreateFrame("Frame",nil,menu)
    header:SetPoint("TOPLEFT",0,0)
    header:SetPoint("TOPRIGHT",-28,0)
    header:SetHeight(32)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() if not InCombatLockdown() then menu:StartMoving() end end)
    header:SetScript("OnDragStop",function() menu:StopMovingOrSizing() rememberPosition() end)
    local title=menu:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOPLEFT",12,-9)
    title:SetText("Summon Desk")
    local close=CreateFrame("Button",nil,menu,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",1,1)
    close:SetScript("OnClick",function() if not InCombatLockdown() then menu:Hide() end end)
    menu.close=close
    menu.status=menu:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    menu.status:SetPoint("TOPLEFT",12,-36)
    menu.status:SetWidth(476)
    menu.status:SetJustifyH("LEFT")
    menu.hint=menu:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    menu.hint:SetPoint("TOPLEFT",12,-55)
    menu.hint:SetWidth(476)
    menu.hint:SetJustifyH("LEFT")
    local line=menu:CreateTexture(nil,"ARTWORK")
    line:SetPoint("TOPLEFT",10,-80)
    line:SetSize(480,2)
    line:SetColorTexture(.52,.25,.68,.8)
    menu.rows={}
    for i=1,pageSize do
        local y=-87-(i-1)*33
        local row={}
        row.name=menu:CreateFontString(nil,"OVERLAY","GameFontNormal")
        row.name:SetPoint("LEFT",menu,"TOPLEFT",12,y-14)
        row.name:SetWidth(144)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.status=menu:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.status:SetPoint("LEFT",menu,"TOPLEFT",162,y-14)
        row.status:SetWidth(156)
        row.status:SetJustifyH("LEFT")
        row.status:SetWordWrap(false)
        row.action=CreateFrame("Button",nil,menu,"SecureActionButtonTemplate,UIPanelButtonTemplate")
        row.action:SetPoint("TOPLEFT",321,y)
        row.action:SetSize(109,29)
        row.action:RegisterForClicks("AnyUp")
        row.action:SetScript("PreClick",function(self)
            if InCombatLockdown() then return end
            local item=row.item
            if not item then return end
            local members=F.roster()
            local unit=memberFor(item,members)
            if not unit or unit~=row.boundUnit or not F.prepareSummon(item.name,item.guid,unit) then
                self:SetAttribute("type",nil)
                return
            end
        end)
        row.remove=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
        row.remove:SetPoint("TOPLEFT",434,y)
        row.remove:SetSize(56,29)
        row.remove:SetText("Remove")
        row.remove:SetScript("OnClick",function()
            if not InCombatLockdown() and row.item then remove(row.item) render() end
        end)
        menu.rows[i]=row
    end
    local addTarget=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
    addTarget:SetPoint("BOTTOMLEFT",10,9)
    addTarget:SetSize(128,25)
    addTarget:SetText("Add current target")
    addTarget:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        local members=F.roster()
        local name=F.fullName("target")
        local unit=name and members[name]
        if unit then add(name,unit)
        else F.say("Target a player in your group to add a summon request.") end
    end)
    menu.addTarget=addTarget
    local group=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
    group:SetPoint("BOTTOMLEFT",144,9)
    group:SetSize(99,25)
    group:SetText("Group roster")
    group:SetScript("OnClick",function(self) F.toggleGroupRoster(self,UIParent) end)
    menu.group=group
    for i=1,2 do
        local nav=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
        nav:SetPoint("BOTTOMRIGHT",i==1 and -48 or -10,9)
        nav:SetSize(34,25)
        nav:SetText(i==1 and "<" or ">")
        nav:SetScript("OnClick",function() page=math.max(1,page+(i==1 and -1 or 1)) render() end)
        if i==1 then menu.prev=nav else menu.next=nav end
    end
    menu:SetScript("OnHide",function() F.closeSummon() end)
end

local function requestHint(db)
    if not IsInGroup() then return "Join a party or raid to summon group members." end
    local channel
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        if db.raid then channel="instance chat" end
    elseif IsInRaid() then
        if db.raid then channel="raid chat" end
    elseif db.party then channel="party chat" end
    channel=channel or (db.whisper and "a whisper")
    if channel then
        local phrase=db.keywords:match("[^\r\n]+")
        for line in db.keywords:gmatch("[^\r\n]+") do
            if clean(line)=="summon" then phrase=line break end
            if clean(phrase)=="" then phrase=line end
        end
        if phrase and clean(phrase)~="" then
            local example=clean(phrase)
            if #example<=40 then return ("Ask a group member to send \"%s\" in %s."):format(example,channel) end
            return ("Ask a group member to send a configured request phrase in %s."):format(channel)
        end
    end
    return "Use Add current target to queue a player, or Group roster to summon directly."
end

render=function()
    updateIndicators()
    if not menu or not menu:IsShown() then return end
    local combat=InCombatLockdown()
    local list=ordered()
    local pages=math.max(1,math.ceil(#list/pageSize))
    page=math.min(page,pages)
    local waiting,awaiting,retries=counts()
    if combat then
        menu.status:SetText("Summoning paused during combat")
        menu.hint:SetText(("%d waiting  |  %d awaiting arrival  |  %d overdue"):format(waiting,awaiting,retries))
        menu.close:SetEnabled(false)
        menu.addTarget:SetEnabled(false)
        menu.group:SetEnabled(false)
        menu.prev:SetEnabled(false)
        menu.next:SetEnabled(false)
        for _,row in ipairs(menu.rows) do
            row.remove:SetEnabled(false)
        end
        return
    end
    menu.close:SetEnabled(true)
    menu.addTarget:SetEnabled(true)
    menu.group:SetEnabled(true)
    local members=F.roster()
    local spell=F.known({ritualID})
    menu.status:SetText(#list==0 and "No summon requests"
        or ("%d waiting  |  %d awaiting arrival  |  %d overdue"):format(waiting,awaiting,retries))
    local db=prefs()
    local unavailable=(db.party and chatUnavailable.party) or (db.raid and (chatUnavailable.raid or chatUnavailable.instance))
        or (db.whisper and chatUnavailable.whisper)
    menu.hint:SetText(not spell and "Learn Ritual of Summoning to summon group members."
        or unavailable and "Some chat requests may be missed. Use Group roster or Add current target."
        or #list==0 and requestHint(db) or "")
    local now,timeout=GetTime(),prefs().arrival
    local shortNames={}
    for name in pairs(members) do
        local short=name:match("^[^-]+")
        shortNames[short]=(shortNames[short] or 0)+1
    end
    for i,row in ipairs(menu.rows) do
        local item=list[(page-1)*pageSize+i]
        row.item=item
        row.boundUnit=nil
        row.action:SetShown(item~=nil)
        row.name:SetText("")
        row.status:SetText("")
        row.remove:SetShown(item~=nil)
        row.remove:SetEnabled(item~=nil)
        row.action:SetAttribute("type",nil)
        if item then
            local unit=memberFor(item,members)
            row.boundUnit=unit
            local blocked=availability(unit)
            local remaining=item.state=="awaiting" and retryRemaining(item,now,timeout)
            local short=item.name:match("^[^-]+")
            row.name:SetText((shortNames[short] or 0)>1 and item.name or short)
            row.status:SetText(blocked or (remaining and (remaining>0 and "Awaiting arrival" or "Arrival timed out"))
                or (item.state=="casting" and "Casting") or (item.interrupted and "Cast interrupted or failed")
                or ("Waiting "..age(now-item.requested)))
            local action=remaining and (remaining>0 and ("Retry in "..remaining.."s") or "Retry summon")
                or (item.interrupted and "Summon again") or "Summon"
            row.action:SetShown(item.state~="casting")
            row.action:SetText(action)
            local usable=spell and not blocked and item.state~="casting" and (not remaining or remaining==0)
            row.action:SetEnabled(usable and true or false)
            if usable then
                row.action:SetAttribute("macrotext","/cast [nocombat,@"..unit..",exists,help,nodead] "..spell)
                row.action:SetAttribute("type","macro")
            end
        end
    end
    menu.prev:SetEnabled(page>1)
    menu.next:SetEnabled(page<pages)
end

F.toggleGroupRoster=F.toggleSummon
function F.toggleSummon(button)
    if InCombatLockdown() then return F.say("Open Summon Desk after combat.") end
    if not menu then makeMenu() end
    if menu:IsShown() and launcher==button then menu:Hide() return end
    launcher=button
    local db=prefs()
    menu:SetScale(db.size/100)
    menu:ClearAllPoints()
    if db.x and db.y then menu:SetPoint("CENTER",UIParent,"CENTER",db.x/(db.size/100),db.y/(db.size/100))
    else
        menu:SetPoint("BOTTOMLEFT",button,"TOPLEFT",0,8)
    end
    menu:Show()
    render()
end

function F.buildSummonSettings(pane)
    local db=prefs()
    local function label(font,text,x,y)
        local title=pane:CreateFontString(nil,"OVERLAY",font)
        title:SetPoint("TOPLEFT",x,-y)
        title:SetText(text)
        return title
    end
    label("GameFontNormal","Summon Desk",310,54)
    label("GameFontHighlightSmall","Exact requests from current group members join the queue once.",310,78)
    local checks={}
    local function check(key,text,y)
        local box=CreateFrame("CheckButton",nil,pane,"UICheckButtonTemplate")
        box:SetPoint("TOPLEFT",306,-y)
        box:SetSize(27,27)
        local caption=label("GameFontHighlightSmall",text,339,y+7)
        box:SetHitRectInsets(0,-caption:GetStringWidth()-8,0,0)
        box:SetScript("OnClick",function(self)
            db[key]=self:GetChecked() and true or false
            render()
        end)
        checks[key]=box
    end
    check("party","Watch party chat",106)
    check("raid","Watch raid and instance chat",137)
    check("whisper","Watch group-member whispers",168)
    check("autoClear","Clear requests when players come nearby",199)
    label("GameFontHighlightSmall","This also covers summons by another player.",310,225)
    label("GameFontNormal","Request phrases (one per line)",310,240)
    local box=CreateFrame("Frame",nil,pane,"BackdropTemplate")
    box:SetPoint("TOPLEFT",310,-264)
    box:SetSize(454,86)
    box:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    box:SetBackdropColor(.025,.017,.035,1)
    box:SetBackdropBorderColor(.48,.38,.55,1)
    local edit=CreateFrame("EditBox",nil,box)
    edit:SetAllPoints()
    edit:SetTextInsets(9,9,6,6)
    edit:SetFontObject(ChatFontNormal)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(300)
    edit:SetAutoFocus(false)
    local save=CreateFrame("Button",nil,pane,"UIPanelButtonTemplate")
    save:SetPoint("TOPRIGHT",box,"BOTTOMRIGHT",0,-5)
    save:SetSize(100,23)
    save:SetText("Save phrases")
    local function reset()
        edit:SetText(db.keywords)
        edit:ClearFocus()
        save:Disable()
    end
    save:SetScript("OnClick",function() db.keywords=edit:GetText() reset() render() end)
    edit:SetScript("OnTextChanged",function() save:SetEnabled(edit:GetText()~=db.keywords) end)
    edit:SetScript("OnEscapePressed",reset)
    label("GameFontHighlightSmall","Matches whole messages only; punctuation at the end is ignored.",310,386)
    label("GameFontNormal","Arrival timeout (seconds)",310,415)
    local timeout=CreateFrame("EditBox",nil,pane,"InputBoxTemplate")
    timeout:SetPoint("TOPLEFT",492,-410)
    timeout:SetSize(50,24)
    timeout:SetNumeric(true)
    timeout:SetMaxLetters(3)
    timeout:SetAutoFocus(false)
    timeout:SetScript("OnEditFocusLost",function(self)
        db.arrival=math.max(30,math.min(300,tonumber(self:GetText()) or db.arrival))
        self:SetText(tostring(db.arrival))
        render()
    end)
    timeout:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    label("GameFontHighlightSmall","Awaiting rows offer Retry; this time marks them as overdue.",310,443)
    label("GameFontNormal","Summon announcement (/say)",310,462)
    label("GameFontHighlightSmall","Use {name} for the player. Leave blank to summon silently.",310,484)
    F.buildSummonField(pane,508)
    local sizeText=label("GameFontHighlight","Desk size",310,613)
    local size=CreateFrame("Slider",nil,pane,"OptionsSliderTemplate")
    for _,part in ipairs({"Low","High","Text"}) do if size[part] then size[part]:Hide() end end
    size:SetPoint("TOPLEFT",313,-637)
    size:SetSize(260,16)
    size:SetMinMaxValues(80,140)
    size:SetValueStep(5)
    size:SetObeyStepOnDrag(true)
    size:SetValue(db.size)
    size:SetScript("OnValueChanged",function(_,value)
        if InCombatLockdown() then return end
        db.size=math.floor(value/5+.5)*5
        sizeText:SetText("Desk size   "..db.size.."%")
        if menu then
            menu:SetScale(db.size/100)
            if db.x and db.y then
                menu:ClearAllPoints()
                menu:SetPoint("CENTER",UIParent,"CENTER",db.x/(db.size/100),db.y/(db.size/100))
            end
        end
    end)
    pane:HookScript("OnShow",function()
        for key,box in pairs(checks) do box:SetChecked(db[key]) end
        reset()
        timeout:SetText(tostring(db.arrival))
        size:SetValue(db.size)
        sizeText:SetText("Desk size   "..db.size.."%")
    end)
end

local events=CreateFrame("Frame")
for _,event in ipairs({"CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT","CHAT_MSG_INSTANCE_CHAT_LEADER","CHAT_MSG_WHISPER",
    "GROUP_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(_,event,...)
    if event:find("^CHAT_MSG_") then
        local db=prefs()
        local source=event=="CHAT_MSG_WHISPER" and "whisper" or event:find("PARTY") and "party"
            or event:find("INSTANCE") and "instance" or "raid"
        if not db[source=="instance" and "raid" or source] then return end
        local message,sender=...
        local guid=select(12,...)
        if not F.public(message) or not F.public(sender) or not F.public(guid) then
            chatUnavailable[source]=true
            if render then render() end
            return
        end
        if chatUnavailable[source] then
            chatUnavailable[source]=nil
            if render then render() end
        end
        if not F.summonRequestMatches(message,db.keywords) then return end
        local members=F.roster()
        local name=F.requester(members,sender,guid)
        if name then add(name,members[name]) end
        return
    end
    if event=="PLAYER_ENTERING_WORLD" then
        chatUnavailable={}
    elseif event=="GROUP_ROSTER_UPDATE" then
        local members=F.roster()
        if rosterReadable(members) then
            for i=#queue,1,-1 do
                if not memberFor(queue[i],members) then table.remove(queue,i) end
            end
        end
    end
    if render then render() end
end)

local ticker=CreateFrame("Frame")
local elapsed=0
ticker:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed<2 then return end
    elapsed=0
    if #queue==0 then return end
    local db=prefs()
    local members=F.roster()
    for i=#queue,1,-1 do
        local item=queue[i]
        if item.state=="casting" and item.castAt and GetTime()-item.castAt>20 then
            item.state="waiting"
            item.interrupted=true
        end
        local unit=memberFor(item,members)
        if unit and db.autoClear then
            local close=nearby(unit)
            if close==false then item.wasFar=true item.nearChecks=0
            elseif close and item.wasFar then
                item.nearChecks=item.nearChecks+1
                if item.nearChecks>=2 then table.remove(queue,i) end
            else item.nearChecks=0 end
        end
    end
    if render then render() end
end)
