local addonName, ChatterNatter = ...
local MinimalistMode = {}
ChatterNatter:RegisterModule("MinimalistMode", MinimalistMode)

local hiddenElements     = {}
local tabStripBackgrounds = {}
local customTabMenu      = nil
local customTabBar       = nil  -- true once per-frame buttons are created

local TAB_ACTIVE_COLOR = { r = 1.0, g = 0.82, b = 0.0 }
local GLOW_INTENSITY   = 0.35

local function GetChatBackgroundAlpha()
    local opacity = tonumber(ChatterNatter:GetSetting("opacity")) or 30
    return math.max(0, math.min(1, opacity / 100))
end

local function IsInCombat()
    if ChatterNatter.Performance and ChatterNatter.Performance.IsInCombatLockdown then
        return ChatterNatter.Performance:IsInCombatLockdown()
    end
    return InCombatLockdown and InCombatLockdown() or false
end

local function AfterCombat(fn)
    if not fn then return end
    if not IsInCombat() then
        pcall(fn)
        return
    end
    if ChatterNatter.Performance and ChatterNatter.Performance.AfterCombat then
        ChatterNatter.Performance:AfterCombat(fn)
        return
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(self, event)
        self:UnregisterEvent(event)
        pcall(fn)
    end)
end

local function GetActiveChatFrame()
    if FCF_GetCurrentChatFrame then
        local f = FCF_GetCurrentChatFrame()
        if f then return f end
    end
    return SELECTED_DOCK_FRAME or SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME or ChatFrame1
end

local function GetSkinAccent()
    local r, g, b = TAB_ACTIVE_COLOR.r, TAB_ACTIVE_COLOR.g, TAB_ACTIVE_COLOR.b
    if ChatterNatter.Skins and ChatterNatter.Skins.GetCurrent then
        local skin = ChatterNatter.Skins:GetCurrent()
        if skin and skin.accent then
            r = skin.accent.r or r
            g = skin.accent.g or g
            b = skin.accent.b or b
        end
    end
    return r, g, b
end

