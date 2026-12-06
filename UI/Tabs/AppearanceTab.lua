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

local MakeScrollSection = UI.MakeScrollSection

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
    end
    -- The template puts the value above the slider's centre, where it runs
    -- into the label. Show it to the right of the slider instead.
    slider.Text:ClearAllPoints()
    slider.Text:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider.Text:SetJustifyH("LEFT")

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

-- App: Font, Size & Opacity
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

    local shadowCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    shadowCheck:SetPoint("TOPLEFT", LABEL_X, yOffset)
    shadowCheck.Text:SetText("Text shadow")
    shadowCheck:SetChecked(ChatterNatter:GetSetting("chatFontShadow") ~= false)
    shadowCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("chatFontShadow", self:GetChecked() and true or false)
        if ChatterNatter.RefreshChatFrames then ChatterNatter:RefreshChatFrames() end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.fontDropdown      = fontDropdown
    self.settingsControls.fontStyleDropdown = fontStyleDropdown
    self.settingsControls.fontSlider        = fontSlider
    self.settingsControls.opacitySlider     = opacitySlider
    self.settingsControls.lineSpacingSlider = lineSpacingSlider
end

-- App: Fading & Tag Style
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

    -- Whole chat window visibility
    yRef[1] = yRef[1] - SECTION_GAP
    SectionTitle(scrollChild, "Chat Window Visibility", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local function RefreshVisibility()
        if ChatterNatter.ChatVisibility and ChatterNatter.ChatVisibility.RefreshAll then
            ChatterNatter.ChatVisibility:RefreshAll()
        end
    end

    local idleCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    idleCheck:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    idleCheck.Text:SetText("Fade chat window when idle (hover or type to show)")
    idleCheck:SetChecked(ChatterNatter:GetSetting("chatFadeWhenIdle"))
    idleCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("chatFadeWhenIdle", self:GetChecked() and true or false)
        RefreshVisibility()
    end)
    yRef[1] = yRef[1] - ROW_HEIGHT

    local combatCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    combatCheck:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    combatCheck.Text:SetText("Hide chat window in combat (open the input box to show)")
    combatCheck:SetChecked(ChatterNatter:GetSetting("chatHideInCombat"))
    combatCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("chatHideInCombat", self:GetChecked() and true or false)
        RefreshVisibility()
    end)
    yRef[1] = yRef[1] - ROW_HEIGHT

    local idleSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterIdleSecondsSlider",
        "Fade after (seconds idle):",
        5, 120, 5,
        ChatterNatter:GetSetting("chatIdleSeconds") or 30,
        function(value) ChatterNatter:SetSetting("chatIdleSeconds", value) end,
        "5", "120"
    )

    local fadedSlider = CreateSlider(scrollChild, yRef,
        "ChatterNatterFadedOpacitySlider",
        "Faded opacity:",
        0, 80, 5,
        ChatterNatter:GetSetting("chatFadedOpacity") or 0,
        function(value) ChatterNatter:SetSetting("chatFadedOpacity", value) end,
        "0%", "80%",
        function(val) return val .. "%" end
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
    self.settingsControls.chatIdleCheck     = idleCheck
    self.settingsControls.chatCombatCheck   = combatCheck
    self.settingsControls.chatIdleSlider    = idleSlider
    self.settingsControls.chatFadedSlider   = fadedSlider
    self.settingsControls.tagStyleDropdown  = tagStyleDropdown
    self.settingsControls.tsFormatDropdown  = tsFormatDropdown
end

-- App: Input Box & Padding
local function ApplyEditBox()
    local ebs = ChatterNatter.EditBoxStyle
    if ebs and ebs.Apply then ebs:Apply() end
end

local function SmallButton(parent, text, width)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 140, 22)
    ChatterNatter.UI:StyleSidebarButton(btn)
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    btn.label = fs
    return btn
end

