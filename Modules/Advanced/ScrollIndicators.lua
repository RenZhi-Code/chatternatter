local addonName, ChatterNatter = ...

--- Scroll Indicators Module
-- Shows indicator when new messages arrive while scrolled up

local ScrollIndicators = {}
ChatterNatter:RegisterModule("ScrollIndicators", ScrollIndicators)

-- Store indicator frames for each chat frame
local indicators = {}

function ScrollIndicators:Initialize()
    self:RefreshAll()

    -- Subscribe to chat frame monitor instead of creating own event frame
    if ChatterNatter.ChatFrameMonitor then
        ChatterNatter.ChatFrameMonitor:Subscribe("ScrollIndicators", function()
            if ChatterNatter:GetSetting("enableScrollIndicators") then
                ScrollIndicators:RefreshAll()
            end
        end, ChatterNatter.Constants.DELAY.REFRESH_MEDIUM)
    end
end

function ScrollIndicators:EnableScrollIndicators()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame and not indicators[i] then
            self:CreateIndicator(chatFrame, i)
            self:HookScrollEvents(chatFrame, i)
        end
    end
end

function ScrollIndicators:CreateIndicator(chatFrame, frameIndex)
    -- Create indicator button
    local indicator = CreateFrame("Button", "ChatterNatterScrollIndicator" .. frameIndex, chatFrame)
    indicator:SetSize(150, 24)
    
    -- Use FrameUtils for proper anchoring
    if ChatterNatter.FrameUtils then
        ChatterNatter.FrameUtils:AnchorToChatFrame(indicator, chatFrame, "BOTTOM", "BOTTOM", 0, 5, ChatterNatter.Constants.FRAME_LEVEL.INDICATOR)
    else
        -- Fallback if FrameUtils not available
        indicator:SetPoint("BOTTOM", chatFrame, "BOTTOM", 0, 5)
        indicator:SetParent(chatFrame)
        indicator:SetClampedToScreen(false)
        indicator:SetFrameStrata(chatFrame:GetFrameStrata())
        indicator:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
    end
    
    indicator:Hide()

    -- Create background
    local bg = indicator:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.7)

    -- Create border
    local border = indicator:CreateTexture(nil, "BORDER")
    border:SetAllPoints()
    border:SetColorTexture(1, 0.8, 0, 1)
    border:SetPoint("TOPLEFT", indicator, "TOPLEFT", 1, -1)
    border:SetPoint("BOTTOMRIGHT", indicator, "BOTTOMRIGHT", -1, 1)

    -- Create text
    local text = indicator:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetText("New messages below")
    text:SetTextColor(1, 1, 0, 1)
    indicator.text = text

    -- Click handler to scroll to bottom
    indicator:SetScript("OnClick", function(self)
        chatFrame:ScrollToBottom()
        self:Hide()
    end)

    -- Hover effects
    indicator:SetScript("OnEnter", function(self)
        bg:SetColorTexture(0.1, 0.1, 0.1, 0.9)
        text:SetTextColor(1, 1, 1, 1)
    end)

    indicator:SetScript("OnLeave", function(self)
        bg:SetColorTexture(0, 0, 0, 0.7)
        text:SetTextColor(1, 1, 0, 1)
    end)

    indicators[frameIndex] = indicator
end

function ScrollIndicators:HookScrollEvents(chatFrame, frameIndex)
    if chatFrame.ChatterNatterScrollHooked then return end

    local indicator = indicators[frameIndex]
    if not indicator then return end

    local scrollBar = chatFrame.ScrollBar or chatFrame.ScrollBar
    if scrollBar then
        hooksecurefunc(chatFrame, "SetScrollOffset", function(self)
            if not ChatterNatter:GetSetting("enableScrollIndicators") then return end
            local atBottom = self:AtBottom()
            if atBottom then
                indicator:Hide()
            end
        end)
    end

    -- Patch 12+: AddMessage hooks taint the chat path (secret values); skip
    if not (ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues) then
        hooksecurefunc(chatFrame, "AddMessage", function(self, text, ...)
            if ChatterNatter:GetSetting("enableScrollIndicators") then
                local atBottom = self:AtBottom()
                if not atBottom and text and text ~= "" then
                    indicator:Show()
                end
            end
        end)
    end

    chatFrame.ChatterNatterScrollHooked = true
end

function ScrollIndicators:DisableScrollIndicators()
    -- Hide all indicators
    for i = 1, NUM_CHAT_WINDOWS do
        if indicators[i] then
            indicators[i]:Hide()
        end
    end
end

function ScrollIndicators:RefreshAll()
    if ChatterNatter:GetSetting("enableScrollIndicators") then
        -- Use ChatFrameMonitor iterator if available
        if ChatterNatter.ChatFrameMonitor then
            ChatterNatter.ChatFrameMonitor:IterateChatFrames(function(chatFrame, i)
                if indicators[i] then
                    -- Re-anchor existing indicator using FrameUtils
                    if ChatterNatter.FrameUtils then
                        ChatterNatter.FrameUtils:AnchorToChatFrame(indicators[i], chatFrame, "BOTTOM", "BOTTOM", 0, 5, ChatterNatter.Constants.FRAME_LEVEL.INDICATOR)
                    else
                        -- Fallback
                        indicators[i]:SetParent(chatFrame)
                        indicators[i]:ClearAllPoints()
                        indicators[i]:SetPoint("BOTTOM", chatFrame, "BOTTOM", 0, 5)
                        indicators[i]:SetFrameStrata(chatFrame:GetFrameStrata())
                        indicators[i]:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
                    end
                else
                    -- Create new indicator if missing
                    self:CreateIndicator(chatFrame, i)
                    self:HookScrollEvents(chatFrame, i)
                end
            end)
        else
            -- Fallback to manual iteration
            for i = 1, NUM_CHAT_WINDOWS do
                local chatFrame = _G["ChatFrame" .. i]
                if chatFrame then
                    if indicators[i] then
                        if ChatterNatter.FrameUtils then
                            ChatterNatter.FrameUtils:AnchorToChatFrame(indicators[i], chatFrame, "BOTTOM", "BOTTOM", 0, 5, ChatterNatter.Constants.FRAME_LEVEL.INDICATOR)
                        else
                            indicators[i]:SetParent(chatFrame)
                            indicators[i]:ClearAllPoints()
                            indicators[i]:SetPoint("BOTTOM", chatFrame, "BOTTOM", 0, 5)
                            indicators[i]:SetFrameStrata(chatFrame:GetFrameStrata())
                            indicators[i]:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
                        end
                    else
                        self:CreateIndicator(chatFrame, i)
                        self:HookScrollEvents(chatFrame, i)
                    end
                end
            end
        end
        self:EnableScrollIndicators()
    else
        self:DisableScrollIndicators()
    end
end

function ScrollIndicators:Disable()
    self:DisableScrollIndicators()

    -- Destroy indicator frames
    for i = 1, NUM_CHAT_WINDOWS do
        if indicators[i] then
            indicators[i]:Hide()
            indicators[i] = nil
        end
    end
end
