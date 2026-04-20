local addonName, ChatterNatter = ...

local ChatTooltips = {}
ChatterNatter:RegisterModule("ChatTooltips", ChatTooltips)

-- Hyperlink types that should use game tooltips.
local validHyperlinkTypes = {
    achievement = true,
    api = false,
    battlepet = false,
    battlePetAbil = false,
    calendarEvent = false,
    channel = false,
    clubFinder = false,
    clubTicket = false,
    community = false,
    conduit = true,
    currency = true,
    death = false,
    dungeonScore = true,
    enchant = false,
    garrfollower = false,
    garrfollowerability = false,
    garrmission = false,
    instancelock = true,
    item = true,
    journal = false,
    keystone = true,
    levelup = false,
    lootHistory = false,
    mawpower = true,
    outfit = false,
    player = false,
    playerCommunity = false,
    BNplayer = false,
    BNplayerCommunity = false,
    quest = true,
    shareachieve = false,
    shareitem = false,
    sharess = false,
    spell = true,
    storecategory = false,
    talent = true,
    talentbuild = false,
    trade = false,
    transmogappearance = false,
    transmogillusion = false,
    transmogset = false,
    unit = true,
    urlIndex = false,
    worldmap = false,
}

local function ShouldShowHyperlinkTooltip(hyperlink)
    if not hyperlink or type(hyperlink) ~= "string" then
        return false
    end
    
    local linkType = hyperlink:match("^(.-):")
    if not linkType then
        return false
    end
    
    return validHyperlinkTypes[linkType] == true
end

function ChatTooltips:Initialize()
    self:RefreshAll()
end

function ChatTooltips:HookChatFrames()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            self:AddTooltipToChatFrame(chatFrame)
        end
    end
end

function ChatTooltips:AddTooltipToChatFrame(chatFrame)
    if not chatFrame then return end
    
    -- Only add tooltips if the setting is enabled
    if not ChatterNatter:GetSetting("enableChatTooltips") then
        return
    end

    -- Disabled chat frame tooltip to prevent persistent overlay issues
    -- Users can access settings via right-click or settings button
    chatFrame:HookScript("OnLeave", function(self)
        -- Always hide tooltip when leaving chat frame to prevent stuck tooltips
        if GameTooltip:IsShown() and GameTooltip:IsOwned(self) then
            GameTooltip:Hide()
        end
    end)

    -- Hook hyperlinks for better tooltips (with filtering)
    chatFrame:HookScript("OnHyperlinkEnter", function(self, link, text)
        -- Only show tooltips if the setting is enabled
        if ChatterNatter:GetSetting("enableChatTooltips") and ShouldShowHyperlinkTooltip(link) then
            ChatTooltips:ShowHyperlinkTooltip(link, text)
        end
    end)

    chatFrame:HookScript("OnHyperlinkLeave", function(self)
        if ChatterNatter:GetSetting("enableChatTooltips") then
            GameTooltip:Hide()
        end
    end)
    
    -- Hook right-click to open settings
    chatFrame:HookScript("OnMouseUp", function(self, button)
        if button == "RightButton" and IsShiftKeyDown() then
            if ChatterNatter.UI and ChatterNatter.UI.OpenSettings then
                ChatterNatter.UI:OpenSettings()
            end
        end
    end)
end

function ChatTooltips:ShowChatFrameTooltip(chatFrame)
    if not chatFrame or not ChatterNatter:GetSetting("enableChatTooltips") then
        return
    end
    
    -- Hide any existing tooltip first
    if GameTooltip:IsShown() then
        GameTooltip:Hide()
    end
    
    -- Don't show chat frame info tooltip - it was causing persistent overlay issues
    -- Users can right-click chat frame or use settings button for options
    return
end

function ChatTooltips:ShowHyperlinkTooltip(link, text)
    if not link then return end

    GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")

    -- Handle different link types
    if link:match("^player:") then
        local playerName = link:match("^player:([^:]+)")
        if playerName then
            GameTooltip:SetText(playerName, 1, 1, 1)
            GameTooltip:AddLine("Player", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Click to whisper", 0.5, 0.5, 1)
            GameTooltip:AddLine("Shift+Click to link in chat", 0.5, 1, 0.5)
        end
    elseif link:match("^channel:") then
        local channelId = link:match("^channel:(%d+)")
        if channelId then
            GameTooltip:SetText("Channel " .. channelId, 1, 1, 1)
            GameTooltip:AddLine("Click to join channel", 0.5, 0.5, 1)
        end
    elseif link:match("^url:") then
        local url = link:match("^url:(.+)")
        if url then
            GameTooltip:SetText("Web Link", 1, 1, 1)
            GameTooltip:AddLine(url, 0.5, 0.8, 1)
            GameTooltip:AddLine("Click to copy URL", 0.5, 1, 0.5)
        end
    elseif link:match("^item:") or link:match("^achievement:") or
           link:match("^spell:") or link:match("^quest:") or
           link:match("^enchant:") or link:match("^trade:") or
           link:match("^talent:") or link:match("^glyph:") then
        -- Default WoW hyperlink tooltip handling
        GameTooltip:SetHyperlink(link)
    else
        -- Check if this is a chat message reference
        if text and text:match("Chat Frame %d+ Message %d+") then
            GameTooltip:SetText("Chat Message", 1, 1, 1)
            GameTooltip:AddLine("This is a reference to a chat message", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Click to view message details", 0.5, 0.5, 1)
        else
            -- Don't show tooltip for unrecognized links to avoid showing raw data
            return
        end
    end

    GameTooltip:Show()
end

function ChatTooltips:RefreshAll()
    if ChatterNatter:GetSetting("enableChatTooltips") then
        self:HookChatFrames()
    else
        self:UnhookChatFrames()
    end
end

function ChatTooltips:UnhookChatFrames()
    -- HookScript handlers stay installed; HookChatFrame checks the setting.
end
