local addonName, ChatterNatter = ...

-- Spam filtering and flood throttling.

local ChatFilters = {}
ChatterNatter:RegisterModule("ChatFilters", ChatFilters)

local strfind = string.find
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

-- Messages shorter than this are never throttled. Spam is long; "d" / "ok" /
-- "inv" are not, and blocking those silently eats legitimate conversation.
local MIN_THROTTLE_LENGTH = 20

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
    return ChatterNatter.SafeText:NormalizeForMatch(text) or ""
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
    -- PLAYER_NAME is captured at load; re-read it if it was unavailable then.
    if not PLAYER_NAME then PLAYER_NAME = UnitName("player") end
    if not author or not PLAYER_NAME then return false end
    -- Patch 12+: author is a secret value in instance/party/raid contexts.
    -- Comparing it is safe, but a secret can never match a plain string, so
    -- treat it as "not the player" and let the message through unfiltered.
    if ChatterNatter.IsSecret(author) then
        return false
    end
    return author == PLAYER_NAME
end

local function GetLineID(...)
    -- CHAT_MSG_* arg 11 is lineID. MessageFilter already consumed msg (arg 1)
    -- and author (arg 2), so within its `...` the lineID sits at index 9, not
    -- 11. Reading index 11 returned the wrong field (usually nil), which broke
    -- the duplicate-suppression guard in ShouldThrottle.
    local lineID = select(9, ...)
    if type(lineID) == "number" or type(lineID) == "string" then
        return lineID
    end
    return nil
end

local function ShouldThrottle(cleanMsg, lineID)
    -- Never throttle short messages. "d", "ok", "lol" and similar legitimately
    -- repeat within seconds; suppressing them silently swallows real chat.
    if #cleanMsg < MIN_THROTTLE_LENGTH then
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

local function ShouldBlockByKeyword(cleanMsg)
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

    local throttle = ChatterNatter:GetSetting("enableThrottle")
    local spam = ChatterNatter:GetSetting("enableSpamFilter")
    if spam and not cachedKeywords then ChatFilters:UpdateSpamCache() end
    spam = spam and #cachedKeywords > 0
    if not throttle and not spam then return false, msg, author, ... end

    -- Both features use the same normalised text; only build it once.
    local cleanMsg = NormalizeText(msg)
    if cleanMsg == "" then return false, msg, author, ... end
    if throttle and ShouldThrottle(cleanMsg, GetLineID(...)) then
        return true
    end

    if spam and ShouldBlockByKeyword(cleanMsg) then
        return true
    end

    return false, msg, author, ...
end

function ChatFilters:Initialize()
    self:RefreshAll()
    if not self._restrictionHooked and ChatterNatter.OnChatRestrictionChanged then
        self._restrictionHooked = true
        ChatterNatter:OnChatRestrictionChanged(function()
            ChatFilters:RefreshAll()
        end)
    end
end

function ChatFilters:RefreshAll()
    if not (ChatterNatter and ChatterNatter.GetSetting) then return end
    -- Profile loads replace the saved keyword text too.
    cachedKeywords = nil

    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
        or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter)
        or ChatFrame_RemoveMessageEventFilter
    if not (addFilter and removeFilter) then return end

    -- Patch 12.0+ (Retail/Forever): message filters run inside Blizzard's chat
    -- path. MessageFilter is secret-safe per message, but to keep instance chat
    -- (where secret payloads occur) fully Blizzard-owned, the filter is only
    -- registered in the open world. It re-registers on leaving the instance.
    local restricted = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted()

    local enabled = (not restricted) and (ChatterNatter:GetSetting("enableSpamFilter")
        or ChatterNatter:GetSetting("enableThrottle")
        or ChatterNatter:GetSetting("hideSystemSpam"))

    for _, evt in ipairs(CHAT_EVENTS) do
        pcall(removeFilter, evt, MessageFilter)
        if enabled then
            pcall(addFilter, evt, MessageFilter)
        end
    end
end
