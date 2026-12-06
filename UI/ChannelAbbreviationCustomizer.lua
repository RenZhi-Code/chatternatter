local addonName, ChatterNatter = ...

-- Channel abbreviations page: per-channel tag text, colour and on/off

local Customizer = {}
ChatterNatter.ChannelAbbreviationCustomizer = Customizer

-- Default abbreviations (fallback)
local DEFAULT_ABBREVIATIONS = {
    ["General"] = {text = "GEN", color = "ffffcc00", enabled = true},
    ["Trade"] = {text = "T", color = "ffff6b26", enabled = true},
    ["LocalDefense"] = {text = "LD", color = "ffff0000", enabled = true},
    ["WorldDefense"] = {text = "WD", color = "ffff4040", enabled = true},
    ["LookingForGroup"] = {text = "LFG", color = "ffff8800", enabled = true},
    ["Guild"] = {text = "G", color = "ff40ff40", enabled = true},
    ["Officer"] = {text = "O", color = "ff40c040", enabled = true},
    ["Party"] = {text = "P", color = "ffaaaaff", enabled = true},
    ["Raid"] = {text = "R", color = "ffff7f00", enabled = true},
    ["Instance"] = {text = "I", color = "ffff7f00", enabled = true},
    -- Speech tags go in front of lines Blizzard shows untagged: off by default.
    ["Say"] = {text = "S", color = "ffffffff", enabled = false},
    ["Yell"] = {text = "Y", color = "ffff2020", enabled = false},
    ["Whisper"] = {text = "W", color = "ffff80ff", enabled = false},
    ["Emote"] = {text = "E", color = "ffffaa00", enabled = false},
    ["Battleground"] = {text = "BG", color = "ffffaa00", enabled = true},
}

-- Channel display order
local CHANNEL_ORDER = {
    "General", "Trade", "LocalDefense", "WorldDefense", "LookingForGroup",
    "Guild", "Officer", "Party", "Raid", "Instance",
    "Say", "Yell", "Whisper", "Emote", "Battleground"
}

-- UI state
local customizerFrame = nil
local channelControls = {}
local previewFrame = nil

-- Initialize customizer database
function Customizer:InitializeDatabase()
    if not ChatterNatterDB.channelAbbreviations then
        ChatterNatterDB.channelAbbreviations = {}
    end

    for _, channelName in ipairs(CHANNEL_ORDER) do
        if not ChatterNatterDB.channelAbbreviations[channelName] then
            ChatterNatterDB.channelAbbreviations[channelName] = {
                text = DEFAULT_ABBREVIATIONS[channelName].text,
                color = DEFAULT_ABBREVIATIONS[channelName].color,
                enabled = DEFAULT_ABBREVIATIONS[channelName].enabled
            }
        end
    end
end

-- Get abbreviation settings for a channel
function Customizer:GetChannelSettings(channelName)
    if not ChatterNatterDB.channelAbbreviations then
        self:InitializeDatabase()
    end
    return ChatterNatterDB.channelAbbreviations[channelName] or DEFAULT_ABBREVIATIONS[channelName]
end

-- Set abbreviation settings for a channel
function Customizer:SetChannelSettings(channelName, settings)
    if not ChatterNatterDB.channelAbbreviations then
        self:InitializeDatabase()
    end
    ChatterNatterDB.channelAbbreviations[channelName] = settings
    ChatterNatter.ChannelAbbreviations:RefreshAll()
end

-- Reset channel to default
function Customizer:ResetChannel(channelName)
    local defaults = DEFAULT_ABBREVIATIONS[channelName]
    if defaults then
        self:SetChannelSettings(channelName, {
            text = defaults.text,
            color = defaults.color,
            enabled = defaults.enabled
        })
    end
end

