local addonName, ns = ...
local L = ns.L

local PREFIX = "MageLink"
-- shortcut: Season-of-Discovery item ID of the Scroll of Liminal Passage, not verified on Forever;
-- check in game with /dump C_Item.GetItemInfo(213548) and replace if it returns nil.
local SCROLL_ID = 213548

-- {zone, inn town, faction} as Classic AreaTable IDs (wago.tools, classic era); the client localizes the names.
-- Faction: "Alliance", "Horde" or nil for neutral towns. Capitals use the city for both IDs: anywhere inside counts.
local A, H = "Alliance", "Horde"
local PLACES = {
    {1519, 1519, A}, {1537, 1537, A}, {1657, 1657, A},       -- Stormwind, Ironforge, Darnassus
    {1637, 1637, H}, {1638, 1638, H}, {1497, 1497, H},       -- Orgrimmar, Thunder Bluff, Undercity
    {1, 131, A},     -- Dun Morogh: Kharanos
    {12, 87, A},     -- Elwynn Forest: Goldshire
    {141, 186, A},   -- Teldrassil: Dolanaar
    {38, 144, A},    -- Loch Modan: Thelsamar
    {40, 108, A},    -- Westfall: Sentinel Hill
    {44, 69, A},     -- Redridge: Lakeshire
    {10, 42, A},     -- Duskwood: Darkshire
    {11, 150, A},    -- Wetlands: Menethil Harbor
    {267, 271, A}, {267, 272, H}, -- Hillsbrad: Southshore, Tarren Mill
    {45, 320, A}, {45, 321, H},   -- Arathi: Refuge Pointe, Hammerfall
    {33, 35}, {33, 117, H},       -- Stranglethorn: Booty Bay, Grom'gol
    {47, 348, A}, {47, 3317, H},  -- Hinterlands: Aerie Peak, Revantusk Village
    {8, 75, H},      -- Swamp of Sorrows: Stonard
    {3, 340, H},     -- Badlands: Kargath
    {85, 159, H},    -- Tirisfal: Brill
    {130, 228, H},   -- Silverpine: The Sepulcher
    {14, 362, H},    -- Durotar: Razor Hill
    {215, 222, H},   -- Mulgore: Bloodhoof Village
    {17, 380, H}, {17, 392}, {17, 378, H},  -- Barrens: Crossroads, Ratchet, Camp Taurajo
    {148, 442, A},   -- Darkshore: Auberdine
    {331, 415, A}, {331, 431, H},   -- Ashenvale: Astranaar, Splintertree Post
    {406, 467, A}, {406, 460, H},   -- Stonetalon: Stonetalon Peak, Sun Rock Retreat
    {405, 608, A}, {405, 2408, H},  -- Desolace: Nijel's Point, Shadowprey Village
    {400, 484, H},   -- Thousand Needles: Freewind Post
    {357, 1116, A}, {357, 1099, H}, -- Feralas: Feathermoon, Camp Mojache
    {15, 513, A}, {15, 496, H},     -- Dustwallow: Theramore, Brackenwall
    {440, 976},      -- Tanaris: Gadgetzan
    {493, 2361},     -- Moonglade: Nighthaven
    {1377, 3425},    -- Silithus: Cenarion Hold
    {618, 2255},     -- Winterspring: Everlook
    {616, 16849},    -- Mount Hyjal: Summit of Eternity
    {139, 2268},     -- Eastern Plaguelands: Light's Hope Chapel
}
local CAPITAL = {}
for _, p in ipairs(PLACES) do if p[1] == p[2] then CAPITAL[p[2]] = true end end

local function ForMyFaction(p) return not p[3] or p[3] == UnitFactionGroup("player") end

local function AreaName(id) return C_Map.GetAreaInfo(id) end

-- Is the player standing in this inn town (or anywhere in this capital)?
local function InTown(town)
    local name = AreaName(town)
    if not name then return false end
    if CAPITAL[town] then return GetRealZoneText() == name end
    return GetSubZoneText() == name
end

local Invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
local Leave = (C_PartyInfo and C_PartyInfo.LeaveParty) or LeaveParty
local SendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
local ItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local ItemSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell

local db
local mages, byName = {}, {}
local selected, scanning
-- short name -> true (asked, waiting) or false (said no); kept across searches until the port
local asked = {}
local place -- selected entry of PLACES

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0MageLink:|r " .. msg) end
local function Short(name) return Ambiguate(name, "none") end
local function Send(msg, target) C_ChatInfo.SendAddonMessage(PREFIX, msg, "WHISPER", target) end

