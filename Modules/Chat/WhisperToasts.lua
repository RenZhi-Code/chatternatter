local addonName, ChatterNatter = ...

--  Whisper pop-ups
--
--  A small card slides in when someone whispers you (players and Battle.net
--  friends): their name in class colour, the start of the message and how to
--  answer. Left-click replies (or opens the conversation in the whisper
--  window when that is on), right-click dismisses. Up to three stack; each
--  goes away by itself after a few seconds (hovering keeps it).
--
--  Inside instances on Retail/Forever whisper details are protected: the card
--  still shows the name and message exactly as the game gives them, but
--  cannot be clicked to reply until you leave.

local WhisperToasts = {}

local Links = ChatterNatter.Links
local MAX_TOASTS = 3
local WIDTH, HEIGHT, GAP = 300, 54, 6

local anchor
local toasts = {}     -- shown, newest first
local pool = {}
local unlocked = false

local IsSecret = ChatterNatter.IsSecret
local function Get(key) return ChatterNatter:GetSetting(key) end

local function Enabled()
    return Get("whisperToasts") == true
end

local function Duration()
    return tonumber(Get("whisperToastDuration")) or 7
end

--  Anchor (movable while unlocked)
local function SavePosition(f)
    local x, y = f:GetRight(), f:GetTop()
    if not (x and y) then return end
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ChatterNatter:SetSetting("whisperToastX", math.floor(x * s - UIParent:GetWidth() + 0.5))
    ChatterNatter:SetSetting("whisperToastY", math.floor(y * s - UIParent:GetHeight() + 0.5))
end

local function PlaceAnchor()
    local x, y = Get("whisperToastX"), Get("whisperToastY")
    anchor:ClearAllPoints()
    if type(x) == "number" and type(y) == "number" then
        anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)
    else
        anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -240)
    end
end

local function GetAnchor()
    if anchor then return anchor end
    local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
    local a = CreateFrame("Frame", "ChatterNatterToastAnchor", UIParent, BD)
    a:SetSize(WIDTH, HEIGHT)
    a:SetFrameStrata("HIGH")
    a:SetMovable(true)
    a:SetClampedToScreen(true)
    if a.SetDontSavePosition then pcall(a.SetDontSavePosition, a, true) end
    a:RegisterForDrag("LeftButton")
    a:SetScript("OnDragStart", function(self) self:StartMoving() end)
    a:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
        PlaceAnchor()
    end)
    if a.SetBackdrop then
        a:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        a:SetBackdropColor(0.1, 0.5, 1, 0.3)
        a:SetBackdropBorderColor(0.3, 0.7, 1, 1)
    end
    a.label = a:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    a.label:SetPoint("CENTER")
    a.label:SetText("Whisper pop-ups - drag to move")
    a:EnableMouse(false)
    a:SetAlpha(0)
    anchor = a
    PlaceAnchor()
    return a
end

function WhisperToasts:SetUnlocked(state)
    unlocked = state and true or false
    local a = GetAnchor()
    a:EnableMouse(unlocked)
    a:SetAlpha(unlocked and 1 or 0)
end

function WhisperToasts:IsUnlocked() return unlocked end

function WhisperToasts:ResetPosition()
    ChatterNatter:SetSetting("whisperToastX", nil)
    ChatterNatter:SetSetting("whisperToastY", nil)
    if anchor then PlaceAnchor() end
end

--  Cards
local function Layout()
    for i, t in ipairs(toasts) do
        t:ClearAllPoints()
        t:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, -(i - 1) * (HEIGHT + GAP))
    end
end