-- Reset all channels to defaults
function Customizer:ResetAll()
    for _, channelName in ipairs(CHANNEL_ORDER) do
        self:ResetChannel(channelName)
    end

    -- Refresh UI
    if customizerFrame and customizerFrame:IsShown() then
        self:UpdateAllControls()
        self:UpdatePreview()
    end

    print("|cff00ff00ChatterNatter:|r Reset all channel abbreviations to defaults")
end

-- Convert color hex to RGB (0-1)
local HexToRGB = ChatterNatter.UI.HexToRGB

-- Convert RGB (0-1) to hex
local RGBToHex = ChatterNatter.UI.RGBToHex

-- Create color picker button
local function CreateColorPicker(parent, channelName, settings)
    return ChatterNatter.UI.CreateColorSwatch(parent,
        function() return HexToRGB(settings.color) end,
        function(r, g, b)
            settings.color = RGBToHex(r, g, b)
            Customizer:SetChannelSettings(channelName, settings)
            Customizer:UpdatePreview()
        end)
end

-- Create a channel customization row
local function CreateChannelRow(parent, channelName, yOffset)
    local settings = Customizer:GetChannelSettings(channelName)

    -- Row layout
    local CHECKBOX_X = 0
    local LABEL_X_OFFSET = 5
    local LABEL_WIDTH = 180
    local INPUT_X_OFFSET = 10
    local INPUT_WIDTH = 120
    local INPUT_HEIGHT = 20
    local COLOR_PICKER_X_OFFSET = 10
    local COLOR_PICKER_SIZE = 20
    local PREVIEW_X_OFFSET = 10
    local RESET_BUTTON_WIDTH = 60
    local RESET_BUTTON_HEIGHT = 22
    local RESET_BUTTON_RIGHT_OFFSET = 10

    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)
    row:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    row:SetHeight(30)

    -- Enable checkbox
    local checkbox = CreateFrame("CheckButton", nil, row, "ChatConfigCheckButtonTemplate")
    checkbox:SetPoint("LEFT", row, "LEFT", CHECKBOX_X, 0)
    checkbox:SetChecked(settings.enabled)
    checkbox:SetScript("OnClick", function(self)
        settings.enabled = self:GetChecked()
        Customizer:SetChannelSettings(channelName, settings)
        Customizer:UpdatePreview()
    end)

    -- Channel name label
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", checkbox, "RIGHT", LABEL_X_OFFSET, 0)
    label:SetWidth(LABEL_WIDTH)
    label:SetJustifyH("LEFT")
    label:SetText(channelName)

    -- Abbreviation input
    local input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    input:SetSize(INPUT_WIDTH, INPUT_HEIGHT)
    input:SetPoint("LEFT", label, "RIGHT", INPUT_X_OFFSET, 0)
    input:SetMaxLetters(12)
    input:SetText(settings.text)
    input:SetAutoFocus(false)
    input:SetScript("OnEnterPressed", function(self)
        settings.text = self:GetText()
        Customizer:SetChannelSettings(channelName, settings)
        Customizer:UpdatePreview()
        self:ClearFocus()
    end)
    input:SetScript("OnEscapePressed", function(self)
        self:SetText(settings.text)
        self:ClearFocus()
    end)

    -- Color picker
    local colorPicker = CreateColorPicker(row, channelName, settings)
    colorPicker:SetSize(COLOR_PICKER_SIZE, COLOR_PICKER_SIZE)
    colorPicker:SetPoint("LEFT", input, "RIGHT", COLOR_PICKER_X_OFFSET, 0)

    -- Preview - use dynamic width anchored to right edge
    local preview = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    preview:SetPoint("LEFT", colorPicker, "RIGHT", PREVIEW_X_OFFSET, 0)
    preview:SetPoint("RIGHT", row, "RIGHT", -(RESET_BUTTON_WIDTH + RESET_BUTTON_RIGHT_OFFSET + 5), 0)
    preview:SetJustifyH("LEFT")
    preview:SetText("|cffffffff[|r|c" .. settings.color .. settings.text .. "|r|cffffffff]|r")

    -- Reset button - anchor to right edge
    local resetBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    resetBtn:SetSize(RESET_BUTTON_WIDTH, RESET_BUTTON_HEIGHT)
    resetBtn:SetPoint("RIGHT", row, "RIGHT", -RESET_BUTTON_RIGHT_OFFSET, 0)
    ChatterNatter.UI:StyleSidebarButton(resetBtn)
    local resetBtnText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetBtnText:SetPoint("CENTER")
    resetBtnText:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        Customizer:ResetChannel(channelName)
        local newSettings = Customizer:GetChannelSettings(channelName)

        checkbox:SetChecked(newSettings.enabled)
        input:SetText(newSettings.text)
        local r, g, b = HexToRGB(newSettings.color)
        colorPicker:SetBackdropColor(r, g, b, 1)
        preview:SetText("|cffffffff[|r|c" .. newSettings.color .. newSettings.text .. "|r|cffffffff]|r")

        Customizer:UpdatePreview()
    end)

    channelControls[channelName] = {
        checkbox = checkbox,
        input = input,
        colorPicker = colorPicker,
        preview = preview,
        resetBtn = resetBtn
    }

    return row
