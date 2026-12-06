local addonName, addon = ...

-- Legacy compatibility: Ensure addon namespace exists
if not ChatterNatter then
    ChatterNatter = addon or {}
end

local function GetSettings()
    -- Use new modular system if available
    if ChatterNatter and ChatterNatter.GetSetting then
        return {
            font = ChatterNatter:GetSetting("font") or "Friz Quadrata",
            fontSize = ChatterNatter:GetSetting("fontSize") or 14,
            chatTabFontSize = ChatterNatter:GetSetting("chatTabFontSize") or 12,
            fontStyle = ChatterNatter:GetSetting("fontStyle") or "NONE",
            showTimestamps = ChatterNatter:GetSetting("showTimestamps"),
            timestampFormat = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]",
            tagStyle = ChatterNatter:GetSetting("tagStyle") or "Default",
            opacity = ChatterNatter:GetSetting("opacity") or 30,
            inputBoxOnTop = ChatterNatter:GetSetting("inputBoxOnTop"),
        }
    end
    -- Fallback to old system
    return ChatterNatter_Settings or addon.DEFAULTS
end

function addon:ApplyChatStyle()
    local s = GetSettings()
    local fontName = s.font or "Friz Quadrata"
    local fontSize = tonumber(s.fontSize) or 14
    local fontStyle = s.fontStyle or ""
    if fontStyle == "NONE" then fontStyle = "" end

    -- Use MediaManager if available
    local fontPath
    if ChatterNatter and ChatterNatter.MediaManager then
        fontPath = ChatterNatter.MediaManager:GetFont(fontName)
    end

    if not fontPath then
        fontPath = addon.fontPathMap and addon.fontPathMap[fontName] or "Fonts\\FRIZQT__.TTF"
    end

    if not fontPath or fontPath == "" then
        fontPath = "Fonts\\FRIZQT__.TTF"
    end

    if not self.chatFont then
        self.chatFont = CreateFont("ChatterNatterChatFont")
    end

    self.chatFont:SetFont(fontPath, fontSize, fontStyle)

    local secureClient = ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()

    -- Build a font size range centered on the user's chosen size
    -- so Blizzard's font size dropdown (Ctrl+scroll) still offers useful steps.
    -- Not on Retail/Forever: that global feeds Blizzard's secure tab menu.
    if not secureClient then
        CHAT_FONT_HEIGHTS = {}
        local baseSize = math.max(8, fontSize - 4)
        for i = 1, 16 do
            CHAT_FONT_HEIGHTS[i] = baseSize + (i - 1)
        end
    end

    local opacity = tonumber(s.opacity or 30)
    local alpha = math.max(0, math.min(1, opacity / 100))

    addon.chatBG = addon.chatBG or {}

    for i = 1, NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame" .. i]
        if frame then
            -- Font family (script fallbacks for CJK) where the client has it.
            local mm = ChatterNatter.MediaManager
            local usedFamily = mm and mm.ApplyChatFont and mm:ApplyChatFont(frame, fontPath, fontSize, fontStyle)
            if not usedFamily then
                frame:SetFontObject(self.chatFont)
                frame:SetFont(fontPath, fontSize, fontStyle)
            end
            local editBox = _G["ChatFrame" .. i .. "EditBox"]
            if editBox then
                editBox:SetFontObject(self.chatFont)
            end
            -- FCF_* calls from addon code taint the dock on Retail/Forever.
            if FCF_SetChatWindowFontSize and not secureClient then
                pcall(FCF_SetChatWindowFontSize, nil, frame, fontSize)
            end
            frame:SetHyperlinksEnabled(true)

            local blizzBG = _G["ChatFrame" .. i .. "Background"]
            if blizzBG then
                blizzBG:Hide()
                blizzBG:SetAlpha(0)
            end

            if not addon.chatBG[i] then
                addon.chatBG[i] = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
                addon.chatBG[i]:SetPoint("TOPLEFT")
                addon.chatBG[i]:SetPoint("BOTTOMRIGHT")
            end

            if ChatterNatter.Skins and ChatterNatter.Skins.PaintFill then
                pcall(ChatterNatter.Skins.PaintFill, ChatterNatter.Skins, addon.chatBG[i], alpha)
            else
                addon.chatBG[i]:SetColorTexture(0, 0, 0, alpha)
            end
            addon.chatBG[i]:Show()

            for _, suffix in ipairs({
                "TopTexture", "BottomTexture", "LeftTexture", "RightTexture",
                "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture"
            }) do
                local tex = _G["ChatFrame" .. i .. suffix]
                if tex then tex:Hide() end
            end
        end
    end