local function Waiting() for _, v in pairs(asked) do if v then return true end end return false end

local function CanInvite()
    if not IsInGroup() then return true end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return false end
    return IsInRaid() or GetNumGroupMembers() < 5
end

---------------------------------------------------------------- UI
local f = CreateFrame("Frame", "MageLinkFrame", UIParent, "BasicFrameTemplateWithInset")
f:SetSize(340, 450)
f:SetPoint("CENTER")
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
tinsert(UISpecialFrames, "MageLinkFrame")
if f.TitleText then f.TitleText:SetText(L.TITLE) end

local myStatus = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
myStatus:SetPoint("TOP", 0, -32)

local function UpdateMyStatus()
    local resting = IsResting()
    myStatus:SetText(resting and L.MY_STATUS_YES or L.MY_STATUS_NO)
    myStatus:SetTextColor(resting and 0.3 or 1, resting and 1 or 0.3, 0.3)
end

local function Button(label, width, template)
    local b = CreateFrame("Button", nil, f, template or "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    return b
end

local Refresh, PlaceMinimapButton -- defined further down
local function PlaceLabel(p)
    if p[1] == p[2] then return AreaName(p[2]) end
    return ("%s - %s"):format(AreaName(p[1]) or "?", AreaName(p[2]) or "?")
end
local function SelectPlace(p)
    place = p
    wipe(mages); wipe(byName)
    selected = nil
    Refresh()
end

-- strcmputf8i sorts umlauts/Cyrillic correctly; plain lower() compare is the fallback.
local function Less(a, b)
    if strcmputf8i then return strcmputf8i(a, b) < 0 end
    return a:lower() < b:lower()
end

-- Places of the player's faction whose zone or town contains the query, sorted by zone, then town.
local function VisiblePlaces(query)
    local list = {}
    for _, p in ipairs(PLACES) do
        local zone, town = AreaName(p[1]), AreaName(p[2])
        if zone and town and ForMyFaction(p) and (query == ""
            or zone:lower():find(query, 1, true) or town:lower():find(query, 1, true)) then
            list[#list + 1] = p
        end
    end
    table.sort(list, function(a, b)
        if a[1] ~= b[1] then return Less(AreaName(a[1]), AreaName(b[1])) end
        return Less(AreaName(a[2]), AreaName(b[2]))
    end)
    return list
end

local filterBox = CreateFrame("EditBox", nil, f, "SearchBoxTemplate")
filterBox:SetSize(270, 20)
filterBox:SetPoint("TOP", 4, -54)
filterBox:SetAutoFocus(false)
if filterBox.Instructions then filterBox.Instructions:SetText(L.FILTER) end
local function Query() return filterBox:GetText():lower() end

-- Without a query: zones as submenus with their towns (capitals directly). With a query: flat list of matches.
local dropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
dropdown:SetPoint("TOP", 0, -80)
dropdown:SetWidth(280)
dropdown:SetupMenu(function(_, root)
    local q, subs = Query(), {}
    for _, p in ipairs(VisiblePlaces(q)) do
        local zone, town = p[1], p[2]
        local parent, label = root, AreaName(town)
        if zone ~= town then
            if q == "" then
                parent = subs[zone] or root:CreateButton(AreaName(zone))
                subs[zone] = parent
            else
                label = PlaceLabel(p)
            end
        end
        parent:CreateRadio(label, function() return place == p end, function() SelectPlace(p) end)
    end
end)
if dropdown.SetSelectionTranslator then
    dropdown:SetSelectionTranslator(function() return place and PlaceLabel(place) or "" end)
end

-- Typing narrows the dropdown; a single match (or Enter) selects it directly.
filterBox:HookScript("OnTextChanged", function(_, userInput)
    if not userInput then return end
    local list = VisiblePlaces(Query())
    if #list == 1 and place ~= list[1] then SelectPlace(list[1]) end
    dropdown:GenerateMenu()
end)
filterBox:SetScript("OnEnterPressed", function(self)
    local first = VisiblePlaces(Query())[1]
    if first then SelectPlace(first) end
    dropdown:GenerateMenu()
    self:ClearFocus()
end)

-- Preselect the inn town the player is standing in, else the first place in the sorted list.
local function PickDefaultPlace()
    local list = VisiblePlaces("")
    place = list[1]
    for _, p in ipairs(list) do
        if InTown(p[2]) then place = p; break end
    end
    dropdown:GenerateMenu()
end

local search = Button(L.SEARCH, 160)
search:SetPoint("TOP", 0, -108)

local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 12, -136)
scroll:SetPoint("BOTTOMRIGHT", -32, 92)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(290, 1)
scroll:SetScrollChild(content)

local rows = {}
local function StatusText(m)
    local a = asked[Short(m.name)]
    if a ~= nil then return a and ("|cffffd100" .. L.ASKED .. "|r") or ("|cffff5555" .. L.REFUSED .. "|r") end
    if not m.addon then return "|cff999999" .. L.NO_ADDON .. "|r" end
    if not m.resting then return "|cffff5555" .. L.NOT_IN_INN .. "|r" end
    return "|cff55ff55" .. L.IN_INN .. (m.auto and (", " .. L.AUTO) or "") .. "|r"
end

function Refresh()
    for i, m in ipairs(mages) do
        local row = rows[i]
        if not row then
            row = CreateFrame("Button", nil, content)
            row:SetSize(290, 18)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 18)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetAllPoints()
            row.text:SetJustifyH("LEFT")
            row:SetScript("OnClick", function(self) selected = mages[self.index]; Refresh() end)
            rows[i] = row
        end
        row.index = i
        -- green check (with count from the 2nd port) for mages that already ported us
        local n = db.ported[Ambiguate(m.name, "short")]
        local mark = n and (" |TInterface\\RaidFrame\\ReadyCheck-Ready:12|t" .. (n > 1 and ("x" .. n) or "")) or ""
        row.text:SetText(("%s%s (%d) - %s"):format(Short(m.name), mark, m.level or 0, StatusText(m)))
        if m == selected then row:LockHighlight() else row:UnlockHighlight() end
        row:Show()
    end
    for i = #mages + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, #mages * 18))
