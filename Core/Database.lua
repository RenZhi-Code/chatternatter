local addonName, ChatterNatter = ...

-- Database defaults following Blizzard standards
ChatterNatter.defaults = {
    -- Core features
    useCopyFeature = true,
    showTimestamps = true,
    timestampFormat = "[%H:%M]",
    tagStyle = "Default",

    -- Appearance
    font = "Friz Quadrata",
    fontSize = 14,
    chatTabFontSize = 12,
    fontStyle = "NONE",
    opacity = 30,
    lineSpacing = 0,
    chatFramePadding = 5,
    chatFrameMargin = 0,

    -- Colors and styling
    usePlayerNameColors = true,
    useChannelAbbreviations = true,
    -- Zone channels (General, LocalDefense): add the zone to the short tag.
    -- "off" = [GEN], "short" = [GEN Elwynn], "full" = [GEN Elwynn Forest]
    channelAbbrevZone = "off",
    -- Put the Say/Yell/Whisper/Emote tag in front of those lines ([S] Bob says: hi)
    -- Loot/currency/rep/XP lines: "chatternatter" (own layout),
    -- "prefix" (Blizzard wording + prefix), "blizzard" (untouched) or
    -- "custom" (templates in ChatterNatterDB.systemMessageTemplates)
    systemMessageStyle = "chatternatter",
    enableChatTooltips = true,

    -- Display engine (Retail 12.x / Forever only): ChatterNatter draws its
    -- own copy of chat so text features work without tainting Blizzard's
    -- secure chat handler. Ignored on classic-engine clients.
    useDisplayEngine = true,
    -- Retail/Forever: draw ChatterNatter-styled tabs over Blizzard's (which
    -- are never modified). Off = Blizzard's stock tabs.
    useTabOverlays = true,
    -- With the tab style above: extend the chat background behind the tab
    -- row so tabs and messages form one panel.
    tabsInsidePanel = true,
    -- Tab look (Settings > Tabs > Tab Style). "__chat" = same font as chat.
    chatTabFont = "__chat",
    chatTabFontOutline = "NONE",
    tabTextColor = { r = 1, g = 1, b = 1 },
    tabTextColorActive = { r = 1, g = 1, b = 1 },
    tabTextIdleAlpha = 65,
    tabHeight = 24,
    tabPaddingX = 6,
    tabBgColor = { r = 0.03, g = 0.045, b = 0.05 },
    tabBgAlpha = 44,
    tabBgActiveAlpha = 65,
    tabUnderline = true,
    tabUnderlineUseAccent = true,
    tabUnderlineColor = { r = 1, g = 0.82, b = 0 },
    tabUnreadColor = { r = 1, g = 0.85, b = 0.3 },
    -- Display-engine extras
    showPlayerLevel = false,
    colorNamesInMessages = false,
    shortenChatText = false,
    -- Whole-window visibility (Modules/UI/ChatVisibility.lua)
    chatFadeWhenIdle = false,
    chatIdleSeconds = 30,
    chatFadedOpacity = 0,
    chatHideInCombat = false,

    -- Optional modules
    enableFadingMessages = false,
    messageFadeTime = 120,
    enableResizableWindows = true,
    lockChatFrames = false,
    enableMinimalistMode = true,
    enableMinimalistTabGlow = true,
    hideChatButtons = true,      -- Blizzard's chat side buttons (channels, emote/language menu)
    enableAltNames = false,
    enableScrollIndicators = false,
    enableURLDetection = false,
    enableKeywordHighlighting = false,
    enableStickyChannels = false,
    enableSoundNotifications = false,
    soundOnWhisper = true,
    soundOnMention = true,
    soundOnGuild = false,
    soundOnParty = false,
    soundOnRaid = false,
    soundIgnoreSelf = true,
    enableSmoothScrolling = false,
    enableTabFlashing = false,
    enableTabColorChange = false,
    enableScrollToBottom = false,

    -- Filtering / spam control
    enableSpamFilter = false,
    enableThrottle = false,
    throttleTime = 60,
    hideSystemSpam = false,

    -- Input box
    inputBoxOnTop = false,          -- legacy; editBoxPosition replaces it
    -- editBoxPosition: "BOTTOM" | "TOP" | "CUSTOM" (nil = derive from inputBoxOnTop)
    editBoxGap = 4,                 -- px between chat window and input box
    editBoxOffsetX = 0,
    editBoxWidth = 0,               -- 0 = match the chat window
    editBoxHeight = 0,              -- 0 = Blizzard's height
    -- editBoxCustomX / editBoxCustomY: saved CUSTOM position (UIParent bottom-left)
    editBoxStyleEnabled = false,
    editBoxBgTexture = "Solid",
    editBoxBgColor = { r = 0, g = 0, b = 0 },
    editBoxBgAlpha = 60,
    editBoxBorderTexture = "Solid",
    editBoxBorderColor = { r = 0.3, g = 0.3, b = 0.3 },
    editBoxBorderAlpha = 100,
    editBoxBorderSize = 1,
    editBoxBgInset = 0,
    editBoxPadding = 0,

    -- Small extras
    soundWhisperFirstOnly = false,   -- whisper sound only after 5 min quiet
    tabAlertWhispersOnly = false,    -- tab flash/colour only for whispers
    copyIncludeTimestamps = true,
    chatFontShadow = true,
    tabsOnMouseover = false,         -- fade tabs + chat buttons until hovered

    -- Chat history restored after /reload or login (per chat window)
    enablePerFrameHistory = true,
    perFrameHistoryLimit = 100,      -- lines kept per window (max 200)
    perFrameHistoryDim = true,       -- restored lines slightly dimmed

    -- Whisper window (IM style)
    enableWhisperWindow = false,
    whisperWindowAutoOpen = true,
    whisperWindowOpacity = 85,
    whisperWindowOnly = true,        -- hide whispers from main chat (outside instances)
    whisperWindowBadge = true,
    whisperWindowSaveHistory = true, -- conversations live in ChatterNatterDB.whisperHistory
    whisperWindowFont = "",          -- "" = same as chat
    whisperWindowFontSize = 0,       -- 0 = same as chat
    whisperWindowFontStyle = "",     -- "" = same as chat
    -- whisperWindowLayout: { x, y, w, h } once moved/resized

    -- Skin (Appearance > Skin): default | slate | frostveil | gilded | bare
    chatSkin = "default",

    -- Search (Modules/Chat/ChatSearch.lua)
    showSearchButton = true,

    -- Merge repeated messages (Modules/Chat/RepeatCollapse.lua)
    collapseRepeats = false,
    collapseRepeatsWindow = 120,     -- seconds

    -- Unread counters on tabs (Modules/UI/UnreadBadges.lua)
    tabUnreadCount = false,

    -- Whisper pop-ups (Modules/Chat/WhisperToasts.lua)
    whisperToasts = false,
    whisperToastDuration = 7,
    whisperToastsHideWhenWindowOpen = true,
    -- whisperToastX / whisperToastY: position once moved

    -- Mention pop-ups (Modules/Chat/Mentions.lua)
    mentionToasts = false,
    mentionToastsChannels = false,   -- also Trade / General / LFG

    -- Chat tools (Modules/Chat/ChatTools.lua, TradeTab.lua)
    chatScrollback = 0,              -- lines per tab; 0 = game default
    tradeTab = false,                -- mirrors whether the Trade tab exists
    hideLoginMessages = false,       -- remove addon "loaded" lines etc. after login

    -- Text extras (Modules/Chat/TextExtras.lua)
    realmNameMode = "full",          -- full | short | hide
    bnetClientIcons = false,
    linkIcons = false,
    linkItemLevel = false,
    clickableInvites = false,
    inviteWordsText = "inv, invite",
    achievementGrats = false,
    gratsText = "Congrats %s!",
    achievementDates = false,
    hoverHighlightPlayer = false,
    clickableTimestamps = false,
    indentWrappedLines = false,

    -- Loot window (Modules/Loot/LootTracker.lua)
    lootTracker = false,
    lootTrackerMinQuality = 0,
    lootTrackerShowGroup = false,
    lootTrackerHideInChat = false,

    -- Message storage
    removeOldMessages = true,
    storeMessages = true,

    -- Debug
    debug = false,
}

