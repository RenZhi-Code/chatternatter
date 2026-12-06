local addonName, ChatterNatter = ...
local MinimalistMode = {}
ChatterNatter:RegisterModule("MinimalistMode", MinimalistMode)

local hiddenElements     = {}
local originalAppearance = {}
local tabStripBackgrounds = {}
local customTabBar       = nil  -- true once per-frame buttons are created

local TAB_ACTIVE_COLOR = { r = 1.0, g = 0.82, b = 0.0 }

-- Retail 12.x / Forever: Blizzard's tabs, dock and text container are never
-- written to (they are part of the secure chat/whisper-window machinery).
-- Tab looks come from Modules/UI/TabOverlays.lua; the top margin is applied
-- to the display engine's own layer instead.
local SecureClient = ChatterNatter.IsSecureClient
local GLOW_INTENSITY   = 0.35

local function IsInCombat()
    return ChatterNatter.Performance:IsInCombatLockdown()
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

    if ChatterNatter.OnDockFrameSelected then
        ChatterNatter:OnDockFrameSelected(function()
            C_Timer.After(ChatterNatter.Constants.DELAY.REFRESH_SHORT, function()
                MinimalistMode:UpdateCustomTabBar()
                ChatterNatter.ScrollIndicators:RefreshAll()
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
    if ChatterNatter:GetSetting("enableMinimalistMode") == false then return end
    if not self.active then
        for i = 1, NUM_CHAT_WINDOWS do
            local cf = _G["ChatFrame" .. i]
            if cf then
                originalAppearance[cf] = {
                    alpha = cf:GetAlpha(), fading = cf:GetFading(), time = cf:GetTimeVisible(),
                }
            end
        end
    end
    self.active = true
    self:CreateCustomTabBar()
    self:UpdateTabStripBackgrounds()
    self:HideChatFrameDecorations()
    self:AddChatFrameMargins()
    self:HideUIElements()
    self:SimplifyChatAppearance()
    self:HookTabAlerts()
    self:HookAlertFrameSystem()
    self:UpdateCustomTabBar()
end

function MinimalistMode:AddChatFrameMargins()
    if SecureClient() then
        -- Room for the cog/copy buttons on our own text layer only.
        if ChatterNatter.DisplayEngine and ChatterNatter.DisplayEngine.SetTopInset then
            ChatterNatter.DisplayEngine:SetTopInset(26)
        end
        return
    end
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.FontStringContainer then
            if not ChatterNatter.GetMark(cf, "ChatterNatter_OriginalTop") then
                local _, _, _, _, top = cf.FontStringContainer:GetPoint(1)
                ChatterNatter.SetMark(cf, "ChatterNatter_OriginalTop", top or 0)
            end
            cf.FontStringContainer:ClearAllPoints()
            cf.FontStringContainer:SetPoint("TOPLEFT",     cf, "TOPLEFT",     0,  ChatterNatter.GetMark(cf, "ChatterNatter_OriginalTop") - 26)
            cf.FontStringContainer:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 0, 0)
        end
    end
end

function MinimalistMode:RemoveChatFrameMargins()
    if SecureClient() then
        if ChatterNatter.DisplayEngine and ChatterNatter.DisplayEngine.SetTopInset then
            ChatterNatter.DisplayEngine:SetTopInset(0)
        end
        return
    end
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.FontStringContainer and ChatterNatter.GetMark(cf, "ChatterNatter_OriginalTop") then
            cf.FontStringContainer:ClearAllPoints()
            cf.FontStringContainer:SetPoint("TOPLEFT",     cf, "TOPLEFT",     0, ChatterNatter.GetMark(cf, "ChatterNatter_OriginalTop"))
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

        local tab = (not SecureClient()) and _G["ChatFrame" .. i .. "Tab"]
        if tab then
            local key = "ChatFrame" .. i .. "Tab"
            if hiddenElements[key] == nil then hiddenElements[key] = tab:IsShown() end
            if tab:GetNormalTexture()    then tab:GetNormalTexture():SetAlpha(0.5)    end
            if tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(0.7) end
            if not ChatterNatter.GetMark(tab, "ChatterNatter_OriginalAlpha") then
                ChatterNatter.SetMark(tab, "ChatterNatter_OriginalAlpha", tab:GetAlpha())
            end
            tab:SetAlpha(1.0)
            tab:EnableMouse(true)
        end

        local resize = _G["ChatFrame" .. i .. "ResizeButton"]
        if resize then
            local key = "ChatFrame" .. i .. "ResizeButton"
            if hiddenElements[key] == nil then hiddenElements[key] = resize:IsShown() end
            resize:Hide()
            if not ChatterNatter.GetMark(resize, "ChatterNatterMinimalistHooked") then
                resize:HookScript("OnShow", function(self)
                    if ChatterNatter:GetSetting("enableMinimalistMode") then self:Hide() end
                end)
                ChatterNatter.SetMark(resize, "ChatterNatterMinimalistHooked", true)
            end
        end

        -- Side buttons (ButtonFrame, social/channel/menu) are handled by
        -- ApplyChatButtons so they can be shown again from settings.

        local editBox = _G["ChatFrame" .. i .. "EditBox"]
        if editBox then
            for _, part in ipairs({ "Left", "Mid", "Right" }) do
                local tex = _G["ChatFrame" .. i .. "EditBox" .. part]
                if tex then
                    local key = "ChatFrame" .. i .. "EditBox" .. part
                    if hiddenElements[key] == nil then hiddenElements[key] = tex:IsShown() end
                    tex:Hide()
                end
            end
        end
    end
end

-- Only the chat frame's own side buttons are ever hidden, and only while
-- "hideChatButtons" is on. Earlier versions also hid UIErrorsFrame (the
-- "Inventory is full" / quest progress text), AlertFrame (achievement and
-- loot toasts), the LFG queue eye, the calendar button and Battle.net
-- toasts; none of those are chat and they are no longer touched.
local CHAT_SIDE_BUTTONS = {
    "QuickJoinToastButton",
    "ChatFrameChannelButton",
    "ChatFrameMenuButton",
    "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton",
    "ChatFrameVoicePromoButton",
    "ChatFrameMixerOpenButton",
    "ChatFrameCommunitiesButton",
    "ChatFrameSocialButton",
}

local function HideChatButtons()
    return ChatterNatter:GetSetting("enableMinimalistMode") ~= false
        and ChatterNatter:GetSetting("hideChatButtons") ~= false
end
MinimalistMode.HideChatButtons = HideChatButtons

-- Hide `el` now and keep it hidden while the setting is on. Its shown state
-- from before we first touched it is remembered so it can be put back.
local origShown = {}
local function SuppressElement(key, el)
    if origShown[key] == nil then origShown[key] = el:IsShown() end
    el:Hide()
    if not ChatterNatter.GetMark(el, "ChatterNatterButtonsHooked") then
        el:HookScript("OnShow", function(self)
            if HideChatButtons() then self:Hide() end
        end)
        ChatterNatter.SetMark(el, "ChatterNatterButtonsHooked", true)
    end
end

local function RestoreElement(key, el)
    if origShown[key] then el:Show() end
end

local function ForEachChatButton(fn)
    for _, name in ipairs(CHAT_SIDE_BUTTONS) do
        local el = _G[name]
        if el and el.Hide then fn(name, el) end
    end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local btnFrame = _G["ChatFrame" .. i .. "ButtonFrame"]
        if btnFrame then fn("ChatFrame" .. i .. "ButtonFrame", btnFrame) end
        local cf = _G["ChatFrame" .. i]
        if cf then
            for _, regionName in ipairs({ "SocialButton", "SocialIcon", "SocialRemoteCircle", "CommunitiesButton" }) do
                local region = cf[regionName]
                if region and region.Hide then fn("ChatFrame" .. i .. regionName, region) end
            end
        end
    end
end

-- Apply the "hideChatButtons" setting (called on load and from settings).
function MinimalistMode:ApplyChatButtons()
    if HideChatButtons() then
        ForEachChatButton(SuppressElement)
    else
        ForEachChatButton(RestoreElement)
    end
end

function MinimalistMode:HideUIElements()
    self:ApplyChatButtons()
end

-- Create a settings cog and copy button parented directly to each chat frame.
-- Parenting to the frame means they move with it for free - no anchor management.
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
        if cf and not ChatterNatter.GetMark(cf, "_cnButtonsCreated") then
            ChatterNatter.SetMark(cf, "_cnButtonsCreated", true)

            local settingsBtn = MakeButton(cf, "ChatterNatter Settings",
                "Interface\\Buttons\\UI-OptionsButton",
                function()
                    if ChatterNatter.UI then ChatterNatter.UI:ToggleSettings() end
                end)
            settingsBtn:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -2, -2)
            ChatterNatter.SetMark(cf, "_cnSettingsBtn", settingsBtn)

            local copyBtn = MakeButton(cf, "Copy Chat",
                "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
                function()
                    if ChatterNatter.CopyFeature and ChatterNatter.CopyFeature.OpenForFrame then
                        ChatterNatter.CopyFeature:OpenForFrame(cf)
                    end
                end)
            copyBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -GAP, 0)
            ChatterNatter.SetMark(cf, "_cnCopyBtn", copyBtn)

            if not ChatterNatter:GetSetting("useCopyFeature") then
                copyBtn:Hide()
            end

            cf:HookScript("OnShow", function()
                if ChatterNatter:GetSetting("enableMinimalistMode") == false then return end
                if ChatterNatter.GetMark(cf, "_cnSettingsBtn") then ChatterNatter.GetMark(cf, "_cnSettingsBtn"):Show() end
                if ChatterNatter.GetMark(cf, "_cnCopyBtn") and ChatterNatter:GetSetting("useCopyFeature") then
                    ChatterNatter.GetMark(cf, "_cnCopyBtn"):Show()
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

function MinimalistMode:PositionDefaultTabs()
    if SecureClient() then return end -- TabOverlays draws tabs there
    local active   = GetActiveChatFrame()
    local activeId = active and active.GetID and active:GetID()

    local skin       = ChatterNatter.Skins:GetCurrent()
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
    if ChatterNatter:GetSetting("enableMinimalistMode") == false then return end
    if not customTabBar then return end

    self:UpdateTabStripBackgrounds()
    self:PositionDefaultTabs()

    local showCopy = ChatterNatter:GetSetting("useCopyFeature")
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf and ChatterNatter.GetMark(cf, "_cnSettingsBtn") then
            ChatterNatter.GetMark(cf, "_cnSettingsBtn"):Show()
        end
        if cf and ChatterNatter.GetMark(cf, "_cnCopyBtn") then
            if showCopy then ChatterNatter.GetMark(cf, "_cnCopyBtn"):Show() else ChatterNatter.GetMark(cf, "_cnCopyBtn"):Hide() end
        end
    end

    local glowEnabled = ChatterNatter:GetSetting("enableMinimalistTabGlow") ~= false
    if SecureClient() then
        -- glow is drawn by TabOverlays
    elseif glowEnabled then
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
    if SecureClient() then return end -- TabOverlays reads the flash itself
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

function MinimalistMode:SimplifyChatAppearance()
    for i = 1, NUM_CHAT_WINDOWS do
        local cf = _G["ChatFrame" .. i]
        if cf then
            cf:SetAlpha(1)
            cf:SetFading(false)
        end
    end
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
    if SecureClient() then return end
    for i = 1, NUM_CHAT_WINDOWS do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then
            if ChatterNatter.GetMark(tab, "ChatterNatter_OriginalAlpha") then
                tab:SetAlpha(ChatterNatter.GetMark(tab, "ChatterNatter_OriginalAlpha"))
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
        -- Our OnShow hooks (HookScript) stay: they check the setting and do
        -- nothing once minimalist mode is off. Clearing them with
        -- SetScript("OnShow", nil) used to wipe Blizzard's own OnShow too.
        if el and shown then el:Show() end
    end

    ForEachChatButton(RestoreElement)
end

function MinimalistMode:RestoreChatAppearance()
    for cf, original in pairs(originalAppearance) do
        cf:SetAlpha(original.alpha)
        cf:SetFading(original.fading)
        cf:SetTimeVisible(original.time)
    end
    wipe(originalAppearance)
end

function MinimalistMode:RefreshAll()
    if ChatterNatter:GetSetting("enableMinimalistMode") ~= false then
        self:EnableMinimalistMode()
    elseif self.active then
        self.active = false
        self:RemoveChatFrameMargins()
        self:RestoreChatFrameDecorations()
        self:RestoreUIElements()
        self:RestoreChatAppearance()
        wipe(hiddenElements)
        for i = 1, NUM_CHAT_WINDOWS do
            local cf = _G["ChatFrame" .. i]
            if cf then
                for _, key in ipairs({ "_cnSettingsBtn", "_cnCopyBtn" }) do
                    local button = ChatterNatter.GetMark(cf, key)
                    if button then button:Hide() end
                end
            end
        end
    end
end
