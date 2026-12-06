local addonName, ChatterNatter = ...

--  Merge repeated messages
--
--  When the same player sends the same text again in a public channel (Trade,
--  LookingForGroup, General, Say, Yell) within a few minutes, the repeat is
--  not shown as a new line. Instead the first line gets a counter: "(x3)".
--
--  How
--    * A Blizzard message filter (the supported way to hide a chat line)
--      hides the repeat.
--    * The first line's text gets the counter appended:
--        - Retail/Forever: through the display engine (our layer, plus
--          Blizzard's stored copy so links keep lining up).
--        - Classic: on the chat window's own stored line.
--  Like ChatterNatter's other filters it only runs in the open world on
--  Retail/Forever, and it needs the display engine there (without it the
--  counter could not be drawn, so repeats are simply shown).

local RepeatCollapse = {}

local Links = ChatterNatter.Links
local SUFFIX_COLOR = "|cff9d9d9d"
local SUFFIX_PATTERN = " |cff9d9d9d%(x%d+%)|r$"

local EVENTS = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL",
}

local groups = {}      -- key -> { time, count, lineID, author, body }
local decisions = {}   -- lineID -> group (repeat to hide) | false (show)
local lastCleanup = 0

local IsSecret = ChatterNatter.IsSecret

local SecureClient = ChatterNatter.IsSecureClient

local function Enabled()
    return ChatterNatter:GetSetting("collapseRepeats") == true
end

local function Window()
    return tonumber(ChatterNatter:GetSetting("collapseRepeatsWindow")) or 120
end

local function Normalize(msg)
    return (msg:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local PLAYER_NAME = UnitName("player")
local function IsMe(author)
    if not PLAYER_NAME then PLAYER_NAME = UnitName("player") end
    local short = author:match("^([^%-]+)")
    return author == PLAYER_NAME or short == PLAYER_NAME
end

local function Cleanup(now)
    if now - lastCleanup < 30 then return end
    lastCleanup = now
    local window = Window()
    for key, g in pairs(groups) do
        if now - g.time > window then groups[key] = nil end
    end
    -- Decisions only matter while every chat window handles the same line.
    local n = 0
    for _ in pairs(decisions) do n = n + 1 end
    if n > 400 then wipe(decisions) end
end

--  Writing the counter onto the first line
local function WithCount(text, count)
    text = text:gsub(SUFFIX_PATTERN, "")
    return text .. " " .. SUFFIX_COLOR .. "(x" .. count .. ")|r"
end

-- Is this stored line the group's first line?
local function Predicate(g)
    local idTag = g.lineID and (":" .. tostring(g.lineID) .. ":") or nil
    local body = g.body
    local short = g.author:match("^([^%-]+)") or g.author
    return function(text)
        if idTag and text:find("|Hplayer:", 1, true) and text:find(idTag, 1, true) then
            return true
        end
        -- Fallback (link formats differ between clients): same text, same
        -- sender name.
        local plain = Links.PlainText(text)
        return plain:find(body, 1, true) ~= nil and plain:find(short, 1, true) ~= nil
    end
end

-- Classic clients: rewrite the newest matching line in the chat window's own
-- buffer and redraw it.
local function RewriteClassic(cf, predicate, rewrite)
    local hb = cf.historyBuffer
    if not (hb and hb.GetEntryAtIndex and hb.GetNumElements) then return 0 end
    for i = 1, hb:GetNumElements() do
        local entry = hb:GetEntryAtIndex(i)
        local msg = entry and entry.message
        if type(msg) == "string" and predicate(msg) then
            entry.message = rewrite(msg)
            if cf.MarkDisplayDirty then pcall(cf.MarkDisplayDirty, cf)
            elseif cf.RefreshDisplay then pcall(cf.RefreshDisplay, cf) end
            return 1
        end
    end
    return 0
end

local function UpdateFirstLine(cf, g)
    local count = g.count
    local predicate = Predicate(g)
    local rewrite = function(text) return WithCount(text, count) end
    if SecureClient() then
        local engine = ChatterNatter.DisplayEngine
        if engine and engine.RewriteLines then
            return engine:RewriteLines(cf, predicate, rewrite, 1)
        end
        return 0
    end
    return RewriteClassic(cf, predicate, rewrite)
end

--  Filter
local function Filter(cf, event, msg, author, ...)
    if not Enabled() then return false end
    if IsSecret(msg) or IsSecret(author) then return false end
    if type(msg) ~= "string" or type(author) ~= "string" or msg == "" or author == "" then return false end
    if IsMe(author) then return false end

    local lineID = select(9, ...)
    if IsSecret(lineID) then return false end
    local channel = select(7, ...)
    if IsSecret(channel) or type(channel) ~= "string" then channel = "" end

    -- Every chat window showing this line asks; answer each the same way.
    if lineID ~= nil and decisions[lineID] ~= nil then
        local g = decisions[lineID]
        if g then
            pcall(UpdateFirstLine, cf, g)
            return true
        end
        return false
    end

    local now = GetTime()
    Cleanup(now)

    local key = event .. "\1" .. channel:lower() .. "\1" .. author:lower() .. "\1" .. Normalize(msg)
    local g = groups[key]
    if g and (now - g.time) <= Window() then
        g.count = g.count + 1
        g.time = now
        if lineID ~= nil then decisions[lineID] = g end
        local ok, changed = pcall(UpdateFirstLine, cf, g)
        if ok and changed and changed > 0 then
            return true
        end
        -- The first line has gone (cleared, scrolled out of the buffer): show
        -- this one and count from it instead.
        if lineID ~= nil then decisions[lineID] = false end
    end

    groups[key] = {
        time = now, count = 1, lineID = lineID, author = author,
        body = Links.PlainText(msg),
    }
    if lineID ~= nil then decisions[lineID] = false end
    return false
end

--  Lifecycle
local function ShouldRun()
    if not Enabled() then return false end
    if ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() then return false end
    if SecureClient() then
        local engine = ChatterNatter.DisplayEngine
        return engine and engine.ShouldBeActive and engine:ShouldBeActive() or false
    end
    return true
end

function RepeatCollapse:RefreshAll()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
    if not (addFilter and removeFilter) then return end
    local want = ShouldRun()
    for _, ev in ipairs(EVENTS) do
        pcall(removeFilter, ev, Filter)
        if want then pcall(addFilter, ev, Filter) end
    end
    if not want then
        wipe(groups)
        wipe(decisions)
    end
end

function RepeatCollapse:Initialize()
    self:RefreshAll()
    if ChatterNatter.OnChatRestrictionChanged then
        ChatterNatter:OnChatRestrictionChanged(function() RepeatCollapse:RefreshAll() end)
    end
end

ChatterNatter:RegisterModule("RepeatCollapse", RepeatCollapse)