-- tabColors is a table, not a scalar, so we initialise it separately in InitializeDatabase.

-- Refresh types for settings
ChatterNatter.RefreshReason = {
    Tabs = 1,
    MessageFont = 2,
    MessageWidget = 3,
    MessageModifier = 4,
    MessageColor = 5,
    Settings = 6,
    Locked = 1000,
}

-- Settings that trigger refresh events
ChatterNatter.RefreshType = {
    font = {[ChatterNatter.RefreshReason.MessageFont] = true},
    fontSize = {[ChatterNatter.RefreshReason.MessageFont] = true},
    chatTabFontSize = {[ChatterNatter.RefreshReason.Tabs] = true},
    fontStyle = {[ChatterNatter.RefreshReason.MessageFont] = true},
    opacity = {[ChatterNatter.RefreshReason.MessageWidget] = true},
    lineSpacing = {[ChatterNatter.RefreshReason.MessageWidget] = true},
    enableFadingMessages = {[ChatterNatter.RefreshReason.MessageWidget] = true},
    messageFadeTime = {[ChatterNatter.RefreshReason.MessageWidget] = true},
    usePlayerNameColors = {[ChatterNatter.RefreshReason.MessageModifier] = true},
    useChannelAbbreviations = {[ChatterNatter.RefreshReason.MessageModifier] = true},
    lockChatFrames = {[ChatterNatter.RefreshReason.Locked] = true},
}

