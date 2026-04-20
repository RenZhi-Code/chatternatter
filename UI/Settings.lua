local addonName, ChatterNatter = ...

-- Settings UI Module with left-side vertical navigation

local UI = {}
ChatterNatter.UI = UI
ChatterNatter.Settings = UI

--[[
  Sidebar structure:
    • Category items (type="category") show the first sub-item of that category.
    • Sub-items (type="sub") show a dedicated isolated content frame.
    • Customizer items (type="customizer") open a customizer panel.
--]]
local sidebarItems = {
    -- Chat Features
    { name = "ChatFeatures",          text = "Chat Features",              type = "category",    indent = 0 },
    { name = "CFGeneral",             text = "General",                    type = "sub",         indent = 1, builder = "CreateCF_General" },
    { name = "CFSpamFilters",         text = "Spam & Filters",             type = "sub",         indent = 1, builder = "CreateCF_SpamFilters" },
    { name = "CFAdvanced",            text = "Advanced Features",          type = "sub",         indent = 1, builder = "CreateCF_Advanced" },
    { name = "ChannelAbbreviations",  text = "Channel Abbreviations",      type = "customizer",  indent = 1, customizer = "ChannelAbbreviations" },
    { name = "LootCurrency",          text = "Loot / Currency",            type = "customizer",  indent = 1, customizer = "LootCurrency" },
    { name = "SoundAlerts",           text = "Sound Alerts",               type = "customizer",  indent = 1, customizer = "Sound" },
    { name = "AltNames",              text = "Alt Name Management",        type = "customizer",  indent = 1, customizer = "AltNames" },
    -- Appearance
    { name = "Appearance",            text = "Appearance",                 type = "category",    indent = 0 },
    { name = "AppFont",               text = "Font, Size & Opacity",       type = "sub",         indent = 1, builder = "CreateApp_Font" },
    { name = "AppFading",             text = "Fading & Tag Style",         type = "sub",         indent = 1, builder = "CreateApp_Fading" },
    { name = "AppLayout",             text = "Input Box & Padding",        type = "sub",         indent = 1, builder = "CreateApp_Layout" },
    { name = "AppTabColors",          text = "Tab Colours",                 type = "sub",         indent = 1, builder = "CreateApp_TabColors" },
    -- Windows & UI
    { name = "WindowsUI",             text = "Windows & UI",               type = "category",    indent = 0 },
    { name = "WUIScroll",             text = "Scroll Indicators & Button", type = "sub",         indent = 1, builder = "CreateWUI_Scroll" },
    { name = "WUIResize",             text = "Resize & Lock Windows",      type = "sub",         indent = 1, builder = "CreateWUI_Resize" },
    -- Keywords
    { name = "Keywords",              text = "Keywords",                   type = "category",    indent = 0 },
    { name = "KWHighlighting",        text = "Keyword Highlighting",       type = "sub",         indent = 1, builder = "CreateKW_Highlighting" },
}

-- Map each category name to which sub-item to show first when the category is clicked
local categoryDefaultSub = {
    ChatFeatures = "CFGeneral",
    Appearance   = "AppFont",
    WindowsUI    = "WUIScroll",
    Keywords     = "KWHighlighting",
}

local currentSidebarSelection   = "CFGeneral"
local subFrames                 = {}   -- name → frame (lazily built)
local categoryButtons           = {}
local currentCustomizer         = nil
local backButton                = nil

