local addonName, ChatterNatter = ...

--  Whisper Window (IM style)
--
--  A separate window that collects whispers into one conversation per person,
--  with a reply box. Whispers still show in normal chat as well: this window
--  only listens to whisper/system events on its own frame and never touches
--  Blizzard's chat frames, tabs, edit boxes or chat functions.
--
--  Forever / Retail 12.x: inside group instances Blizzard may hand addons
--  whisper text and senders as protected ("secret") values. Those are never
--  read, compared or stored here: the window only notes that a whisper came
--  in (it is in main chat as usual) and replying waits until you leave.
--
--  Conversations can be kept between sessions (ChatterNatterDB.whisperHistory).
--  Battle.net conversations are stored by BattleTag, because the account IDs
--  Blizzard hands out only last for one login session.

local WhisperWindow = {}

local MAX_ENTRIES   = 150   -- per conversation
local MAX_CONVOS    = 50
local GROUP_GAP     = 300   -- seconds of quiet before a new message group
local LIST_WIDTH    = 160
local TITLE_HEIGHT  = 24
local INPUT_HEIGHT  = 24
local ROW_HEIGHT    = 36
local INSTANCE_KEY  = "_instance"

local CLASS_ICONS   = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local BNET_ICON     = "Interface\\FriendsFrame\\Battlenet-Battleneticon"
local MAIL_ICON     = "Interface\\Minimap\\Tracking\\Mailbox"

local convos     = {}   -- key -> conversation (saved when history is on)
local selectedKey
local frame             -- built on first use
local badge             -- unread badge, built on first use
local rows       = {}
local eventsOn   = false
local loaded     = false

local function Get(key) return ChatterNatter:GetSetting(key) end

local IsSecret = ChatterNatter.IsSecret

local function Restricted()
    return ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() or false
end

local function TypeColor(chatType, fr, fg, fb)
    local info = ChatTypeInfo and ChatTypeInfo[chatType]
    if info and type(info.r) == "number" then return info.r, info.g, info.b end
    return fr, fg, fb
end

local function ChatFont()
    return _G.ChatterNatterChatFont or _G.ChatFontNormal
end

-- The window's own font: chat font unless font / size / outline are set
-- under Whispers. Empty font, size 0 and empty style mean "same as chat".
local windowFont
local function WindowFont()
    local face  = Get("whisperWindowFont")
    local size  = tonumber(Get("whisperWindowFontSize")) or 0
    local style = Get("whisperWindowFontStyle")
    if (face == nil or face == "") and size <= 0 and (style == nil or style == "") then
        return ChatFont()
    end
    local mm = ChatterNatter.MediaManager
    local path = (face and face ~= "" and mm and mm:GetFont(face))
        or (mm and mm:GetFont(Get("font") or "Friz Quadrata"))
        or "Fonts\\FRIZQT__.TTF"
    if size <= 0 then size = tonumber(Get("fontSize")) or 14 end
    local flags = (style and style ~= "") and style or Get("fontStyle")
    if not flags or flags == "NONE" then flags = "" end

    windowFont = windowFont or CreateFont("ChatterNatterWhisperFont")
    if not pcall(windowFont.SetFont, windowFont, path, size, flags) then
        pcall(windowFont.SetFont, windowFont, "Fonts\\FRIZQT__.TTF", size, flags)
    end
    windowFont:SetShadowOffset(1, -1)
    windowFont:SetShadowColor(0, 0, 0, 1)
    return windowFont
end

--  Text helpers
local function TimeText(ts)
    if Get("showTimestamps") == false or type(ts) ~= "number" then return "" end
    local fmt = Get("timestampFormat") or "[%H:%M]"
    local ok, s = pcall(date, fmt, ts)
    if not ok or type(s) ~= "string" then return "" end
    if date("%Y%m%d", ts) ~= date("%Y%m%d") then
        s = date("%d %b ", ts) .. s
    end
    return "|cff888888" .. s .. "|r"
end

local function Ago(ts)
    if type(ts) ~= "number" then return "" end
    local d = time() - ts
    if d < 60 then return "now" end
    if d < 3600 then return math.floor(d / 60) .. "m" end
    if d < 86400 then return math.floor(d / 3600) .. "h" end
    return math.floor(d / 86400) .. "d"
end

