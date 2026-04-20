local addonName, ChatterNatter = ...

--- Scroll-to-Bottom Button Module
-- Adds a visible button when scrolled up to quickly return to latest messages
-- Inspired by Chattynator's scroll behavior
local ScrollToBottom = {}
ChatterNatter:RegisterModule("ScrollToBottom", ScrollToBottom)

-- Storage for scroll buttons per chat frame
local scrollButtons = {}

local function GetChatFrameScrollPercentage(chatFrame)
    if not chatFrame then return nil end

    if chatFrame.AtBottom and chatFrame:AtBottom() then
        return 1
    end

    local scrollBar = chatFrame.ScrollBar
    if not scrollBar then return nil end

    if scrollBar.GetScrollPercentage then
        local ok, pct = pcall(scrollBar.GetScrollPercentage, scrollBar)
        if ok and type(pct) == "number" then
            return pct
        end
    end

    if scrollBar.GetValue and scrollBar.GetMinMaxValues then
        local ok, minVal, maxVal = pcall(scrollBar.GetMinMaxValues, scrollBar)
        if ok and type(minVal) == "number" and type(maxVal) == "number" and maxVal > minVal then
            local ok2, currentVal = pcall(scrollBar.GetValue, scrollBar)
            if ok2 and type(currentVal) == "number" then
                return (currentVal - minVal) / (maxVal - minVal)
            end
        end
    end

    return nil
end

local function IsChatFrameAtBottom(chatFrame)
    if not chatFrame then return true end

    if chatFrame.AtBottom then
        local ok, atBottom = pcall(chatFrame.AtBottom, chatFrame)
        if ok then
            return not not atBottom
        end
    end

    local pct = GetChatFrameScrollPercentage(chatFrame)
    if type(pct) ~= "number" then
        return true
    end
    return pct >= 0.99
end

function ScrollToBottom:Initialize()
    if not ChatterNatter:GetSetting("enableScrollToBottom") then
        return
    end

    -- Add scroll-to-bottom buttons to existing chat frames
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            self:AddScrollButton(chatFrame, i)
        end
    end

    -- Subscribe to chat frame monitor instead of creating own event frame
    if ChatterNatter.ChatFrameMonitor then
        ChatterNatter.ChatFrameMonitor:Subscribe("ScrollToBottom", function()
            if ChatterNatter:GetSetting("enableScrollToBottom") then
                ScrollToBottom:RefreshAll()
            end
        end, ChatterNatter.Constants.DELAY.REFRESH_MEDIUM)
    end
end

--- Add scroll-to-bottom button to a chat frame
function ScrollToBottom:AddScrollButton(chatFrame, frameIndex)
    if not chatFrame or scrollButtons[frameIndex] then
        return -- Already has button
    end

    -- Create the button
    local button = CreateFrame("Button", "ChatterNatter_ScrollToBottomBtn" .. frameIndex, chatFrame)
    button:SetSize(32, 32)
    button:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -8, 8)
    
    -- Use FrameUtils for proper anchoring
    if ChatterNatter.FrameUtils then
        ChatterNatter.FrameUtils:AnchorToChatFrame(button, chatFrame, "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8, ChatterNatter.Constants.FRAME_LEVEL.BUTTON)
    else
        -- Fallback if FrameUtils not available
        button:SetParent(chatFrame)
        button:SetClampedToScreen(false)
        button:SetFrameStrata(chatFrame:GetFrameStrata())
        button:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
        button:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -8, 8)
    end
    
    button:Hide() -- Hidden by default

    -- Create texture for down arrow
    local texture = button:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    texture:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up")

    -- Highlight texture
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Highlight")
    highlight:SetBlendMode("ADD")

    -- Click behavior
    button:SetScript("OnClick", function()
        -- Scroll to bottom
        if chatFrame.ScrollToBottom then
            chatFrame:ScrollToBottom()
        elseif chatFrame.ScrollBar and chatFrame.ScrollBar.SetValue then
            -- Older slider-based scrollbars
            local minVal = 0
            if chatFrame.ScrollBar.GetMinMaxValues then
                local ok, minV = pcall(chatFrame.ScrollBar.GetMinMaxValues, chatFrame.ScrollBar)
                if ok and type(minV) == "number" then
                    minVal = minV
                end
            end
            pcall(chatFrame.ScrollBar.SetValue, chatFrame.ScrollBar, minVal)
        end

        -- Hide button immediately
        button:Hide()
    end)

    -- Tooltip
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Scroll to Bottom")
        GameTooltip:AddLine("Click to jump to latest messages", 1, 1, 1)
        GameTooltip:Show()
    end)

    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Store button reference
    scrollButtons[frameIndex] = button

    -- Hook scroll events to show/hide button
    self:HookScrollEvents(chatFrame, button, frameIndex)