end

-- Update all controls from database
function Customizer:UpdateAllControls()
    for channelName, controls in pairs(channelControls) do
        local settings = self:GetChannelSettings(channelName)
        controls.checkbox:SetChecked(settings.enabled)
        controls.input:SetText(settings.text)
        local r, g, b = HexToRGB(settings.color)
        controls.colorPicker:SetBackdropColor(r, g, b, 1)
        controls.preview:SetText("|cffffffff[|r|c" .. settings.color .. settings.text .. "|r|cffffffff]|r")
    end
end

-- Example chat lines for the live preview, as the game would show them
-- without ChatterNatter. They go through the real abbreviation code, so the
-- preview follows the on/off switch, each channel's tick box, text, colour
-- and the zone option exactly as chat will.
local PREVIEW_COLUMNS = {
    {
        "|Hchannel:channel:91|h[1. General - Elwynn Forest]|h |cffffc0c0Bob: hi all|r",
        "|Hchannel:channel:92|h[2. Trade - City]|h |cffffc0c0Alice: WTS [Linen Cloth]|r",
        "|Hchannel:channel:93|h[3. LocalDefense - Elwynn Forest]|h |cffffc0c0Tom: Hogger up|r",
        "|Hchannel:channel:94|h[4. WorldDefense]|h |cffffc0c0Goldshire is under attack!|r",
        "|Hchannel:channel:95|h[5. LookingForGroup]|h |cffffc0c0Max: LF tank|r",
        "Changed Channel: |Hchannel:CHANNEL:91|h[1. General - Hellfire Peninsula]|h",
        { "Ivy says: hello", speech = "Say" },
        { "|cffff4040Jon yells: run!|r", speech = "Yell" },
    },
    {
        "[Guild] |cff40ff40Carl: grats on the mount!|r",
        "[Officer] |cff40c040Eve: raid at 8|r",
        "[Party] |cffaaaaffDana: ready?|r",
        "[Raid] |cffff7f00Finn: pull in 5|r",
        "[Instance] |cffff7f00Gus: need heals|r",
        "[Battleground] |cffff7f00Hal: inc farm|r",
        { "|cffff80ffKim whispers: hey|r", speech = "Whisper" },
        { "|cffff8040Lee waves.|r", speech = "Emote" },
    },
}