-- Lightweight right-click menu, built lazily on first use.
local function EnsureCustomMenu()
    if customTabMenu then return customTabMenu end

    local menu = CreateFrame("Frame", "ChatterNatterCustomMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel(250)
    menu:SetClampedToScreen(true)
    menu:SetSize(220, 10)
    menu:SetBackdrop({
        bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    menu:SetBackdropColor(0.06, 0.06, 0.07, 0.95)
    menu:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.95)
    menu:Hide()
    menu.buttons = {}

    -- Invisible overlay so clicking outside closes the menu
    local overlay = CreateFrame("Frame", nil, UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:EnableMouse(true)
    overlay:SetFrameStrata("DIALOG")
    overlay:SetFrameLevel(menu:GetFrameLevel() - 1)
    overlay:Hide()
    overlay:SetScript("OnMouseDown", function() menu:Hide() end)
    menu:SetScript("OnShow", function() overlay:Show() end)
    menu:SetScript("OnHide", function() overlay:Hide() end)

    local name = menu:GetName()
    if name then
        _G.UISpecialFrames = _G.UISpecialFrames or {}
        table.insert(_G.UISpecialFrames, name)
    end

    local function OpenChatEditor(cf)
        if not cf then return end
        if FCF_OpenChatWindowEditBox then
            pcall(FCF_OpenChatWindowEditBox, cf)
            return
        end
        if cf.editBox then
            cf.editBox:Show()
            if not IsInCombat() then pcall(cf.editBox.SetFocus, cf.editBox) end
            if ChatEdit_UpdateHeader then pcall(ChatEdit_UpdateHeader, cf.editBox) end
        end
    end

    menu.items = {
        { text = "ChatterNatter Settings...", action = function()
            if ChatterNatter.UI and ChatterNatter.UI.OpenSettings then
                pcall(ChatterNatter.UI.OpenSettings, ChatterNatter.UI)
            end
        end },
        { divider = true },
        { text = "Edit Chat Window...", action = function(cf)
            AfterCombat(function() OpenChatEditor(cf) end)
        end },
        { divider = true },
        { text = "Copy Active Chat", action = function(cf)
            if cf and ChatterNatter.CopyFeature and ChatterNatter.CopyFeature.OpenForFrame then
                pcall(ChatterNatter.CopyFeature.OpenForFrame, ChatterNatter.CopyFeature, cf)
            end
        end },
        { text = "Scroll To Bottom", action = function(cf)
            if not cf then return end
            if cf.ScrollToBottom then
                pcall(cf.ScrollToBottom, cf)
            elseif cf.ScrollBar and cf.ScrollBar.SetValue then
                pcall(cf.ScrollBar.SetValue, cf.ScrollBar, 0)
            end
        end },
        { divider = true },
        { text = "Create New Window", action = function()
            AfterCombat(function()
                if FCF_OpenNewWindow then pcall(FCF_OpenNewWindow) end
            end)
        end },
        { text = "Close Window", danger = true, action = function(cf)
            AfterCombat(function()
                if cf and FCF_Close and NUM_CHAT_WINDOWS and NUM_CHAT_WINDOWS > 1 then
                    pcall(FCF_Close, cf)
                end
            end)
        end },
    }

    local function EnsureButton(index)
        if menu.buttons[index] then return menu.buttons[index] end

        local btn = CreateFrame("Button", nil, menu, "BackdropTemplate")
        btn:SetHeight(18)
        btn:SetBackdrop({ bgFile = "Interface\\ChatFrame\\ChatFrameBackground" })
        btn:SetBackdropColor(0, 0, 0, 0)

        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints(btn)
        btn.bg:SetColorTexture(1, 1, 1, 0.08)
        btn.bg:Hide()

        btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.text:SetPoint("LEFT", 8, 0)
        btn.text:SetJustifyH("LEFT")

        btn:SetScript("OnEnter", function(self) self.bg:Show() end)
        btn:SetScript("OnLeave", function(self) self.bg:Hide() end)

        menu.buttons[index] = btn
        return btn
    end

    function menu:Layout(cf)
        local y = -6
        local last
        for i = 1, #self.items do
            local item = self.items[i]
            if item.divider then
                local line = EnsureButton(i)
                line:SetHeight(1)
                line:ClearAllPoints()
                if last then
                    line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
                else
                    line:SetPoint("TOPLEFT", self, "TOPLEFT", 8, y)
                end
                line:SetPoint("TOPRIGHT", self, "TOPRIGHT", -8, y)
                line.bg:Show()
                line.bg:SetColorTexture(1, 1, 1, 0.12)
                line.text:SetText("")
                line:SetScript("OnClick", nil)
                line:SetScript("OnEnter", nil)
                line:SetScript("OnLeave", nil)
                last = line
                y = y - 10
            else
                local btn = EnsureButton(i)
                btn:SetHeight(18)
                btn:ClearAllPoints()
                if last then
                    btn:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -4)
                else
                    btn:SetPoint("TOPLEFT", self, "TOPLEFT", 6, y)
                end
                btn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -6, y)
                btn.bg:Hide()
                btn.bg:SetColorTexture(1, 1, 1, 0.08)
                btn.text:SetTextColor(item.danger and 1 or 1, item.danger and 0.3 or 1, item.danger and 0.3 or 1, 1)
                btn.text:SetText(item.text or "")
                btn:SetScript("OnClick", function()
                    self:Hide()
                    if item.action then pcall(item.action, cf) end
                end)
                last = btn
                y = y - 22
            end
        end
        self:SetHeight(math.abs(y) + 10)
    end

    customTabMenu = menu
    return menu
end

function MinimalistMode:ToggleCustomMenu(chatFrame, anchor)
    local menu = EnsureCustomMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    local cf = chatFrame or GetActiveChatFrame()
    menu:Layout(cf)
    menu:ClearAllPoints()
    if anchor and anchor.GetEffectiveScale then
        menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    else
        menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    menu:Show()
end

function MinimalistMode:Initialize()
    local delay = (ChatterNatter.Constants and ChatterNatter.Constants.DELAY and ChatterNatter.Constants.DELAY.INIT_DELAY) or 1.5
    C_Timer.After(delay, function()
        MinimalistMode:RefreshAll()
    end)
    -- Safety net: if something was still loading at 1.5s, catch it at 4s
    C_Timer.After(4, function()
        if customTabBar then
            MinimalistMode:UpdateCustomTabBar()
        else
            MinimalistMode:RefreshAll()
        end
    end)

    if ChatterNatter.ChatFrameMonitor then
        ChatterNatter.ChatFrameMonitor:Subscribe("MinimalistMode", function(event)
            if event ~= "PLAYER_ENTERING_WORLD" then
                C_Timer.After(ChatterNatter.Constants.DELAY.REFRESH_SHORT, function()
                    MinimalistMode:UpdateCustomTabBar()
                end)
            end
        end)
    end

    if FCF_SelectDockFrame and hooksecurefunc then
        hooksecurefunc("FCF_SelectDockFrame", function()
            C_Timer.After(ChatterNatter.Constants.DELAY.REFRESH_SHORT, function()
                MinimalistMode:UpdateCustomTabBar()
                if ChatterNatter.ScrollIndicators and ChatterNatter.ScrollIndicators.RefreshAll then
                    ChatterNatter.ScrollIndicators:RefreshAll()
                end
                if ChatterNatter.ScrollToBottom and ChatterNatter.ScrollToBottom.RefreshAll then
                    ChatterNatter.ScrollToBottom:RefreshAll()
                end
            end)
        end)
    end

    -- UPDATE_CHAT_COLOR only exists in some client builds
    pcall(function()
        ChatterNatter:RegisterEventCallback("UPDATE_CHAT_COLOR", "MinimalistMode", function()
            C_Timer.After(ChatterNatter.Constants.DELAY.REFRESH_SHORT, function()
                MinimalistMode:UpdateCustomTabBar()
            end)
        end)
    end)

    ChatterNatter:RegisterEventCallback("CHAT_MSG_CHANNEL_NOTICE", "MinimalistMode", function()
        C_Timer.After(ChatterNatter.Constants.DELAY.REFRESH_SHORT, function()
            MinimalistMode:UpdateCustomTabBar()
        end)
    end)
end

function MinimalistMode:EnableMinimalistMode()
    self:CreateCustomTabBar()
    self:UpdateTabStripBackgrounds()
    self:HideChatFrameDecorations()
    self:AddChatFrameMargins()
    self:HideUIElements()
    self:SimplifyChatAppearance()
    self:HookTabAlerts()
    self:HookAlertFrameSystem()
end

function MinimalistMode:AddChatFrameMargins()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.FontStringContainer then
            if not cf.ChatterNatter_OriginalTop then
                local _, _, _, _, top = cf.FontStringContainer:GetPoint(1)
                cf.ChatterNatter_OriginalTop = top or 0
            end
            cf.FontStringContainer:ClearAllPoints()
            cf.FontStringContainer:SetPoint("TOPLEFT",     cf, "TOPLEFT",     0,  cf.ChatterNatter_OriginalTop - 26)
            cf.FontStringContainer:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 0, 0)
        end
    end
