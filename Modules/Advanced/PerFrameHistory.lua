local addonName, ChatterNatter = ...

--  Chat history (per chat window)
--
--  Remembers the last lines of player chat in each chat window and puts them
--  back after a /reload or login, below the login messages (other addons'
--  "loaded" lines, played time) once those have finished.
--
--  Recording: a Blizzard message filter that only READS the line and returns
--  false (never changes or hides anything). It is registered only outside
--  group instances on Retail/Forever, and skips protected values, so instance
--  chat stays fully Blizzard-owned and is not recorded.
--
--  Saved per character in ChatterNatterDB.chatHistory:
--    [frameID] = { lastLineID = n, lines = { { t = epoch, text = "...",
--                                              r = .., g = .., b = .. }, ... } }
--  Oldest first on logout. While running, `head` marks the oldest ring slot;
--  full buffers overwrite that slot instead of shifting every saved line.

local PerFrameHistory = {}
ChatterNatter:RegisterModule("PerFrameHistory", PerFrameHistory)

local HARD_MAX = 200
local EMPTY = {}

local function Linearize(entry)
    local lines, head = entry.lines, entry.head
    if head and head > 1 and head <= #lines then
        local ordered = {}
        for i = 1, #lines do ordered[i] = lines[(head + i - 2) % #lines + 1] end
        entry.lines = ordered
    end
    entry.head = nil
    return entry.lines
end

