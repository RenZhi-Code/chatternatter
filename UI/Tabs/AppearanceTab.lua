local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

-- Shared layout constants
local LABEL_X          = 10
local DROPDOWN_X       = 10   -- dropdowns always start at same X as labels
local DROPDOWN_WIDTH   = 250
local SLIDER_X         = 10
local SLIDER_WIDTH     = 200
local SLIDER_LABEL_GAP = 15
local ROW_HEIGHT       = 25
local SECTION_GAP      = 20
local SLIDER_GAP       = 45
local DROPDOWN_ROW     = 48   -- label (18) + dropdown (24) + gap (6)

local function MakeScrollSection(parent)
    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", -20, 0)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(scrollFrame:GetWidth() - 20, 1)
    scrollFrame:SetScrollChild(scrollChild)
    return scrollFrame, scrollChild
end

local function SectionTitle(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", LABEL_X, yOff)
    fs:SetText(text)
    return fs
end

local function CreateSlider(scrollChild, yOffsetRef, name, labelText, minVal, maxVal, step, currentVal, onChange, lowText, highText, valueFormatter)
    local yOffset = yOffsetRef[1]

    local label = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", LABEL_X, yOffset)
    label:SetText(labelText)
    yOffset = yOffset - SLIDER_LABEL_GAP

    local slider = CreateFrame("Slider", name, scrollChild, "OptionsSliderTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetWidth(SLIDER_WIDTH)
    slider:SetPoint("TOPLEFT", SLIDER_X, yOffset)
    slider:SetObeyStepOnDrag(true)

    if not slider.Text then
        slider.Text = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slider.Text:SetPoint("TOP", slider, "BOTTOM", 0, 0)
    end

    slider:SetScript("OnValueChanged", function(self, value)
        if type(value) == "number" then
            local roundedValue = math.floor(value + 0.5)
            if onChange then onChange(roundedValue) end
            if self.Text then
                if valueFormatter then
                    self.Text:SetText(valueFormatter(roundedValue))
                else
                    self.Text:SetText(tostring(roundedValue))
                end
            end
        end
    end)

    slider:SetValue(currentVal)
    if slider.Text then
        if valueFormatter then
            slider.Text:SetText(valueFormatter(currentVal))
        else
            slider.Text:SetText(tostring(currentVal))
        end
    end
    if slider.Low  then slider.Low:SetText(lowText  or tostring(minVal)) end
    if slider.High then slider.High:SetText(highText or tostring(maxVal)) end

    yOffset = yOffset - SLIDER_GAP
    yOffsetRef[1] = yOffset
    return slider, label
end

--- App: Font, Size & Opacity
function UI:CreateApp_Font(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "Font Settings", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    -- Font dropdown
    local fontDropdownLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontDropdownLabel:SetPoint("TOPLEFT", LABEL_X, yOffset)
    fontDropdownLabel:SetText("Chat Font:")
    yOffset = yOffset - 20

    local fonts = {}
    if ChatterNatter.MediaManager then
        fonts = ChatterNatter.MediaManager:GetFontList()
    end

    local fontDropdown = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = ChatterNatter:GetSetting("font") or "Friz Quadrata",
        onChange = function(value)
            ChatterNatter:SetSetting("font", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end
    })
    fontDropdown:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yOffset)

    local fontItems = {}
    for _, fontName in ipairs(fonts) do
        table.insert(fontItems, {text = fontName, value = fontName})
    end
    ChatterNatter.Dropdown:SetItems(fontDropdown, fontItems)
    ChatterNatter.Dropdown:SetValue(fontDropdown, ChatterNatter:GetSetting("font") or "Friz Quadrata")
    yOffset = yOffset - DROPDOWN_ROW

    -- Font Style dropdown
    local fontStyleLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontStyleLabel:SetPoint("TOPLEFT", LABEL_X, yOffset)
    fontStyleLabel:SetText("Font Style:")
    yOffset = yOffset - 20

    local fontStyles = {"NONE", "OUTLINE", "THICKOUTLINE", "MONOCHROME", "MONOCHROMEOUTLINE", "THICKOUTLINEMONOCHROME"}
    local fontStyleDropdown = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = ChatterNatter:GetSetting("fontStyle") or "NONE",
        onChange = function(value)
            ChatterNatter:SetSetting("fontStyle", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end
    })
    fontStyleDropdown:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yOffset)

    local fontStyleItems = {}
    for _, fontStyle in ipairs(fontStyles) do
        table.insert(fontStyleItems, {text = fontStyle, value = fontStyle})
    end
    ChatterNatter.Dropdown:SetItems(fontStyleDropdown, fontStyleItems)
    ChatterNatter.Dropdown:SetValue(fontStyleDropdown, ChatterNatter:GetSetting("fontStyle") or "NONE")
    yOffset = yOffset - DROPDOWN_ROW

    -- Font Size slider
    local yRef = {yOffset}
    local fontSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterFontSlider",
        "Font Size:",
        8, 30, 1,
        ChatterNatter:GetSetting("fontSize") or 14,
        function(value)
            ChatterNatter:SetSetting("fontSize", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
            if C_Timer and ChatterNatter.EnableTabStyle then
                C_Timer.After(0.05, function()
                    if ChatterNatter.EnableTabStyle then
                        ChatterNatter:EnableTabStyle()
                    end
                end)
            end
        end,
        "8", "30"
    )
    yOffset = yRef[1]

    local tabFontSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterTabFontSlider",
        "Chat Tab Font Size:",
        8, 24, 1,
        ChatterNatter:GetSetting("chatTabFontSize") or 12,
        function(value)
            ChatterNatter:SetSetting("chatTabFontSize", value)
            if ChatterNatter.EnableTabStyle then
                ChatterNatter:EnableTabStyle()
            end
            if ChatterNatter.MinimalistMode and ChatterNatter.MinimalistMode.UpdateCustomTabBar then
                ChatterNatter.MinimalistMode:UpdateCustomTabBar()
            end
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
            if C_Timer and ChatterNatter.EnableTabStyle then
                C_Timer.After(0.05, function()
                    if ChatterNatter.EnableTabStyle then
                        ChatterNatter:EnableTabStyle()
                    end
                end)
            end
        end,
        "8", "24"
    )
    yOffset = yRef[1]

    -- Background Opacity slider
    local opacitySlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterOpacitySlider",
        "Background Opacity:",
        0, 100, 1,
        ChatterNatter:GetSetting("opacity") or 30,
        function(value)
            ChatterNatter:SetSetting("opacity", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end,
        "0%", "100%",
        function(val) return val .. "%" end
    )
    yOffset = yRef[1]

    -- Line Spacing slider
    local lineSpacingSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterLineSpacingSlider",
        "Line Spacing:",
        0, 10, 1,
        ChatterNatter:GetSetting("lineSpacing") or 0,
        function(value)
            ChatterNatter:SetSetting("lineSpacing", value)
            if ChatterNatter.LineSpacing and ChatterNatter.LineSpacing.RefreshAll then
                ChatterNatter.LineSpacing:RefreshAll()
            end
        end,
        "0", "10"
    )
    yOffset = yRef[1]

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.fontDropdown      = fontDropdown
    self.settingsControls.fontStyleDropdown = fontStyleDropdown
    self.settingsControls.fontSlider        = fontSlider
    self.settingsControls.tabFontSlider     = tabFontSlider
    self.settingsControls.opacitySlider     = opacitySlider
    self.settingsControls.lineSpacingSlider = lineSpacingSlider