end

local request = Button(L.REQUEST, 150)
request:SetPoint("BOTTOMLEFT", 14, 60)

-- Using an item is protected, so the scroll needs a secure button the player clicks.
-- shortcut: closing the window in combat is blocked by this secure child; fine since porting needs resting anyway.
local port = Button(L.PORT, 150, "SecureActionButtonTemplate, UIPanelButtonTemplate")
port:SetPoint("BOTTOMRIGHT", -14, 60)
port:RegisterForClicks("AnyUp", "AnyDown")
port:SetAttribute("type", "item")
port:SetAttribute("item", "item:" .. SCROLL_ID)

local auto = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
auto:SetPoint("BOTTOMLEFT", 12, 20)
local autoLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
autoLabel:SetPoint("LEFT", auto, "RIGHT", 2, 0)
autoLabel:SetText(L.AUTOINVITE)
auto:SetScript("OnClick", function(self) db.autoInvite = self:GetChecked() and true or false end)

f:SetScript("OnShow", function() UpdateMyStatus(); if not place then PickDefaultPlace() end end)

---------------------------------------------------------------- Who search
local function EndScan()
    scanning = false
    C_FriendList.SetWhoToUi(false)
    if FriendsFrame then FriendsFrame:RegisterEvent("WHO_LIST_UPDATE") end
end

search:SetScript("OnClick", function()
    if scanning then return Print(L.WHO_BUSY) end
    -- /who matches the inn town itself (tested: "/who Kharanos" lists only players in Kharanos)
    local town = place and AreaName(place[2])
    if not town then return end
    local info = C_CreatureInfo.GetClassInfo(8) -- 8 = Mage
    local class = info and info.className or LOCALIZED_CLASS_NAMES_MALE.MAGE
    scanning = true
    -- keep Blizzard's who window closed; results come to us via WHO_LIST_UPDATE
    if FriendsFrame then FriendsFrame:UnregisterEvent("WHO_LIST_UPDATE") end
    C_FriendList.SetWhoToUi(true)
    C_FriendList.SendWho(('"%s" c-"%s"'):format(town, class)) -- must run from the click (hardware event)
    Print(L.SEARCHING:format(PlaceLabel(place)))
    C_Timer.After(6, function() if scanning then EndScan() end end)
end)