-- Update live preview
function Customizer:UpdatePreview()
    if not previewFrame then return end

    local on = ChatterNatter:GetSetting("useChannelAbbreviations") and true or false
    local module = ChatterNatter.ChannelAbbreviations

    for c, lines in ipairs(PREVIEW_COLUMNS) do
        for i, entry in ipairs(lines) do
            local line = type(entry) == "table" and entry[1] or entry
            local shown = line
            if type(entry) == "table" and entry.speech then
                -- Say/Yell/Whisper/Emote: tag in front when that option is on
                local tag = on and module and module.SpeechTagFor and module:SpeechTagFor(entry.speech)
                if tag then shown = tag .. " " .. line end
            elseif on and module and module.ProcessChannelAbbreviations then
                local ok, result = pcall(module.ProcessChannelAbbreviations, module, line)
                if ok and type(result) == "string" and result ~= "" then shown = result end
            end
            local fs = previewFrame.columns[c] and previewFrame.columns[c][i]
            if fs then fs:SetText(shown) end
        end
    end
    previewFrame.note:SetText(on and "" or "(off: names shown in full)")

    -- Row tags: greyed out while abbreviations are off or that channel is off
    for channelName, controls in pairs(channelControls) do
        local settings = self:GetChannelSettings(channelName)
        if on and settings.enabled then
            controls.preview:SetText("|cffffffff[|r|c" .. settings.color .. settings.text .. "|r|cffffffff]|r")
        else
            controls.preview:SetText("|cff666666[" .. (settings.text or "") .. "]|r")
        end
    end
end