end

--- App: Fading & Tag Style
function UI:CreateApp_Fading(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yRef = {-10}

    SectionTitle(scrollChild, "Fading Messages", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    -- Enable Fading checkbox
    local fadingCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    fadingCheck:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    fadingCheck.Text:SetText("Enable Fading Messages")
    fadingCheck:SetChecked(ChatterNatter:GetSetting("enableFadingMessages"))
    fadingCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableFadingMessages", self:GetChecked())
        if ChatterNatter.FadingMessages and ChatterNatter.FadingMessages.RefreshAll then
            ChatterNatter.FadingMessages:RefreshAll()
        end
    end)
    yRef[1] = yRef[1] - ROW_HEIGHT

    -- Fade Time slider
    local fadeTimeSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterFadeTimeSlider",
        "Fade Time (seconds):",
        30, 300, 10,
        ChatterNatter:GetSetting("messageFadeTime") or 120,
        function(value)
            ChatterNatter:SetSetting("messageFadeTime", value)
            if ChatterNatter.FadingMessages and ChatterNatter.FadingMessages.RefreshAll then
                ChatterNatter.FadingMessages:RefreshAll()
            end
        end,
        "30", "300"
    )

    -- Tag Style
    yRef[1] = yRef[1] - SECTION_GAP
    SectionTitle(scrollChild, "Chat Tag Style", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local tagStyleDropdownLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tagStyleDropdownLabel:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    tagStyleDropdownLabel:SetText("Channel Tags:")
    yRef[1] = yRef[1] - 20

    local tagStyleDropdown = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = ChatterNatter:GetSetting("tagStyle") or "Default",
        onChange = function(value)
            ChatterNatter:SetSetting("tagStyle", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end
    })
    tagStyleDropdown:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yRef[1])
    ChatterNatter.Dropdown:SetItems(tagStyleDropdown, {
        {text = "Default (Blizzard)",       value = "Default"},
        {text = "Short ([G], [P], [W]...)", value = "Short"},
        {text = "Normal (Full, Recolored)", value = "Normal"},
    })
    ChatterNatter.Dropdown:SetValue(tagStyleDropdown, ChatterNatter:GetSetting("tagStyle") or "Default")
    yRef[1] = yRef[1] - DROPDOWN_ROW

    -- Timestamp Format
    SectionTitle(scrollChild, "Timestamp Format", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local tsFormatDropdownLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tsFormatDropdownLabel:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    tsFormatDropdownLabel:SetText("Format:")
    yRef[1] = yRef[1] - 20

    local tsFormatDropdown = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]",
        onChange = function(value)
            ChatterNatter:SetSetting("timestampFormat", value)
            if ChatterNatter.Timestamps and ChatterNatter.Timestamps.RefreshAll then
                ChatterNatter.Timestamps:RefreshAll()
            end
        end
    })
    tsFormatDropdown:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yRef[1])
    ChatterNatter.Dropdown:SetItems(tsFormatDropdown, {
        {text = "24-hour [HH:MM]",          value = "[%H:%M]"},
        {text = "24-hour [HH:MM:SS]",       value = "[%H:%M:%S]"},
        {text = "12-hour [hh:mm AM/PM]",    value = "[%I:%M %p]"},
        {text = "12-hour [hh:mm:ss AM/PM]", value = "[%I:%M:%S %p]"},
    })
    ChatterNatter.Dropdown:SetValue(tsFormatDropdown, ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]")
    yRef[1] = yRef[1] - DROPDOWN_ROW

    scrollChild:SetHeight(math.abs(yRef[1]) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.fadingCheck       = fadingCheck
    self.settingsControls.fadeTimeSlider    = fadeTimeSlider
    self.settingsControls.tagStyleDropdown  = tagStyleDropdown
    self.settingsControls.tsFormatDropdown  = tsFormatDropdown
end

--- App: Input Box & Padding
function UI:CreateApp_Layout(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yRef = {-10}

    SectionTitle(scrollChild, "Chat Input Box", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local inputBoxCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    inputBoxCheck:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    inputBoxCheck.Text:SetText("Move Input Box to Top of Chat Frame")
    inputBoxCheck:SetChecked(ChatterNatter:GetSetting("inputBoxOnTop"))
    inputBoxCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("inputBoxOnTop", self:GetChecked())
        if ChatterNatter and ChatterNatter.RefreshChatFrames then
            ChatterNatter:RefreshChatFrames()
        end
    end)
    yRef[1] = yRef[1] - ROW_HEIGHT - SECTION_GAP

    SectionTitle(scrollChild, "Layout Settings", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    -- Chat Frame Padding
    local paddingSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterPaddingSlider",
        "Chat Frame Padding:",
        0, 20, 1,
        ChatterNatter:GetSetting("chatFramePadding") or 5,
        function(value)
            ChatterNatter:SetSetting("chatFramePadding", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end,
        "0", "20",
        function(val) return val .. "px" end
    )

    -- Chat Frame Margin
    local marginSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterMarginSlider",
        "Chat Frame Margin:",
        0, 20, 1,
        ChatterNatter:GetSetting("chatFrameMargin") or 0,
        function(value)
            ChatterNatter:SetSetting("chatFrameMargin", value)
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end,
        "0", "20",
        function(val) return val .. "px" end
    )

    scrollChild:SetHeight(math.abs(yRef[1]) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.inputBoxCheck  = inputBoxCheck
    self.settingsControls.paddingSlider  = paddingSlider
    self.settingsControls.marginSlider   = marginSlider
end
