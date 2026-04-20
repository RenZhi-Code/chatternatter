local addonName, ChatterNatter = ...

-- Per-frame chat history buffers.

local PerFrameHistory = {}
ChatterNatter:RegisterModule("PerFrameHistory", PerFrameHistory)

local GetTime = GetTime
local select = select

local eventTypeMap = {
    CHAT_MSG_SAY = "SAY",
    CHAT_MSG_YELL = "YELL",
    CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_OFFICER = "GUILD",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_RAID_WARNING = "RAID",
    CHAT_MSG_INSTANCE_CHAT = "RAID",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "RAID",
    CHAT_MSG_WHISPER = "WHISPER",
    CHAT_MSG_WHISPER_INFORM = "WHISPER",
    CHAT_MSG_BN_WHISPER = "WHISPER",
    CHAT_MSG_BN_WHISPER_INFORM = "WHISPER",
    CHAT_MSG_CHANNEL = "CHANNEL",
}

local function EnsureDB()
    ChatterNatterDB = ChatterNatterDB or {}
    ChatterNatterDB.perFrameHistory = ChatterNatterDB.perFrameHistory or {}
    ChatterNatterDB.perFrameHistoryMeta = ChatterNatterDB.perFrameHistoryMeta or {}
end

local function GetSafeText(rawText)
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.ToString then
        return ChatterNatter.SafeText:ToString(rawText)
    end
    if rawText == nil then return nil end
    if type(rawText) == "string" then return rawText end
    local ok, s = pcall(tostring, rawText)
    if not ok or s == "" then return nil end
    return s
end

local function StripRealm(name)
    if type(name) ~= "string" then return name end
    local dash = name:find("-", 1, true)
    if dash then
        return name:sub(1, dash - 1)
    end
    return name
end

local function GetLineID(...)
    local lineID = select(11, ...)
    if type(lineID) == "number" or type(lineID) == "string" then
        return lineID
    end
    return nil
end

local function GetFrameID(frame)
    if not frame or not frame.GetID then return nil end
    local id = frame:GetID()
    if type(id) ~= "number" then return nil end
    return id
end

local function GetLimit()
    local limit = tonumber(ChatterNatter:GetSetting("perFrameHistoryLimit")) or 50
    if limit < 0 then limit = 0 end
    if limit > 200 then limit = 200 end
    return limit
end

local function FormatMessage(message, author, eventKey)
    local timestamp = date("%H:%M")
    local a = StripRealm(author)
    if a and a ~= "" then
        return string.format("|cffaaaaaa[%s]|r |cffffd700[%s]|r: %s", timestamp, a, message)
    end
    return string.format("|cffaaaaaa[%s]|r %s", timestamp, message)
end

local function AddWithLimit(tbl, value, limit)
    table.insert(tbl, value)
    if #tbl > limit then
        table.remove(tbl, 1)
    end
end

local function ShouldDim()
    return ChatterNatter:GetSetting("perFrameHistoryDim") ~= false
end

local function StoreMessage(frame, eventKey, formatted, lineID)
    EnsureDB()
    local frameId = GetFrameID(frame)
    if not frameId then return end
    if frameId == 2 then
        return
    end

    local limit = GetLimit()
    if limit == 0 then return end

    local store = ChatterNatterDB.perFrameHistory
    store[frameId] = store[frameId] or {}
    store[frameId][eventKey] = store[frameId][eventKey] or {}

    -- Deduplicate by lineID per frame+event
    if lineID ~= nil then
        local meta = ChatterNatterDB.perFrameHistoryMeta
        meta[frameId] = meta[frameId] or {}
        if meta[frameId][eventKey] == lineID then
            return
        end
        meta[frameId][eventKey] = lineID
    end

    AddWithLimit(store[frameId][eventKey], formatted, limit)
end

local function HistoryFilter(self, event, message, author, ...)
    if not ChatterNatter:GetSetting("enablePerFrameHistory") then
        return false, message, author, ...
    end

    local eventKey = eventTypeMap[event]
    if not eventKey then
        return false, message, author, ...
    end

    local safeMessage = GetSafeText(message)
    if not safeMessage then
        return false, message, author, ...
    end

    local safeAuthor = GetSafeText(author)
    local lineID = GetLineID(...)

    local formatted = FormatMessage(safeMessage, safeAuthor, eventKey)
    StoreMessage(self, eventKey, formatted, lineID)

    return false, message, author, ...
end

function PerFrameHistory:Initialize()
    self:RefreshAll()
end

function PerFrameHistory:Restore()
    if not ChatterNatter:GetSetting("enablePerFrameHistory") then
        return
    end

    EnsureDB()
    local store = ChatterNatterDB.perFrameHistory
    if type(store) ~= "table" then return end

    local dim = ShouldDim()

    for frameId, byEvent in pairs(store) do
        local frame = _G["ChatFrame" .. tostring(frameId)]
        if frame and frameId ~= 2 and type(byEvent) == "table" then
            pcall(frame.AddMessage, frame, "-------------- Chat History --------------", 0.6, 0.6, 0.6)
            for _, messages in pairs(byEvent) do
                if type(messages) == "table" then
                    for _, msg in ipairs(messages) do
                        if type(msg) == "string" then
                            if dim then
                                pcall(frame.AddMessage, frame, "|cff888888" .. msg .. "|r")
                            else
                                pcall(frame.AddMessage, frame, msg)
                            end
                        end
                    end
                end
            end
            pcall(frame.AddMessage, frame, "------------------------------------------", 0.6, 0.6, 0.6)
        end
    end
end

function PerFrameHistory:RefreshAll()
    EnsureDB()
    -- Patch 12.0+: message event filters taint the chat path and trigger secret/taint errors.
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        for eventName in pairs(eventTypeMap) do
            pcall(ChatFrame_RemoveMessageEventFilter, eventName, HistoryFilter)
        end
        return
    end
    for eventName in pairs(eventTypeMap) do
        pcall(ChatFrame_RemoveMessageEventFilter, eventName, HistoryFilter)
        if ChatterNatter:GetSetting("enablePerFrameHistory") then
            pcall(ChatFrame_AddMessageEventFilter, eventName, HistoryFilter)
        end
    end

    if ChatterNatter:GetSetting("enablePerFrameHistory") and not self._restoreScheduled then
        self._restoreScheduled = true
        C_Timer.After(1, function()
            pcall(function()
                PerFrameHistory:Restore()
            end)
        end)
    end
end