end

local function GetTabText(tab, index)
    return _G["ChatFrame"..index.."TabText"] or (tab and tab.Text) or (tab and tab.GetFontString and tab:GetFontString())
end

local function ApplyTabFont(tab, tabText)
    if not tabText then return end

    local fontSize = tonumber(ChatterNatter and ChatterNatter.GetSetting and ChatterNatter:GetSetting("chatTabFontSize")) or 12
    fontSize = math.max(8, math.min(24, fontSize))
    local fontFlags = "OUTLINE"

    local fontPath = "Fonts\\FRIZQT__.TTF"
    if GameFontNormal and GameFontNormal.GetFont then
        local ok, path = pcall(GameFontNormal.GetFont, GameFontNormal)
        if ok and path and path ~= "" then
            fontPath = path
        end
    elseif tabText.GetFont then
        local ok, path = pcall(tabText.GetFont, tabText)
        if ok and path and path ~= "" then
            fontPath = path
        end
    end

    local applied = false
    if tabText.SetFont then
        local ok, result = pcall(tabText.SetFont, tabText, fontPath, fontSize, fontFlags)
        applied = ok and result ~= false
        if not applied then
            ok, result = pcall(tabText.SetFont, tabText, "Fonts\\FRIZQT__.TTF", fontSize, fontFlags)
            applied = ok and result ~= false
        end
    end
    if tabText.SetHeight then
        tabText:SetHeight(fontSize + 6)
    end
    if tabText.SetShadowOffset then
        tabText:SetShadowOffset(1, -1)
    end

    if applied and tab and tab.SetWidth and tabText.GetStringWidth then
        local ok, textWidth = pcall(tabText.GetStringWidth, tabText)
        if ok and textWidth and textWidth > 0 then
            tab:SetWidth(math.max(44, textWidth + 28))
        end
    end
end

local function GetActiveChatFrameId()
    local active
    if FCF_GetCurrentChatFrame then
        active = FCF_GetCurrentChatFrame()
    end
    active = active or SELECTED_DOCK_FRAME or SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME or ChatFrame1
    if active and active.GetID then
        return active:GetID()
    end
    return nil
end

-- Retail 12.x / Forever: tabs and the dock are never written to (see
-- Modules/UI/TabOverlays.lua); the overlays provide the look instead.
local function HandsOffTabs()
    return ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()
end

local function RefreshDockTabTextStyles()
    if HandsOffTabs() then return end
    local activeId = GetActiveChatFrameId()
    for i = 1, NUM_CHAT_WINDOWS do
        local tab = _G["ChatFrame"..i.."Tab"]
        local tabText = GetTabText(tab, i)
        if tab and tabText then
            ApplyTabFont(tab, tabText)
            local isActive = (activeId ~= nil and i == activeId) or false
            local hasUnread = (not isActive) and (tab.hasUnread == true)
            if isActive then
                tabText:SetTextColor(1, 0.82, 0)
                tabText:SetAlpha(1)
                tab:SetAlpha(1)
            elseif hasUnread then
                tabText:SetTextColor(1.0, 1.0, 0.0)
                tabText:SetAlpha(1)
                tab:SetAlpha(1)
            else
                tabText:SetTextColor(0.78, 0.78, 0.78)
                tabText:SetAlpha(0.75)
                tab:SetAlpha(0.75)
            end
        end
    end