local function OnWhoList()
    if not scanning then return end
    EndScan()
    wipe(mages); wipe(byName)
    selected = nil
    local me, town = UnitName("player"), place[2]
    -- /who only knows the zone; addon users answer whether they stand in the chosen town
    for i = 1, C_FriendList.GetNumWhoResults() do
        local w = C_FriendList.GetWhoInfo(i)
        if w and w.filename == "MAGE" and Short(w.fullName) ~= me then
            local m = { name = w.fullName, level = w.level }
            mages[#mages + 1] = m
            byName[Short(w.fullName)] = m
            -- stagger pings so the addon-message throttle doesn't drop them
            C_Timer.After(#mages * 0.3, function() Send("P:" .. town, m.name) end)
        end
    end
    if #mages == 0 then Print(L.NONE_FOUND) end
    Refresh()
end

---------------------------------------------------------------- Request / invite flow
request:SetScript("OnClick", function()
    if not selected then return Print(L.SELECT_FIRST) end
    if not IsResting() then return Print(L.NOT_RESTING_SELF) end
    if IsInGroup() then return Print(L.LEAVE_GROUP_FIRST) end
    if ItemCount(SCROLL_ID) == 0 then Print(L.NO_SCROLL) end
    local target = Short(selected.name)
    asked[target] = true
    if selected.addon then
        Send("R:" .. place[2], selected.name)
    else
        SendChat(db.whisper or L.WHISPER, "WHISPER", nil, selected.name)
    end
    Print(L.REQUESTED:format(target))
    Refresh()
end)

StaticPopupDialogs.MAGELINK_REQUEST = {
    text = L.REQ_POPUP,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, sender) Invite(sender) end,
    OnCancel = function(_, sender) Send("N", sender) end,
    timeout = 30,
    whileDead = true,
    hideOnEscape = true,
}

-- The asked mage decides: only invites while resting (Zzz icon) in the requested town and able to invite.
-- Custom texts: db.whisper / db.goodbye; nil means the localized default (L.WHISPER / L.GOODBYE).
local DEFAULTS = { whisper = "WHISPER", goodbye = "GOODBYE" }
local function SetText(key, text)
    text = strtrim(text or "")
    db[key] = (text ~= "" and text ~= L[DEFAULTS[key]]) and text or nil
end
StaticPopupDialogs.MAGELINK_EDIT_TEXT = {
    text = "%s",
    button1 = ACCEPT,
    button2 = CANCEL,
    button3 = DEFAULT,
    hasEditBox = true,
    maxLetters = 255, -- chat message limit
    editBoxWidth = 350,
    OnShow = function(self, key)
        local eb = self.editBox or self:GetEditBox()
        eb:SetText(db[key] or L[DEFAULTS[key]])
        eb:HighlightText()
    end,
    OnAccept = function(self, key) SetText(key, (self.editBox or self:GetEditBox()):GetText()) end,
    OnAlt = function(_, key) db[key] = nil end,
    EditBoxOnEnterPressed = function(eb, key) SetText(key, eb:GetText()); eb:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}
local function EditText(key, label) StaticPopup_Show("MAGELINK_EDIT_TEXT", label, nil, key) end

local function TextsMenu(_, root)
    root:CreateButton(L.EDIT_WHISPER, function() EditText("whisper", L.EDIT_WHISPER) end)
    root:CreateButton(L.EDIT_GOODBYE, function() EditText("goodbye", L.EDIT_GOODBYE) end)
end
local texts = Button(L.TEXTS, 90)
texts:SetPoint("BOTTOMRIGHT", -14, 24)
texts:SetScript("OnClick", function(self) MenuUtil.CreateContextMenu(self, TextsMenu) end)

local function OnRequest(sender, town)
    if not IsResting() or not InTown(town) or not CanInvite() then return Send("N", sender) end
    if db.autoInvite then
        Invite(sender)
    else
        StaticPopup_Show("MAGELINK_REQUEST", Short(sender), nil, sender)
    end
end

local function OnAddonMessage(prefix, msg, _, sender)
    if prefix ~= PREFIX then return end
    local who = Short(sender)
    local cmd, a, b, c = strsplit(":", msg)
    if cmd == "P" then
        local here = InTown(tonumber(a) or 0)
        Send(("S:%d:%d:%d"):format(IsResting() and 1 or 0, db.autoInvite and 1 or 0, here and 1 or 0), sender)
    elseif cmd == "S" and byName[who] then
        local m = byName[who]
        if c ~= "1" then -- addon user is elsewhere in the zone: drop them, only the town counts
            byName[who] = nil
            tDeleteItem(mages, m)
            if selected == m then selected = nil end
        else
            m.addon, m.resting, m.auto = true, a == "1", b == "1"
        end
        Refresh()
    elseif cmd == "R" then
        OnRequest(sender, tonumber(a) or 0)
    elseif cmd == "N" and asked[who] then
        asked[who] = false
        Print(L.DECLINED:format(who))
        Refresh()
    end
end

---------------------------------------------------------------- Events
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("WHO_LIST_UPDATE")
f:RegisterEvent("PLAYER_UPDATE_RESTING")
f:RegisterEvent("PARTY_INVITE_REQUEST")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
f:RegisterEvent("PLAYER_ENTERING_WORLD")

-- After the port's loading screen: thank after 1s, leave after 3s, but only if we really
-- arrived next to the host (a failed port, e.g. host not in an inn, shows no loading screen).
local ported, host -- host: short name of the mage whose invite we accepted

-- Party unit of the host; targeting is protected, but an emote can name its unit directly.
local function HostUnit()
    for i = 1, GetNumSubgroupMembers() do
        local u = "party" .. i
        if host and UnitName(u) == host then return u end
    end
end

local function AfterPort()
    ported = false
    C_Timer.After(1, function()
        local u = HostUnit()
        if not (IsInGroup() and u and UnitIsVisible(u)) then return end -- loading screen was something else
        wipe(asked)
        db.ported[host] = (db.ported[host] or 0) + 1
        Refresh()
        SendChat(db.goodbye or L.GOODBYE, "PARTY")
        DoEmote("THANK", u)
        C_Timer.After(2, function() if IsInGroup() then Leave(); Print(L.LEFT_GROUP) end end)
    end)
end

f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        MageLinkDB = MageLinkDB or { autoInvite = false }
        db = MageLinkDB
        db.ported = db.ported or {} -- short name -> number of ports with this mage
        auto:SetChecked(db.autoInvite)
        PlaceMinimapButton()
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif event == "CHAT_MSG_ADDON" then
        OnAddonMessage(...)
    elseif event == "WHO_LIST_UPDATE" then
        OnWhoList()
    elseif event == "PLAYER_UPDATE_RESTING" then
        UpdateMyStatus()
    elseif event == "PARTY_INVITE_REQUEST" then
        local inviter = ...
        if asked[Short(inviter)] then
            host = Ambiguate(inviter, "short")
            AcceptGroup()
            StaticPopup_Hide("PARTY_INVITE")
            Print(L.INVITED:format(Short(inviter)))
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellID = ...
        local _, scrollSpell = ItemSpell(SCROLL_ID)
        if Waiting() and scrollSpell and spellID == scrollSpell then ported = true end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if ported then AfterPort() end
    end
end)

