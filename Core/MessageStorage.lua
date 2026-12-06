local addonName, ChatterNatter = ...

-- Message storage
--
-- A small in-memory log of recent chat lines, used by "Copy chat" when it
-- can't read the lines straight off the chat window. Kept lean on purpose:
--  * Fixed-size ring buffer: the oldest line is dropped in place. (The old
--    version rebuilt a 1000-entry table for every new line once full, which
--    churned a lot of memory in busy chat.)
--  * Not saved to disk. Older versions kept it in SavedVariables, which grew
--    character files by hundreds of KB; that old log is cleared on load.
--  * Skipped entirely while the display engine is active (Retail/Forever):
--    there Copy chat reads exactly what is on screen instead.

local MessageStorage = {}
ChatterNatter.MessageStorage = MessageStorage

local MAX_MESSAGES = 1000

local buf = {}          -- fixed slots; first/last are logical positions
local first, last = 1, 0
local idCounter = 0

local function Count() return last - first + 1 end

local function Reset()
    buf = {}
    first, last = 1, 0
end

-- Copy chat only needs this when it can't read our display layer.
local function Needed()
    if not ChatterNatter:GetSetting("storeMessages") then return false end
    local engine = ChatterNatter.DisplayEngine
    if engine and engine.IsActive and engine:IsActive() then return false end
    return true
end

-- Whether lines are being kept right now (callers can skip building
-- metadata for every message when not).
function MessageStorage:IsNeeded()
    return Needed()
end

function MessageStorage:Initialize()
    -- Drop the log older versions saved to disk; it is never read back.
    if ChatterNatterDB then ChatterNatterDB.messageLog = nil end
    Reset()
end

local function FrameName(metadata)
    local cf = type(metadata) == "table" and metadata.chatFrame
    if type(cf) == "table" and cf.GetName then
        local ok, name = pcall(cf.GetName, cf)
        if ok and type(name) == "string" then return name end
    end
    return type(metadata) == "table" and type(metadata.chatFrameName) == "string"
        and metadata.chatFrameName or nil
end

function MessageStorage:AddMessage(text, r, g, b, metadata)
    if type(text) ~= "string" or not Needed() then return nil end

    idCounter = idCounter + 1
    local id = "m" .. idCounter
    last = last + 1
    buf[(last - 1) % MAX_MESSAGES + 1] = {
        id = id,
        text = text,
        color = { r = r or 1, g = g or 1, b = b or 1 },
        timestamp = time(),
        source = type(metadata) == "table" and metadata.source or "CHAT",
        event = type(metadata) == "table" and metadata.event or "UNKNOWN",
        metadata = {
            chatFrameName = FrameName(metadata),
            playerGUID = type(metadata) == "table" and type(metadata.playerGUID) == "string"
                and metadata.playerGUID or nil,
        },
    }

    if Count() > MAX_MESSAGES then first = first + 1 end
    return id
end

function MessageStorage:GetMessageRaw(id)
    for i = last, first, -1 do
        local m = buf[(i - 1) % MAX_MESSAGES + 1]
        if m and m.id == id then return m end
    end
    return nil
end

function MessageStorage:InvalidateProcessedMessage(id)
    -- Compatibility entry point for API.InvalidateMessage. Storage keeps raw
    -- messages only; there is no processed-message cache to invalidate.
end

-- Newest `maxMessages` matching messages, returned oldest first.
local function Collect(filter, maxMessages)
    maxMessages = maxMessages or 200
    local out, n = {}, 0
    for i = last, first, -1 do
        if n >= maxMessages then break end
        local m = buf[(i - 1) % MAX_MESSAGES + 1]
        if m and (not filter or filter(m)) then
            n = n + 1
            out[n] = m
        end
    end
    for i = 1, math.floor(n / 2) do
        out[i], out[n - i + 1] = out[n - i + 1], out[i]
    end
    return out
end

function MessageStorage:GetMessagesForFrame(chatFrame, maxMessages)
    if not (chatFrame and chatFrame.GetName) then return {} end
    local frameName = chatFrame:GetName()
    if not frameName then return {} end
    return Collect(function(m) return m.metadata and m.metadata.chatFrameName == frameName end, maxMessages)
end

function MessageStorage:GetMessageText(chatFrame, maxMessages, includeTimestamps)
    local messages = self:GetMessagesForFrame(chatFrame, maxMessages or 200)
    local parts, n = {}, 0
    local fmt = includeTimestamps and (ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]")
    for _, message in ipairs(messages) do
        local msgText = message.text
        if msgText then
            msgText = msgText:gsub("|c%x%x%x%x%x%x%x%x", "")
                :gsub("|r", "")
                :gsub("|H.-|h", "")
                :gsub("|h", "")
                :gsub("|n", "\n")
                :gsub("|t", "\t")
            if fmt and message.timestamp then
                local ok, stamp = pcall(date, fmt, message.timestamp)
                if ok and type(stamp) == "string" and stamp ~= "" then
                    msgText = stamp .. " " .. msgText
                end
            end
            n = n + 1
            parts[n] = msgText
        end
    end
    if n == 0 then return "" end
    return table.concat(parts, "\n") .. "\n"
end

function MessageStorage:ClearAll()
    Reset()
    if ChatterNatterDB then ChatterNatterDB.messageLog = nil end
end
