local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

--  Overview: the settings window's front page.
--
--  An at-a-glance list of every feature and whether it's on, grouped like the
--  sidebar. Each row is clickable and opens the page where it's set. The
--  list is re-read every time the page is shown, so it's never stale.

local function Get(key) return ChatterNatter:GetSetting(key) end
local function On(key) return function() return Get(key) and true or false end end
-- Settings stored as "on unless set to false"
local function OnUnlessFalse(key) return function() return Get(key) ~= false end end

local STYLE_TEXT = { chatternatter = "ChatterNatter", prefix = "Blizzard + prefix", blizzard = "Blizzard", custom = "Custom" }
local ZONE_TEXT = { short = "short zone", full = "full zone", notices = "zone on notices" }
local REALM_TEXT = { full = "full", short = "short", hide = "hidden" }

-- Each entry: label, page (sidebar item name), state function returning
-- on (bool) and an optional detail string shown after it.
local GROUPS = {
    { title = "Chat", rows = {
        { "Timestamps",            "CFGeneral", On("showTimestamps") },
        { "Chat history restore",  "CFGeneral", OnUnlessFalse("enablePerFrameHistory") },
        { "Player name colours",   "CFGeneral", On("usePlayerNameColors") },
        { "Channel abbreviations", "ChannelAbbreviations", function()
            local on = Get("useChannelAbbreviations") and true or false
            return on, on and ZONE_TEXT[Get("channelAbbrevZone")] or nil
        end },
        { "Loot / rep / XP lines", "LootCurrency", function()
            local style = Get("systemMessageStyle")
            if not STYLE_TEXT[style] then style = "chatternatter" end
            return style ~= "blizzard", STYLE_TEXT[style]
        end },
        { "Link tooltips",         "CFGeneral", On("enableChatTooltips") },
        { "Clickable URLs",        "CFGeneral", On("enableURLDetection") },
        { "Sticky channels",       "CFGeneral", On("enableStickyChannels") },
        { "Shorten chat text",     "CFAdvanced", On("shortenChatText") },
        { "Smooth scrolling",      "CFAdvanced", On("enableSmoothScrolling") },
    } },
    { title = "Filters & Tools", rows = {
        { "Spam filter",           "CFSpamFilters", On("enableSpamFilter") },
        { "Repeat throttle",       "CFSpamFilters", On("enableThrottle") },
        { "Hide system spam",      "CFSpamFilters", On("hideSystemSpam") },
        { "Collapse repeats",      "CFSearch", On("collapseRepeats") },
        { "Search button",         "CFSearch", OnUnlessFalse("showSearchButton") },
        { "Trade / LFG tab",       "CFTools", On("tradeTab") },
        { "Hide addon login lines","CFTools", On("hideLoginMessages") },
        { "Longer scrollback",     "CFTools", function()
            local n = tonumber(Get("chatScrollback")) or 0
            return n > 0, n > 0 and (n .. " lines") or nil
        end },
    } },
    { title = "Text Extras", rows = {
        { "Realm names",           "CFTextExtras", function()
            local mode = Get("realmNameMode") or "full"
            return mode ~= "full", REALM_TEXT[mode]
        end },
        { "Link icons",            "CFTextExtras", On("linkIcons") },
        { "Item level on links",   "CFTextExtras", On("linkItemLevel") },
        { "Clickable invites",     "CFTextExtras", On("clickableInvites") },
        { "Achievement grats",     "CFTextExtras", On("achievementGrats") },
        { "Achievement dates",     "CFTextExtras", On("achievementDates") },
        { "Battle.net game icons", "CFTextExtras", On("bnetClientIcons") },
        { "Clickable timestamps",  "CFTextExtras", On("clickableTimestamps") },
        { "Indent wrapped lines",  "CFTextExtras", On("indentWrappedLines") },
        { "Alt names",             "AltNames", On("enableAltNames") },
    } },
    { title = "Look", rows = {
        { "Skin",                  "AppSkin", function()
            local skins = ChatterNatter.Skins
            local def = skins and skins.GetCurrent and skins:GetCurrent()
            return true, def and (def.label or def.key) or nil
        end, info = true },
        { "Fade old messages",     "AppFading", On("enableFadingMessages") },
        { "Fade chat when idle",   "AppFading", On("chatFadeWhenIdle") },
        { "Hide chat in combat",   "AppFading", On("chatHideInCombat") },
        { "Styled input box",      "AppLayout", On("editBoxStyleEnabled") },
        { "ChatterNatter tab style","TabsStyle", OnUnlessFalse("useTabOverlays") },
        { "Hide Blizzard chat buttons","TabsStyle", OnUnlessFalse("hideChatButtons") },
        { "Tabs on mouseover",     "TabsStyle", On("tabsOnMouseover") },
        { "Unread counts on tabs", "TabsStyle", On("tabUnreadCount") },
        { "Tab flashing",          "TabsStyle", On("enableTabFlashing") },
    } },
    { title = "Whispers & Alerts", rows = {
        { "Whisper window",        "WhisperWindow", On("enableWhisperWindow") },
        { "Whisper pop-ups",       "WhisperToasts", On("whisperToasts") },
        { "Mention pop-ups",       "WhisperToasts", On("mentionToasts") },
        { "Sound alerts",          "SoundAlerts", On("enableSoundNotifications") },
        { "Keyword highlighting",  "KWHighlighting", On("enableKeywordHighlighting") },
    } },
    { title = "Windows & Loot", rows = {
        { "Scroll indicators",     "WUIScroll", On("enableScrollIndicators") },
        { "Scroll-to-bottom button","WUIScroll", On("enableScrollToBottom") },
        { "Resizable windows",     "WUIResize", On("enableResizableWindows") },
        { "Lock windows",          "WUIResize", On("lockChatFrames") },
        { "Loot window",           "LootTracker", On("lootTracker") },
    } },
}