local function Release(t)
    for i, x in ipairs(toasts) do
        if x == t then table.remove(toasts, i) break end
    end
    t:Hide()
    t.data = nil
    pool[#pool + 1] = t
    Layout()
end

local function Reply(data)
    if not data or data.secret then return end
    -- Mentions: start a whisper to whoever said your name.
    if data.kind == "mention" then
        local fn = _G.ChatFrame_SendTell or (ChatFrameUtil and ChatFrameUtil.SendTell)
        if fn and type(data.sender) == "string" then pcall(fn, data.sender) end
        return
    end
    -- The whisper window, when on, owns conversations.
    local ww = ChatterNatter.WhisperWindow
    if data.key and ww and ww.IsEnabled and ww:IsEnabled() and ww.ShowConversationFor then
        ww:ShowConversationFor(data.key)
        return
    end
    if data.isBN then
        local fn = _G.ChatFrame_SendBNetTell or (ChatFrameUtil and ChatFrameUtil.SendBNetTell)
        if fn and type(data.sender) == "string" then pcall(fn, data.sender) end
    else
        local fn = _G.ChatFrame_SendTell or (ChatFrameUtil and ChatFrameUtil.SendTell)
        if fn and type(data.sender) == "string" then pcall(fn, data.sender) end
    end
end

local function CreateCard()
    local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
    local t = CreateFrame("Button", nil, UIParent, BD)
    t:SetSize(WIDTH, HEIGHT)
    t:SetFrameStrata("HIGH")
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if t.SetBackdrop then
        t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        t:SetBackdropColor(0.04, 0.045, 0.06, 0.92)
        t:SetBackdropBorderColor(0, 0, 0, 0.9)
    end

    t.accent = t:CreateTexture(nil, "ARTWORK")
    t.accent:SetPoint("TOPLEFT", 1, -1)
    t.accent:SetPoint("BOTTOMLEFT", 1, 1)
    t.accent:SetWidth(3)

    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(30, 30)
    t.icon:SetPoint("LEFT", 12, 0)

    t.name = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t.name:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 2)
    t.name:SetPoint("RIGHT", t, "RIGHT", -44, 0)
    t.name:SetJustifyH("LEFT")
    t.name:SetWordWrap(false)

    t.time = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    t.time:SetPoint("TOPRIGHT", -8, -7)

    t.msg = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t.msg:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -3)
    t.msg:SetPoint("RIGHT", t, "RIGHT", -10, 0)
    t.msg:SetJustifyH("LEFT")
    t.msg:SetJustifyV("TOP")
    t.msg:SetHeight(26)
    if t.msg.SetMaxLines then pcall(t.msg.SetMaxLines, t.msg, 2) end

    t.hover = t:CreateTexture(nil, "HIGHLIGHT")
    t.hover:SetAllPoints()
    t.hover:SetColorTexture(1, 1, 1, 0.05)

    -- Slide in from the right and fade.
    t.anim = t:CreateAnimationGroup()
    local fade = t.anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.18)
    local slide = t.anim:CreateAnimation("Translation")
    slide:SetOffset(24, 0)
    slide:SetDuration(0)
    slide:SetOrder(1)
    local back = t.anim:CreateAnimation("Translation")
    back:SetOffset(-24, 0)
    back:SetDuration(0.18)
    back:SetSmoothing("OUT")
    back:SetOrder(2)

    t:SetScript("OnClick", function(self, button)
        local data = self.data
        Release(self)
        if button == "LeftButton" then Reply(data) end
    end)
    t:SetScript("OnEnter", function(self)
        self.hovered = true
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if self.data and self.data.secret then
            GameTooltip:SetText("Replies wait until you leave the instance.", 1, 1, 1)
        elseif self.data and self.data.kind == "mention" then
            GameTooltip:SetText("Left-click: whisper them   Right-click: dismiss", 1, 1, 1)
        else
            GameTooltip:SetText("Left-click: reply   Right-click: dismiss", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function(self)
        self.hovered = false
        self.expires = GetTime() + 2
        GameTooltip:Hide()
    end)
    t:SetScript("OnUpdate", function(self)
        if not self.hovered and self.expires and GetTime() >= self.expires then
            Release(self)
        end
    end)
    return t
end

local function ClassColor(guid)
    if type(guid) ~= "string" or guid == "" or IsSecret(guid) then return nil end
    local ok, _, classFile = pcall(GetPlayerInfoByGUID, guid)
    if not ok or type(classFile) ~= "string" then return nil end
    local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[classFile]
    return c, classFile
end

local function ClassIcon(t, classFile)
    if classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
        t.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        t.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[classFile]))
    else
        t.icon:SetTexture("Interface\\ChatFrame\\UI-ChatWhisper-Up")
        t.icon:SetTexCoord(0, 1, 0, 1)
    end
end

local function Preview(msg)
    local plain = Links.PlainText(msg):gsub("%s+", " ")
    if #plain > 140 then plain = plain:sub(1, 137) .. "..." end
    return plain
end

