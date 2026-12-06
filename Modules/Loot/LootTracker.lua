local addonName, ChatterNatter = ...

--  Loot Tracker
--
--  A separate, movable loot window:
--    * every item you loot (and, if you like, what your group loots), with
--      icon, amount and vendor value
--    * session length, value of your items, money looted and gold per hour
--    * a minimum-quality filter and a Reset button
--    * optional: your own loot and money lines shown only here, not in chat
--
--  It reads the loot messages the game sends. On Retail/Forever some lines
--  inside instances are protected and cannot be read; those are skipped.
--  The session is kept across /reload until you press Reset.
--
--  Open it with /cn loot, a key binding, or Settings > Loot.

local LootTracker = {}

local Links = ChatterNatter.Links
local IsSecret = Links.IsSecret

local MAX_ITEMS = 300
local frame
local refreshQueued = false

local QUALITY_BY_COLOR = {
    ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3,
    ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6, ["00ccff"] = 7,
}

local FILTERS = {
    { value = 0, text = "All qualities" },
    { value = 1, text = "Common and better" },
    { value = 2, text = "Uncommon and better" },
    { value = 3, text = "Rare and better" },
    { value = 4, text = "Epic and better" },
}

local function Get(key) return ChatterNatter:GetSetting(key) end

function LootTracker:IsEnabled()
    return Get("lootTracker") == true
end

local function Session()
    ChatterNatterDB = ChatterNatterDB or {}
    local s = ChatterNatterDB.lootSession
    if type(s) ~= "table" or type(s.items) ~= "table" then
        s = { start = time(), items = {}, money = 0 }
        ChatterNatterDB.lootSession = s
    end
    s.money = tonumber(s.money) or 0
    s.start = tonumber(s.start) or time()
    return s
end

