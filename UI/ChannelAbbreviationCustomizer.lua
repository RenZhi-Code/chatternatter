local addonName, ChatterNatter = ...

--[[
    Channel Abbreviation Customizer

    Deep customization panel for channel abbreviations
    - Per-channel enable/disable
    - Custom abbreviation text
    - Custom colors
    - Live preview
    - Reset to defaults
]]

local Customizer = {}
ChatterNatter.ChannelAbbreviationCustomizer = Customizer

-- Default abbreviations (fallback)
local DEFAULT_ABBREVIATIONS = {
    ["General"] = {text = "GEN", color = "ffffcc00", enabled = true},
    ["Trade"] = {text = "T", color = "ffff6b26", enabled = true},
    ["LocalDefense"] = {text = "LD", color = "ffff0000", enabled = true},
    ["LookingForGroup"] = {text = "LFG", color = "ffff8800", enabled = true},
    ["Guild"] = {text = "G", color = "ff40ff40", enabled = true},
    ["Officer"] = {text = "O", color = "ff40c040", enabled = true},
    ["Party"] = {text = "P", color = "ffaaaaff", enabled = true},
    ["Raid"] = {text = "R", color = "ffff7f00", enabled = true},
    ["Instance"] = {text = "I", color = "ffff7f00", enabled = true},
    ["Say"] = {text = "S", color = "ffffffff", enabled = true},
    ["Yell"] = {text = "Y", color = "ffff2020", enabled = true},
    ["Whisper"] = {text = "W", color = "ffff80ff", enabled = true},
    ["Emote"] = {text = "E", color = "ffffaa00", enabled = true},
    ["Battleground"] = {text = "BG", color = "ffffaa00", enabled = true},
}

-- Channel display order
local CHANNEL_ORDER = {
    "General", "Trade", "LocalDefense", "LookingForGroup",
    "Guild", "Officer", "Party", "Raid", "Instance",
    "Say", "Yell", "Whisper", "Emote", "Battleground"
}

-- UI state
local customizerFrame = nil
local channelControls = {}
local previewFrame = nil

--- Initialize customizer database
function Customizer:InitializeDatabase()
    if not ChatterNatterDB.channelAbbreviations then
        ChatterNatterDB.channelAbbreviations = {}
    end

    -- Ensure all channels have entries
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

--- Get abbreviation settings for a channel
function Customizer:GetChannelSettings(channelName)
    if not ChatterNatterDB.channelAbbreviations then
        self:InitializeDatabase()
    end
    return ChatterNatterDB.channelAbbreviations[channelName] or DEFAULT_ABBREVIATIONS[channelName]
end

--- Set abbreviation settings for a channel
function Customizer:SetChannelSettings(channelName, settings)
    if not ChatterNatterDB.channelAbbreviations then
        self:InitializeDatabase()
    end
    ChatterNatterDB.channelAbbreviations[channelName] = settings
    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
        ChatterNatter.ChannelAbbreviations:RefreshAll()
    end
end

--- Reset channel to default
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

--- Reset all channels to defaults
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

--- Convert color hex to RGB (0-1)
local function HexToRGB(hex)
    hex = hex:gsub("^ff", "") -- Remove alpha if present
    local r = tonumber(hex:sub(1,2), 16) / 255
    local g = tonumber(hex:sub(3,4), 16) / 255
    local b = tonumber(hex:sub(5,6), 16) / 255
    return r, g, b
end

--- Convert RGB (0-1) to hex
local function RGBToHex(r, g, b)
    return string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
end

