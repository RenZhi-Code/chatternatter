local addonName, ChatterNatter = ...

-- Spam filtering and flood throttling.

local ChatFilters = {}
ChatterNatter:RegisterModule("ChatFilters", ChatFilters)

local strfind = string.find
local gsub = string.gsub
local upper = string.upper
local ipairs = ipairs
local tinsert = table.insert
local GetTime = GetTime
local UnitName = UnitName
local select = select

local PLAYER_NAME = UnitName("player")

local SystemEvents = {
    CHAT_MSG_CHANNEL_JOIN = true,
    CHAT_MSG_CHANNEL_LEAVE = true,
    CHAT_MSG_CHANNEL_NOTICE = true,
    CHAT_MSG_CHANNEL_NOTICE_USER = true,
}

local HistoryTime = {}
local HistoryID = {}
local LAST_CLEANUP = 0
local CLEANUP_INTERVAL = 300

local cachedKeywords = nil

local CHAT_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE",
    "CHAT_MSG_GUILD", "CHAT_MSG_GUILD_MOTD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_SYSTEM",
    "CHAT_MSG_ACHIEVEMENT", "CHAT_MSG_GUILD_ACHIEVEMENT",
    "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE",
    "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER",
}

local function NormalizeText(text)
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.NormalizeForMatch then
        return ChatterNatter.SafeText:NormalizeForMatch(text) or ""
    end
    if type(text) ~= "string" then return "" end
    text = gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = gsub(text, "|r", "")
    text = gsub(text, "|H.-|h.-|h", "")
    text = gsub(text, "[%s%p%c]", "")
    return upper(text)
end

local function GetKeywordText()
    if not ChatterNatterDB then return "" end
    if type(ChatterNatterDB.spamKeywordsText) == "string" then
        return ChatterNatterDB.spamKeywordsText
    end
    return ""
end

function ChatFilters:UpdateSpamCache()
    cachedKeywords = {}
    local raw = GetKeywordText()
    for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line ~= "" then
            tinsert(cachedKeywords, NormalizeText(line))
        end
    end
end

local function CleanupCaches()
    HistoryTime = {}
    HistoryID = {}
    LAST_CLEANUP = GetTime()
end

local function ShouldHideSystemSpam(event)
    if not ChatterNatter:GetSetting("hideSystemSpam") then
        return false
    end
    return SystemEvents[event] == true
end

local function IsPlayerAuthor(author)
    if not author or not PLAYER_NAME then return false end
    return author == PLAYER_NAME
end

local function GetLineID(...)
    -- For most chat events, lineID is arg 11. If missing, returns nil.
    local lineID = select(11, ...)
    if type(lineID) == "number" or type(lineID) == "string" then
        return lineID
    end
    return nil
end

local function ShouldThrottle(msg, lineID)
    if not ChatterNatter:GetSetting("enableThrottle") then
        return false
    end

    local cleanMsg = NormalizeText(msg)
    if cleanMsg == "" then
        return false
    end

    local now = GetTime()
    if LAST_CLEANUP == 0 then
        LAST_CLEANUP = now
    elseif now - LAST_CLEANUP > CLEANUP_INTERVAL then
        CleanupCaches()
    end

    local lastTime = HistoryTime[cleanMsg]
    local lastID = HistoryID[cleanMsg]

    if lastID ~= nil and lineID ~= nil and lastID == lineID then
        -- Same server message repeated across frames; allow it.
        return false
    end

    local throttleWindow = tonumber(ChatterNatter:GetSetting("throttleTime")) or 60
    if lastTime and (now - lastTime) < throttleWindow then
        return true
    end

    HistoryTime[cleanMsg] = now
    HistoryID[cleanMsg] = lineID
    return false
end

local function ShouldBlockByKeyword(msg)
    if not ChatterNatter:GetSetting("enableSpamFilter") then
        return false
    end

    if not cachedKeywords then
        ChatFilters:UpdateSpamCache()
    end

    local cleanMsg = NormalizeText(msg)
    if cleanMsg == "" then
        return false
    end

    for i = 1, #cachedKeywords do
        local kw = cachedKeywords[i]
        if kw ~= "" and strfind(cleanMsg, kw, 1, true) then
            return true
        end
    end

    return false
end

local function MessageFilter(self, event, msg, author, ...)
    if not msg then
        return false, msg, author, ...
    end

    if ShouldHideSystemSpam(event) then
        return true
    end

    if IsPlayerAuthor(author) then
        return false, msg, author, ...
    end

    local lineID = GetLineID(...)

    if ShouldThrottle(msg, lineID) then
        return true
    end

    if ShouldBlockByKeyword(msg) then
        return true
    end

    return false, msg, author, ...
end

function ChatFilters:Initialize()
    self:RefreshAll()
end

function ChatFilters:RefreshAll()
    if not (ChatterNatter and ChatterNatter.GetSetting) then return end

    -- Patch 12.0+: message event filters taint the chat path and trigger secret/taint errors.
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        return
    end

    local enabled = ChatterNatter:GetSetting("enableSpamFilter")
        or ChatterNatter:GetSetting("enableThrottle")
        or ChatterNatter:GetSetting("hideSystemSpam")

    for _, evt in ipairs(CHAT_EVENTS) do
        pcall(ChatFrame_RemoveMessageEventFilter, evt, MessageFilter)
        if enabled then
            pcall(ChatFrame_AddMessageEventFilter, evt, MessageFilter)
        end
    end
end