--  Parsing the game's loot messages (built from its own localized strings)
-- "You receive loot: %sx%d." -> "^You receive loot: (.-)x(%d+)%.$"
-- (also handles positional "%1$s" forms used by some languages).
local function ToPattern(fmt, unanchored)
    if type(fmt) ~= "string" then return nil end
    local out, i = {}, 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            local whole, kind = fmt:match("^(%%%d*%$?([sd]))", i)
            if whole then
                out[#out + 1] = (kind == "d") and "(%d+)" or "(.-)"
                i = i + #whole
            else
                out[#out + 1] = "%%"
                i = i + 1
            end
        elseif c:match("[%^%$%(%)%.%[%]%*%+%-%?]") then
            out[#out + 1] = "%" .. c
            i = i + 1
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
    local p = table.concat(out)
    if unanchored then return p end
    return "^" .. p .. "$"
end

local SELF_FORMATS = {
    "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF_MULTIPLE",
    "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", "LOOT_ITEM_REFUND_MULTIPLE",
    "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_CREATED_SELF",
    "LOOT_ITEM_BONUS_ROLL_SELF", "LOOT_ITEM_REFUND",
}
local OTHER_FORMATS = {
    "LOOT_ITEM_MULTIPLE", "LOOT_ITEM_PUSHED_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_MULTIPLE",
    "LOOT_ITEM", "LOOT_ITEM_PUSHED", "LOOT_ITEM_BONUS_ROLL",
}

local selfPatterns, otherPatterns, moneyPatterns

-- Forget the patterns so they're rebuilt from the current strings. Called
-- when the Loot / Currency settings rewrite or restore the game's loot
-- strings (Classic): the messages change wording, so the patterns must too.
function LootTracker:ResetPatterns()
    selfPatterns, otherPatterns, moneyPatterns = nil, nil, nil
end

local function BuildPatterns()
    if selfPatterns then return end
    selfPatterns, otherPatterns, moneyPatterns = {}, {}, {}
    for _, key in ipairs(SELF_FORMATS) do
        local p = ToPattern(_G[key])
        if p then selfPatterns[#selfPatterns + 1] = p end
    end
    for _, key in ipairs(OTHER_FORMATS) do
        local p = ToPattern(_G[key])
        if p then otherPatterns[#otherPatterns + 1] = p end
    end
    for key, mult in pairs({ GOLD_AMOUNT = 10000, SILVER_AMOUNT = 100, COPPER_AMOUNT = 1 }) do
        local p = ToPattern(_G[key], true)
        if p then moneyPatterns[#moneyPatterns + 1] = { p, mult } end
    end
end

-- Pick the link, count and name out of a match, whatever the word order.
local function Sort(captures)
    local link, count, who
    for _, c in ipairs(captures) do
        if type(c) == "string" and c:find("|H", 1, true) then link = c
        elseif tonumber(c) and not count then count = tonumber(c)
        elseif type(c) == "string" and c ~= "" then who = c end
    end
    return link, count or 1, who
end

local function ParseLoot(msg)
    BuildPatterns()
    for _, p in ipairs(selfPatterns) do
        local caps = { msg:match(p) }
        if caps[1] then
            local link, count = Sort(caps)
            if link then return link, count, nil end
        end
    end
    for _, p in ipairs(otherPatterns) do
        local caps = { msg:match(p) }
        if caps[1] then
            local link, count, who = Sort(caps)
            if link and who then return link, count, who end
        end
    end
    return nil
end

local function ParseMoney(msg)
    BuildPatterns()
    local total = 0
    for _, m in ipairs(moneyPatterns) do
        local n = msg:match(m[1])
        if n then total = total + tonumber(n) * m[2] end
    end
    return total
end

--  Item info
local function ItemInfo(link)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return nil end
    local ok, name, _, quality, _, _, _, _, _, _, icon, sellPrice = pcall(fn, link)
    if not ok then return nil end
    return name, quality, icon, sellPrice
end

local function Quality(link)
    local color = link:match("|cff(%x%x%x%x%x%x)")
    if color and QUALITY_BY_COLOR[color:lower()] then return QUALITY_BY_COLOR[color:lower()] end
    local _, q = ItemInfo(link)
    return q
end

local function Icon(link)
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if id and C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, id)
        if ok and icon then return icon end
    end
    if id and GetItemIcon then
        local ok, icon = pcall(GetItemIcon, id)
        if ok and icon then return icon end
    end
    local _, _, icon = ItemInfo(link)
    return icon
end

local function Value(item)
    if not item.link:find("|Hitem:", 1, true) then return 0 end
    local _, _, _, price = ItemInfo(item.link)
    return (tonumber(price) or 0) * (item.count or 1)
end

local function Coins(copper)
    copper = math.floor(tonumber(copper) or 0)
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, copper)
        if ok and type(s) == "string" then return s end
    end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return string.format("%dg %ds %dc", g, s, c) end
    if s > 0 then return string.format("%ds %dc", s, c) end
    return c .. "c"
end

local function Duration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local h, m = math.floor(seconds / 3600), math.floor(seconds / 60) % 60
    if h > 0 then return string.format("%dh %02dm", h, m) end
    return string.format("%dm", m)
end

--  Window
local function Totals()
    local s = Session()
    local items = 0
    for _, it in ipairs(s.items) do
        if not it.who then items = items + Value(it) end
    end
    local elapsed = math.max(60, time() - s.start)
    local perHour = (items + s.money) / (elapsed / 3600)
    return items, s.money, perHour, time() - s.start
end

local function Passes(item)
    local minQ = tonumber(Get("lootTrackerMinQuality")) or 0
    if item.who and Get("lootTrackerShowGroup") ~= true then return false end
    local q = item.q
    if q == nil then q = Quality(item.link) end
    if q == nil then return true end
    return q >= minQ
end

local function FormatItem(it)
    local stamp = "|cff808080" .. date("%H:%M", it.t or time()) .. "|r "
    local icon = Icon(it.link)
    local iconStr = icon and ("|T" .. tostring(icon) .. ":0:0:0:0:64:64:5:59:5:59|t ") or ""
    local count = (it.count and it.count > 1) and (" x" .. it.count) or ""
    local who = it.who and ("|cffbbbbbb" .. (it.who:match("^([^%-]+)") or it.who) .. ":|r ") or ""
    local value = ""
    if not it.who then
        local v = Value(it)
        if v > 0 then value = "  " .. Coins(v) end
    end
    return stamp .. who .. iconStr .. it.link .. count .. value
end

local function UpdateStats()
    if not frame then return end
    local items, money, perHour, elapsed = Totals()
    frame.stats:SetText(
        "|cffaaaaaaSession|r " .. Duration(elapsed)
        .. "   |cffaaaaaaItems|r " .. Coins(items)
        .. "   |cffaaaaaaMoney|r " .. Coins(money)
        .. "\n|cffaaaaaaPer hour|r " .. Coins(perHour)
    )
end

local function OnHyperlinkClick(self, link, text, button)
    if type(link) ~= "string" then return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and type(text) == "string" then
        local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
        if insert then pcall(insert, text) end
        return
    end
    if IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then
        pcall(DressUpItemLink, text)
        return
    end
    pcall(SetItemRef, link, text, button, self)
end

local ROW_HEIGHT = 18

local function OnRowLinkEnter(self, link)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() else GameTooltip:Hide() end
end

local function GetRow(i)
    local row = frame.rows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, frame.content)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 2, -(i - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", frame.content, "RIGHT", 0, 0)
    row:SetHyperlinksEnabled(true)
    row:EnableMouse(true)
    row:SetScript("OnHyperlinkClick", OnHyperlinkClick)
    row:SetScript("OnHyperlinkEnter", OnRowLinkEnter)
    row:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    row.text = row:CreateFontString(nil, "OVERLAY")
    row.text:SetFontObject(ChatFontNormal)
    row.text:SetPoint("LEFT", 0, 0)
    row.text:SetPoint("RIGHT", 0, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    frame.rows[i] = row
    return row
end

local function Rebuild()
    if not (frame and frame:IsShown()) then return end
    local s = Session()
    local shown = 0
    -- Newest first.
    for i = #s.items, 1, -1 do
        local it = s.items[i]
        if Passes(it) then
            shown = shown + 1
            local row = GetRow(shown)
            row.text:SetText(FormatItem(it))
            row:Show()
        end
    end
    for i = shown + 1, #frame.rows do frame.rows[i]:Hide() end
    frame.content:SetHeight(math.max(1, shown * ROW_HEIGHT))
    frame.empty:SetShown(shown == 0)
    UpdateStats()
    local minQ = tonumber(Get("lootTrackerMinQuality")) or 0
    for _, f in ipairs(FILTERS) do
        if f.value == minQ then frame.qualityBtn.text:SetText(f.text) end
    end
    frame.groupBtn.text:SetText(Get("lootTrackerShowGroup") == true and "Everyone" or "Mine only")
end

local function QueueRebuild()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.3, function()
        refreshQueued = false
        Rebuild()
    end)
end

local function SaveLayout(f)
    local left, top = f:GetLeft(), f:GetTop()
    if not (left and top) then return end
    ChatterNatterDB.lootTrackerLayout = {
        x = math.floor(left + 0.5), y = math.floor(top + 0.5),
        w = math.floor(f:GetWidth() + 0.5), h = math.floor(f:GetHeight() + 0.5),
    }
end

local function SmallButton(parent, label, width)
    local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(width, 18)
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        b:SetBackdropColor(1, 1, 1, 0.06)
        b:SetBackdropBorderColor(1, 1, 1, 0.12)
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetScript("OnEnter", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1, 0.82, 0, 0.8) end end)
    b:SetScript("OnLeave", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1, 1, 1, 0.12) end end)
    return b
end

local function Build()
    if frame then return frame end
    local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
    local f = CreateFrame("Frame", "ChatterNatterLootTracker", UIParent, BD)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    f:EnableMouse(true)
    if f.SetResizeBounds then f:SetResizeBounds(300, 180, 900, 900)
    elseif f.SetMinResize then f:SetMinResize(300, 180) end
    if f.SetDontSavePosition then pcall(f.SetDontSavePosition, f, true) end
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f:SetBackdropColor(0.03, 0.035, 0.045, 0.92)
        f:SetBackdropBorderColor(0, 0, 0, 0.9)
    end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SaveLayout(self) end)

    local layout = ChatterNatterDB and ChatterNatterDB.lootTrackerLayout
    if type(layout) == "table" and layout.x then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", layout.x, layout.y)
        f:SetSize(layout.w or 360, layout.h or 300)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
        f:SetSize(360, 300)
    end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText("Loot")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)

    f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.stats:SetPoint("TOPLEFT", 10, -26)
    f.stats:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.stats:SetJustifyH("LEFT")
    f.stats:SetSpacing(2)

    -- Controls
    local qualityBtn = SmallButton(f, "", 130)
    qualityBtn:SetPoint("TOPLEFT", 10, -58)
    qualityBtn:SetScript("OnClick", function()
        local cur = tonumber(Get("lootTrackerMinQuality")) or 0
        local nextIndex = 1
        for i, q in ipairs(FILTERS) do
            if q.value == cur then nextIndex = (i % #FILTERS) + 1 end
        end
        ChatterNatter:SetSetting("lootTrackerMinQuality", FILTERS[nextIndex].value)
        Rebuild()
    end)
    f.qualityBtn = qualityBtn

    local groupBtn = SmallButton(f, "", 80)
    groupBtn:SetPoint("LEFT", qualityBtn, "RIGHT", 4, 0)
    groupBtn:SetScript("OnClick", function()
        ChatterNatter:SetSetting("lootTrackerShowGroup", Get("lootTrackerShowGroup") ~= true)
        Rebuild()
    end)
    f.groupBtn = groupBtn

    local resetBtn = SmallButton(f, "Reset", 54)
    resetBtn:SetPoint("LEFT", groupBtn, "RIGHT", 4, 0)
    resetBtn:SetScript("OnClick", function() LootTracker:Reset() end)

    local divider = f:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 6, -82)
    divider:SetPoint("TOPRIGHT", -6, -82)
    divider:SetHeight(1)
    divider:SetColorTexture(1, 1, 1, 0.1)

    -- List: newest item at the top, filled from the top down. Each row is
    -- its own frame with links enabled, so items stay hoverable/clickable.
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -88)
    scroll:SetPoint("BOTTOMRIGHT", -28, 14)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w)
        if w and w > 0 then content:SetWidth(w) end
    end)
    f.scroll, f.content, f.rows = scroll, content, {}

    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOP", scroll, "TOP", 10, -20)
    f.empty:SetText("Nothing looted yet")

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); SaveLayout(f); Rebuild() end)

    -- Session clock
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc >= 1 then acc = 0; UpdateStats() end
    end)
    f:SetScript("OnShow", Rebuild)
    tinsert(UISpecialFrames, "ChatterNatterLootTracker")
    f:Hide()
    frame = f
    return f