--- Create the main settings window
function UI:CreateSettingsWindow()
    if self.settingsFrame then return end

    local frame = CreateFrame("Frame", "ChatterNatterSettings", UIParent, "BackdropTemplate")
    frame:SetSize(820, 620)
    frame:SetPoint("CENTER")
    frame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    frame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()

    local gradient = frame:CreateTexture(nil, "BACKGROUND")
    gradient:SetAllPoints()
    gradient:SetGradient("VERTICAL", CreateColor(0.1, 0.1, 0.15, 1), CreateColor(0.05, 0.05, 0.1, 1))

    frame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    frame:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)

    local titleBg = frame:CreateTexture(nil, "ARTWORK")
    titleBg:SetPoint("TOPLEFT", 4, -4)
    titleBg:SetPoint("TOPRIGHT", -4, -4)
    titleBg:SetHeight(40)
    titleBg:SetColorTexture(0.15, 0.15, 0.15, 0.8)

    local titleBorder = frame:CreateTexture(nil, "ARTWORK")
    titleBorder:SetPoint("TOPLEFT", titleBg, "BOTTOMLEFT", 0, 0)
    titleBorder:SetPoint("TOPRIGHT", titleBg, "BOTTOMRIGHT", 0, 0)
    titleBorder:SetHeight(1)
    titleBorder:SetColorTexture(0.5, 0.5, 0.5, 0.5)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("LEFT", titleBg, "LEFT", 16, 0)
    title:SetText("ChatterNatter")
    title:SetTextColor(1, 0.82, 0)

    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    version:SetPoint("RIGHT", titleBg, "RIGHT", -30, 0)
    version:SetTextColor(0.6, 0.6, 0.6)
    version:SetText("v" .. (ChatterNatter.version or "unknown"))

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", -4, -4)

    self:CreateSidebar(frame)
    self:CreateContentArea(frame)
    self:CreateBackButton(frame)

    self.settingsFrame = frame

    -- Show the default sub-item
    self:ShowSubItem("CFGeneral")
end

--- Create left sidebar with hierarchical menu items
function UI:CreateSidebar(parent)
    local sidebar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    sidebar:SetPoint("TOPLEFT",     parent, "TOPLEFT",     10, -50)
    sidebar:SetPoint("BOTTOMLEFT",  parent, "BOTTOMLEFT",  10,  10)
    sidebar:SetWidth(190)
    sidebar:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    sidebar:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    sidebar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

    -- Scroll frame so the list never overflows the window
    local scrollFrame = CreateFrame("ScrollFrame", nil, sidebar, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT",     sidebar, "TOPLEFT",     4,  -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -20, 4)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(scrollFrame:GetWidth())
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)

    local CATEGORY_HEIGHT = 34
    local SUB_HEIGHT      = 28
    local SPACING         = 2
    local INDENT_PX       = 14
    local BTN_W           = scrollFrame:GetWidth() - 8   -- leave a little breathing room

    local yPos = -8

    for _, item in ipairs(sidebarItems) do
        local isCategory = (item.indent == 0)
        local btnH = isCategory and CATEGORY_HEIGHT or SUB_HEIGHT
        local btnW = isCategory and BTN_W or (BTN_W - INDENT_PX)
        local btnX = isCategory and 4    or (4 + INDENT_PX)

        local btn = CreateFrame("Button", "ChatterNatterSidebar_" .. item.name, scrollChild, "BackdropTemplate")
        btn:SetSize(btnW, btnH)
        btn:SetPoint("TOPLEFT", btnX, yPos)
        btn:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false, edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 }
        })

        local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(0.3, 0.3, 0.3, 0.3)

        local font = isCategory and "GameFontNormal" or "GameFontNormalSmall"
        local btnText = btn:CreateFontString(nil, "OVERLAY", font)
        btnText:SetPoint("LEFT",  btn, "LEFT",  8, 0)
        btnText:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
        btnText:SetJustifyH("LEFT")
        btnText:SetWordWrap(false)
        btnText:SetText(item.text)
        btn.text = btnText

        if isCategory then
            local accent = btn:CreateTexture(nil, "ARTWORK")
            accent:SetSize(3, btnH - 6)
            accent:SetPoint("LEFT", btn, "LEFT", 2, 0)
            accent:SetColorTexture(1, 0.82, 0, 0.6)
            btn.accentBar = accent
        end

        btn:SetScript("OnClick", function()
            if item.type == "category" then
                local defaultSub = categoryDefaultSub[item.name]
                if defaultSub then UI:ShowSubItem(defaultSub) end
            elseif item.type == "sub" then
                UI:ShowSubItem(item.name)
            else
                UI:ShowSubmenuCustomizer(item.name, item.customizer)
                UI:UpdateSidebarSelection(item.name)
            end
        end)

        categoryButtons[item.name] = btn
        btn.sidebarItem = item
        yPos = yPos - (btnH + SPACING)
    end

    scrollChild:SetHeight(math.abs(yPos) + 8)

    self.sidebar = sidebar
    self:UpdateSidebarSelection(currentSidebarSelection)
end