end

function MinimalistMode:RemoveChatFrameMargins()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.FontStringContainer and cf.ChatterNatter_OriginalTop then
            cf.FontStringContainer:ClearAllPoints()
            cf.FontStringContainer:SetPoint("TOPLEFT",     cf, "TOPLEFT",     0, cf.ChatterNatter_OriginalTop)
            cf.FontStringContainer:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 0, 0)
        end
    end
end

function MinimalistMode:HookAlertFrameSystem()
    if not AlertFrame or AlertFrame.ChatterNatterMinimalistSystemHooked then return end
    AlertFrame.ChatterNatterMinimalistSystemHooked = true
end

function MinimalistMode:HideChatFrameDecorations()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if not cf then break end

        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then
            hiddenElements["ChatFrame" .. i .. "Tab"] = tab:IsShown()
            if tab:GetNormalTexture()    then tab:GetNormalTexture():SetAlpha(0.5)    end
            if tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(0.7) end
            if not tab.ChatterNatter_OriginalAlpha then
                tab.ChatterNatter_OriginalAlpha = tab:GetAlpha()
            end
            tab:SetAlpha(1.0)
            tab:EnableMouse(true)
        end

        local resize = _G["ChatFrame" .. i .. "ResizeButton"]
        if resize then
            hiddenElements["ChatFrame" .. i .. "ResizeButton"] = resize:IsShown()
            resize:Hide()
            if not resize.ChatterNatterMinimalistHooked then
                resize:HookScript("OnShow", function(self)
                    if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                end)
                resize.ChatterNatterMinimalistHooked = true
            end
        end

        local btnFrame = _G["ChatFrame" .. i .. "ButtonFrame"]
        if btnFrame then
            hiddenElements["ChatFrame" .. i .. "ButtonFrame"] = btnFrame:IsShown()
            btnFrame:Hide()
            if not btnFrame.ChatterNatterMinimalistHooked then
                btnFrame:HookScript("OnShow", function(self)
                    if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                end)
                btnFrame.ChatterNatterMinimalistHooked = true
            end
        end

        local socialBtn = _G["ChatFrameSocialButton"] or cf.SocialButton
        if socialBtn then
            hiddenElements["ChatFrameSocialButton"] = socialBtn:IsShown()
            socialBtn:Hide()
            if not socialBtn.ChatterNatterMinimalistHooked then
                socialBtn:HookScript("OnShow", function(self)
                    if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                end)
                socialBtn.ChatterNatterMinimalistHooked = true
            end
        end

        for _, regionName in ipairs({ "SocialButton", "SocialIcon", "SocialRemoteCircle", "CommunitiesButton" }) do
            local region = cf[regionName]
            if region then
                local key = "ChatFrame" .. i .. regionName
                hiddenElements[key] = region:IsShown()
                region:Hide()
                if not region.ChatterNatterMinimalistHooked then
                    region:HookScript("OnShow", function(self)
                        if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                    end)
                    region.ChatterNatterMinimalistHooked = true
                end
            end
        end

        local editBox = _G["ChatFrame" .. i .. "EditBox"]
        if editBox then
            for _, part in ipairs({ "Left", "Mid", "Right" }) do
                local tex = _G["ChatFrame" .. i .. "EditBox" .. part]
                if tex then tex:Hide() end
            end
        end
    end