local function NextLine(entry, limit)
    local lines = entry.lines
    -- A setting change may shrink or grow the buffer. Reorder only then.
    if #lines ~= limit then
        lines = Linearize(entry)
        if #lines > limit then
            local newest = {}
            for i = #lines - limit + 1, #lines do newest[#newest + 1] = lines[i] end
            entry.lines, lines = newest, newest
        end
    end
    if #lines < limit then
        local line = {}
        lines[#lines + 1] = line
        return line
    end
    local head = entry.head or 1
    local line = lines[head]
    if type(line) ~= "table" then line = {}; lines[head] = line end
    entry.head = head % limit + 1
    return line
end

-- event -> { chat type for the colour, label }
local EVENTS = {
    CHAT_MSG_SAY                  = { "SAY",                  "says" },
    CHAT_MSG_YELL                 = { "YELL",                 "yells" },
    CHAT_MSG_GUILD                = { "GUILD",                "[Guild]" },
    CHAT_MSG_OFFICER              = { "OFFICER",              "[Officer]" },
    CHAT_MSG_PARTY                = { "PARTY",                "[Party]" },
    CHAT_MSG_PARTY_LEADER         = { "PARTY_LEADER",         "[Party Leader]" },
    CHAT_MSG_RAID                 = { "RAID",                 "[Raid]" },
    CHAT_MSG_RAID_LEADER          = { "RAID_LEADER",          "[Raid Leader]" },
    CHAT_MSG_RAID_WARNING         = { "RAID_WARNING",         "[Raid Warning]" },
    CHAT_MSG_INSTANCE_CHAT        = { "INSTANCE_CHAT",        "[Instance]" },
    CHAT_MSG_INSTANCE_CHAT_LEADER = { "INSTANCE_CHAT_LEADER", "[Instance Leader]" },
    CHAT_MSG_WHISPER              = { "WHISPER",              "[From]" },
    CHAT_MSG_WHISPER_INFORM       = { "WHISPER_INFORM",       "[To]" },
    CHAT_MSG_BN_WHISPER           = { "BN_WHISPER",           "[From]" },
    CHAT_MSG_BN_WHISPER_INFORM    = { "BN_WHISPER_INFORM",    "[To]" },
    CHAT_MSG_CHANNEL              = { "CHANNEL",              nil },
}

local function Enabled()
    return ChatterNatter:GetSetting("enablePerFrameHistory") ~= false
end

local IsSecret = ChatterNatter.IsSecret

local function Plain(v)
    if v == nil or IsSecret(v) or type(v) ~= "string" then return nil end
    return v
end

local function Limit()
    local n = tonumber(ChatterNatter:GetSetting("perFrameHistoryLimit")) or 100
    if n < 0 then n = 0 end
    if n > HARD_MAX then n = HARD_MAX end
    return math.floor(n)
end

local function Store()
    ChatterNatterDB = ChatterNatterDB or {}
    if type(ChatterNatterDB.chatHistory) ~= "table" then ChatterNatterDB.chatHistory = {} end
    -- Old per-type format from earlier versions: dropped (it had no times).
    ChatterNatterDB.perFrameHistory = nil
    ChatterNatterDB.perFrameHistoryMeta = nil
    return ChatterNatterDB.chatHistory
end

local function ShortName(name)
    if type(name) ~= "string" then return nil end
    return name:match("^([^%-]+)") or name
end

-- The line as it will be shown again (without time - added at restore).
local function Compose(event, info, msg, author, channelIndex, channelName)
    local who = ShortName(author)
    local label = info[2]
    if event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL" then
        return string.format("%s %s: %s", who or "?", label, msg)
    end
    if event == "CHAT_MSG_CHANNEL" then
        local ch = channelName and channelName ~= "" and channelName or "Channel"
        if type(channelIndex) == "number" and channelIndex > 0 then
            ch = channelIndex .. ". " .. ch
        end
        label = "[" .. ch .. "]"
    end
    if who and who ~= "" then
        return string.format("%s %s: %s", label, who, msg)
    end
    return string.format("%s %s", label, msg)
end

-- Does chat window `cf` show this kind of line, by its own tab settings
-- (right-click tab > Settings)? Message filters run for every window that
-- receives the event, before the game checks this, so without it a guild
-- line was saved into every tab. Mirrors the game's own check; when the
-- window's lists can't be read, answers yes (old behaviour).
local eventGroups -- event -> { group, ... }
local function GroupsFor(event)
    if not eventGroups then
        eventGroups = {}
        if type(ChatTypeGroup) == "table" then
            for group, events in pairs(ChatTypeGroup) do
                if type(events) == "table" then
                    for _, ev in pairs(events) do
                        if type(ev) == "string" then
                            eventGroups[ev] = eventGroups[ev] or {}
                            table.insert(eventGroups[ev], group)
                        end
                    end
                end
            end
        end
    end
    return eventGroups[event]
end

local function FrameShows(cf, event, channelName, zoneChannelID)
    if not cf then return false end
    if event == "CHAT_MSG_CHANNEL" then
        local list = cf.channelList
        if type(list) ~= "table" then return true end
        local want = type(channelName) == "string" and channelName:upper() or nil
        local zones = type(cf.zoneChannelList) == "table" and cf.zoneChannelList or EMPTY
        for i, name in pairs(list) do
            if want and type(name) == "string" and name:upper() == want then return true end
            if type(zoneChannelID) == "number" and zoneChannelID > 0 and zones[i] == zoneChannelID then
                return true
            end
        end
        return false
    end
    local types = cf.messageTypeList
    if type(types) ~= "table" then return true end
    -- The plain type ("GUILD", "WHISPER" for WHISPER_INFORM) or any message
    -- group that contains the event.
    local info = EVENTS[event]
    local plain = info and info[1]:gsub("_INFORM$", "") or event:gsub("^CHAT_MSG_", ""):gsub("_INFORM$", "")
    local groups = GroupsFor(event) or EMPTY
    for _, have in pairs(types) do
        if have == plain then return true end
        for _, g in ipairs(groups) do
            if have == g then return true end
        end
    end
    return false
end

-- Event args after (message, author): language, channelString, target,
-- flags, zoneChannelID, channelIndex, channelBaseName, languageID, lineID ...
local function HistoryFilter(self, event, msg, author, _, _, _, _, zoneChannelID, channelIndex, channelBaseName, _, lineID)
    if not Enabled() then return false end
    local info = EVENTS[event]
    if not info then return false end
    -- Whispers living only in the whisper window are not main-chat history.
    if info[1]:find("WHISPER", 1, true) and ChatterNatter:GetSetting("enableWhisperWindow")
        and ChatterNatter:GetSetting("whisperWindowOnly") ~= false then
        return false
    end
    msg, author = Plain(msg), Plain(author)
    if not msg then return false end
    if IsSecret(lineID) or IsSecret(channelIndex) or IsSecret(channelBaseName)
        or IsSecret(zoneChannelID) then return false end

    local frameID = self and self.GetID and self:GetID()
    if type(frameID) ~= "number" or frameID == 2 then return false end -- 2 = combat log
    local channelName = Plain(channelBaseName)
    if not FrameShows(self, event, channelName, zoneChannelID) then return false end
    local limit = Limit()
    if limit == 0 then return false end

    local store = Store()
    local entry = store[frameID]
    if type(entry) ~= "table" or type(entry.lines) ~= "table" then
        entry = { lines = {} }
        store[frameID] = entry
    end
    -- The same line reaches each filter once per window; skip repeats.
    if lineID ~= nil and entry.lastLineID == lineID then return false end
    entry.lastLineID = lineID

    local r, g, b = 1, 1, 1
    local cti = ChatTypeInfo and ChatTypeInfo[info[1]]
    if cti and type(cti.r) == "number" then r, g, b = cti.r, cti.g, cti.b end

    local line = NextLine(entry, limit)
    line.t = time()
    line.text = Compose(event, info, msg, author, channelIndex, channelName)
    line.r, line.g, line.b = r, g, b
    line.e, line.c = event, channelName
    line.z = type(zoneChannelID) == "number" and zoneChannelID > 0 and zoneChannelID or nil
    return false
end

local function TimeText(t)
    if ChatterNatter:GetSetting("showTimestamps") == false or type(t) ~= "number" then return "" end
    local fmt = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]"
    local ok, s = pcall(date, fmt, t)
    if not ok or type(s) ~= "string" then return "" end
    return s .. " "