end

function addon:EnableTabStyle()
    -- Also skips re-anchoring docked windows: Blizzard's dock positions them.
    if HandsOffTabs() then return end
    for i = 1, NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame"..i]
        local tab = _G["ChatFrame"..i.."Tab"]
        local tabText = GetTabText(tab, i)

        if frame and tab and tabText then
            -- Use FrameUtils for safe texture clearing
            if ChatterNatter.FrameUtils then
                ChatterNatter.FrameUtils:SafeSetNormalTexture(tab, "")
                pcall(function() tab:SetHighlightTexture("") end)
                pcall(function() tab:SetPushedTexture("") end)
                pcall(function() tab:SetDisabledTexture("") end)
            else
                -- Fallback
                pcall(function() tab:SetHighlightTexture("") end)
                pcall(function() tab:SetNormalTexture("") end)
                pcall(function() tab:SetPushedTexture("") end)
                pcall(function() tab:SetDisabledTexture("") end)
            end

            for j = 1, tab:GetNumRegions() do
                local region = select(j, tab:GetRegions())
                if region and region:GetObjectType() == "Texture" then
                    region:Hide()
                end
            end

            -- Do NOT modify tab height, strata, or level - these are managed by
            -- Blizzard's dock system. Changing them breaks docked frame positioning,
            -- causing Guild/Party content to appear outside the chat frame.
            tab:EnableMouse(true)

            ApplyTabFont(tab, tabText)

            tab:SetAlpha(1)
            tabText:SetAlpha(1)

            -- Guard against hook stacking: only add hooks once per tab
            if not tab._chatterNatterTabHooked then
                tab:HookScript("OnEnter", function()
                    tab:SetAlpha(1)
                    tabText:SetAlpha(1)
                end)
                tab:HookScript("OnLeave", function()
                    RefreshDockTabTextStyles()
                end)
                tab._chatterNatterTabHooked = true
            end
        end
    end

    -- Guard against hook stacking: only set up dock hooks once
    if not addon._dockHooksInitialized then
        -- Helper: anchor a single non-primary frame to ChatFrame1
        local IsCombatLogFrame = addon.FrameUtils.IsCombatLog

        local function AnchorFrame(f)
            if not f or not ChatFrame1 or f == ChatFrame1 then return end
            if f._cnAnchorGuard then return end
            -- Only windows docked with General. A popped-out (floating)
            -- window has its own position and must not be pulled back.
            if not f.isDocked then return end
            f._cnAnchorGuard = true
            f:ClearAllPoints()
            if IsCombatLogFrame(f) then
                -- The combat log's filter bar ("My actions", "What happened
                -- to me?") sits directly ABOVE the combat log frame. Blizzard
                -- keeps the frame's top lowered by the bar's height so the
                -- bar fits inside the chat area; matching ChatFrame1 exactly
                -- pushed the bar up over the tab row and blocked the tabs.
                local bar = _G.CombatLogQuickButtonFrame_Custom
                local barH = (bar and bar.GetHeight and bar:GetHeight()) or 0
                if barH <= 0 then barH = 24 end
                f:SetPoint("TOPLEFT", ChatFrame1, "TOPLEFT", 0, -barH)
                f:SetPoint("BOTTOMRIGHT", ChatFrame1, "BOTTOMRIGHT", 0, 0)
            else
                f:SetAllPoints(ChatFrame1)
            end
            -- Tell WoW's C code NOT to save/restore this frame's position.
            -- Without this, SetMovable + StopMovingOrSizing sets UserPlaced=true,
            -- and WoW's internal C code restores the saved position on Show(),
            -- which can't be intercepted from Lua.
            pcall(f.SetUserPlaced, f, false)
            pcall(f.SetMovable, f, false)
            f._cnAnchorGuard = false
        end

        -- Anchor all non-primary frames
        local function AnchorAllDockedFrames()
            if not ChatFrame1 then return end
            for j = 2, NUM_CHAT_WINDOWS do
                local f = _G["ChatFrame"..j]
                if f then
                    AnchorFrame(f)
                end
            end
        end

        -- Hook FCF_SelectDockFrame to reset tab alpha and re-anchor
        ChatterNatter:OnDockFrameSelected(function(chatFrame)
            AnchorAllDockedFrames()
            RefreshDockTabTextStyles()
            -- Use a ticker to repeatedly enforce anchoring for 0.5s.
            -- Blizzard's dock system may defer repositioning via C code
            -- that runs after our hook; the ticker outlasts it.
            if addon._anchorTicker then
                addon._anchorTicker:Cancel()
            end
            addon._anchorTicker = C_Timer.NewTicker(0.05, function()
                AnchorAllDockedFrames()
            end, 10)
        end)

        -- Anchor on startup after Blizzard's layout settles
        C_Timer.After(1, function() AnchorAllDockedFrames() end)
        C_Timer.After(3, function() AnchorAllDockedFrames() end)

        addon._dockHooksInitialized = true
    end

    RefreshDockTabTextStyles()