--- Create color picker button
local function CreateColorPicker(parent, channelName, settings)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    -- Size will be set by caller

    -- Create backdrop for color display
    button:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })

    -- Set initial color
    local r, g, b = HexToRGB(settings.color)
    button:SetBackdropColor(r, g, b, 1)
    button:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    -- Click to open color picker
    button:SetScript("OnClick", function()
        local r, g, b = HexToRGB(settings.color)

        ColorPickerFrame:SetupColorPickerAndShow({
            r = r,
            g = g,
            b = b,
            hasOpacity = false,
            swatchFunc = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                settings.color = RGBToHex(nr, ng, nb)
                button:SetBackdropColor(nr, ng, nb, 1)
                Customizer:SetChannelSettings(channelName, settings)
                Customizer:UpdatePreview()
            end,
            cancelFunc = function(previousValues)
                settings.color = RGBToHex(previousValues.r, previousValues.g, previousValues.b)
                button:SetBackdropColor(previousValues.r, previousValues.g, previousValues.b, 1)
                Customizer:SetChannelSettings(channelName, settings)
                Customizer:UpdatePreview()
            end,
        })
    end)

    return button
end

--- Create a channel customization row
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
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(resetBtn)
    end
    local resetBtnText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetBtnText:SetPoint("CENTER")
    resetBtnText:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        Customizer:ResetChannel(channelName)
        local newSettings = Customizer:GetChannelSettings(channelName)

        -- Update controls
        checkbox:SetChecked(newSettings.enabled)
        input:SetText(newSettings.text)
        local r, g, b = HexToRGB(newSettings.color)
        colorPicker:SetBackdropColor(r, g, b, 1)
        preview:SetText("|cffffffff[|r|c" .. newSettings.color .. newSettings.text .. "|r|cffffffff]|r")

        Customizer:UpdatePreview()
    end)

    -- Store references
    channelControls[channelName] = {
        checkbox = checkbox,
        input = input,
        colorPicker = colorPicker,
        preview = preview,
        resetBtn = resetBtn
    }

    return row
end

--- Update all controls from database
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

--- Update live preview
function Customizer:UpdatePreview()
    if not previewFrame then return end

    local previewText = ""
    for _, channelName in ipairs(CHANNEL_ORDER) do
        local settings = self:GetChannelSettings(channelName)
        if settings.enabled then
            local abbrev = "|cffffffff[|r|c" .. settings.color .. settings.text .. "|r|cffffffff]|r"
            previewText = previewText .. abbrev .. " " .. channelName .. "   "
        end
    end

    previewFrame.text:SetText(previewText)
end

--- Create the main customizer frame
function Customizer:CreateFrame(parent)
    if customizerFrame then
        return customizerFrame
    end

    -- Initialize database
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

    -- Enable Channel Abbreviations checkbox
    local enableCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -15)
    if enableCheck.Text then
        enableCheck.Text:SetText("Enable Channel Abbreviations")
    end
    enableCheck:SetChecked(ChatterNatter:GetSetting("useChannelAbbreviations"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("useChannelAbbreviations", self:GetChecked())
        if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
            ChatterNatter.ChannelAbbreviations:RefreshAll()
        end
    end)

    -- Scroll frame for channel list
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", enableCheck, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 120)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local scrollWidth = scrollFrame:GetWidth() - 20
    scrollChild:SetSize(scrollWidth, #CHANNEL_ORDER * 35)
    scrollFrame:SetScrollChild(scrollChild)

    -- Create channel rows
    local yOffset = -5
    for _, channelName in ipairs(CHANNEL_ORDER) do
        CreateChannelRow(scrollChild, channelName, yOffset)
        yOffset = yOffset - 35
    end

    -- Preview section
    local previewLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    previewLabel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 65)
    previewLabel:SetText("Live Preview:")

    local previewBg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    previewBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
    previewBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    previewBg:SetHeight(50)
    previewBg:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    previewBg:SetBackdropColor(0, 0, 0, 0.8)
    previewBg:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local previewText = previewBg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    previewText:SetPoint("LEFT", previewBg, "LEFT", 10, 0)
    previewText:SetPoint("RIGHT", previewBg, "RIGHT", -10, 0)
    previewText:SetJustifyH("LEFT")

    previewFrame = {bg = previewBg, text = previewText}

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    resetAllBtn:SetSize(120, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    end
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

--- Show the customizer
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

--- Hide the customizer
function Customizer:Hide()
    if customizerFrame then
        customizerFrame:Hide()
    end
end