--- Update which sidebar button is highlighted
function UI:UpdateSidebarSelection(selectedName)
    currentSidebarSelection = selectedName
    for _, item in ipairs(sidebarItems) do
        local btn = categoryButtons[item.name]
        if btn and btn.text then
            local isCategory = (item.indent == 0)
            if item.name == selectedName then
                btn:SetBackdropColor(0.2, 0.2, 0.2, 1)
                btn:SetBackdropBorderColor(1, 0.82, 0, 1)
                btn.text:SetTextColor(1, 0.82, 0)
                if btn.accentBar then btn.accentBar:SetColorTexture(1, 0.82, 0, 1) end
            else
                if isCategory then
                    btn:SetBackdropColor(0.15, 0.15, 0.15, 0.8)
                    btn:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.8)
                    btn.text:SetTextColor(0.9, 0.9, 0.9)
                    if btn.accentBar then btn.accentBar:SetColorTexture(1, 0.82, 0, 0.4) end
                else
                    btn:SetBackdropColor(0.12, 0.12, 0.12, 0.7)
                    btn:SetBackdropBorderColor(0.25, 0.25, 0.25, 0.6)
                    btn.text:SetTextColor(0.7, 0.7, 0.7)
                end
            end
        end
    end
end

--- Style a button to match the sidebar buttons
function UI:StyleSidebarButton(btn, width, height)
    if not btn then return end

    if ChatterNatter.FrameUtils then
        local tex = btn:GetNormalTexture()
        if tex then ChatterNatter.FrameUtils:SafeSetNormalTexture(btn, "") end
    elseif btn.SetNormalTexture then
        local tex = btn:GetNormalTexture()
        if tex then pcall(function() btn:SetNormalTexture("") end) end
    end
    if btn.SetPushedTexture then
        local tex = btn:GetPushedTexture()
        if tex then pcall(function() btn:SetPushedTexture("") end) end
    end
    if btn.SetHighlightTexture then
        local tex = btn:GetHighlightTexture()
        if tex then pcall(function() btn:SetHighlightTexture("") end) end
    end
    if btn.SetDisabledTexture then
        local tex = btn:GetDisabledTexture()
        if tex then pcall(function() btn:SetDisabledTexture("") end) end
    end

    if width and height then btn:SetSize(width, height) end

    if not btn:GetBackdrop() then
        btn:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false, edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 }
        })
    end

    btn:SetBackdropColor(0.15, 0.15, 0.15, 0.8)
    btn:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8)

    if not btn.highlight then
        btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        btn.highlight:SetAllPoints()
        btn.highlight:SetColorTexture(0.3, 0.3, 0.3, 0.3)
    end

    local originalOnEnter = btn:GetScript("OnEnter")
    local originalOnLeave = btn:GetScript("OnLeave")

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.2, 0.2, 0.2, 1)
        self:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        local text = self:GetFontString() or self.text
        if text then text:SetTextColor(1, 1, 1) end
        if originalOnEnter then originalOnEnter(self) end
    end)

    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.15, 0.15, 0.15, 0.8)
        self:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8)
        local text = self:GetFontString() or self.text
        if text then text:SetTextColor(0.8, 0.8, 0.8) end
        if originalOnLeave then originalOnLeave(self) end
    end)

    local text = btn:GetFontString() or btn.text
    if text then text:SetTextColor(0.8, 0.8, 0.8) end
end

--- Create content area (right side)
function UI:CreateContentArea(parent)
    local contentArea = CreateFrame("Frame", nil, parent)
    contentArea:SetPoint("TOPLEFT", 210, -50)
    contentArea:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    self.contentArea = contentArea
end

--- Create back button (hidden by default)
function UI:CreateBackButton(parent)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(100, 25)
    btn:SetPoint("TOPLEFT", 210, -50)
    btn:Hide()
    self:StyleSidebarButton(btn)
    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btnText:SetPoint("CENTER")
    btnText:SetText("Back")
    btn.text = btnText
    btn:SetScript("OnClick", function() UI:GoBack() end)
    backButton = btn
    self.backButton = btn
end