end

function addon:HookTooltips()
    for i = 1, NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame"..i]
        if frame and not ChatterNatter.GetMark(frame, "_chatterNatterTooltipHooked") then
            frame:SetHyperlinksEnabled(true)
            -- The single hover-tooltip hook for chat frames. Links:ShowTooltip
            -- filters out link types that open windows (e.g. profession links).
            frame:HookScript("OnHyperlinkEnter", function(self, link)
                ChatterNatter.Links:ShowTooltip(self, link)
            end)
            frame:HookScript("OnHyperlinkLeave", function(self)
                if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            ChatterNatter.SetMark(frame, "_chatterNatterTooltipHooked", true)
        end
    end
end

function addon:ApplyInputBoxPosition()
    -- Modules/UI/EditBoxStyle.lua owns position, size and look.
    local ebs = ChatterNatter and ChatterNatter.EditBoxStyle
    if ebs and ebs.Apply then
        ebs:Apply()
        return
    end
    local s = GetSettings()
    for i = 1, NUM_CHAT_WINDOWS do
        local f = _G["ChatFrame"..i]
        local eb = _G["ChatFrame"..i.."EditBox"]
        if f and eb then
            eb:ClearAllPoints()
            if s.inputBoxOnTop then
                eb:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
                eb:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 4)
            else
                eb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
                eb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
            end
        end
    end
end

-- Patch 12+: guard the individual value rather than disabling the filter.
-- A secret msg is passed straight through untouched (secret check comes before
-- any type()/string op); only a plain string is matched against. Returning
-- plain `false` leaves the message unmodified.
local function LootMessageFilter(self, event, msg, ...)
    if ChatterNatter.IsSecret(msg) then
        return false
    end
    if type(msg) ~= "string" then
        return false
    end
    -- Only for ChatterNatter's own style: with "Blizzard (unchanged)",
    -- "Blizzard wording + prefix" or "Custom" the loot line must not be
    -- rewritten here (Settings > Loot / Currency > Message style).
    local lc = ChatterNatter.LootCurrencyCustomizer
    if lc and lc.GetStyle and lc:GetStyle() ~= "chatternatter" then
        return false
    end

    local itemLink = msg:match("You receive loot: (.+)")
    if itemLink then
        return false, "|cffff0000LOOT: |r" .. itemLink, ...
    end
    return false
end