end

function MinimalistMode:HideUIElements()
    local toHide = {
        "GameTimeFrame",
        "QueueStatusMinimapButton",
        "QuickJoinToastButton",
        "QuickJoinRoleSelectionFrame",
        "ChatFrameChannelButton",
        "ChatFrameMenuButton",
        "ChatFrameToggleVoiceDeafenButton",
        "ChatFrameToggleVoiceMuteButton",
        "ChatFrameVoicePromoButton",
        "ChatFrameMixerOpenButton",
        "ChatFrameCommunitiesButton",
        "ChatFrameSocialButton",
        "ToastFrame",
        "ToastFrameManager",
        "BNToastFrame",
        "UIErrorsFrame",
        "AlertFrame",
        "AlertFrameHolder",
        "AchievementAlertFrame",  "AchievementAlertFrame1",  "AchievementAlertFrame2",
        "AchievementAlertFrame3", "AchievementAlertFrame4",  "AchievementAlertFrame5",
        "AchievementAlertFrame6", "AchievementAlertFrame7",  "AchievementAlertFrame8",
        "AchievementAlertFrame9", "AchievementAlertFrame10",
        "QuestAlertFrame",   "QuestAlertFrame1",   "QuestAlertFrame2",
        "QuestAlertFrame3",  "QuestAlertFrame4",   "QuestAlertFrame5",
        "CriteriaAlertFrame",  "CriteriaAlertFrame1",  "CriteriaAlertFrame2",
        "CriteriaAlertFrame3", "CriteriaAlertFrame4",  "CriteriaAlertFrame5",
        "GroupLootContainer",  "GroupLootContainer1",  "GroupLootContainer2",
        "GroupLootContainer3", "GroupLootContainer4",
        "VoiceChatPromptFrame",
        "VoiceChatPromptButton",
        "VoiceChatChannelActivatedNotification",
        "VoiceChatDeafenedNotification",
        "VoiceChatMutedNotification",
        "VoiceChatTranscriptionFrame",
        "VoiceChatHeadsetButton",
        "VoiceChatButton",
        "VoiceChatToggleButton",
        "VoiceChatToastManager",
        "VoiceChatNotificationFrame",
    }

    for _, frameName in ipairs(toHide) do
        local el = _G[frameName]
        if el then
            hiddenElements[frameName] = el:IsShown()
            el:Hide()
            if not el.ChatterNatterMinimalistHooked then
                el:HookScript("OnShow", function(self)
                    if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                end)
                el.ChatterNatterMinimalistHooked = true
            end
        end
    end

    if AlertFrame then
        AlertFrame:UnregisterAllEvents()
        AlertFrame:Hide()
        if not AlertFrame.ChatterNatterMinimalistHooked then
            AlertFrame:HookScript("OnShow", function(self)
                if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
            end)
            AlertFrame.ChatterNatterMinimalistHooked = true
        end
    end

    if UIErrorsFrame then
        UIErrorsFrame:UnregisterAllEvents()
        UIErrorsFrame:Hide()
        if not UIErrorsFrame.ChatterNatterMinimalistHooked then
            UIErrorsFrame:HookScript("OnShow", function(self)
                if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
            end)
            UIErrorsFrame.ChatterNatterMinimalistHooked = true
        end
    end