local ROW_H     = 18
local HEADER_H  = 22
local GROUP_GAP = 10
local COL_GAP   = 16

local function OpenPage(pageName)
    for _, item in ipairs(UI:GetSidebarItems()) do
        if item.name == pageName then
            if item.type == "sub" then
                UI:ShowSubItem(item.name)
            elseif item.type == "customizer" then
                UI:ShowSubmenuCustomizer(item.name, item.customizer)
                UI:UpdateSidebarSelection(item.name)
            end
            return
        end
    end
end

local function MakeRow(parent, def, width)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, ROW_H)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)

    local dot = btn:CreateTexture(nil, "ARTWORK")
    dot:SetSize(8, 8)
    dot:SetPoint("LEFT", 4, 0)
    btn.dot = dot

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", dot, "RIGHT", 8, 0)
    label:SetJustifyH("LEFT")
    label:SetText(def[1])
    btn.label = label

    local state = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    state:SetPoint("RIGHT", -4, 0)
    state:SetJustifyH("RIGHT")
    btn.state = state

    btn:SetScript("OnClick", function() OpenPage(def[2]) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(def[1], 1, 0.82, 0)
        GameTooltip:AddLine("Click to open its settings.", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    btn.def = def
    return btn
end

local function PaintRow(btn)
    local ok, on, detail = pcall(btn.def[3])
    if not ok then on, detail = false, nil end
    if on then
        btn.dot:SetColorTexture(0.25, 0.85, 0.35, 1)
        btn.label:SetTextColor(0.95, 0.95, 0.95)
        btn.state:SetText(detail and ("|cff66dd77" .. detail .. "|r") or "|cff66dd77On|r")
    else
        btn.dot:SetColorTexture(0.35, 0.35, 0.35, 1)
        btn.label:SetTextColor(0.55, 0.55, 0.55)
        btn.state:SetText(detail and ("|cff777777" .. detail .. "|r") or "|cff666666Off|r")
    end
    return on
end

function UI:CreateOverview(parent)
    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", -24, 0)

    local sc = CreateFrame("Frame", nil, scrollFrame)
    local totalW = (parent:GetWidth() > 0 and parent:GetWidth() or 600) - 34
    sc:SetSize(totalW, 1)
    scrollFrame:SetScrollChild(sc)

    local title = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Overview")

    local summary = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    summary:SetPoint("LEFT", title, "RIGHT", 12, 0)

    local hint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("RIGHT", sc, "RIGHT", -10, 0)
    hint:SetJustifyH("LEFT")
    hint:SetTextColor(0.7, 0.7, 0.7)
    hint:SetText("|cff66dd77Green|r is on, |cff888888grey|r is off. Click any line to go to its settings.")

    -- Two columns; each group goes in whichever column is shorter so far.
    local colW = math.floor((totalW - 20 - COL_GAP) / 2)
    local colY = { -58, -58 }
    local rows = {}

    for _, group in ipairs(GROUPS) do
        local col = (colY[1] >= colY[2]) and 1 or 2
        local x = 10 + (col - 1) * (colW + COL_GAP)
        local y = colY[col]

        local header = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        header:SetPoint("TOPLEFT", x, y)
        header:SetText(group.title)

        local line = sc:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.25)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", x, y - 16)
        line:SetWidth(colW)
        y = y - HEADER_H

        for _, def in ipairs(group.rows) do
            local row = MakeRow(sc, def, colW)
            row:SetPoint("TOPLEFT", x, y)
            rows[#rows + 1] = row
            y = y - ROW_H
        end
        colY[col] = y - GROUP_GAP
    end
    sc:SetHeight(math.abs(math.min(colY[1], colY[2])) + 10)

    local function Refresh()
        local onCount, total = 0, 0
        for _, row in ipairs(rows) do
            local on = PaintRow(row)
            if not row.def.info then
                total = total + 1
                if on then onCount = onCount + 1 end
            end
        end
        summary:SetText(("|cff66dd77%d|r of %d features on"):format(onCount, total))
    end

    parent:HookScript("OnShow", Refresh)
    Refresh()
    self.RefreshOverview = Refresh
end