-- Get nested setting (supports "key.subkey.subsubkey")
-- Split path of a dotted key ("a.b.c" -> { "a", "b", "c" }), or false for a
-- plain key. Settings are read on every chat line, so each key is split once.
local keyPaths = setmetatable({}, { __index = function(t, key)
    local path = key:find(".", 1, true) and { strsplit(".", key) } or false
    t[key] = path
    return path
end })

local function GetNestedSetting(key)
    local tree = keyPaths[key]
    local root = ChatterNatterDB

    for i = 1, #tree do
        if type(root) ~= "table" then
            return nil
        end
        root = root[tree[i]]
        if root == nil then
            return nil
        end
    end

    return root
end

-- Set nested setting (supports "key.subkey.subsubkey")
local function SetNestedSetting(key, value)
    local tree = keyPaths[key]
    local root = ChatterNatterDB

    for i = 1, #tree - 1 do
        if not root[tree[i]] or type(root[tree[i]]) ~= "table" then
            root[tree[i]] = {}
        end
        root = root[tree[i]]
    end

    local oldValue = root[tree[#tree]]
    root[tree[#tree]] = value

    return oldValue ~= value, oldValue
end

-- Initialize database
function ChatterNatter:InitializeDatabase()
    ChatterNatterDB = ChatterNatterDB or {}
    ChatterNatter_Settings = ChatterNatter_Settings or {}

    -- Migrate old settings format if needed
    if ChatterNatter_Settings and not ChatterNatterDB.migrated then
        for key, value in pairs(ChatterNatter_Settings) do
            if ChatterNatterDB[key] == nil then
                ChatterNatterDB[key] = value
            end
        end
        ChatterNatterDB.migrated = true
    end

    -- Say/Yell/Whisper/Emote tags used to need both their row ticked AND a
    -- separate "Also tag Say, Yell, Whisper and Emote" box. The box is gone:
    -- the rows alone decide, and they now default to off. Anyone who didn't
    -- have the box on gets those rows switched off so nothing changes.
    if not ChatterNatterDB.speechTagRowsMigrated then
        local rows = ChatterNatterDB.channelAbbreviations
        if type(rows) == "table" and ChatterNatterDB.abbrevSpeechTags ~= true then
            for _, key in ipairs({ "Say", "Yell", "Whisper", "Emote" }) do
                if type(rows[key]) == "table" then rows[key].enabled = false end
            end
        end
        ChatterNatterDB.abbrevSpeechTags = nil
        ChatterNatterDB.speechTagRowsMigrated = true
    end

    -- Per-tab colour table (not a scalar default, so handled here)
    if type(ChatterNatterDB.tabColors) ~= "table" then
        ChatterNatterDB.tabColors = {}
    end
    if type(ChatterNatterDB.tabAlertsOff) ~= "table" then
        ChatterNatterDB.tabAlertsOff = {}
    end

    -- Apply defaults for missing settings and validate types
    local fixed = 0
    for key, value in pairs(self.defaults) do
        if ChatterNatterDB[key] == nil then
            ChatterNatterDB[key] = value
        else
            -- Validate that existing values have correct type
            local expectedType = type(value)
            local actualType = type(ChatterNatterDB[key])
            if expectedType ~= actualType then
                ChatterNatterDB[key] = value
                fixed = fixed + 1
            end
        end
    end

    -- Special validation for numeric values
    local numericSettings = {
        "fontSize", "chatTabFontSize", "opacity", "lineSpacing", "messageFadeTime",
        "throttleTime", "chatFramePadding", "chatFrameMargin",
        "editBoxGap", "editBoxOffsetX", "editBoxWidth", "editBoxHeight",
        "editBoxBgAlpha", "editBoxBorderAlpha", "editBoxBorderSize",
        "tabTextIdleAlpha", "tabHeight", "tabPaddingX", "tabBgAlpha", "tabBgActiveAlpha",
        "editBoxBgInset", "editBoxPadding", "whisperWindowOpacity", "whisperWindowFontSize", "perFrameHistoryLimit",
        "collapseRepeatsWindow", "whisperToastDuration", "lootTrackerMinQuality", "chatScrollback",
    }

    for _, key in ipairs(numericSettings) do
        local value = ChatterNatterDB[key]
        if value ~= nil and type(value) ~= "number" then
            ChatterNatterDB[key] = ChatterNatter.defaults[key] or 0
            fixed = fixed + 1
        end
    end

    -- Special validation for boolean values
    local booleanSettings = {
        "useCopyFeature", "showTimestamps", "usePlayerNameColors", "useChannelAbbreviations",
        "enableFadingMessages", "enableResizableWindows", "lockChatFrames",
        "inputBoxOnTop", "enableChatTooltips", "enableMinimalistTabGlow", "hideChatButtons",
        "enableAltNames", "enableScrollIndicators", "enableURLDetection",
        "enableKeywordHighlighting", "enableStickyChannels", "enableSoundNotifications",
        "soundOnWhisper", "soundOnMention", "soundOnGuild", "soundOnParty", "soundOnRaid", "soundIgnoreSelf",
        "enableSmoothScrolling", "enableTabFlashing", "enableTabColorChange", "enableScrollToBottom",
        "enableSpamFilter", "enableThrottle", "hideSystemSpam",
        "useDisplayEngine", "useTabOverlays", "tabsInsidePanel", "tabUnderline", "tabUnderlineUseAccent", "showPlayerLevel", "colorNamesInMessages",
        "shortenChatText", "chatFadeWhenIdle", "chatHideInCombat",
        "editBoxStyleEnabled", "enableWhisperWindow", "whisperWindowAutoOpen",
        "whisperWindowOnly", "whisperWindowBadge", "whisperWindowSaveHistory",
        "soundWhisperFirstOnly", "tabAlertWhispersOnly", "copyIncludeTimestamps", "chatFontShadow", "tabsOnMouseover",
        "enablePerFrameHistory", "perFrameHistoryDim",
        "showSearchButton", "collapseRepeats", "tabUnreadCount", "whisperToasts", "whisperToastsHideWhenWindowOpen",
        "bnetClientIcons", "linkIcons", "linkItemLevel", "clickableInvites", "achievementGrats", "achievementDates",
        "hoverHighlightPlayer", "clickableTimestamps", "indentWrappedLines",
        "lootTracker", "lootTrackerShowGroup", "lootTrackerHideInChat",
        "mentionToasts", "mentionToastsChannels", "tradeTab", "hideLoginMessages",
    }

    for _, key in ipairs(booleanSettings) do
        local value = ChatterNatterDB[key]
        if value ~= nil and type(value) ~= "boolean" then
            ChatterNatterDB[key] = ChatterNatter.defaults[key] or false
            fixed = fixed + 1
        end
    end
end

function ChatterNatter:SetSetting(key, value, scope)
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end

    local isNested = keyPaths[key]
    local oldValue
    local changed = false

    if isNested then
        changed, oldValue = SetNestedSetting(key, value)
    else
        oldValue = ChatterNatterDB[key]
        changed = (oldValue ~= value)
        ChatterNatterDB[key] = value
    end

    -- Use AccountSettings if available (supports account-wide settings)
    if self.AccountSettings and self.AccountSettings.SetSetting then
        self.AccountSettings:SetSetting(key, value, scope)
    end

    -- Trigger callbacks if value changed
    if changed and self.CallbackRegistry then
        self.CallbackRegistry:TriggerEvent("SettingChanged", key)

        -- Trigger refresh events if this setting has refresh types
        if self.RefreshType and self.RefreshType[key] then
            self.CallbackRegistry:TriggerEvent("RefreshStateChange", self.RefreshType[key])
        end

        -- Debounce RefreshAll to prevent cascading refreshes
        -- Multiple setting changes will trigger a single refresh after a short delay
        if self.RefreshAll then
            if self._refreshTimer then self._refreshTimer:Cancel() end
            self._refreshTimer = C_Timer.NewTimer(ChatterNatter.Constants.PERFORMANCE.REFRESH_DEBOUNCE_MS / 1000, function()
                self._refreshTimer = nil
                pcall(self.RefreshAll, self)
            end)
        end
    end
end

function ChatterNatter:GetSetting(key)
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end

    local isNested = keyPaths[key]
    local value

    if isNested then
        value = GetNestedSetting(key)
    else
        value = ChatterNatterDB[key]
    end

    -- Use AccountSettings if available (supports account-wide settings)
    if value == nil and self.AccountSettings and self.AccountSettings.GetSetting then
        value = self.AccountSettings:GetSetting(key)
    end

    -- Fallback to defaults
    if value == nil and self.defaults then
        -- For nested keys, try to get from defaults (would need nested defaults structure)
        if not isNested then
            value = self.defaults[key]
        end
    end

    return value
end