local function Show(data)
    GetAnchor()
    local t = table.remove(pool) or CreateCard()
    t.data = data
    t.hovered = false
    t.expires = GetTime() + Duration()

    local wc = ChatTypeInfo and ChatTypeInfo[data.chatType or (data.isBN and "BN_WHISPER" or "WHISPER")]
    t.accent:SetColorTexture(wc and wc.r or 1, wc and wc.g or 0.5, wc and wc.b or 1, 1)
    t.time:SetText(date("%H:%M"))

    if data.secret then
        -- Protected values: shown exactly as given, never read.
        t.icon:SetTexture("Interface\\ChatFrame\\UI-ChatWhisper-Up")
        t.icon:SetTexCoord(0, 1, 0, 1)
        t.name:SetTextColor(1, 0.82, 0)
        if not pcall(t.name.SetText, t.name, data.sender) then t.name:SetText("Whisper") end
        if not pcall(t.msg.SetText, t.msg, data.msg) then t.msg:SetText("") end
    else
        local c, classFile = ClassColor(data.guid)
        ClassIcon(t, classFile)
        if data.isBN then
            t.icon:SetTexture("Interface\\FriendsFrame\\Battlenet-Battleneticon")
            t.icon:SetTexCoord(0, 1, 0, 1)
            local bn = FRIENDS_BNET_NAME_COLOR
            t.name:SetTextColor(bn and bn.r or 0.51, bn and bn.g or 0.77, bn and bn.b or 1)
        elseif c then
            t.name:SetTextColor(c.r, c.g, c.b)
        else
            t.name:SetTextColor(1, 0.82, 0)
        end
        local name = data.sender
        if not data.isBN then
            local ok, short = pcall(Ambiguate, data.sender, "short")
            if ok and type(short) == "string" then name = short end
        end
        if data.kind == "mention" and type(data.where) == "string" then
            name = name .. " |cff9a9a9ain " .. data.where .. "|r"
        end
        t.name:SetText(name)
        t.msg:SetText(Preview(data.msg))
    end

    table.insert(toasts, 1, t)
    while #toasts > MAX_TOASTS do Release(toasts[#toasts]) end
    Layout()
    t:SetAlpha(1)
    t:Show()
    t.anim:Stop()
    t.anim:Play()
end

--  Events
local function OnEvent(_, event, msg, sender, _, _, _, _, _, _, _, _, _, guid, bnID)
    if not Enabled() then return end

    local isBN = (event == "CHAT_MSG_BN_WHISPER")
    local secret = IsSecret(msg) or IsSecret(sender) or IsSecret(guid) or IsSecret(bnID)
    if secret then
        Show({ secret = true, isBN = isBN, sender = sender, msg = msg })
        return
    end
    if type(msg) ~= "string" or type(sender) ~= "string" then return end

    local key
    if isBN then
        local tag
        if type(bnID) == "number" and C_BattleNet and C_BattleNet.GetAccountInfoByID then
            local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnID)
            if ok and type(info) == "table" and type(info.battleTag) == "string" and not IsSecret(info.battleTag) then
                tag = info.battleTag
            end
        end
        key = tag and ("BN:" .. tag) or ("BNID:" .. tostring(bnID))
    else
        key = "P:" .. sender
    end

    -- Skip the pop-up only for the person whose conversation you're already
    -- reading in the whisper window; anyone else still pops up.
    if Get("whisperToastsHideWhenWindowOpen") ~= false then
        local ww = ChatterNatter.WhisperWindow
        if ww and ww.IsViewingConversation and ww:IsViewingConversation(key) then return end
    end
    Show({ isBN = isBN, sender = sender, msg = msg, guid = guid, key = key })
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(...)
    local ok, err = pcall(OnEvent, ...)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r whisper pop-up: " .. tostring(err))
    end
end)

-- Show a sample card (settings preview).
function WhisperToasts:Test()
    local name = UnitName("player") or "Someone"
    local guid = UnitGUID and UnitGUID("player")
    Show({ sender = name, msg = "This is what a whisper pop-up looks like. Left-click to reply.",
        guid = guid, key = "P:" .. name })
end

-- Show a "someone said your name" card. Used by the Mentions module.
-- data = { sender, msg, guid, where = "Guild", chatType = "GUILD" }
function WhisperToasts:ShowMention(data)
    if type(data) ~= "table" then return end
    data.kind = "mention"
    Show(data)
end

-- Sample mention card (settings preview).
function WhisperToasts:TestMention()
    local name = UnitName("player") or "Someone"
    local guid = UnitGUID and UnitGUID("player")
    self:ShowMention({ sender = name, guid = guid, where = GUILD or "Guild", chatType = "GUILD",
        msg = "Is " .. name .. " coming to the raid tonight? (example)" })
end

function WhisperToasts:RefreshAll()
    eventFrame:UnregisterAllEvents()
    if Enabled() then
        eventFrame:RegisterEvent("CHAT_MSG_WHISPER")
        eventFrame:RegisterEvent("CHAT_MSG_BN_WHISPER")
    elseif Get("mentionToasts") ~= true then
        for i = #toasts, 1, -1 do Release(toasts[i]) end
    end
end

function WhisperToasts:Initialize()
    self:RefreshAll()
end

ChatterNatter:RegisterModule("WhisperToasts", WhisperToasts)