-- Plain one-line version for the list preview.
local function Plain(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return text
end

-- ChatterNatter's own text features, run on the message body only.
local function Process(msg)
    if type(msg) ~= "string" then return msg end
    local kh = ChatterNatter.KeywordHighlighting
    if Get("enableKeywordHighlighting") and kh and kh.ProcessKeywords then
        local ok, res = pcall(kh.ProcessKeywords, kh, msg)
        if ok and type(res) == "string" then msg = res end
    end
    local url = ChatterNatter.URLDetection
    if Get("enableURLDetection") and url and url.ProcessURLs then
        local ok, res = pcall(url.ProcessURLs, url, msg)
        if ok and type(res) == "string" then msg = res end
    end
    return msg
end

local function AltMain(name)
    if not Get("enableAltNames") or type(name) ~= "string" then return nil end
    local an = ChatterNatter.AltNames
    if not an then return nil end
    local key = name:lower()
    local main = (an.customMappings and an.customMappings[key]) or (an.altMappings and an.altMappings[key])
    if type(main) == "string" and main:lower() ~= key then return main end
    return nil
end

local function ClassColor(classFile)
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c and c.colorStr then return "|c" .. c.colorStr end
    return "|cffffffff"
end

local function ShortTag(tag)
    if type(tag) ~= "string" then return nil end
    return tag:match("^([^#]+)") or tag
end

local function DisplayName(c)
    if c.kind == "I" then return "|cffaaaaaaIn instance|r" end
    if c.kind == "BN" then
        return "|cff82c5ff" .. (c.bnDisplay or ShortTag(c.battleTag) or "Battle.net friend") .. "|r"
    end
    local name = c.name or "?"
    local main = AltMain(name)
    if main then
        return ClassColor(c.classFile) .. main .. "|r |cff888888(" .. name .. ")|r"
    end
    return ClassColor(c.classFile) .. name .. "|r"
end

--  Conversations and saved history
local function SortedKeys()
    local keys = {}
    for k in pairs(convos) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return (convos[a].last or 0) > (convos[b].last or 0) end)
    return keys
end

local function GetConvo(key, kind)
    local c = convos[key]
    if c then return c end
    if not kind then return nil end
    c = { key = key, kind = kind, entries = {}, unread = 0, last = time() }
    convos[key] = c
    -- Cap the number of conversations: drop the quietest.
    local keys = SortedKeys()
    for i = MAX_CONVOS + 1, #keys do
        if keys[i] ~= key and keys[i] ~= selectedKey then convos[keys[i]] = nil end
    end
    return c
end

local function ApplySaveSetting()
    if not ChatterNatterDB then return end
    if Get("whisperWindowSaveHistory") ~= false then
        ChatterNatterDB.whisperHistory = { version = 1, convos = convos }
    else
        ChatterNatterDB.whisperHistory = nil
    end
end

local function LoadHistory()
    if loaded then return end
    loaded = true
    local saved = ChatterNatterDB and ChatterNatterDB.whisperHistory
    if Get("whisperWindowSaveHistory") == false then return end
    if type(saved) ~= "table" or type(saved.convos) ~= "table" then return end
    for key, c in pairs(saved.convos) do
        if type(key) == "string" and type(c) == "table" and type(c.entries) == "table" then
            -- Session-only values: Battle.net IDs and name tokens change per login.
            c.bnID, c.bnDisplay, c.online = nil, nil, nil
            c.unread = tonumber(c.unread) or 0
            c.key = key
            convos[key] = c
        end
    end
end

--  Online status (friends, Battle.net friends, guild)
local guildOnline, guildBuilt = {}, 0

local function GuildStatus(name)
    if not IsInGuild or not IsInGuild() or type(GetGuildRosterInfo) ~= "function" then return nil end
    if GetTime() - guildBuilt > 60 then
        guildBuilt = GetTime()
        wipe(guildOnline)
        local n = (GetNumGuildMembers and GetNumGuildMembers()) or 0
        for i = 1, math.min(n, 1000) do
            local ok, full, _, _, _, _, _, _, _, online = pcall(GetGuildRosterInfo, i)
            if ok and type(full) == "string" and not IsSecret(full) then
                local short = full:match("^([^%-]+)") or full
                guildOnline[full:lower()] = online and true or false
                guildOnline[short:lower()] = online and true or false
            end
        end
    end
    local v = guildOnline[name:lower()]
    if v == nil then
        local short = name:match("^([^%-]+)")
        if short then v = guildOnline[short:lower()] end
    end
    return v
end

local function ResolveBN(c)
    if c.bnID or type(c.battleTag) ~= "string" then return end
    if not (C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNGetNumFriends) then return end
    local ok, n = pcall(BNGetNumFriends)
    if not ok or type(n) ~= "number" then return end
    for i = 1, math.min(n, 500) do
        local okI, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
        if okI and type(info) == "table" and info.battleTag == c.battleTag
            and type(info.bnetAccountID) == "number" then
            c.bnID = info.bnetAccountID
            if type(info.accountName) == "string" and not IsSecret(info.accountName) then
                c.bnDisplay = info.accountName
            end
            return
        end
    end
end

