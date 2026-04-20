local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

-- Shared layout constants
local CHECKBOX_X    = 10
local ROW_HEIGHT    = 25
local SECTION_GAP   = 20

local function MakeScrollSection(parent)
    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", -20, 0)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(scrollFrame:GetWidth() - 20, 1)
    scrollFrame:SetScrollChild(scrollChild)
    return scrollFrame, scrollChild
end

local function NewCheckbox(parent, label)
    local cb = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
    cb.Text:SetText(label)
    return cb
end

local function SectionTitle(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", CHECKBOX_X, yOff)
    fs:SetText(text)
    return fs
end

--- CF: General — Copy, Timestamps, Colors, Tooltips, URL, Sticky
function UI:CreateCF_General(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "General", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    -- Copy Feature
    local copyCheck = NewCheckbox(scrollChild, "Copy Chat Feature")
    copyCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    copyCheck:SetChecked(ChatterNatter:GetSetting("useCopyFeature"))
    copyCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("useCopyFeature", self:GetChecked())
        if ChatterNatter.CopyFeature and ChatterNatter.CopyFeature.RefreshAll then
            ChatterNatter.CopyFeature:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Timestamps
    local timestampCheck = NewCheckbox(scrollChild, "Show Timestamps")
    timestampCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    timestampCheck:SetChecked(ChatterNatter:GetSetting("showTimestamps"))
    timestampCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("showTimestamps", self:GetChecked())
        if ChatterNatter.Timestamps and ChatterNatter.Timestamps.RefreshAll then
            ChatterNatter.Timestamps:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Player Name Colors
    local colorsCheck = NewCheckbox(scrollChild, "Player Name Colors")
    colorsCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    colorsCheck:SetChecked(ChatterNatter:GetSetting("usePlayerNameColors"))
    colorsCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("usePlayerNameColors", self:GetChecked())
        if ChatterNatter.PlayerNameColors and ChatterNatter.PlayerNameColors.RefreshAll then
            ChatterNatter.PlayerNameColors:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT + (-SECTION_GAP)

    -- Chat Tooltips
    local tooltipCheck = NewCheckbox(scrollChild, "Chat Link Tooltips (hover over items, spells, achievements in chat)")
    tooltipCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    tooltipCheck:SetChecked(ChatterNatter:GetSetting("enableChatTooltips"))
    tooltipCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableChatTooltips", self:GetChecked())
        if ChatterNatter.ChatTooltips and ChatterNatter.ChatTooltips.RefreshAll then
            ChatterNatter.ChatTooltips:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- URL Detection
    local urlCheck = NewCheckbox(scrollChild, "URL Detection")
    urlCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    urlCheck:SetChecked(ChatterNatter:GetSetting("enableURLDetection"))
    urlCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableURLDetection", self:GetChecked())
        if ChatterNatter.URLDetection and ChatterNatter.URLDetection.RefreshAll then
            ChatterNatter.URLDetection:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Sticky Channels
    local stickyCheck = NewCheckbox(scrollChild, "Sticky Channels (remember last channel)")
    stickyCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    stickyCheck:SetChecked(ChatterNatter:GetSetting("enableStickyChannels"))
    stickyCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableStickyChannels", self:GetChecked())
        if ChatterNatter.StickyChannels and ChatterNatter.StickyChannels.RefreshAll then
            ChatterNatter.StickyChannels:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.copyCheck           = copyCheck
    self.settingsControls.timestampCheck      = timestampCheck
    self.settingsControls.colorsCheck         = colorsCheck
    self.settingsControls.tooltipCheck        = tooltipCheck
    self.settingsControls.enableURLDetection  = urlCheck
    self.settingsControls.enableStickyChannels = stickyCheck
end

--- CF: Spam & Filters — spam keyword filter, throttle, system spam
function UI:CreateCF_SpamFilters(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "Spam & Filters", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    -- Spam filter with Edit Keywords button
    local spamFilterCheck = NewCheckbox(scrollChild, "Spam Filter (keyword list)")
    spamFilterCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    spamFilterCheck:SetChecked(ChatterNatter:GetSetting("enableSpamFilter"))
    spamFilterCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableSpamFilter", self:GetChecked())
        if ChatterNatter.ChatFilters and ChatterNatter.ChatFilters.RefreshAll then
            ChatterNatter.ChatFilters:RefreshAll()
        end
    end)

    local editSpamKeywordsBtn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    editSpamKeywordsBtn:SetPoint("LEFT", spamFilterCheck.Text, "RIGHT", 20, 0)
    editSpamKeywordsBtn:SetSize(120, 22)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(editSpamKeywordsBtn)
    end
    local editSpamKeywordsText = editSpamKeywordsBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    editSpamKeywordsText:SetPoint("CENTER")
    editSpamKeywordsText:SetText("Edit Keywords")
    editSpamKeywordsBtn:SetScript("OnClick", function()
        if not (ChatterNatter.Dialogs and ChatterNatter.Dialogs.ShowMultiLineEditBox) then
            print("|cffff0000ChatterNatter:|r Dialog system not ready.")
            return
        end
        local current = (ChatterNatterDB and ChatterNatterDB.spamKeywordsText) or ""
        ChatterNatter.Dialogs.ShowMultiLineEditBox(
            "Spam Keywords (one per line)\n\nMessages containing any keyword will be hidden.",
            current,
            "Save",
            "Cancel",
            function(newText)
                ChatterNatterDB = ChatterNatterDB or {}
                ChatterNatterDB.spamKeywordsText = newText or ""
                if ChatterNatter.ChatFilters and ChatterNatter.ChatFilters.UpdateSpamCache then
                    ChatterNatter.ChatFilters:UpdateSpamCache()
                end
            end
        )
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Anti-flood throttle
    local throttleCheck = NewCheckbox(scrollChild, "Anti-flood throttle (block repeats)")
    throttleCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    throttleCheck:SetChecked(ChatterNatter:GetSetting("enableThrottle"))
    throttleCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableThrottle", self:GetChecked())
        if ChatterNatter.ChatFilters and ChatterNatter.ChatFilters.RefreshAll then
            ChatterNatter.ChatFilters:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Hide system spam
    local hideSystemSpamCheck = NewCheckbox(scrollChild, "Hide channel join/leave/notice spam")
    hideSystemSpamCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    hideSystemSpamCheck:SetChecked(ChatterNatter:GetSetting("hideSystemSpam"))
    hideSystemSpamCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("hideSystemSpam", self:GetChecked())
        if ChatterNatter.ChatFilters and ChatterNatter.ChatFilters.RefreshAll then
            ChatterNatter.ChatFilters:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.enableSpamFilter   = spamFilterCheck
    self.settingsControls.enableThrottle     = throttleCheck
    self.settingsControls.hideSystemSpam     = hideSystemSpamCheck
end

--- CF: Advanced — Smooth Scrolling, Tab Flashing, Tab Color Change
function UI:CreateCF_Advanced(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "Smooth Scroll & Tab Alerts", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    -- Smooth Scrolling
    local smoothScrollCheck = NewCheckbox(scrollChild, "Smooth Scrolling")
    smoothScrollCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    smoothScrollCheck:SetChecked(ChatterNatter:GetSetting("enableSmoothScrolling"))
    smoothScrollCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableSmoothScrolling", self:GetChecked())
        if ChatterNatter.SmoothScrolling and ChatterNatter.SmoothScrolling.RefreshAll then
            ChatterNatter.SmoothScrolling:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Tab Flashing
    local tabFlashCheck = NewCheckbox(scrollChild, "Tab Flashing (on new messages)")
    tabFlashCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    tabFlashCheck:SetChecked(ChatterNatter:GetSetting("enableTabFlashing"))
    tabFlashCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableTabFlashing", self:GetChecked())
        if ChatterNatter.TabAlerts and ChatterNatter.TabAlerts.RefreshAll then
            ChatterNatter.TabAlerts:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    -- Tab Color Change
    local tabColorCheck = NewCheckbox(scrollChild, "Tab Color Change (highlight tabs with new messages)")
    tabColorCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    tabColorCheck:SetChecked(ChatterNatter:GetSetting("enableTabColorChange"))
    tabColorCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableTabColorChange", self:GetChecked())
        if ChatterNatter.TabAlerts and ChatterNatter.TabAlerts.RefreshAll then
            ChatterNatter.TabAlerts:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.enableSmoothScrolling = smoothScrollCheck
    self.settingsControls.enableTabFlashing     = tabFlashCheck
    self.settingsControls.enableTabColorChange  = tabColorCheck
end