--- Show a sub-item's dedicated content frame
function UI:ShowSubItem(subName)
    -- Hide any currently visible customizer
    if self.currentCustomizerFrame then
        self.currentCustomizerFrame:Hide()
        self.currentCustomizerFrame:SetParent(nil)
        self.currentCustomizerFrame = nil
    end
    currentCustomizer = nil

    -- Hide all sub frames
    for _, f in pairs(subFrames) do
        f:Hide()
    end

    if self.sidebar then self.sidebar:Show() end
    if backButton   then backButton:Hide()   end

    -- Find the sidebar item
    local item = nil
    for _, si in ipairs(sidebarItems) do
        if si.name == subName then item = si break end
    end
    if not item or item.type ~= "sub" then return end

    -- Lazily build the frame
    if not subFrames[subName] then
        if not self.contentArea then return end
        local f = CreateFrame("Frame", nil, self.contentArea)
        f:SetAllPoints(self.contentArea)
        f:Hide()

        local builderName = item.builder
        if builderName and self[builderName] then
            local ok, err = pcall(function() self[builderName](self, f) end)
            if not ok then
                print("|cffff0000ChatterNatter Error:|r Failed to build " .. subName .. ": " .. tostring(err))
            end
        end
        subFrames[subName] = f
    end

    subFrames[subName]:Show()

    -- Highlight this sub-item in sidebar
    self:UpdateSidebarSelection(subName)
    currentSidebarSelection = subName

    -- Special handling
    if subName == "KWHighlighting" and self.keywordListFrame then
        self:UpdateKeywordList(subFrames[subName])
    end
end

--- Show a customizer from submenu
function UI:ShowSubmenuCustomizer(submenuName, customizerName)
    local customizerFunc = nil

    if customizerName == "ChannelAbbreviations" then
        customizerFunc = function(frame)
            if ChatterNatter.ChannelAbbreviationCustomizer then
                ChatterNatter.ChannelAbbreviationCustomizer:Show(frame)
            end
        end
    elseif customizerName == "LootCurrency" then
        customizerFunc = function(frame)
            if ChatterNatter.LootCurrencyCustomizer then
                ChatterNatter.LootCurrencyCustomizer:Show(frame)
            end
        end
    elseif customizerName == "Keywords" then
        customizerFunc = function(frame)
            if ChatterNatter.KeywordCustomizer then
                ChatterNatter.KeywordCustomizer:Show(frame)
            end
        end
    elseif customizerName == "Sound" then
        customizerFunc = function(frame)
            if ChatterNatter.SoundCustomizer then
                ChatterNatter.SoundCustomizer:Show(frame)
            end
        end
    elseif customizerName == "AltNames" then
        customizerFunc = function(frame)
            if ChatterNatter.AltNamesCustomizer then
                ChatterNatter.AltNamesCustomizer:Show(frame)
            end
        end
    end

    if customizerFunc then
        self:ShowCustomizer(submenuName, customizerFunc)
    end
end

--- Show a customizer within the content area
function UI:ShowCustomizer(customizerName, customizerFunc)
    if not self.contentArea then return end

    -- Hide all sub frames
    for _, f in pairs(subFrames) do
        f:Hide()
    end

    if self.sidebar then self.sidebar:Show() end
    if backButton   then backButton:Hide()   end

    currentCustomizer = customizerName
    local sidebarName = customizerName
    if customizerName == "Sound" then sidebarName = "SoundAlerts" end
    self:UpdateSidebarSelection(sidebarName)

    local customizerFrame = CreateFrame("Frame", nil, self.contentArea, "BackdropTemplate")
    customizerFrame:SetAllPoints(self.contentArea)
    customizerFrame:SetFrameStrata(self.contentArea:GetFrameStrata())
    customizerFrame:SetFrameLevel(self.contentArea:GetFrameLevel() + 1)
    customizerFrame:SetClampedToScreen(false)

    if self.currentCustomizerFrame then
        self.currentCustomizerFrame:Hide()
        self.currentCustomizerFrame:SetParent(nil)
        self.currentCustomizerFrame = nil
    end
    self.currentCustomizerFrame = customizerFrame

    if customizerFunc and type(customizerFunc) == "function" then
        local success, err = pcall(customizerFunc, customizerFrame)
        if not success then
            print("|cffff0000ChatterNatter Error:|r Failed to show customizer " .. customizerName .. ": " .. tostring(err))
            self:GoBack()
            return
        end
    end

    customizerFrame:Show()
end