-- true = online, false = offline, nil = unknown
local function Status(c)
    if c.kind == "BN" then
        ResolveBN(c)
        if c.bnID and C_BattleNet and C_BattleNet.GetAccountInfoByID then
            local ok, info = pcall(C_BattleNet.GetAccountInfoByID, c.bnID)
            if ok and type(info) == "table" and type(info.gameAccountInfo) == "table" then
                return info.gameAccountInfo.isOnline and true or false
            end
        end
        return nil
    elseif c.kind == "P" and type(c.target) == "string" then
        if C_FriendList and C_FriendList.GetFriendInfo then
            local ok, info = pcall(C_FriendList.GetFriendInfo, c.target)
            if not (ok and type(info) == "table") and c.name then
                ok, info = pcall(C_FriendList.GetFriendInfo, c.name)
            end
            if ok and type(info) == "table" then return info.connected and true or false end
        end
        local g = GuildStatus(c.target)
        if g ~= nil then return g end
        return c.online
    end
    return nil
end

--  Rendering
-- Lines (text, r, g, b) that one entry adds to the message area.
local function EntryLines(c, e, prev, out)
    local newGroup = not prev or (prev.out ~= e.out) or (prev.sys ~= e.sys)
        or ((e.ts or 0) - (prev.ts or 0) > GROUP_GAP)
    if e.sys then
        if prev then out[#out + 1] = { " ", 1, 1, 1 } end
        out[#out + 1] = { TimeText(e.ts) .. " |cffaaaaaa" .. (e.msg or "") .. "|r", 0.7, 0.7, 0.7 }
        return
    end
    if newGroup then
        if prev then out[#out + 1] = { " ", 1, 1, 1 } end
        local who = e.out and "|cffccccccYou|r" or DisplayName(c)
        out[#out + 1] = { who .. "  " .. TimeText(e.ts), 1, 1, 1 }
    end
    local r, g, b
    if e.out then
        r, g, b = TypeColor(c.kind == "BN" and "BN_WHISPER_INFORM" or "WHISPER_INFORM", 1, 0.5, 1)
    else
        r, g, b = TypeColor(c.kind == "BN" and "BN_WHISPER" or "WHISPER", 1, 0.5, 1)
    end
    out[#out + 1] = { "   " .. Process(e.msg or ""), r, g, b }
end

local UpdateList, ShowConversation, UpdateBadge

local function AddEntry(c, e)
    local entries = c.entries
    local prev = entries[#entries]
    entries[#entries + 1] = e
    if #entries > MAX_ENTRIES then table.remove(entries, 1) end
    c.last = e.ts
    if e.sys then
        c.preview = e.msg
    elseif e.out then
        c.preview = "You: " .. Plain(e.msg)
    else
        c.preview = Plain(e.msg)
    end
    if frame and frame:IsShown() and selectedKey == c.key then
        local out = {}
        EntryLines(c, e, prev, out)
        for _, l in ipairs(out) do frame.messages:AddMessage(l[1], l[2], l[3], l[4]) end
    end
end

--  Window
local function SaveLayout()
    if not frame then return end
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    if not left or not bottom then return end
    ChatterNatter:SetSetting("whisperWindowLayout", {
        x = math.floor(left + 0.5), y = math.floor(bottom + 0.5),
        w = math.floor(frame:GetWidth() + 0.5), h = math.floor(frame:GetHeight() + 0.5),
    })
end

local function ApplyLayout()
    if not frame then return end
    local l = Get("whisperWindowLayout")
    frame:ClearAllPoints()
    if type(l) == "table" and type(l.x) == "number" and type(l.y) == "number" then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l.x, l.y)
        frame:SetSize(l.w or 500, l.h or 280)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        frame:SetSize(500, 280)
    end
end

local function ApplyLook()
    if not frame then return end
    local alpha = tonumber(Get("whisperWindowOpacity")) or 85
    frame:SetBackdropColor(0.05, 0.05, 0.05, alpha / 100)
    frame.list:SetBackdropColor(0, 0, 0, math.min(1, alpha / 100 + 0.1))
    local font = WindowFont()
    if font then
        pcall(frame.messages.SetFontObject, frame.messages, font)
        pcall(frame.input.SetFontObject, frame.input, font)
    end
    -- A font object carries its own justification (the chat font's is
    -- centred), so set left alignment AFTER the font, every time.
    frame.messages:SetJustifyH("LEFT")
    frame.input:SetJustifyH("LEFT")
end

local function UpdateInputState()
    if not frame then return end
    local c = selectedKey and convos[selectedKey]
    local hint
    if not c then
        hint = "Select a conversation"
    elseif c.kind == "I" then
        hint = "Reply from main chat while in an instance"
    elseif Restricted() then
        hint = "Replies paused in instances - use main chat"
    end
    if hint then
        frame.input:ClearFocus()
        frame.input:EnableMouse(false)
        frame.input.hint:SetText(hint)
        frame.input.hint:Show()
    else
        frame.input:EnableMouse(true)
        frame.input.hint:SetText("Type a reply and press Enter")
        frame.input.hint:SetShown(frame.input:GetText() == "" and not frame.input:HasFocus())
    end
end

local function SendReply(text)
    local c = selectedKey and convos[selectedKey]
    if not c or c.kind == "I" then return false end
    if Restricted() then
        print("|cff00ff00ChatterNatter:|r Replies from the whisper window are paused in instances. Use main chat for now.")
        return false
    end
    local ok
    if c.kind == "BN" then
        ResolveBN(c)
        if not c.bnID then
            print("|cffff0000ChatterNatter:|r That Battle.net friend isn't on your friends list right now.")
            return false
        end
        ok = pcall(BNSendWhisper, c.bnID, text)
    else
        local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        ok = send and pcall(send, text, "WHISPER", nil, c.target)
    end
    if not ok then
        print("|cffff0000ChatterNatter:|r Could not send that whisper. Try main chat.")
    end
    return ok
end

local function OnHyperlinkClick(self, link, text, button)
    if type(link) ~= "string" then return end
    local linkType = link:match("^(%a+):")
    -- Name links are left alone: Blizzard's player menu and whisper box
    -- belong to Blizzard's own chat.
    if linkType == "player" or linkType == "BNplayer" or linkType == "playerCommunity" then return end
    if linkType == "url" then
        local ud = ChatterNatter.URLDetection
        if ud and ud.HandleURLClick then pcall(ud.HandleURLClick, ud, link:sub(5)) end
        return
    end
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
        -- Only ever into our own reply box.
        if frame and frame.input:HasFocus() and type(text) == "string" then
            frame.input:Insert(text)
        end
        return
    end
    pcall(SetItemRef, link, text, button, self)
end

local function BuildFrame()
    if frame then return frame end
    local BD = BackdropTemplateMixin and "BackdropTemplate" or nil

    local f = CreateFrame("Frame", "ChatterNatterWhisperWindow", UIParent, BD)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    f:EnableMouse(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(360, 180, 1400, 1000)
    elseif f.SetMinResize then
        f:SetMinResize(360, 180)
    end
    if f.SetDontSavePosition then pcall(f.SetDontSavePosition, f, true) end
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    f:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
    f:Hide()

    -- Title bar (drag to move)
    local title = CreateFrame("Frame", nil, f)
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetPoint("TOPRIGHT", 0, 0)
    title:SetHeight(TITLE_HEIGHT)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function() f:StartMoving() end)
    title:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SaveLayout() end)
    local titleBg = title:CreateTexture(nil, "BACKGROUND")
    titleBg:SetAllPoints()
    titleBg:SetColorTexture(1, 1, 1, 0.06)
    local titleText = title:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("LEFT", 8, 0)
    titleText:SetText("Whispers")

    local close = CreateFrame("Button", nil, title, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:SetPoint("RIGHT", 0, 0)
    close:SetScript("OnClick", function() f:Hide() end)

    -- Conversation list (left)
    local list = CreateFrame("ScrollFrame", nil, f, BD)
    list:SetPoint("TOPLEFT", 1, -TITLE_HEIGHT)
    list:SetPoint("BOTTOMLEFT", 1, 1)
    list:SetWidth(LIST_WIDTH)
    list:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    list:EnableMouseWheel(true)
    local listChild = CreateFrame("Frame", nil, list)
    listChild:SetSize(LIST_WIDTH, 1)
    list:SetScrollChild(listChild)
    list:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, listChild:GetHeight() - self:GetHeight())
        local v = math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * ROW_HEIGHT))
        self:SetVerticalScroll(v)
    end)
    f.list, f.listChild = list, listChild

    local empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", 8, -8)
    empty:SetPoint("TOPRIGHT", -8, -8)
    empty:SetJustifyH("LEFT")
    empty:SetText("No whispers yet")
    f.empty = empty

    -- Reply box
    local input = CreateFrame("EditBox", nil, f, BD)
    input:SetPoint("BOTTOMLEFT", LIST_WIDTH + 8, 6)
    input:SetPoint("BOTTOMRIGHT", -20, 6)
    input:SetHeight(INPUT_HEIGHT)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input:SetTextInsets(6, 6, 0, 0)
    input:SetFontObject(ChatFont() or ChatFontNormal)
    input:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    input:SetBackdropColor(0, 0, 0, 0.6)
    input:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    local hint = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", 8, 0)
    input.hint = hint
    input:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        if text and text:match("%S") then
            if SendReply(text) then self:SetText("") end
        else
            self:ClearFocus()
        end
    end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEditFocusGained", function(self)
        self:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        UpdateInputState()
    end)
    input:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
        UpdateInputState()
    end)
    input:SetScript("OnTextChanged", function() UpdateInputState() end)
    f.input = input

    -- Messages
    local smf = CreateFrame("ScrollingMessageFrame", nil, f)
    smf:SetPoint("TOPLEFT", LIST_WIDTH + 10, -TITLE_HEIGHT - 6)
    smf:SetPoint("BOTTOMRIGHT", -10, INPUT_HEIGHT + 12)
    smf:SetFontObject(ChatFont() or ChatFontNormal)
    smf:SetJustifyH("LEFT")
    smf:SetFading(false)
    smf:SetMaxLines(MAX_ENTRIES * 3)
    if smf.SetIndentedWordWrap then pcall(smf.SetIndentedWordWrap, smf, true) end
    smf:EnableMouse(true)
    smf:EnableMouseWheel(true)
    smf:SetHyperlinksEnabled(true)
    smf:SetScript("OnMouseWheel", function(self, delta)
        if IsShiftKeyDown() then
            if delta > 0 then self:ScrollToTop() else self:ScrollToBottom() end
        elseif delta > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    smf:SetScript("OnHyperlinkClick", OnHyperlinkClick)
    smf:SetScript("OnHyperlinkEnter", function(self, link)
        if type(link) ~= "string" then return end
        local linkType = link:match("^(%a+):")
        if linkType == "item" or linkType == "spell" or linkType == "achievement"
            or linkType == "quest" or linkType == "currency" or linkType == "enchant" then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() end
        end
    end)
    smf:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    f.messages = smf

    -- Resize grip
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); SaveLayout() end)

    -- Refresh "5m ago" times and online dots now and then.
    local tick = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        tick = tick + elapsed
        if tick >= 30 then
            tick = 0
            UpdateList()
        end
    end)

    f:SetScript("OnShow", function()
        if not selectedKey or not convos[selectedKey] then
            local keys = SortedKeys()
            ShowConversation(keys[1])
        else
            ShowConversation(selectedKey)
        end
        UpdateBadge()
    end)
    f:SetScript("OnHide", function() UpdateBadge() end)

    frame = f
    ApplyLayout()
    ApplyLook()
    return f
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, frame.listChild)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_HEIGHT)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local sel = row:CreateTexture(nil, "BACKGROUND")
    sel:SetAllPoints()
    sel:SetColorTexture(1, 0.82, 0, 0.16)
    row.sel = sel
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.07)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", 6, -4)
    row.icon = icon

    local dot = row:CreateTexture(nil, "OVERLAY")
    dot:SetSize(6, 6)
    dot:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
    dot:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.dot = dot

    local ago = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ago:SetPoint("TOPRIGHT", -6, -5)
    row.ago = ago

    local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -1)
    name:SetPoint("RIGHT", ago, "LEFT", -4, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    row.name = name

    local count = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", -6, 5)
    count:SetTextColor(1, 0.82, 0)
    row.count = count

    local preview = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    preview:SetPoint("BOTTOMLEFT", 6, 5)
    preview:SetPoint("RIGHT", count, "LEFT", -4, 0)
    preview:SetJustifyH("LEFT")
    preview:SetWordWrap(false)
    row.preview = preview

    row:SetScript("OnClick", function(self, button)
        if not self.key then return end
        if button == "RightButton" then
            WhisperWindow:CloseConversation(self.key)
        else
            ShowConversation(self.key)
        end
    end)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Click to open, right-click to close", 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = row
    return row
end

local function SetRowIcon(row, c)
    local icon = row.icon
    if c.kind == "BN" then
        icon:SetTexture(BNET_ICON)
        icon:SetTexCoord(0, 1, 0, 1)
        icon:Show()
    elseif c.kind == "P" and c.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c.classFile] then
        icon:SetTexture(CLASS_ICONS)
        icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[c.classFile]))
        icon:Show()
    else
        icon:SetTexture("Interface\\Buttons\\WHITE8X8")
        icon:SetTexCoord(0, 1, 0, 1)
        icon:SetVertexColor(0.3, 0.3, 0.3, 0.6)
        icon:Show()
        return
    end
    icon:SetVertexColor(1, 1, 1, 1)