-- Colour swatch bound to a {r,g,b} setting; re-applies the input box live.
local function ColorSwatch(parent, settingKey, fr, fg, fb)
    local swatch = CreateFrame("Button", nil, parent, "BackdropTemplate")
    swatch:SetSize(22, 22)
    swatch:SetBackdrop({
        bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    swatch:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)

    local function Current()
        local c = ChatterNatter:GetSetting(settingKey)
        if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
        return fr, fg, fb
    end
    local function Show(r, g, b) swatch:SetBackdropColor(r, g, b, 1) end
    Show(Current())

    swatch:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.82, 0, 1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Click to change colour", 1, 1, 1)
        GameTooltip:Show()
    end)
    swatch:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        GameTooltip:Hide()
    end)
    swatch:SetScript("OnClick", function()
        local open = UI.OpenColorPicker
        if not open then return end
        local or_, og, ob = Current()
        local function Set(r, g, b)
            ChatterNatter:SetSetting(settingKey, { r = r, g = g, b = b })
            Show(r, g, b)
            ApplyEditBox()
        end
        open(or_, og, ob, Set, Set, function() Set(or_, og, ob) end)
    end)
    return swatch
end

local function MediaDropdown(scrollChild, yRef, labelText, kind, settingKey)
    local label = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    label:SetText(labelText)
    yRef[1] = yRef[1] - 20

    local dd = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = ChatterNatter:GetSetting(settingKey) or "None",
        onChange = function(value)
            ChatterNatter:SetSetting(settingKey, value)
            ApplyEditBox()
        end,
    })
    dd:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yRef[1])

    local items = {}
    local names = ChatterNatter.MediaManager and ChatterNatter.MediaManager:GetMediaList(kind) or { "None" }
    for _, name in ipairs(names) do
        items[#items + 1] = { text = name, value = name }
    end
    ChatterNatter.Dropdown:SetItems(dd, items)
    ChatterNatter.Dropdown:SetValue(dd, ChatterNatter:GetSetting(settingKey) or "None")
    return dd
end

local function SettingSlider(scrollChild, yRef, name, labelText, minVal, maxVal, step, key, fallback, fmt)
    local current = ChatterNatter:GetSetting(key)
    if type(current) ~= "number" then current = fallback end
    return CreateSlider(scrollChild, yRef, name, labelText, minVal, maxVal, step, current,
        function(value)
            ChatterNatter:SetSetting(key, value)
            ApplyEditBox()
        end,
        nil, nil, fmt)
end

local function Px(v) return v .. "px" end
local function Pct(v) return v .. "%" end

function UI:CreateApp_Layout(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yRef = {-10}
    local ebs = ChatterNatter.EditBoxStyle

    -- Position & size
    SectionTitle(scrollChild, "Chat Input Box", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local posLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    posLabel:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    posLabel:SetText("Position:")
    yRef[1] = yRef[1] - 20

    local unlockBtn, resetPosBtn

    local function UpdateCustomButtons()
        local custom = ebs and ebs:GetPositionMode() == "CUSTOM"
        if unlockBtn then
            if custom then unlockBtn:Enable() else unlockBtn:Disable() end
            unlockBtn:SetAlpha(custom and 1 or 0.4)
            unlockBtn.label:SetText((ebs and ebs:IsUnlocked()) and "Lock Position" or "Unlock to Move")
        end
        if resetPosBtn then
            if custom then resetPosBtn:Enable() else resetPosBtn:Disable() end
            resetPosBtn:SetAlpha(custom and 1 or 0.4)
        end
    end

    local posDropdown = ChatterNatter.Dropdown:Create(scrollChild, nil, DROPDOWN_WIDTH, {
        defaultText = "Below chat window",
        onChange = function(value)
            ChatterNatter:SetSetting("editBoxPosition", value)
            ChatterNatter:SetSetting("inputBoxOnTop", value == "TOP")
            if value ~= "CUSTOM" and ebs and ebs:IsUnlocked() then
                ebs:SetUnlocked(false)
            end
            ApplyEditBox()
            UpdateCustomButtons()
        end,
    })
    posDropdown:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", DROPDOWN_X, yRef[1])
    ChatterNatter.Dropdown:SetItems(posDropdown, {
        { text = "Below chat window", value = "BOTTOM" },
        { text = "Above chat window", value = "TOP" },
        { text = "Custom (drag anywhere)", value = "CUSTOM" },
    })
    yRef[1] = yRef[1] - DROPDOWN_ROW

    unlockBtn = SmallButton(scrollChild, "Unlock to Move", 140)
    unlockBtn:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    unlockBtn:SetScript("OnClick", function()
        if not ebs then return end
        ebs:SetUnlocked(not ebs:IsUnlocked())
        UpdateCustomButtons()
    end)
    unlockBtn:SetScript("OnHide", function()
        -- Leaving the page locks the anchor again.
        if ebs and ebs:IsUnlocked() then
            ebs:SetUnlocked(false)
            UpdateCustomButtons()
        end
    end)

    resetPosBtn = SmallButton(scrollChild, "Reset Position", 140)
    resetPosBtn:SetPoint("LEFT", unlockBtn, "RIGHT", 10, 0)
    resetPosBtn:SetScript("OnClick", function()
        if ebs then ebs:ResetCustomPosition() end
    end)
    yRef[1] = yRef[1] - 22 - 18

    ChatterNatter.Dropdown:SetValue(posDropdown, ebs and ebs:GetPositionMode() or "BOTTOM")
    UpdateCustomButtons()

    local gapSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBGapSlider",
        "Distance from chat window (Above/Below):", -40, 80, 1, "editBoxGap", 4, Px)
    local offXSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBOffsetXSlider",
        "Horizontal offset (Above/Below):", -300, 300, 1, "editBoxOffsetX", 0, Px)
    local widthSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBWidthSlider",
        "Width:", 0, 1200, 5, "editBoxWidth", 0,
        function(v) return v == 0 and "Match chat" or Px(v) end)
    local heightSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBHeightSlider",
        "Height:", 0, 60, 1, "editBoxHeight", 0,
        function(v) return v == 0 and "Default" or Px(v) end)

    yRef[1] = yRef[1] - SECTION_GAP + 10

    -- Background & border
    SectionTitle(scrollChild, "Input Box Background & Border", yRef[1])
    yRef[1] = yRef[1] - ROW_HEIGHT

    local styleCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    styleCheck:SetPoint("TOPLEFT", LABEL_X, yRef[1])
    styleCheck.Text:SetText("Use custom background & border (replaces Blizzard's input box art)")
    styleCheck:SetChecked(ChatterNatter:GetSetting("editBoxStyleEnabled") == true)
    styleCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("editBoxStyleEnabled", self:GetChecked() and true or false)
        ApplyEditBox()
    end)
    yRef[1] = yRef[1] - ROW_HEIGHT - 6

    local bgDropdown = MediaDropdown(scrollChild, yRef, "Background:", "background", "editBoxBgTexture")
    local bgSwatch = ColorSwatch(scrollChild, "editBoxBgColor", 0, 0, 0)
    bgSwatch:SetPoint("LEFT", bgDropdown, "RIGHT", 10, 0)
    yRef[1] = yRef[1] - DROPDOWN_ROW + 6

    local bgAlphaSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBBgAlphaSlider",
        "Background opacity:", 0, 100, 1, "editBoxBgAlpha", 60, Pct)

    local borderDropdown = MediaDropdown(scrollChild, yRef, "Border:", "border", "editBoxBorderTexture")
    local borderSwatch = ColorSwatch(scrollChild, "editBoxBorderColor", 0.3, 0.3, 0.3)
    borderSwatch:SetPoint("LEFT", borderDropdown, "RIGHT", 10, 0)
    yRef[1] = yRef[1] - DROPDOWN_ROW + 6

    local borderAlphaSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBBorderAlphaSlider",
        "Border opacity:", 0, 100, 1, "editBoxBorderAlpha", 100, Pct)
    local borderSizeSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBBorderSizeSlider",
        "Border size:", 1, 32, 1, "editBoxBorderSize", 1, Px)
    local insetSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBInsetSlider",
        "Background inset (inside the border):", 0, 16, 1, "editBoxBgInset", 0, Px)
    local padSlider = SettingSlider(scrollChild, yRef, "ChatterNatterEBPaddingSlider",
        "Frame padding (grow/shrink around the box):", -10, 20, 1, "editBoxPadding", 0, Px)

    local mediaNote = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    mediaNote:SetPoint("TOPLEFT", LABEL_X, yRef[1] + 10)
    mediaNote:SetWidth(420)
    mediaNote:SetJustifyH("LEFT")
    mediaNote:SetText("Backgrounds and borders from SharedMedia (LibSharedMedia-3.0) are listed when an addon providing them is loaded.")
    yRef[1] = yRef[1] - 24 - SECTION_GAP

    -- Chat frame layout (unchanged)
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
    self.settingsControls.editBoxPosDropdown = posDropdown
    self.settingsControls.editBoxStyleCheck  = styleCheck
    self.settingsControls.paddingSlider      = paddingSlider
    self.settingsControls.marginSlider       = marginSlider
end