end

--  Recording
local function Record(link, count, who)
    local s = Session()
    local item = { t = time(), link = link, count = count, who = who, q = Quality(link) }
    s.items[#s.items + 1] = item
    while #s.items > MAX_ITEMS do table.remove(s.items, 1) end
    if frame and frame:IsShown() then
        if Passes(item) then
            Rebuild()   -- new item goes in at the top
        else
            UpdateStats()
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, event, msg)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if frame and frame:IsShown() then QueueRebuild() end
        return
    end
    if IsSecret(msg) or type(msg) ~= "string" then return end
    if event == "CHAT_MSG_LOOT" then
        local link, count, who = ParseLoot(msg)
        if link then Record(link, count, who) end
    elseif event == "CHAT_MSG_MONEY" then
        local copper = ParseMoney(msg)
        if copper > 0 then
            local s = Session()
            s.money = s.money + copper
            if frame and frame:IsShown() then UpdateStats() end
        end
    end
end)

--  "Only in the loot window": hide your own loot and money lines from chat
local function HideFilter(_, event, msg)
    if IsSecret(msg) or type(msg) ~= "string" then return false end
    if not LootTracker:IsEnabled() or Get("lootTrackerHideInChat") ~= true then return false end
    if event == "CHAT_MSG_MONEY" then return ParseMoney(msg) > 0 end
    local link, _, who = ParseLoot(msg)
    return link ~= nil and who == nil