--- Go back to default sub-item (CFGeneral)
function UI:GoBack()
    if self.currentCustomizerFrame then
        self.currentCustomizerFrame:Hide()
        self.currentCustomizerFrame:SetParent(nil)
        self.currentCustomizerFrame = nil
    end
    currentCustomizer = nil
    self:ShowSubItem("CFGeneral")
end

--- Open settings window
function UI:OpenSettings()
    local success, err = pcall(function()
        if not self.settingsFrame then
            self:CreateSettingsWindow()
        end
        if self.settingsFrame then
            self:UpdateSettingsWindow()
            self.settingsFrame:Show()
        else
            print("|cffff0000ChatterNatter Error:|r Failed to create settings window")
        end
    end)
    if not success then
        print("|cffff0000ChatterNatter Error:|r " .. tostring(err))
    end
end

function UI:ToggleSettings()
    if self.settingsFrame and self.settingsFrame:IsShown() then
        self.settingsFrame:Hide()
    else
        self:OpenSettings()
    end
end

--- Update settings window with current values
function UI:UpdateSettingsWindow()
    if not self.settingsFrame or not self.settingsControls then return end

    local c = self.settingsControls

    if c.copyCheck              then c.copyCheck:SetChecked(ChatterNatter:GetSetting("useCopyFeature")) end
    if c.timestampCheck         then c.timestampCheck:SetChecked(ChatterNatter:GetSetting("showTimestamps")) end
    if c.colorsCheck            then c.colorsCheck:SetChecked(ChatterNatter:GetSetting("usePlayerNameColors")) end
    if c.tooltipCheck           then c.tooltipCheck:SetChecked(ChatterNatter:GetSetting("enableChatTooltips")) end
    if c.enableURLDetection     then c.enableURLDetection:SetChecked(ChatterNatter:GetSetting("enableURLDetection")) end
    if c.enableStickyChannels   then c.enableStickyChannels:SetChecked(ChatterNatter:GetSetting("enableStickyChannels")) end
    if c.enableSmoothScrolling  then c.enableSmoothScrolling:SetChecked(ChatterNatter:GetSetting("enableSmoothScrolling")) end
    if c.enableTabFlashing      then c.enableTabFlashing:SetChecked(ChatterNatter:GetSetting("enableTabFlashing")) end
    if c.enableTabColorChange   then c.enableTabColorChange:SetChecked(ChatterNatter:GetSetting("enableTabColorChange")) end
    if c.enableKeywordHighlighting then c.enableKeywordHighlighting:SetChecked(ChatterNatter:GetSetting("enableKeywordHighlighting")) end
    if c.fadingCheck            then c.fadingCheck:SetChecked(ChatterNatter:GetSetting("enableFadingMessages")) end
    if c.enableScrollIndicators then c.enableScrollIndicators:SetChecked(ChatterNatter:GetSetting("enableScrollIndicators")) end
    if c.enableScrollToBottom   then c.enableScrollToBottom:SetChecked(ChatterNatter:GetSetting("enableScrollToBottom")) end
    if c.enableResizableWindows then c.enableResizableWindows:SetChecked(ChatterNatter:GetSetting("enableResizableWindows")) end
    if c.lockChatFrames         then c.lockChatFrames:SetChecked(ChatterNatter:GetSetting("lockChatFrames")) end

    if c.fontDropdown and ChatterNatter.Dropdown then
        ChatterNatter.Dropdown:SetValue(c.fontDropdown, ChatterNatter:GetSetting("font") or "Friz Quadrata")
    end
    if c.fontStyleDropdown and ChatterNatter.Dropdown then
        ChatterNatter.Dropdown:SetValue(c.fontStyleDropdown, ChatterNatter:GetSetting("fontStyle") or "NONE")
    end

    if c.fontSlider then
        local fontSize = ChatterNatter:GetSetting("fontSize") or 14
        if type(fontSize) == "number" then
            local script = c.fontSlider:GetScript("OnValueChanged")
            c.fontSlider:SetScript("OnValueChanged", nil)
            c.fontSlider:SetValue(fontSize)
            if c.fontSlider.Text then c.fontSlider.Text:SetText(fontSize) end
            c.fontSlider:SetScript("OnValueChanged", script)
        end
    end

    if c.tabFontSlider then
        local tabFontSize = ChatterNatter:GetSetting("chatTabFontSize") or 12
        if type(tabFontSize) == "number" then
            local script = c.tabFontSlider:GetScript("OnValueChanged")
            c.tabFontSlider:SetScript("OnValueChanged", nil)
            c.tabFontSlider:SetValue(tabFontSize)
            if c.tabFontSlider.Text then c.tabFontSlider.Text:SetText(tabFontSize) end
            c.tabFontSlider:SetScript("OnValueChanged", script)
        end
    end

    if c.opacitySlider then
        local opacity = ChatterNatter:GetSetting("opacity") or 30
        if type(opacity) == "number" then
            local script = c.opacitySlider:GetScript("OnValueChanged")
            c.opacitySlider:SetScript("OnValueChanged", nil)
            c.opacitySlider:SetValue(opacity)
            if c.opacitySlider.Text then c.opacitySlider.Text:SetText(opacity .. "%") end
            c.opacitySlider:SetScript("OnValueChanged", script)
        end
    end

    if c.lineSpacingSlider then
        local lineSpacing = ChatterNatter:GetSetting("lineSpacing") or 0
        if type(lineSpacing) == "number" then
            local script = c.lineSpacingSlider:GetScript("OnValueChanged")
            c.lineSpacingSlider:SetScript("OnValueChanged", nil)
            c.lineSpacingSlider:SetValue(lineSpacing)
            if c.lineSpacingSlider.Text then c.lineSpacingSlider.Text:SetText(lineSpacing) end
            c.lineSpacingSlider:SetScript("OnValueChanged", script)
        end
    end

    if c.fadeTimeSlider then
        local fadeTime = ChatterNatter:GetSetting("messageFadeTime") or 120
        if type(fadeTime) == "number" then
            local script = c.fadeTimeSlider:GetScript("OnValueChanged")
            c.fadeTimeSlider:SetScript("OnValueChanged", nil)
            c.fadeTimeSlider:SetValue(fadeTime)
            if c.fadeTimeSlider.Text then c.fadeTimeSlider.Text:SetText(fadeTime) end
            c.fadeTimeSlider:SetScript("OnValueChanged", script)
        end
    end

    if c.keywordSoundCheck and ChatterNatterDB and ChatterNatterDB.keywords then
        local playerName = UnitName("player"):lower()
        if ChatterNatterDB.keywords[playerName] then
            c.keywordSoundCheck:SetChecked(ChatterNatterDB.keywords[playerName].sound or false)
        end
    end

    if currentSidebarSelection == "KWHighlighting" and self.keywordListFrame then
        self:UpdateKeywordList(subFrames["KWHighlighting"])
    end