end

UpdateList = function()
    if not frame then return end
    local keys = SortedKeys()
    for i, key in ipairs(keys) do
        local c = convos[key]
        local row = GetRow(i)
        row.key = key
        SetRowIcon(row, c)
        row.name:SetText(DisplayName(c))
        row.ago:SetText(Ago(c.last))
        row.preview:SetText(c.preview or "")
        row.count:SetText((c.unread or 0) > 0 and tostring(c.unread) or "")
        row.sel:SetShown(key == selectedKey)
        local online = Status(c)
        if online == true then
            row.dot:SetVertexColor(0.2, 0.9, 0.2, 1); row.dot:Show()
        elseif online == false then
            row.dot:SetVertexColor(0.5, 0.5, 0.5, 1); row.dot:Show()
        else
            row.dot:Hide()
        end
        row:Show()
    end
    for i = #keys + 1, #rows do
        rows[i].key = nil
        rows[i]:Hide()
    end
    frame.listChild:SetHeight(math.max(1, #keys * ROW_HEIGHT))
    frame.empty:SetShown(#keys == 0)
end

ShowConversation = function(key)
    if not frame then return end
    local c = key and convos[key]
    selectedKey = c and key or nil
    frame.messages:Clear()
    if c then
        c.unread = 0
        local out, prev = {}, nil
        for _, e in ipairs(c.entries) do
            EntryLines(c, e, prev, out)
            prev = e
        end
        for _, l in ipairs(out) do frame.messages:AddMessage(l[1], l[2], l[3], l[4]) end
        frame.messages:ScrollToBottom()
    end
    UpdateList()
    UpdateInputState()
    UpdateBadge()
end

--  Unread badge (shown while the window is closed)
local function TotalUnread()
    local n = 0
    for _, c in pairs(convos) do n = n + (c.unread or 0) end
    return n
end

local function PlaceBadge()
    badge:ClearAllPoints()
    local p = Get("whisperBadgePos")
    if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
        badge:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
    elseif ChatFrame1 then
        badge:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPRIGHT", 8, 4)
    else
        badge:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
    end
end

local function BuildBadge()
    if badge then return badge end
    local b = CreateFrame("Button", "ChatterNatterWhisperBadge", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(46, 22)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    if b.SetDontSavePosition then pcall(b.SetDontSavePosition, b, true) end
    b:RegisterForDrag("LeftButton")
    b:RegisterForClicks("LeftButtonUp")
    b:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    b:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    b:SetBackdropBorderColor(1, 0.82, 0, 0.8)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexture(MAIL_ICON)
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    b.text = text
    b:SetScript("OnDragStart", function(self) self:StartMoving() end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, bt = self:GetLeft(), self:GetBottom()
        if l and bt then
            ChatterNatter:SetSetting("whisperBadgePos", { x = math.floor(l + 0.5), y = math.floor(bt + 0.5) })
        end
    end)
    b:SetScript("OnClick", function()
        BuildFrame()
        -- Open the conversation with the newest unread whisper.
        for _, key in ipairs(SortedKeys()) do
            if (convos[key].unread or 0) > 0 then selectedKey = key break end
        end
        frame:Show()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Unread whispers", 1, 0.82, 0)
        for _, key in ipairs(SortedKeys()) do
            local c = convos[key]
            if (c.unread or 0) > 0 then
                GameTooltip:AddDoubleLine(DisplayName(c), tostring(c.unread), 1, 1, 1, 1, 0.82, 0)
            end
        end
        GameTooltip:AddLine("Click to open, drag to move", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    badge = b
    PlaceBadge()
    return b
end

UpdateBadge = function()
    local n = TotalUnread()
    local want = WhisperWindow:IsEnabled() and Get("whisperWindowBadge") ~= false
        and n > 0 and not (frame and frame:IsShown())
    if not want then
        if badge then badge:Hide() end
        return
    end
    BuildBadge()
    badge.text:SetText(n)
    badge:SetWidth(30 + badge.text:GetStringWidth())
    badge:Show()
end

--  Events
-- When an incoming whisper is what put a conversation on screen. The pop-ups
-- may handle the same event after us, and must not mistake that for "you
-- were already reading it". GetTime() is fixed for the whole frame.
local autoShownKey, autoShownAt

local function OnIncoming(c)
    if not frame or not frame:IsShown() then
        if Get("whisperWindowAutoOpen") ~= false and not InCombatLockdown() then
            BuildFrame()
            selectedKey = c.key
            autoShownKey, autoShownAt = c.key, GetTime()
            frame:Show()   -- OnShow opens selectedKey
            return
        end
        c.unread = (c.unread or 0) + 1
    elseif selectedKey ~= c.key then
        if not selectedKey then
            autoShownKey, autoShownAt = c.key, GetTime()
            ShowConversation(c.key)
            return
        end
        c.unread = (c.unread or 0) + 1
    end
    UpdateList()
    UpdateBadge()
end

local NOT_FOUND_PATTERN
local function NotFoundPattern()
    if NOT_FOUND_PATTERN == nil then
        local fmt = _G.ERR_CHAT_PLAYER_NOT_FOUND_S
        if type(fmt) == "string" then
            local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
            NOT_FOUND_PATTERN = "^" .. p:gsub("%%s", "(.+)") .. "$"
        else
            NOT_FOUND_PATTERN = false
        end
    end
    return NOT_FOUND_PATTERN
end

local function FindPlayerConvo(name)
    if type(name) ~= "string" then return nil end
    local c = convos["P:" .. name]
    if c then return c end
    local lower = name:lower()
    for _, conv in pairs(convos) do
        if conv.kind == "P" and ((conv.name and conv.name:lower() == lower)
            or (conv.target and conv.target:lower() == lower)) then
            return conv
        end
    end
    return nil
end

local function FindBNConvo(bnID)
    if type(bnID) ~= "number" then return nil end
    for _, conv in pairs(convos) do
        if conv.kind == "BN" and conv.bnID == bnID then return conv end
    end
    return nil
end

local function AddSystemLine(c, text)
    AddEntry(c, { ts = time(), sys = true, msg = text })
    UpdateList()
end

local function OnEvent(_, event, msg, sender, _, _, _, _, _, _, _, _, _, guid, bnID)
    if not WhisperWindow:IsEnabled() then return end

    -- Protected values (instances on 12.x): never read them.
    local secret = IsSecret(msg) or IsSecret(sender) or IsSecret(bnID) or IsSecret(guid)

    if event == "CHAT_MSG_SYSTEM" then
        if secret or type(msg) ~= "string" then return end
        local pat = NotFoundPattern()
        local who = pat and msg:match(pat)
        local c = who and FindPlayerConvo(who)
        if c then
            c.online = false
            AddSystemLine(c, msg)
        end
        return
    end

    if event == "CHAT_MSG_AFK" or event == "CHAT_MSG_DND" then
        if secret or type(msg) ~= "string" or type(sender) ~= "string" then return end
        local c = FindPlayerConvo(sender)
        if c then
            local label = (event == "CHAT_MSG_AFK") and "Away" or "Busy"
            AddSystemLine(c, label .. (msg ~= "" and (": " .. msg) or ""))
        end
        return
    end

    if event == "CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE" then
        if secret then return end
        local c = FindBNConvo(bnID)
        if c then AddSystemLine(c, "Your Battle.net friend is offline.") end
        return
    end

    local incoming = (event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER")
    local isBN = (event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM")

    if secret or type(msg) ~= "string" or type(sender) ~= "string" then
        if incoming then
            local c = GetConvo(INSTANCE_KEY, "I")
            AddEntry(c, { ts = time(), sys = true,
                msg = "New whisper - it is in your main chat while you're in an instance." })
            OnIncoming(c)
        end
        return
    end

    local c
    if isBN then
        if type(bnID) ~= "number" then return end
        local tag
        if C_BattleNet and C_BattleNet.GetAccountInfoByID then
            local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnID)
            if ok and type(info) == "table" and type(info.battleTag) == "string"
                and not IsSecret(info.battleTag) then
                tag = info.battleTag
            end
        end
        local key = tag and ("BN:" .. tag) or ("BNID:" .. bnID)
        c = GetConvo(key, "BN")
        c.battleTag = tag or c.battleTag
        c.bnID = bnID
        c.bnDisplay = sender
    else
        c = GetConvo("P:" .. sender, "P")
        c.target = sender
        local ok, short = pcall(Ambiguate, sender, "short")
        c.name = (ok and type(short) == "string") and short or sender
        if type(guid) == "string" and guid ~= "" then
            local okG, _, classFile = pcall(GetPlayerInfoByGUID, guid)
            if okG and type(classFile) == "string" then c.classFile = classFile end
        end
        if incoming then c.online = true end
    end

    AddEntry(c, { ts = time(), out = (not incoming) or nil, msg = msg })

    if incoming then
        OnIncoming(c)
    else
        -- You just whispered someone (/w, reply key, or this window):
        -- open the window on that conversation. You started it, so this
        -- happens in combat too.
        if not frame or not frame:IsShown() then
            BuildFrame()
            selectedKey = c.key
            frame:Show()   -- OnShow opens selectedKey
            return
        elseif selectedKey ~= c.key then
            ShowConversation(c.key)
            return
        end
        UpdateList()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(...)
    local ok, err = pcall(OnEvent, ...)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r whisper window: " .. tostring(err))
    end
end)

local EVENTS = {
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE",
    "CHAT_MSG_AFK", "CHAT_MSG_DND", "CHAT_MSG_SYSTEM",
}

--  "Whispers only in the window": hide them from main chat
--
--  Uses Blizzard's own message-filter list (the supported way to hide a chat
--  line). The filter only says yes/no; it never changes text. It stands down
--  completely inside group instances on 12.x (protected values) - whispers
--  then show in main chat as usual, which is also what the window says.
local HIDE_EVENTS = {
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
}

local function HideFromMainChat(_, _, msg)
    if IsSecret(msg) or type(msg) ~= "string" then return false end
    if not WhisperWindow:IsEnabled() or Get("whisperWindowOnly") == false then return false end
    return true
end

local filtersOn = false
local function UpdateMainChatFilter()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
    if not addFilter or not removeFilter then return end
    local want = WhisperWindow:IsEnabled() and Get("whisperWindowOnly") ~= false and not Restricted()
    if want == filtersOn then return end
    filtersOn = want
    for _, e in ipairs(HIDE_EVENTS) do
        pcall(removeFilter, e, HideFromMainChat)
        if want then pcall(addFilter, e, HideFromMainChat) end
    end
end

-- With whispers hidden from main chat, Blizzard's "new whispers in their own
-- tab" mode would still open an (empty) whisper tab. While "only here" is on,
-- that game option is kept at In-line; the player's own choice is saved and
-- put back when the window or "only here" is turned off. Only the option is
-- changed - Blizzard's whisper windows themselves are never touched.
local function GetCV(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    return GetCVar and GetCVar(name)
end
local function SetCV(name, value)
    if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, name, value) end
    if SetCVar then return pcall(SetCVar, name, value) end
end

local whisperModeRetry
local function UpdateWhisperMode()
    if not ChatterNatterDB then return end
    if InCombatLockdown() then
        if not whisperModeRetry then
            whisperModeRetry = CreateFrame("Frame")
            whisperModeRetry:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                UpdateWhisperMode()
            end)
        end
        whisperModeRetry:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local want = WhisperWindow:IsEnabled() and Get("whisperWindowOnly") ~= false
    local saved = ChatterNatterDB.whisperModeSaved
    if want then
        local w, bn = GetCV("whisperMode"), GetCV("bnWhisperMode")
        if (w and w ~= "inline") or (bn and bn ~= "inline") then
            if type(saved) ~= "table" then
                ChatterNatterDB.whisperModeSaved = { w = w, bn = bn }
            end
            if w and w ~= "inline" then SetCV("whisperMode", "inline") end
            if bn and bn ~= "inline" then SetCV("bnWhisperMode", "inline") end
        end
    elseif type(saved) == "table" then
        if saved.w then SetCV("whisperMode", saved.w) end
        if saved.bn then SetCV("bnWhisperMode", saved.bn) end
        ChatterNatterDB.whisperModeSaved = nil
    end
end

local function SetEvents(on)
    if on == eventsOn then return end
    eventsOn = on
    for _, e in ipairs(EVENTS) do
        if on then
            pcall(eventFrame.RegisterEvent, eventFrame, e)
        else
            pcall(eventFrame.UnregisterEvent, eventFrame, e)
        end
    end
end

--  Module API
function WhisperWindow:IsEnabled()
    return Get("enableWhisperWindow") == true
end

function WhisperWindow:Toggle()
    if not self:IsEnabled() then
        print("|cff00ff00ChatterNatter:|r The whisper window is off. Turn it on under Whispers in /cn settings.")
        return
    end
    BuildFrame()
    frame:SetShown(not frame:IsShown())
end

function WhisperWindow:Open()
    if not self:IsEnabled() then return end
    BuildFrame()
    frame:Show()
end

-- True when the window is open on conversation `key` and you were already
-- looking at it before the current whisper arrived. Used by the pop-ups.
function WhisperWindow:IsViewingConversation(key)
    if not (self:IsEnabled() and frame and frame:IsShown()) then return false end
    if type(key) ~= "string" or selectedKey ~= key then return false end
    if autoShownKey == key and autoShownAt == GetTime() then return false end
    return true
end

-- Open the window on the conversation `key` ("P:Name-Realm", "BN:Tag#123").
-- Used by the whisper pop-ups.
function WhisperWindow:ShowConversationFor(key)
    if not self:IsEnabled() then return end
    BuildFrame()
    if type(key) == "string" and convos[key] then
        if frame:IsShown() then
            ShowConversation(key)
        else
            selectedKey = key
            frame:Show()   -- OnShow opens selectedKey
        end
    else
        frame:Show()
    end
end

function WhisperWindow:CloseConversation(key)
    convos[key] = nil
    if selectedKey == key then
        selectedKey = nil
        ShowConversation(SortedKeys()[1])
    else
        UpdateList()
    end
    UpdateBadge()
end

function WhisperWindow:ClearAll()
    wipe(convos)
    selectedKey = nil
    if frame then ShowConversation(nil) end
    UpdateBadge()
end

function WhisperWindow:ResetLayout()
    ChatterNatter:SetSetting("whisperWindowLayout", nil)
    ChatterNatter:SetSetting("whisperBadgePos", nil)
    ApplyLayout()
    if badge then PlaceBadge() end
end

function WhisperWindow:Initialize()
    LoadHistory()
    if ChatterNatter.OnChatRestrictionChanged then
        ChatterNatter:OnChatRestrictionChanged(function()
            UpdateInputState()
            UpdateMainChatFilter()
        end)
    end
    self:RefreshAll()
end

function WhisperWindow:RefreshAll()
    local on = self:IsEnabled()
    SetEvents(on)
    UpdateMainChatFilter()
    UpdateWhisperMode()
    ApplySaveSetting()
    if frame then
        if on then
            ApplyLook()
            if frame:IsShown() then ShowConversation(selectedKey) end
        else
            frame:Hide()
        end
    end
    UpdateBadge()
end

ChatterNatter:RegisterModule("WhisperWindow", WhisperWindow)