end

local function UpdateHideFilter()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
    if not (addFilter and removeFilter) then return end
    local restricted = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted()
    local want = LootTracker:IsEnabled() and Get("lootTrackerHideInChat") == true and not restricted
    for _, ev in ipairs({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY" }) do
        pcall(removeFilter, ev, HideFilter)
        if want then pcall(addFilter, ev, HideFilter) end
    end
end

--  API
function LootTracker:Toggle()
    if not self:IsEnabled() then
        print("|cff00ff00ChatterNatter:|r The loot window is off. Turn it on under Loot in /cn settings.")
        return
    end
    Build()
    frame:SetShown(not frame:IsShown())
end

function LootTracker:Open()
    if not self:IsEnabled() then return end
    Build()
    frame:Show()
end

function LootTracker:Reset()
    ChatterNatterDB.lootSession = { start = time(), items = {}, money = 0 }
    Rebuild()
end

function LootTracker:RefreshAll()
    eventFrame:UnregisterAllEvents()
    if self:IsEnabled() then
        eventFrame:RegisterEvent("CHAT_MSG_LOOT")
        eventFrame:RegisterEvent("CHAT_MSG_MONEY")
        pcall(eventFrame.RegisterEvent, eventFrame, "GET_ITEM_INFO_RECEIVED")
        Session()
    elseif frame then
        frame:Hide()
    end
    UpdateHideFilter()
    if frame and frame:IsShown() then Rebuild() end
end

function LootTracker:Initialize()
    self:RefreshAll()
    if ChatterNatter.OnChatRestrictionChanged then
        ChatterNatter:OnChatRestrictionChanged(function() UpdateHideFilter() end)
    end
end

ChatterNatter:RegisterModule("LootTracker", LootTracker)
