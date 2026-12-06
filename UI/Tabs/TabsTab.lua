local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

--  Settings > Tabs > Tab Style
--  Every chat tab option in one place: style, text, shape & background,
--  selected tab, new-message alerts and visibility.
--  On Retail / WoW Forever the tab overlays (Modules/UI/TabOverlays.lua) read
--  these every frame, so changes show immediately.

local LABEL_X          = 10
local CHECKBOX_X       = 10
local DROPDOWN_WIDTH   = 250
local SLIDER_WIDTH     = 200
local SLIDER_LABEL_GAP = 15
local SLIDER_GAP       = 45
local ROW_HEIGHT       = 25
local SECTION_GAP      = 20
local DROPDOWN_ROW     = 48
local SWATCH_ROW       = 30

local IsSecureClient = ChatterNatter.IsSecureClient

local function RefreshTabs()
    local t = ChatterNatter.TabOverlays
    if t and t.RefreshAll then pcall(t.RefreshAll, t) end
    if not IsSecureClient() then
        if ChatterNatter.EnableTabStyle then pcall(ChatterNatter.EnableTabStyle, ChatterNatter) end
        local mm = ChatterNatter.MinimalistMode
        if mm and mm.UpdateCustomTabBar then pcall(mm.UpdateCustomTabBar, mm) end
    end
end

local MakeScrollSection = UI.MakeScrollSection

local function SectionTitle(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", LABEL_X, y[1])
    fs:SetText(text)
    y[1] = y[1] - ROW_HEIGHT
    return fs
end

local function Note(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", LABEL_X, y[1])
    fs:SetWidth(440)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(0.7, 0.7, 0.7)
    fs:SetText(text)
    y[1] = y[1] - math.max(16, fs:GetStringHeight() + 6)
    return fs
end

local function Check(parent, y, label, key, defaultOn, onChange)
    local cb = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
    cb.Text:SetText(label)
    cb:SetPoint("TOPLEFT", CHECKBOX_X, y[1])
    local v = ChatterNatter:GetSetting(key)
    if defaultOn then
        cb:SetChecked(v ~= false)
    else
        cb:SetChecked(v == true)
    end
    cb:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting(key, self:GetChecked() and true or false)
        if onChange then onChange(self:GetChecked()) end
        RefreshTabs()
    end)
    y[1] = y[1] - ROW_HEIGHT
    return cb
end

local function Slider(parent, y, name, label, minVal, maxVal, key, fallback, fmt, onChange)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y[1])
    text:SetText(label)
    y[1] = y[1] - SLIDER_LABEL_GAP

    local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetWidth(SLIDER_WIDTH)
    slider:SetPoint("TOPLEFT", LABEL_X, y[1])
    if not slider.Text then
        slider.Text = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    slider.Text:ClearAllPoints()
    slider.Text:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider.Text:SetJustifyH("LEFT")
    if slider.Low  then slider.Low:SetText(fmt and fmt(minVal) or tostring(minVal)) end
    if slider.High then slider.High:SetText(fmt and fmt(maxVal) or tostring(maxVal)) end

    local current = tonumber(ChatterNatter:GetSetting(key)) or fallback
    slider:SetValue(current)
    slider.Text:SetText(fmt and fmt(current) or tostring(current))
    slider:SetScript("OnValueChanged", function(self, value)
        if type(value) ~= "number" then return end
        value = math.floor(value + 0.5)
        self.Text:SetText(fmt and fmt(value) or tostring(value))
        ChatterNatter:SetSetting(key, value)
        if onChange then onChange(value) end
        RefreshTabs()
    end)

    y[1] = y[1] - SLIDER_GAP
    return slider
end

