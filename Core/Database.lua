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
    enableChatTooltips = true,

    -- Optional modules
    enableFadingMessages = false,
    messageFadeTime = 120,
    enableResizableWindows = true,
    lockChatFrames = false,
    enableMinimalistMode = true,
    enableMinimalistTabGlow = true,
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
    inputBoxOnTop = false,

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
local function GetNestedSetting(key)
    local tree = {strsplit(".", key)}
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
    local tree = {strsplit(".", key)}
    local root = ChatterNatterDB
    
    -- Create nested structure if needed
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

--- Initialize database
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

    -- Minimalist mode is always on; override any saved value
    ChatterNatterDB.enableMinimalistMode = true

    -- Per-tab colour table (not a scalar default, so handled here)
    if type(ChatterNatterDB.tabColors) ~= "table" then
        ChatterNatterDB.tabColors = {}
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
        "inputBoxOnTop", "enableChatTooltips", "enableMinimalistTabGlow",
        "enableAltNames", "enableScrollIndicators", "enableURLDetection",
        "enableKeywordHighlighting", "enableStickyChannels", "enableSoundNotifications",
        "soundOnWhisper", "soundOnMention", "soundOnGuild", "soundOnParty", "soundOnRaid", "soundIgnoreSelf",
        "enableSmoothScrolling", "enableTabFlashing", "enableTabColorChange", "enableScrollToBottom",
        "enableSpamFilter", "enableThrottle", "hideSystemSpam",
    }
    
    for _, key in ipairs(booleanSettings) do
        local value = ChatterNatterDB[key]
        if value ~= nil and type(value) ~= "boolean" then
            ChatterNatterDB[key] = ChatterNatter.defaults[key] or false
            fixed = fixed + 1
        end
    end
end

-- Enhanced SetSetting with refresh callbacks
local originalSetSetting = ChatterNatter.SetSetting
function ChatterNatter:SetSetting(key, value, scope)
    -- Ensure database exists
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end

    -- Check if this is a nested setting
    local isNested = key:find("%.")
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
            if not self._refreshTimer then
                self._refreshTimer = C_Timer.NewTimer(ChatterNatter.Constants.PERFORMANCE.REFRESH_DEBOUNCE_MS / 1000, function()
                    pcall(self.RefreshAll, self)
                    self._refreshTimer = nil
                end)
            else
                -- Reset timer if already pending
                self._refreshTimer:Cancel()
                self._refreshTimer = C_Timer.NewTimer(ChatterNatter.Constants.PERFORMANCE.REFRESH_DEBOUNCE_MS / 1000, function()
                    pcall(self.RefreshAll, self)
                    self._refreshTimer = nil
                end)
            end
        end
    end
end

-- Enhanced GetSetting with nested support
local originalGetSetting = ChatterNatter.GetSetting
function ChatterNatter:GetSetting(key)
    -- Ensure database exists
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end

    -- Check if this is a nested setting
    local isNested = key:find("%.")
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