end

-- Returns true once per-frame buttons have been created.
function MinimalistMode:IsButtonBarVisible()
    return customTabBar == true
end

-- Create a settings cog and copy button parented directly to each chat frame.
-- Parenting to the frame means they move with it for free — no anchor management.
function MinimalistMode:CreateCustomTabBar()
    if customTabBar then return end
    customTabBar = true

    local BTN_SIZE = 18
    local GAP      = 2

    local function MakeButton(parent, tip, texture, onClick)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetSize(BTN_SIZE, BTN_SIZE)
        btn:SetFrameStrata("HIGH")
        btn:SetFrameLevel(600)
        btn:SetBackdrop({
            bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 8, edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        btn:SetBackdropColor(0.1, 0.1, 0.1, 0.85)
        btn:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.9)

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT",     3, -3)
        icon:SetPoint("BOTTOMRIGHT", -3, 3)
        icon:SetTexture(texture)

        btn:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(1, 0.82, 0, 1)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.9)
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function() pcall(onClick) end)
        return btn
    end

    local count = (NUM_CHAT_WINDOWS and NUM_CHAT_WINDOWS > 0) and NUM_CHAT_WINDOWS or 10
    for i = 1, count do
        local cf = _G["ChatFrame" .. i]
        if cf and not cf._cnButtonsCreated then
            cf._cnButtonsCreated = true

            local settingsBtn = MakeButton(cf, "ChatterNatter Settings",
                "Interface\\Buttons\\UI-OptionsButton",
                function()
                    if ChatterNatter.UI then ChatterNatter.UI:ToggleSettings() end
                end)
            settingsBtn:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -2, -2)
            cf._cnSettingsBtn = settingsBtn

            local copyBtn = MakeButton(cf, "Copy Chat",
                "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
                function()
                    if ChatterNatter.CopyFeature and ChatterNatter.CopyFeature.OpenForFrame then
                        ChatterNatter.CopyFeature:OpenForFrame(cf)
                    end
                end)
            copyBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -GAP, 0)
            cf._cnCopyBtn = copyBtn

            if not ChatterNatter:GetSetting("useCopyFeature") then
                copyBtn:Hide()
            end

            cf:HookScript("OnShow", function()
                if cf._cnSettingsBtn then cf._cnSettingsBtn:Show() end
                if cf._cnCopyBtn and ChatterNatter:GetSetting("useCopyFeature") then
                    cf._cnCopyBtn:Show()
                end
            end)
        end
    end

    self:PositionDefaultTabs()
    self:UpdateCustomTabBar()
end