-- Create the main customizer frame
function Customizer:CreateFrame(parent)
    if customizerFrame then
        return customizerFrame
    end

    self:InitializeDatabase()

    -- Main frame
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    customizerFrame = frame

    -- Title
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Channel Abbreviation Customization")

    -- Description
    local desc = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    desc:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    desc:SetJustifyH("LEFT")
    desc:SetTextColor(0.7, 0.7, 0.7)
    desc:SetText("Customize how channel names appear in chat. Enable/disable per channel, change abbreviation text and colors.")
    -- Shown every time the page opens (the frame is built once and reused)
    frame:HookScript("OnShow", function()
        local warning = ChatterNatter.UI and ChatterNatter.UI.ChatRestyleWarning and ChatterNatter.UI:ChatRestyleWarning()
        desc:SetText(warning or "Customize how channel names appear in chat. Enable/disable per channel, change abbreviation text and colors.")
    end)

    -- Enable Channel Abbreviations checkbox
    local enableCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -15)
    if enableCheck.Text then
        enableCheck.Text:SetText("Enable Channel Abbreviations")
    end
    enableCheck:SetChecked(ChatterNatter:GetSetting("useChannelAbbreviations"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("useChannelAbbreviations", self:GetChecked())
        ChatterNatter.ChannelAbbreviations:RefreshAll()
        Customizer:UpdatePreview()
    end)

    -- Say / Yell / Whisper / Emote: each row's own checkbox turns its tag
    -- on (off by default), e.g. [S] Bob says: hi.

    -- Zone in the tag for General / LocalDefense
    local zoneLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zoneLabel:SetPoint("TOPLEFT", enableCheck, "BOTTOMLEFT", 4, -12)
    zoneLabel:SetText("Zone in General / LocalDefense tags:")

    if ChatterNatter.Dropdown then
        local zoneDropdown = ChatterNatter.Dropdown:Create(frame, nil, 230, {
            onChange = function(value)
                ChatterNatter:SetSetting("channelAbbrevZone", value)
                Customizer:UpdatePreview()
            end
        })
        zoneDropdown:SetPoint("LEFT", zoneLabel, "RIGHT", 10, 0)
        ChatterNatter.Dropdown:SetItems(zoneDropdown, {
            { value = "off",   text = "Off  [GEN]" },
            { value = "notices", text = "Notices only (Changed Channel)" },
            { value = "short", text = "Short  [GEN Elwynn]" },
            { value = "full",  text = "Full  [GEN Elwynn Forest]" },
        })
        ChatterNatter.Dropdown:SetValue(zoneDropdown, ChatterNatter:GetSetting("channelAbbrevZone") or "off")
    end

    local zoneNote = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    zoneNote:SetPoint("TOPLEFT", zoneLabel, "BOTTOMLEFT", 0, -14)
    zoneNote:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    zoneNote:SetJustifyH("LEFT")
    zoneNote:SetTextColor(0.7, 0.7, 0.7)
    zoneNote:SetText("Shows which zone a General or LocalDefense line came from. Short and Full add it to every tag, \"Changed Channel\" messages included; Notices only keeps [GEN] on chat lines and shows the full zone just on Changed/Joined/Left Channel messages. Trade stays [T]: its name never says which city you're in.")

    -- Scroll frame for channel list
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", zoneNote, "BOTTOMLEFT", -4, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 190)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local scrollWidth = scrollFrame:GetWidth() - 20
    scrollChild:SetSize(scrollWidth, #CHANNEL_ORDER * 35)
    scrollFrame:SetScrollChild(scrollChild)

    local yOffset = -5
    for _, channelName in ipairs(CHANNEL_ORDER) do
        CreateChannelRow(scrollChild, channelName, yOffset)
        yOffset = yOffset - 35
    end

    -- Preview section
    local previewLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    previewLabel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 154)
    previewLabel:SetText("Live Preview:")

    local previewBg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    previewBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
    previewBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    previewBg:SetHeight(138)
    previewBg:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    previewBg:SetBackdropColor(0, 0, 0, 0.8)
    previewBg:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    -- One font string per line: a non-wrapping font string only draws its
    -- first line, and separate lines let a long one be cut short alone.
    local LINE_H = 15
    local columns = {}
    for c = 1, #PREVIEW_COLUMNS do
        columns[c] = {}
        for i = 1, #PREVIEW_COLUMNS[c] do
            local line = previewBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            line:SetJustifyH("LEFT")
            line:SetWordWrap(false)
            local y = -8 - (i - 1) * LINE_H
            if c == 1 then
                line:SetPoint("TOPLEFT", previewBg, "TOPLEFT", 10, y)
                line:SetPoint("RIGHT", previewBg, "CENTER", -6, 0)
            else
                line:SetPoint("TOPLEFT", previewBg, "TOP", 6, y)
                line:SetPoint("RIGHT", previewBg, "RIGHT", -10, 0)
            end
            line:SetHeight(LINE_H)
            columns[c][i] = line
        end
    end

    local note = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    note:SetPoint("LEFT", previewLabel, "RIGHT", 10, 0)
    note:SetTextColor(0.6, 0.6, 0.6)

    previewFrame = {bg = previewBg, columns = columns, note = note}

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 152)
    resetAllBtn:SetSize(120, 25)
    ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    local resetAllBtnText = resetAllBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetAllBtnText:SetPoint("CENTER")
    resetAllBtnText:SetText("Reset All")
    resetAllBtn:SetScript("OnClick", function()
        self:ResetAll()
    end)

    -- Initial preview update
    self:UpdatePreview()

    return frame
end

-- Show the customizer
function Customizer:Show(parent)
    -- Clear all existing children from parent to prevent overlapping
    local children = {parent:GetChildren()}
    for _, child in ipairs(children) do
        if child ~= customizerFrame then
            child:Hide()
            child:SetParent(nil)
        end
    end
    local regions = {parent:GetRegions()}
    for _, region in ipairs(regions) do
        if region:IsObjectType("FontString") or region:IsObjectType("Texture") then
            region:Hide()
            region:SetParent(nil)
        end
    end

    if not customizerFrame then
        self:CreateFrame(parent)
    else
        -- Reparent if parent changed
        if customizerFrame:GetParent() ~= parent then
            customizerFrame:SetParent(parent)
            customizerFrame:SetAllPoints()
        end
    end
    customizerFrame:Show()
    self:UpdateAllControls()
    self:UpdatePreview()
end

-- Hide the customizer
function Customizer:Hide()
    if customizerFrame then
        customizerFrame:Hide()
    end
end