end

--- Hook scroll events to detect when user scrolls up
function ScrollToBottom:HookScrollEvents(chatFrame, button, frameIndex)
    -- Check if already hooked to avoid duplicate hooks
    if chatFrame.ChatterNatter_ScrollToBottomHooked then return end
    chatFrame.ChatterNatter_ScrollToBottomHooked = true
    
    -- Use SetScrollOffset hook (works for all chat frame types)
    if chatFrame.SetScrollOffset then
        hooksecurefunc(chatFrame, "SetScrollOffset", function(self)
            if not ChatterNatter:GetSetting("enableScrollToBottom") then
                button:Hide()
                return
            end

            local atBottom = IsChatFrameAtBottom(self)

            if atBottom then
                button:Hide()
            else
                button:Show()
            end
        end)
    end
    
    -- Try to hook ScrollBar if it's a Slider (older WoW versions)
    if chatFrame.ScrollBar then
        local scrollBar = chatFrame.ScrollBar
        -- Check if it's a Slider with OnValueChanged
        if scrollBar.GetObjectType and scrollBar:GetObjectType() == "Slider" then
            scrollBar:HookScript("OnValueChanged", function(self)
                if not ChatterNatter:GetSetting("enableScrollToBottom") then
                    button:Hide()
                    return
                end

                local minVal, maxVal = self:GetMinMaxValues()
                local currentVal = self:GetValue()

                if currentVal <= 1 then
                    button:Hide()
                else
                    button:Show()
                end
            end)
        end
    end

    -- Also hook the mouse wheel
    chatFrame:HookScript("OnMouseWheel", function(self, delta)
        if not ChatterNatter:GetSetting("enableScrollToBottom") then
            button:Hide()
            return
        end

         -- Check if we're scrolled up
         C_Timer.After(0.1, function()
            button:SetShown(not IsChatFrameAtBottom(chatFrame))
         end)
     end)

    -- Patch 12+: AddMessage hooks taint the chat path (secret values); skip (button still works via SetScrollOffset / scroll)
    if not (ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues) then
        hooksecurefunc(chatFrame, "AddMessage", function(self, ...)
            if not ChatterNatter:GetSetting("enableScrollToBottom") then
                button:Hide()
                return
            end
            local atBottom = IsChatFrameAtBottom(self)
            if atBottom then
                button:Hide()
            end
        end)
    end
end

--- Show or hide all scroll buttons based on setting
function ScrollToBottom:UpdateVisibility()
    local enabled = ChatterNatter:GetSetting("enableScrollToBottom")

    for frameIndex, button in pairs(scrollButtons) do
        if enabled then
            -- Check scroll position to determine if button should show
            local chatFrame = _G["ChatFrame" .. frameIndex]
            if chatFrame then
                button:SetShown(not IsChatFrameAtBottom(chatFrame))
            end
        else
            button:Hide()
        end
    end
end

--- Remove scroll button from a chat frame
function ScrollToBottom:RemoveScrollButton(frameIndex)
    if scrollButtons[frameIndex] then
        scrollButtons[frameIndex]:Hide()
        scrollButtons[frameIndex] = nil
    end
end

--- Remove all scroll buttons
function ScrollToBottom:RemoveAllButtons()
    for frameIndex in pairs(scrollButtons) do
        self:RemoveScrollButton(frameIndex)
    end
end

function ScrollToBottom:RefreshAll()
    local enabled = ChatterNatter:GetSetting("enableScrollToBottom")
    
    if enabled then
        -- Re-check all chat frames and ensure buttons are properly anchored
        for i = 1, NUM_CHAT_WINDOWS do
            local chatFrame = _G["ChatFrame" .. i]
            if chatFrame then
                if scrollButtons[i] then
                    -- Re-anchor existing button using FrameUtils
                    if ChatterNatter.FrameUtils then
                        ChatterNatter.FrameUtils:AnchorToChatFrame(scrollButtons[i], chatFrame, "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8, ChatterNatter.Constants.FRAME_LEVEL.BUTTON)
                    else
                        -- Fallback
                        scrollButtons[i]:SetParent(chatFrame)
                        scrollButtons[i]:ClearAllPoints()
                        scrollButtons[i]:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -8, 8)
                        scrollButtons[i]:SetFrameStrata(chatFrame:GetFrameStrata())
                        scrollButtons[i]:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
                    end
                else
                    -- Create new button if missing
                    self:AddScrollButton(chatFrame, i)
                end
            end
        end
        -- Update visibility of existing buttons
        self:UpdateVisibility()
    else
        -- Hide all buttons
        self:RemoveAllButtons()
    end
end

return ScrollToBottom
