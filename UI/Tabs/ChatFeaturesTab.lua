local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

-- Shared layout constants
local CHECKBOX_X    = 10
local ROW_HEIGHT    = 25
local SECTION_GAP   = 20

local MakeScrollSection = UI.MakeScrollSection

local NewCheckbox = UI.NewCheckbox

local function SectionTitle(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", CHECKBOX_X, yOff)
    fs:SetText(text)
    return fs
end

-- CF: General - Copy, Timestamps, Colors, Tooltips, URL, Sticky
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

    local copyStampCheck = NewCheckbox(scrollChild, "Include timestamps when copying")
    copyStampCheck:SetPoint("TOPLEFT", CHECKBOX_X + 20, yOffset)
    copyStampCheck:SetChecked(ChatterNatter:GetSetting("copyIncludeTimestamps") ~= false)
    copyStampCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("copyIncludeTimestamps", self:GetChecked() and true or false)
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

    -- Chat history
    local historyCheck = NewCheckbox(scrollChild, "Restore chat history after /reload or login")
    historyCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    historyCheck:SetChecked(ChatterNatter:GetSetting("enablePerFrameHistory") ~= false)
    historyCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enablePerFrameHistory", self:GetChecked() and true or false)
        if ChatterNatter.PerFrameHistory and ChatterNatter.PerFrameHistory.RefreshAll then
            ChatterNatter.PerFrameHistory:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    local historyDimCheck = NewCheckbox(scrollChild, "Dim restored lines")
    historyDimCheck:SetPoint("TOPLEFT", CHECKBOX_X + 20, yOffset)
    historyDimCheck:SetChecked(ChatterNatter:GetSetting("perFrameHistoryDim") ~= false)
    historyDimCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("perFrameHistoryDim", self:GetChecked() and true or false)
    end)

    local clearHistoryBtn = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    clearHistoryBtn:SetSize(150, 20)
    clearHistoryBtn:SetPoint("LEFT", historyDimCheck.Text, "RIGHT", 16, 0)
    clearHistoryBtn:SetText("Clear saved history")
    clearHistoryBtn:SetScript("OnClick", function()
        if ChatterNatter.PerFrameHistory and ChatterNatter.PerFrameHistory.Clear then
            ChatterNatter.PerFrameHistory:Clear()
            print("|cff00ff00ChatterNatter:|r Saved chat history cleared.")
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

-- CF: Spam & Filters - spam keyword filter, throttle, system spam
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
        ChatterNatter.ChatFilters:RefreshAll()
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
        ChatterNatter.ChatFilters:RefreshAll()
    end)
    yOffset = yOffset - ROW_HEIGHT

    local hideSystemSpamCheck = NewCheckbox(scrollChild, "Hide channel join/leave/notice spam")
    hideSystemSpamCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    hideSystemSpamCheck:SetChecked(ChatterNatter:GetSetting("hideSystemSpam"))
    hideSystemSpamCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("hideSystemSpam", self:GetChecked())
        ChatterNatter.ChatFilters:RefreshAll()
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.enableSpamFilter   = spamFilterCheck
    self.settingsControls.enableThrottle     = throttleCheck
    self.settingsControls.hideSystemSpam     = hideSystemSpamCheck
end

-- CF: Advanced - Smooth Scrolling, Tab Flashing, Tab Color Change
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

    -- Tab flashing / colour change / whispers-only moved to Tabs > Tab Style.

    -- Chat display extras
    yOffset = yOffset - 10
    SectionTitle(scrollChild, "Chat Display", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    local function RedrawChat()
        local engine = ChatterNatter.DisplayEngine
        if engine and engine.QueueRebuildAll then engine:QueueRebuildAll() end
    end

    local secureClient = ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()
    local extraControls = {}

    local function AddToggle(label, key, onChange)
        local check = NewCheckbox(scrollChild, label)
        check:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
        check:SetChecked(ChatterNatter:GetSetting(key) ~= false and ChatterNatter:GetSetting(key) ~= nil)
        check:SetScript("OnClick", function(self)
            ChatterNatter:SetSetting(key, self:GetChecked() and true or false)
            if onChange then onChange() end
        end)
        yOffset = yOffset - ROW_HEIGHT
        extraControls[key] = check
    end

    AddToggle("Show sender level next to names", "showPlayerLevel", function()
        if ChatterNatter.ChatExtras and ChatterNatter.ChatExtras.RefreshAll then
            ChatterNatter.ChatExtras:RefreshAll()
        end
        RedrawChat()
    end)
    AddToggle("Shorter wording: \"[Name]: hi\" instead of \"[Name] says: hi\"", "shortenChatText", RedrawChat)

    -- New whispers in their own tab: Blizzard's own whisperMode setting.
    -- Blizzard opens and manages the tab itself; we only change the setting.
    do
        local function GetCV(name)
            if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
            return GetCVar and GetCVar(name)
        end
        local function SetCV(name, value)
            if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, name, value) end
            if SetCVar then return pcall(SetCVar, name, value) end
        end
        local check = NewCheckbox(scrollChild, "Open new whispers in their own tab (Blizzard setting)")
        check:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
        local function Refresh()
            local mode = GetCV("whisperMode")
            check:SetChecked(mode ~= nil and mode ~= "inline")
        end
        Refresh()
        check:SetScript("OnShow", Refresh)
        check:SetScript("OnClick", function(self)
            if InCombatLockdown and InCombatLockdown() then
                print("|cff33ff99ChatterNatter:|r Can't change this in combat.")
                Refresh()
                return
            end
            local mode = self:GetChecked() and "popout" or "inline"
            SetCV("whisperMode", mode)
            SetCV("bnWhisperMode", mode)
            Refresh()
        end)
        yOffset = yOffset - ROW_HEIGHT
    end

    AddToggle("Colour party/raid member names inside messages", "colorNamesInMessages", function()
        if ChatterNatter.ChatExtras and ChatterNatter.ChatExtras.RefreshAll then
            ChatterNatter.ChatExtras:RefreshAll()
        end
        RedrawChat()
    end)

    if secureClient then
        AddToggle("ChatterNatter chat display (needed for abbreviations, timestamps, ...)", "useDisplayEngine", function()
            if ChatterNatter.RefreshAll then pcall(ChatterNatter.RefreshAll, ChatterNatter) end
        end)
    end

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    for key, check in pairs(extraControls) do
        self.settingsControls[key] = check
    end
    self.settingsControls.enableSmoothScrolling = smoothScrollCheck
end