function MinimalistMode:UpdateTabStripBackgrounds()
    -- Strip backgrounds above frames are gone; hide any stale ones from older sessions
    for i = 1, NUM_CHAT_WINDOWS do
        if tabStripBackgrounds[i] then tabStripBackgrounds[i]:Hide() end
    end
end

-- No-op: buttons are parented to their frames and move automatically.
function MinimalistMode:ReanchorTabBarToActiveFrame()
end

function MinimalistMode:PositionDefaultTabs()
    local active   = GetActiveChatFrame()
    local activeId = active and active.GetID and active:GetID()

    local skin       = ChatterNatter.Skins and ChatterNatter.Skins.GetCurrent and ChatterNatter.Skins:GetCurrent()
    local useFlatTabs = skin and skin.applyTab

    for i = 1, NUM_CHAT_WINDOWS do
        local cf  = _G["ChatFrame" .. i]
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if cf and tab and tab:IsShown() then
            tab:SetAlpha(1.0)
            tab:EnableMouse(true)
            tab:SetFrameLevel(cf:GetFrameLevel() + 10)

            if not useFlatTabs then
                if tab:GetNormalTexture()    then tab:GetNormalTexture():SetAlpha(1.0)    end
                if tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(1.0) end
            end

            local tabText = tab.Text or (tab.GetFontString and tab:GetFontString())
            if tabText then tabText:Show() end

            if ChatterNatter:GetSetting("enableMinimalistTabGlow") ~= false then
                if not tab.cnActiveGlow then
                    tab.cnActiveGlow = tab:CreateTexture(nil, "BACKGROUND", nil, -1)
                    tab.cnActiveGlow:SetPoint("TOPLEFT",     tab, "TOPLEFT",     -4,  2)
                    tab.cnActiveGlow:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT",  4, -2)
                    local r, g, b = GetSkinAccent()
                    tab.cnActiveGlow:SetColorTexture(r, g, b, GLOW_INTENSITY)
                    tab.cnActiveGlow:Hide()
                end
            elseif tab.cnActiveGlow then
                tab.cnActiveGlow:Hide()
            end

            if ChatterNatter.Skins and ChatterNatter.Skins.ApplyToTab then
                pcall(ChatterNatter.Skins.ApplyToTab, ChatterNatter.Skins, tab, (activeId and i == activeId) or false)
            end

            -- Custom tab colour applied last so it always wins over skins/defaults
            if ChatterNatterDB and ChatterNatterDB.tabColors then
                local c = ChatterNatterDB.tabColors[i]
                if c then
                    local tt = tab.Text or (tab.GetFontString and tab:GetFontString())
                    if tt then tt:SetTextColor(c.r, c.g, c.b) end
                end
            end
        end
    end
end

function MinimalistMode:UpdateCustomTabBar()
    if not customTabBar then return end

    self:UpdateTabStripBackgrounds()
    self:PositionDefaultTabs()

    local showCopy = ChatterNatter:GetSetting("useCopyFeature")
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and cf._cnCopyBtn then
            if showCopy then cf._cnCopyBtn:Show() else cf._cnCopyBtn:Hide() end
        end
    end

    local glowEnabled = ChatterNatter:GetSetting("enableMinimalistTabGlow") ~= false
    if glowEnabled then
        local active   = GetActiveChatFrame()
        local activeId = active and active.GetID and active:GetID()
        local r, g, b  = GetSkinAccent()
        for i = 1, NUM_CHAT_WINDOWS do
            local tab = _G["ChatFrame" .. i .. "Tab"]
            if tab and tab.cnActiveGlow then
                tab.cnActiveGlow:SetColorTexture(r, g, b, GLOW_INTENSITY)
                if activeId and i == activeId then
                    tab.cnActiveGlow:Show()
                else
                    tab.cnActiveGlow:Hide()
                end
            end
        end
    else
        for i = 1, NUM_CHAT_WINDOWS do
            local tab = _G["ChatFrame" .. i .. "Tab"]
            if tab and tab.cnActiveGlow then tab.cnActiveGlow:Hide() end
        end
    end
end

