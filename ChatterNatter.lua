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
    
    -- Build a font size range centered on the user's chosen size
    -- so Blizzard's font size dropdown (Ctrl+scroll) still offers useful steps
    CHAT_FONT_HEIGHTS = {}
    local baseSize = math.max(8, fontSize - 4)
    for i = 1, 16 do
        CHAT_FONT_HEIGHTS[i] = baseSize + (i - 1)
    end

    local opacity = tonumber(s.opacity or 30)
    local alpha = math.max(0, math.min(1, opacity / 100))

    addon.chatBG = addon.chatBG or {}

    for i = 1, NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame" .. i]
        if frame then
            frame:SetFontObject(self.chatFont)
            frame:SetFont(fontPath, fontSize, fontStyle)
            local editBox = _G["ChatFrame" .. i .. "EditBox"]
            if editBox then
                editBox:SetFontObject(self.chatFont)
            end
            FCF_SetChatWindowFontSize(nil, frame, fontSize)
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

            addon.chatBG[i]:SetColorTexture(0, 0, 0, alpha)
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

local function RefreshDockTabTextStyles()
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
        local function AnchorFrame(f)
            if not f or not ChatFrame1 or f == ChatFrame1 then return end
            if f._cnAnchorGuard then return end
            f._cnAnchorGuard = true
            f:ClearAllPoints()
            f:SetAllPoints(ChatFrame1)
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
        hooksecurefunc("FCF_SelectDockFrame", function(chatFrame)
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
        if frame and not frame._chatterNatterTooltipHooked then
            frame:SetHyperlinksEnabled(true)
            frame:HookScript("OnHyperlinkEnter", function(self, link)
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                GameTooltip:SetHyperlink(link)
                GameTooltip:Show()
            end)
            frame:HookScript("OnHyperlinkLeave", function()
                GameTooltip:Hide()
            end)
            frame._chatterNatterTooltipHooked = true
        end
    end
end

function addon:ApplyInputBoxPosition()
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


function addon:SetupChatMessageFilters()
    if self.messageFilterInitialized then return end

    -- Patch 12.0+: message event filters run in Blizzard's chat path and taint the stack,
    -- causing "table index is secret" / "string conversion on a secret" errors. Skip the filter.
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        self.messageFilterInitialized = true
        return
    end

    local red = "|cffff0000"
    local reset = "|r"

    local function LootMessageFilter(self, event, msg, ...)
        local itemLink = msg:match("You receive loot: (.+)")
        if itemLink then
            return false, red .. "LOOT: " .. reset .. itemLink, ...
        end
        return false
    end

    ChatFrame_AddMessageEventFilter("CHAT_MSG_LOOT", LootMessageFilter)

    self.messageFilterInitialized = true
end

-- Register player name highlighting with modular system
if ChatterNatter and ChatterNatter.RegisterAddMessageProcessor then
    -- Priority 1: strip color codes from inside |h[...]|h display names first,
    -- so WoW's hyperlink renderer can parse them correctly.
    ChatterNatter:RegisterAddMessageProcessor("SanitizePlayerLinks", function(text)
        if addon.SanitizePlayerLinks then
            return addon.SanitizePlayerLinks(text)
        end
        return text
    end, 11)

    ChatterNatter:RegisterAddMessageProcessor("PlayerNameColors", function(text)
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