-- Colour swatch row bound to a {r,g,b} setting.
local function Swatch(parent, y, label, key, fr, fg, fb)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y[1] - 4)
    text:SetText(label)

    local swatch = CreateFrame("Button", nil, parent, "BackdropTemplate")
    swatch:SetSize(22, 22)
    swatch:SetPoint("TOPLEFT", LABEL_X + 210, y[1])
    swatch:SetBackdrop({
        bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    swatch:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)

    local function Current()
        local c = ChatterNatter:GetSetting(key)
        if type(c) == "table" and type(c.r) == "number" then return c.r, c.g or fg, c.b or fb end
        return fr, fg, fb
    end
    local function Show(r, g, b) swatch:SetBackdropColor(r, g, b, 1) end
    Show(Current())

    local function Set(r, g, b)
        ChatterNatter:SetSetting(key, { r = r, g = g, b = b })
        Show(r, g, b)
        RefreshTabs()
    end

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
        open(or_, og, ob, Set, Set, function() Set(or_, og, ob) end)
    end)

    -- Reset to the built-in colour.
    local reset = CreateFrame("Button", nil, parent)
    reset:SetSize(50, 22)
    reset:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    local rfs = reset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rfs:SetPoint("LEFT")
    rfs:SetText("Reset")
    rfs:SetTextColor(0.6, 0.6, 0.6)
    reset:SetScript("OnEnter", function() rfs:SetTextColor(1, 0.82, 0) end)
    reset:SetScript("OnLeave", function() rfs:SetTextColor(0.6, 0.6, 0.6) end)
    reset:SetScript("OnClick", function() Set(fr, fg, fb) end)

    y[1] = y[1] - SWATCH_ROW
    return swatch
end

local function Dropdown(parent, y, label, items, key, fallback)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y[1])
    text:SetText(label)
    y[1] = y[1] - 20

    local current = ChatterNatter:GetSetting(key) or fallback
    local defaultText = current
    for _, it in ipairs(items) do
        if it.value == current then defaultText = it.text end
    end
    local dd = ChatterNatter.Dropdown:Create(parent, nil, DROPDOWN_WIDTH, {
        defaultText = defaultText,
        onChange = function(value)
            ChatterNatter:SetSetting(key, value)
            RefreshTabs()
        end,
    })
    dd:SetPoint("TOPLEFT", parent, "TOPLEFT", LABEL_X, y[1])
    ChatterNatter.Dropdown:SetItems(dd, items)
    ChatterNatter.Dropdown:SetValue(dd, current)
    y[1] = y[1] - DROPDOWN_ROW
    return dd
end

local function Pct(v) return v .. "%" end
local function Px(v) return v .. "px" end

