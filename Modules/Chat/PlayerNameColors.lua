local addonName, ChatterNatter = ...

--- Player Name Colors Module (Simplified)
-- Implements player name coloring in chat

local PlayerNameColors = {}

--- Initialize Player Name Colors
function PlayerNameColors:Initialize()
    if not ChatterNatter:GetSetting("usePlayerNameColors") then return end

    -- Use WoW's built-in class color functionality
    self:EnablePlayerNameColors()
end

--- Enable player name colors
function PlayerNameColors:EnablePlayerNameColors()
    -- Patch 12.0+: senderName is a secret value in instance/raid/party contexts.
    -- Setting colorNameByClass = true causes GetDecoratedSenderName to index the class
    -- color table with a secret senderName key → "table index is secret" crash.
    -- Blizzard's built-in class coloring handles this correctly on 12.0+; skip our override.
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        return
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            local messageTypes = {GetChatWindowMessages(i)}
            for _, msgType in ipairs(messageTypes) do
                if ChatTypeInfo[msgType] then
                    ChatTypeInfo[msgType].colorNameByClass = true
                end
            end
        end
    end
end

--- Disable player name colors
function PlayerNameColors:DisablePlayerNameColors()
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        return
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            local messageTypes = {GetChatWindowMessages(i)}
            for _, msgType in ipairs(messageTypes) do
                if ChatTypeInfo[msgType] then
                    ChatTypeInfo[msgType].colorNameByClass = false
                end
            end
        end
    end
end

--- Refresh all player name colors (called when settings change)
function PlayerNameColors:RefreshAll()
    if ChatterNatter:GetSetting("usePlayerNameColors") then
        self:EnablePlayerNameColors()
    else
        self:DisablePlayerNameColors()
    end
end

function PlayerNameColors:Disable()
    self:DisablePlayerNameColors()
end

--- Register this module
ChatterNatter:RegisterModule("PlayerNameColors", PlayerNameColors)