end

--- Refresh settings display (called by AccountSettings)
function UI:RefreshSettingsDisplay()
    self:UpdateSettingsWindow()
end

--- Register with Blizzard Settings
function UI:RegisterWithBlizzardSettings()
    local panel = CreateFrame("Frame", "ChatterNatterSettingsPanel")
    panel.name = "ChatterNatter"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ChatterNatter")

    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetText("Clean chat addon with modular design")

    local openSettingsButton = CreateFrame("Button", nil, panel, "BackdropTemplate")
    openSettingsButton:SetSize(200, 30)
    openSettingsButton:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -16)
    if self.StyleSidebarButton then self:StyleSidebarButton(openSettingsButton) end
    local openSettingsButtonText = openSettingsButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    openSettingsButtonText:SetPoint("CENTER")
    openSettingsButtonText:SetText("Open Full Settings")
    openSettingsButton:SetScript("OnClick", function() UI:OpenSettings() end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(panel, "ChatterNatter")
        if cat then
            Settings.RegisterAddOnCategory(cat)
            self.settingsCategory = cat
        end
    end

    self.blizzardPanel = panel
    return panel
end

-- Stub methods kept for compatibility with any code that calls them
function UI:RegisterCategoryScrollFrame() end
function UI:RegisterAnchor() end
function UI:SwitchToAnchor(catName, anchorName) end
function UI:ScrollToAnchor(catName, anchorName) end
function UI:SwitchCategory(catName)
    local defaultSub = categoryDefaultSub[catName]
    if defaultSub then self:ShowSubItem(defaultSub) end
end