function UI:CreateTabs_Style(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }
    local secure = IsSecureClient()
    local controls = {}

    SectionTitle(sc, y, "Tab Style")
    if secure then
        Check(sc, y, "ChatterNatter tab style (off = Blizzard's own tabs)", "useTabOverlays", true)
        Check(sc, y, "Tabs inside chat panel (one frame with the chat)", "tabsInsidePanel", true)
    else
        Note(sc, y, "On this game version tabs keep a simpler style; only the font size, glow, alerts and mouse-over options below apply.")
    end
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Text")
    if secure then
        local fontItems = { { text = "Same as chat font", value = "__chat" } }
        if ChatterNatter.MediaManager then
            for _, name in ipairs(ChatterNatter.MediaManager:GetFontList()) do
                fontItems[#fontItems + 1] = { text = name, value = name }
            end
        end
        Dropdown(sc, y, "Tab Font:", fontItems, "chatTabFont", "__chat")
        Dropdown(sc, y, "Tab Font Outline:", {
            { text = "None (soft shadow)", value = "NONE" },
            { text = "Outline",            value = "OUTLINE" },
            { text = "Thick outline",      value = "THICKOUTLINE" },
        }, "chatTabFontOutline", "NONE")
    end
    controls.tabFontSlider = Slider(sc, y, "ChatterNatterTabsFontSize", "Tab Font Size:", 8, 24,
        "chatTabFontSize", 12, nil, function()
            if ChatterNatter.RefreshChatFrames then pcall(ChatterNatter.RefreshChatFrames, ChatterNatter) end
        end)
    if secure then
        Swatch(sc, y, "Selected tab text colour", "tabTextColorActive", 1, 1, 1)
        Swatch(sc, y, "Other tabs text colour", "tabTextColor", 1, 1, 1)
        Slider(sc, y, "ChatterNatterTabsIdleAlpha", "Other tabs text brightness:", 0, 100,
            "tabTextIdleAlpha", 65, Pct)
        Note(sc, y, "Colours set for a single tab under Tabs > Tab Colours take priority over these.")
    end
    y[1] = y[1] - SECTION_GAP

    if secure then
        SectionTitle(sc, y, "Shape & Background")
        Slider(sc, y, "ChatterNatterTabsHeight", "Tab Height:", 16, 40, "tabHeight", 24, Px)
        Slider(sc, y, "ChatterNatterTabsPadding", "Text Side Padding:", 0, 30, "tabPaddingX", 6, Px)
        Swatch(sc, y, "Tab background colour", "tabBgColor", 0.03, 0.045, 0.05)
        Slider(sc, y, "ChatterNatterTabsBgAlpha", "Tab background opacity:", 0, 100, "tabBgAlpha", 44, Pct)
        Slider(sc, y, "ChatterNatterTabsBgActiveAlpha", "Selected tab background opacity:", 0, 100,
            "tabBgActiveAlpha", 65, Pct)
        Note(sc, y, "With \"Tabs inside chat panel\" on, the tab row uses the chat background (Appearance > Font, Size & Opacity) instead.")
        y[1] = y[1] - SECTION_GAP
    end

    SectionTitle(sc, y, "Selected Tab")
    if secure then
        Check(sc, y, "Underline", "tabUnderline", true)
        Check(sc, y, "Underline uses the accent colour", "tabUnderlineUseAccent", true)
        Swatch(sc, y, "Custom underline colour", "tabUnderlineColor", 1, 0.82, 0)
    end
    controls.minimalistGlowCheck = Check(sc, y, "Soft glow", "enableMinimalistTabGlow", true, function()
        local mm = ChatterNatter.MinimalistMode
        if mm and mm.UpdateCustomTabBar then pcall(mm.UpdateCustomTabBar, mm) end
    end)
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "New Messages")
    controls.enableTabFlashing = Check(sc, y, "Tab flashing (on new messages)", "enableTabFlashing", false, function()
        if ChatterNatter.TabAlerts and ChatterNatter.TabAlerts.RefreshAll then ChatterNatter.TabAlerts:RefreshAll() end
    end)
    controls.enableTabColorChange = Check(sc, y, "Tab colour change (highlight tabs with new messages)", "enableTabColorChange", false, function()
        if ChatterNatter.TabAlerts and ChatterNatter.TabAlerts.RefreshAll then ChatterNatter.TabAlerts:RefreshAll() end
    end)
    Check(sc, y, "Only flash/highlight tabs for whispers", "tabAlertWhispersOnly", false)
    Check(sc, y, "Unread counter: number of new lines on tabs you're not viewing", "tabUnreadCount", false, function()
        local ub = ChatterNatter.UnreadBadges
        if ub and ub.RefreshAll then pcall(ub.RefreshAll, ub) end
    end)
    if secure then
        Swatch(sc, y, "New message colour", "tabUnreadColor", 1, 0.85, 0.3)
    end
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Visibility")
    Check(sc, y, "Minimalist chat controls and decorations", "enableMinimalistMode", true, function()
        local mm = ChatterNatter.MinimalistMode
        if mm and mm.RefreshAll then mm:RefreshAll() end
    end)
    Check(sc, y, "Minimalist chat controls and decorations", "enableMinimalistMode", true, function()
        local mm = ChatterNatter.MinimalistMode
        if mm and mm.RefreshAll then mm:RefreshAll() end
    end)
    Check(sc, y, "Show tabs and chat buttons only on mouse-over", "tabsOnMouseover", false, function()
        if ChatterNatter.MouseoverFade and ChatterNatter.MouseoverFade.RefreshAll then
            ChatterNatter.MouseoverFade:RefreshAll()
        end
    end)
    Check(sc, y, "Hide Blizzard's chat buttons (channels, emote / language menu)", "hideChatButtons", true, function()
        local mm = ChatterNatter.MinimalistMode
        if mm and mm.ApplyChatButtons then pcall(mm.ApplyChatButtons, mm) end
    end)

    sc:SetHeight(math.abs(y[1]) + 20)

    self.settingsControls = self.settingsControls or {}
    for k, v in pairs(controls) do
        self.settingsControls[k] = v
    end
end
