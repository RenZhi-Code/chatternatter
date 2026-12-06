local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

local LABEL_X     = 10
local ROW_HEIGHT  = 25
local SECTION_GAP = 20

local MakeScrollSection = UI.MakeScrollSection

local function SectionTitle(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", LABEL_X, yOff)
    fs:SetText(text)
    return fs
end

local function Note(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", LABEL_X + 4, yOff)
    fs:SetWidth(460)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Button(parent, text, width)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 160, 24)
    if UI.StyleSidebarButton then UI:StyleSidebarButton(btn) end
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    return btn
end

local function WW() return ChatterNatter.WhisperWindow end

-- Whispers: IM-style window
function UI:CreateWhisper_Window(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local y = -10

    SectionTitle(scrollChild, "Whisper Window", y)
    y = y - ROW_HEIGHT

    local intro = Note(scrollChild,
        "An instant-messenger style window: one conversation per person, with a reply box. " ..
        "Whispers can show only here, or in your normal chat as well.", y)
    y = y - intro:GetStringHeight() - 12

    local enable = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    enable:SetPoint("TOPLEFT", LABEL_X, y)
    enable.Text:SetText("Enable IM-style whisper window")
    enable:SetChecked(ChatterNatter:GetSetting("enableWhisperWindow") == true)
    y = y - ROW_HEIGHT

    local autoOpen = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    autoOpen:SetPoint("TOPLEFT", LABEL_X + 20, y)
    autoOpen.Text:SetText("Open automatically when a whisper arrives (not in combat)")
    autoOpen:SetChecked(ChatterNatter:GetSetting("whisperWindowAutoOpen") ~= false)
    autoOpen:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("whisperWindowAutoOpen", self:GetChecked() and true or false)
    end)
    y = y - ROW_HEIGHT

    local function SubCheck(label, key, default)
        local cb = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
        cb:SetPoint("TOPLEFT", LABEL_X + 20, y)
        cb.Text:SetText(label)
        local v = ChatterNatter:GetSetting(key)
        if v == nil then v = default end
        cb:SetChecked(v and true or false)
        cb:SetScript("OnClick", function(self)
            ChatterNatter:SetSetting(key, self:GetChecked() and true or false)
            local ww = WW()
            if ww and ww.RefreshAll then ww:RefreshAll() end
        end)
        y = y - ROW_HEIGHT
        return cb
    end

    local onlyCheck  = SubCheck("Show whispers only here, not in main chat", "whisperWindowOnly", true)
    local badgeCheck = SubCheck("Show an unread badge while the window is closed", "whisperWindowBadge", true)
    local saveCheck  = SubCheck("Remember conversations between sessions", "whisperWindowSaveHistory", true)
    y = y - 10

    -- Background opacity
    local opLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    opLabel:SetPoint("TOPLEFT", LABEL_X + 20, y)
    opLabel:SetText("Window background opacity:")
    y = y - 18

    local slider = CreateFrame("Slider", "ChatterNatterWhisperOpacitySlider", scrollChild, "OptionsSliderTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(0, 100)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetWidth(200)
    slider:SetPoint("TOPLEFT", LABEL_X + 24, y)
    if not slider.Text then
        slider.Text = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    slider.Text:ClearAllPoints()
    slider.Text:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    if slider.Low then slider.Low:SetText("0%") end
    if slider.High then slider.High:SetText("100%") end
    local current = tonumber(ChatterNatter:GetSetting("whisperWindowOpacity")) or 85
    slider:SetValue(current)
    slider.Text:SetText(current .. "%")
    slider:SetScript("OnValueChanged", function(self, value)
        value = math.floor((tonumber(value) or 0) + 0.5)
        self.Text:SetText(value .. "%")
        ChatterNatter:SetSetting("whisperWindowOpacity", value)
        local ww = WW()
        if ww and ww.RefreshAll then ww:RefreshAll() end
    end)
    y = y - 45

    -- Font
    local function Refresh()
        local ww = WW()
        if ww and ww.RefreshAll then ww:RefreshAll() end
    end

    local function LabeledDropdown(label, key, items, fallback)
        local fs = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("TOPLEFT", LABEL_X + 20, y)
        fs:SetText(label)
        y = y - 20
        local current = ChatterNatter:GetSetting(key) or fallback
        local dd = ChatterNatter.Dropdown:Create(scrollChild, nil, 220, {
            defaultText = "Same as chat",
            onChange = function(value)
                ChatterNatter:SetSetting(key, value)
                Refresh()
            end,
        })
        dd:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", LABEL_X + 24, y)
        ChatterNatter.Dropdown:SetItems(dd, items)
        ChatterNatter.Dropdown:SetValue(dd, current)
        y = y - 44
        return dd, fs
    end

    local fontItems = { { text = "Same as chat", value = "" } }
    if ChatterNatter.MediaManager then
        for _, name in ipairs(ChatterNatter.MediaManager:GetFontList()) do
            fontItems[#fontItems + 1] = { text = name, value = name }
        end
    end
    local fontDD, fontLabel = LabeledDropdown("Font:", "whisperWindowFont", fontItems, "")

    local styleDD, styleLabel = LabeledDropdown("Outline:", "whisperWindowFontStyle", {
        { text = "Same as chat",  value = "" },
        { text = "None",          value = "NONE" },
        { text = "Outline",       value = "OUTLINE" },
        { text = "Thick outline", value = "THICKOUTLINE" },
        { text = "Monochrome",    value = "MONOCHROME" },
    }, "")

    local sizeLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sizeLabel:SetPoint("TOPLEFT", LABEL_X + 20, y)
    sizeLabel:SetText("Font size:")
    y = y - 18

    local sizeSlider = CreateFrame("Slider", "ChatterNatterWhisperFontSizeSlider", scrollChild, "OptionsSliderTemplate")
    sizeSlider:SetOrientation("HORIZONTAL")
    sizeSlider:SetMinMaxValues(0, 30)
    sizeSlider:SetValueStep(1)
    sizeSlider:SetObeyStepOnDrag(true)
    sizeSlider:SetWidth(200)
    sizeSlider:SetPoint("TOPLEFT", LABEL_X + 24, y)
    if not sizeSlider.Text then
        sizeSlider.Text = sizeSlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    sizeSlider.Text:ClearAllPoints()
    sizeSlider.Text:SetPoint("LEFT", sizeSlider, "RIGHT", 10, 0)
    if sizeSlider.Low then sizeSlider.Low:SetText("Chat") end
    if sizeSlider.High then sizeSlider.High:SetText("30") end
    local function SizeText(v) return v <= 0 and "Same as chat" or (v .. "px") end
    local curSize = tonumber(ChatterNatter:GetSetting("whisperWindowFontSize")) or 0
    sizeSlider:SetValue(curSize)
    sizeSlider.Text:SetText(SizeText(curSize))
    sizeSlider:SetScript("OnValueChanged", function(self, value)
        value = math.floor((tonumber(value) or 0) + 0.5)
        -- Sizes 1-7 are unreadable; treat them as "same as chat".
        if value > 0 and value < 8 then value = 0 end
        self.Text:SetText(SizeText(value))
        ChatterNatter:SetSetting("whisperWindowFontSize", value)
        Refresh()
    end)
    y = y - 45

    -- Buttons
    local openBtn = Button(scrollChild, "Open / Close Window", 160)
    openBtn:SetPoint("TOPLEFT", LABEL_X + 20, y)
    openBtn:SetScript("OnClick", function()
        local ww = WW()
        if ww then ww:Toggle() end
    end)

    local resetBtn = Button(scrollChild, "Reset Position", 120)
    resetBtn:SetPoint("LEFT", openBtn, "RIGHT", 8, 0)
    resetBtn:SetScript("OnClick", function()
        local ww = WW()
        if ww then ww:ResetLayout() end
    end)

    local clearBtn = Button(scrollChild, "Clear Conversations", 150)
    clearBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)
    clearBtn:SetScript("OnClick", function()
        local ww = WW()
        if ww then ww:ClearAll() end
    end)
    y = y - 24 - SECTION_GAP

    local function UpdateEnabled()
        local on = enable:GetChecked() and true or false
        local alpha = on and 1 or 0.4
        for _, w in ipairs({ autoOpen, onlyCheck, badgeCheck, saveCheck, slider, sizeSlider,
                             openBtn, resetBtn, clearBtn }) do
            w:SetAlpha(alpha)
            if on then w:Enable() else w:Disable() end
        end
        for _, w in ipairs({ opLabel, fontLabel, styleLabel, sizeLabel }) do
            w:SetAlpha(alpha)
        end
        -- Our dropdowns are frames with a clickable button inside.
        for _, dd in ipairs({ fontDD, styleDD }) do
            dd:SetAlpha(alpha)
            if dd.button then dd.button:EnableMouse(on) end
        end
    end
    enable:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableWhisperWindow", self:GetChecked() and true or false)
        local ww = WW()
        if ww and ww.RefreshAll then ww:RefreshAll() end
        UpdateEnabled()
    end)
    UpdateEnabled()

    SectionTitle(scrollChild, "Good to know", y)
    y = y - ROW_HEIGHT
    local tips = Note(scrollChild,
        "- Toggle the window with |cff00ffff/cn whispers|r (or |cff00ffff/cn w|r).\n" ..
        "- Drag the title bar to move it, the bottom-right corner to resize.\n" ..
        "- Right-click a name in the list to close that conversation.\n" ..
        "- Shift-click an item link while typing to add it to your reply.\n" ..
        "- Away/busy auto-replies and 'player not online' messages show in the conversation.\n" ..
        "- In dungeons, raids, battlegrounds and arenas the game protects whisper details, " ..
        "so whispers always show in main chat there, the window only notes that one arrived, " ..
        "and replies from the window wait until you leave.\n" ..
        "- While 'only here' is on, Blizzard's 'New whispers' option is kept at In-line so no " ..
        "empty whisper tabs open. Your own choice comes back when you turn it off.", y)
    y = y - tips:GetStringHeight() - 10

    scrollChild:SetHeight(math.abs(y) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.whisperWindowCheck = enable
end