function MinimalistMode:HookTabAlerts()
    for i = 1, NUM_CHAT_WINDOWS do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab and not tab.ChatterNatter_AlertHooked and tab.glow then
            hooksecurefunc(tab.glow, "Show", function()
                C_Timer.After(0.1, function() MinimalistMode:UpdateCustomTabBar() end)
            end)
            hooksecurefunc(tab.glow, "Hide", function()
                C_Timer.After(0.1, function() MinimalistMode:UpdateCustomTabBar() end)
            end)
            tab.ChatterNatter_AlertHooked = true
        end
    end
end

function MinimalistMode:DestroyCustomTabBar()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf then
            if cf._cnSettingsBtn then cf._cnSettingsBtn:Hide() end
            if cf._cnCopyBtn     then cf._cnCopyBtn:Hide()     end
        end
    end
    for _, tex in pairs(tabStripBackgrounds) do
        if tex and tex.Hide then tex:Hide() end
    end
end

function MinimalistMode:SimplifyChatAppearance()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf then
            cf:SetAlpha(1)
            cf:SetFading(false)
        end
    end
end

function MinimalistMode:DisableMinimalistMode()
    self:RemoveChatFrameMargins()
    self:RestoreChatFrameDecorations()
    self:RestoreUIElements()
    self:RestoreChatAppearance()
    self:UnhookAlertFrameSystem()
    hiddenElements = {}
    -- Buttons stay visible permanently
    self:CreateCustomTabBar()
    self:UpdateCustomTabBar()
end

function MinimalistMode:UnhookAlertFrameSystem()
    if not AlertFrame or not AlertFrame.ChatterNatterMinimalistSystemHooked then return end
    AlertFrame.ChatterNatterMinimalistSystemHooked = nil
end

function MinimalistMode:RestoreChatFrameDecorations()
    for name, shown in pairs(hiddenElements) do
        local el = _G[name]
        if el and shown then el:Show() end
    end
    for i = 1, NUM_CHAT_WINDOWS do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then
            if tab.ChatterNatter_OriginalAlpha then
                tab:SetAlpha(tab.ChatterNatter_OriginalAlpha)
            end
            if tab:GetNormalTexture()    then tab:GetNormalTexture():SetAlpha(1)    end
            if tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(1) end

            local tabText = tab.Text or (tab.GetFontString and tab:GetFontString())
            if tabText and tab.ChatterNatter_OriginalTextAlpha ~= nil then
                tabText:SetAlpha(tab.ChatterNatter_OriginalTextAlpha)
            end
            if tab.cnMonogram   then tab.cnMonogram:Hide()  end
            if tab.cnActiveGlow then tab.cnActiveGlow:Hide() end
            if tab._cnOrigWidth and tab.SetWidth then
                pcall(tab.SetWidth, tab, tab._cnOrigWidth)
            end
        end
    end
end

function MinimalistMode:RestoreUIElements()
    for name, shown in pairs(hiddenElements) do
        local el = _G[name]
        if el then
            if el.ChatterNatterMinimalistHooked then
                el:SetScript("OnShow", nil)
                el.ChatterNatterMinimalistHooked = nil
            end
            if shown then el:Show() end
        end
    end

    if AlertFrame and AlertFrame.ChatterNatterMinimalistHooked then
        AlertFrame:SetScript("OnShow", nil)
        AlertFrame.ChatterNatterMinimalistHooked = nil
    end

    if UIErrorsFrame and UIErrorsFrame.ChatterNatterMinimalistHooked then
        UIErrorsFrame:SetScript("OnShow", nil)
        UIErrorsFrame.ChatterNatterMinimalistHooked = nil
        if UIErrorsFrame.RegisterEvent then
            UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
            UIErrorsFrame:RegisterEvent("UI_INFO_MESSAGE")
        end
    end
end

function MinimalistMode:RestoreChatAppearance()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf then
            cf:SetAlpha(1)
            cf:SetFading(true)
            cf:SetTimeVisible(120)
        end
    end
end

function MinimalistMode:RefreshAll()
    self:EnableMinimalistMode()
end