local function Toggle() f:SetShown(not f:IsShown()) end
SLASH_MAGELINK1, SLASH_MAGELINK2 = "/magelink", "/ml"
SlashCmdList.MAGELINK = Toggle

---------------------------------------------------------------- Minimap button
local mb = CreateFrame("Button", "MageLinkMinimapButton", Minimap)
mb:SetSize(31, 31)
mb:SetFrameStrata("MEDIUM")
mb:SetFrameLevel(8)
mb:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local icon = mb:CreateTexture(nil, "BACKGROUND")
icon:SetTexture("Interface\\Icons\\INV_Scroll_03")
icon:SetSize(20, 20)
icon:SetPoint("TOPLEFT", 7, -5)
local border = mb:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")

function PlaceMinimapButton()
    local angle = math.rad(db.minimapAngle or 210)
    local r = Minimap:GetWidth() / 2 + 5
    mb:ClearAllPoints()
    mb:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

mb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mb:RegisterForDrag("LeftButton")
mb:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        db.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
        PlaceMinimapButton()
    end)
end)
mb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

mb:SetScript("OnClick", function(self, button)
    if button == "LeftButton" then return Toggle() end
    MenuUtil.CreateContextMenu(self, function(_, root)
        root:CreateTitle(L.TITLE)
        root:CreateButton(L.MENU_TOGGLE, Toggle)
        TextsMenu(nil, root)
        root:CreateCheckbox(L.AUTOINVITE, function() return db.autoInvite end, function()
            db.autoInvite = not db.autoInvite
            auto:SetChecked(db.autoInvite)
        end)
    end)
end)

mb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.TITLE)
    GameTooltip:AddLine(L.MINIMAP_TIP, 1, 1, 1)
    GameTooltip:AddLine(db.autoInvite and ("|cff55ff55" .. L.AUTOINVITE .. "|r") or ("|cff999999" .. L.AUTOINVITE .. "|r"))
    GameTooltip:Show()
end)
mb:SetScript("OnLeave", GameTooltip_Hide)