end

-- Lines this module put back, so "Hide addon login messages" leaves them alone
-- (they carry no chat event, like addon prints). Keyed by Blizzard's stored
-- entry, and by text where a frame has no readable buffer.
local HISTORY_ENTRIES = setmetatable({}, { __mode = "k" })
local HISTORY_TEXT = {}

function PerFrameHistory:IsHistoryLine(entry, text)
    if entry ~= nil and HISTORY_ENTRIES[entry] then return true end
    return type(text) == "string" and HISTORY_TEXT[text] == true
end

local function AddHistoryLine(frame, text, r, g, b)
    HISTORY_TEXT[text] = true
    pcall(frame.AddMessage, frame, text, r, g, b)
    local hb = frame.historyBuffer
    local e = hb and hb.GetEntryAtIndex and hb:GetEntryAtIndex(1)
    if type(e) == "table" then HISTORY_ENTRIES[e] = true end
end

-- Restored lines go at the BOTTOM, after the login messages (addon "loaded"
-- lines, played time), as an ordinary AddMessage - exactly what any addon's
-- print does. Each line carries its saved time (yellow, like live stamps);
-- the timestamp feature leaves lines that already have one alone.
function PerFrameHistory:Restore()
    if not Enabled() then return end
    local store = Store()
    local dim = ChatterNatter:GetSetting("perFrameHistoryDim") ~= false
    local kh = ChatterNatter.KeywordHighlighting
    if kh then kh.suppressSounds = true end
    -- Restored lines are not news (unread counters ignore them).
    ChatterNatter.restoringHistory = true

    for frameID, entry in pairs(store) do
        local frame = type(frameID) == "number" and _G["ChatFrame" .. frameID]
        local lines = type(entry) == "table" and entry.lines
        if type(lines) == "table" then lines = Linearize(entry) end
        -- Only lines this tab still shows (its settings may have changed since,
        -- and history saved by older versions had every tab's lines in it -
        -- those carry no event and are dropped).
        local keep = {}
        if frame and frameID ~= 2 and type(lines) == "table" then
            for _, l in ipairs(lines) do
                if type(l) == "table" and type(l.text) == "string" and type(l.e) == "string"
                    and FrameShows(frame, l.e, l.c, l.z) then
                    keep[#keep + 1] = l
                end
            end
            entry.lines = keep
        end
        if #keep > 0 then
            AddHistoryLine(frame, "--------- Chat history ---------", 0.5, 0.5, 0.5)
            for _, l in ipairs(keep) do
                do
                    local r, g, b = l.r or 1, l.g or 1, l.b or 1
                    if dim then r, g, b = r * 0.6, g * 0.6, b * 0.6 end
                    local stamp = TimeText(l.t)
                    if stamp ~= "" then stamp = "|cffFFFF00" .. stamp:sub(1, -2) .. "|r " end
                    AddHistoryLine(frame, stamp .. l.text, r, g, b)
                end
            end
            AddHistoryLine(frame, "--------------------------------", 0.5, 0.5, 0.5)
        end
    end

    ChatterNatter.restoringHistory = false
    if kh then kh.suppressSounds = false end
end

-- Wait until the login burst is over: restore once no chat window has had a
-- new line for QUIET seconds (checked from our own timer), or after MAX_WAIT.
-- MIN_WAIT: some addons print several seconds in (Zygor's guide lines, a
-- second played-time request), after a short quiet spell; history must land
-- after them.
local QUIET, MIN_WAIT, MAX_WAIT, POLL = 3.0, 8.0, 25.0, 0.5

local function TotalLines()
    local n = 0
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.GetNumMessages then
            local ok, c = pcall(cf.GetNumMessages, cf)
            if ok and type(c) == "number" then n = n + c end
        end
    end
    return n
end

local function WhenQuiet(fn)
    local waited, quietFor, last = 0, 0, TotalLines()
    local function step()
        waited = waited + POLL
        local now = TotalLines()
        if now == last then quietFor = quietFor + POLL else quietFor, last = 0, now end
        if (quietFor >= QUIET and waited >= MIN_WAIT) or waited >= MAX_WAIT then
            fn()
            return
        end
        C_Timer.After(POLL, step)
    end
    C_Timer.After(POLL, step)
end

local function DoRestore()
    local ok, err = pcall(PerFrameHistory.Restore, PerFrameHistory)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r history restore: " .. tostring(err))
    end
end

-- Set once the login burst is over (see Initialize).
local loginSettled = false

local filtersOn = false

-- /cn history: what each tab has saved and what it's set to show.
function PerFrameHistory:Report()
    local p = function(s) print("|cff00ff00ChatterNatter:|r " .. s) end
    p("Chat history: " .. (Enabled() and "on" or "OFF") .. ", keeping " .. Limit() .. " lines per tab"
        .. ", recording " .. (filtersOn and "yes" or "no (in an instance, or off)"))
    local store = Store()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and i ~= 2 then
            local e = store[i]
            local n = (type(e) == "table" and type(e.lines) == "table") and #e.lines or 0
            local tagged = 0
            if n > 0 then
                for _, l in ipairs(e.lines) do if type(l) == "table" and l.e then tagged = tagged + 1 end end
            end
            local types = type(cf.messageTypeList) == "table" and cf.messageTypeList or nil
            local chans = type(cf.channelList) == "table" and cf.channelList or nil
            local tlist = {}
            if types then for _, t in pairs(types) do if #tlist < 6 then tlist[#tlist + 1] = tostring(t) end end end
            local clist = {}
            if chans then for _, c in pairs(chans) do clist[#clist + 1] = tostring(c) end end
            p(string.format("  %d. %s: %d saved (%d new-style) | types: %s | channels: %s",
                i, tostring(cf.name or "?"), n, tagged,
                types and (#tlist > 0 and table.concat(tlist, ", ") .. (#tlist >= 6 and ", ..." or "") or "none") or "unreadable",
                chans and (#clist > 0 and table.concat(clist, ", ") or "none") or "unreadable"))
        end
    end
end

function PerFrameHistory:Clear()
    if ChatterNatterDB then ChatterNatterDB.chatHistory = {} end
end

-- Preserve the chronological saved format for older addon versions too.
local saveFrame = CreateFrame("Frame")
saveFrame:RegisterEvent("PLAYER_LOGOUT")
saveFrame:SetScript("OnEvent", function()
    local store = ChatterNatterDB and ChatterNatterDB.chatHistory
    if type(store) ~= "table" then return end
    for _, entry in pairs(store) do
        if type(entry) == "table" and type(entry.lines) == "table" then Linearize(entry) end
    end
end)

local function UpdateFilters()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
    if not (addFilter and removeFilter) then return end
    local restricted = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted()
    local want = Enabled() and not restricted
    if want == filtersOn then return end
    filtersOn = want
    for event in pairs(EVENTS) do
        pcall(removeFilter, event, HistoryFilter)
        if want then pcall(addFilter, event, HistoryFilter) end
    end
end

local function Restricted()
    return ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() or false
end

-- With "Hide addon login messages" on, history can go back straight away:
-- anything addons print after it is hidden, so it still ends up last.
local function EarlyRestore()
    return ChatterNatter:GetSetting("hideLoginMessages") == true
end

-- Once per session, after the login messages have died down (see
-- WhenQuiet), or early (see above). Logged in inside an instance: wait
-- until you leave, so instance chat stays Blizzard-owned.
local function TryRestore(early)
    if PerFrameHistory._restored or not Enabled() then return end
    if not (loginSettled or early) then return end
    if Restricted() then
        PerFrameHistory._restorePending = true
        return
    end
    PerFrameHistory._restored = true
    PerFrameHistory._restorePending = nil
    DoRestore()
end

function PerFrameHistory:RefreshAll()
    Store()
    if not self._restrictionHooked and ChatterNatter.OnChatRestrictionChanged then
        self._restrictionHooked = true
        ChatterNatter:OnChatRestrictionChanged(function()
            UpdateFilters()
            if PerFrameHistory._restorePending then TryRestore() end
        end)
    end
    UpdateFilters()
end

function PerFrameHistory:Initialize()
    self:RefreshAll()
    if self._waiting then return end
    self._waiting = true
    -- Hiding on: a moment for the chat tabs to finish setting up, then restore.
    if EarlyRestore() then
        C_Timer.After(1, function() TryRestore(true) end)
    end
    -- Once login has gone quiet: hide the login messages (if that's on), then
    -- put the history back underneath (unless it already went back early;
    -- restored lines are marked, so the clean-up leaves them alone).
    WhenQuiet(function()
        loginSettled = true
        local tools = ChatterNatter.ChatTools
        if tools then tools.loginSettled = true end
        if tools and tools.HideLoginMessages then
            local ok, err = pcall(tools.HideLoginMessages, tools)
            if not ok and ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r hide login messages: " .. tostring(err))
            end
        end
        TryRestore()
    end)
end