-- Add or remove the loot filter for the current context. On Midnight-engine
-- clients (Retail/Forever) it is only registered outside group instances, so
-- instance chat stays fully Blizzard-owned.
function addon:UpdateLootMessageFilter()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
        or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter)
        or ChatFrame_RemoveMessageEventFilter
    if not addFilter then return end

    local restricted = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted()
    -- With the display engine running, the Loot/Currency customizer renders
    -- loot lines itself; this simpler filter would rewrite them first.
    local engine = ChatterNatter.DisplayEngine
    local engineOn = engine and engine.ShouldBeActive and engine:ShouldBeActive()
    if removeFilter then
        pcall(removeFilter, "CHAT_MSG_LOOT", LootMessageFilter)
    end
    if not restricted and not engineOn then
        pcall(addFilter, "CHAT_MSG_LOOT", LootMessageFilter)
    end
end

function addon:SetupChatMessageFilters()
    if self.messageFilterInitialized then return end
    self.messageFilterInitialized = true

    self:UpdateLootMessageFilter()
    if ChatterNatter.OnChatRestrictionChanged then
        ChatterNatter:OnChatRestrictionChanged(function()
            addon:UpdateLootMessageFilter()
        end)
    end
end

-- Register player name highlighting with modular system
if ChatterNatter and ChatterNatter.RegisterAddMessageProcessor then
    -- Priority 1: strip color codes from inside |h[...]|h display names first,
    -- so WoW's hyperlink renderer can parse them correctly.
    -- Midnight-engine clients (Retail 12.x / Forever): Blizzard class-colours
    -- the name INSIDE the player link itself (see PlayerNameColors.lua), so
    -- both processors stand down there - SanitizePlayerLinks would strip
    -- those colours, and HighlightPlayerNames' link pattern does not match
    -- the 12.x link format.
    local function SecureClient()
        return ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()
    end

    ChatterNatter:RegisterAddMessageProcessor("SanitizePlayerLinks", function(text)
        if SecureClient() then return text end
        if addon.SanitizePlayerLinks then
            return addon.SanitizePlayerLinks(text)
        end
        return text
    end, 11)

    ChatterNatter:RegisterAddMessageProcessor("PlayerNameColors", function(text)
        if SecureClient() then return text end
        if addon.HighlightPlayerNames then
            return addon.HighlightPlayerNames(text)
        end
        return text
    end, 20)

    -- Register tag styling processor (only if channel abbreviations are disabled)
    ChatterNatter:RegisterAddMessageProcessor("ChannelTags", function(text)
        local s = GetSettings()
        -- Only apply tag styling if channel abbreviations are disabled
        -- Channel abbreviations module handles its own formatting
        local useAbbrev = ChatterNatter:GetSetting("useChannelAbbreviations")
        if not useAbbrev and s.tagStyle and s.tagStyle ~= "Default" and addon.ReplaceChannelTags then
            return addon.ReplaceChannelTags(text)
        end
        return text
    end, 15)
end

function addon:RefreshAll()
    self:ApplyChatStyle()
    self:EnableTabStyle()
    self:HookTooltips()
    self:ApplyInputBoxPosition()
    self:SetupChatMessageFilters()
    for i = 1, NUM_CHAT_WINDOWS do
        -- (timestamp hooks handled by Modules/Chat/Timestamps.lua)
    end

    -- Refresh modular system if available
    if ChatterNatter and ChatterNatter.RefreshChatFrames then
        ChatterNatter:RefreshChatFrames()
    end

    -- Also refresh all registered modules (e.g. MinimalistMode)
    -- so they can re-apply their own settings after our changes above
    if ChatterNatter and ChatterNatter.modules then
        for name, module in pairs(ChatterNatter.modules) do
            if module.RefreshAll and type(module.RefreshAll) == "function" then
                pcall(module.RefreshAll, module)
            end
        end
    end
end

do
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:SetScript("OnEvent", function(_, event, arg1)
        if event == "ADDON_LOADED" and arg1 == addonName then
            if not ChatterNatter_Settings then
                ChatterNatter_Settings = {}
            end
            if not ChatterNatter or not ChatterNatter.eventFrame then
                addon:RefreshAll()
            end
        end
    end)
end
