local addonName, ChatterNatter = ...

-- Player Name Colors Module
-- Colours sender names by class.
--
-- Midnight-engine clients (Retail 12.x / Forever): Blizzard colours the names
-- itself when a chat type's "colorNameByClass" option is on. We switch that
-- option on through Blizzard's own API (SetChatColorNameByClass). Blizzard
-- then updates ChatTypeInfo from its own secure event handler, so nothing of
-- Blizzard's is written by addon code (writing ChatTypeInfo directly taints
-- the chat handler -> "table index is secret" crashes on secret sender names).
-- This also works inside instances, where names are secret and no addon code
-- could colour them.
--
-- Classic-engine clients: unchanged - set ChatTypeInfo directly.

local PlayerNameColors = {}

-- Chat types whose sender names should be class coloured.
local CHAT_TYPES = {
    "SAY", "YELL", "EMOTE", "TEXT_EMOTE",
    "GUILD", "OFFICER",
    "PARTY", "PARTY_LEADER",
    "RAID", "RAID_LEADER", "RAID_WARNING",
    "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
    "WHISPER", "WHISPER_INFORM",
    "BATTLEGROUND", "BATTLEGROUND_LEADER",
}
-- Numbered channels (General, Trade, LocalDefense, ...)
for i = 1, 20 do
    CHAT_TYPES[#CHAT_TYPES + 1] = "CHANNEL" .. i
end

local IsSecureClient = ChatterNatter.IsSecureClient

-- Midnight-engine path: ask Blizzard to colour names by class.
local function EnableViaBlizzardAPI()
    local setFn = _G.SetChatColorNameByClass
    if type(setFn) ~= "function" or type(ChatTypeInfo) ~= "table" then
        if ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r SetChatColorNameByClass is not available; class colours left to Blizzard's chat settings.")
        end
        return
    end
    for _, chatType in ipairs(CHAT_TYPES) do
        local info = ChatTypeInfo[chatType]
        -- Only call for types that exist and are not already on (reading
        -- ChatTypeInfo is fine; only writing it from addon code taints).
        if info and info.colorNameByClass ~= true then
            pcall(setFn, chatType, true)
        end
    end
end

-- Initialize Player Name Colors
function PlayerNameColors:Initialize()
    if not ChatterNatter:GetSetting("usePlayerNameColors") then return end
    self:EnablePlayerNameColors()
end

-- Enable player name colors
function PlayerNameColors:EnablePlayerNameColors()
    if IsSecureClient() then
        EnableViaBlizzardAPI()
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

-- Disable player name colors
function PlayerNameColors:DisablePlayerNameColors()
    -- Midnight-engine clients: the option lives in Blizzard's own chat
    -- settings now; turning ours off leaves the player's Blizzard choice alone.
    if IsSecureClient() then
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

-- Refresh all player name colors (called when settings change)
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

-- Register this module
ChatterNatter:RegisterModule("PlayerNameColors", PlayerNameColors)
