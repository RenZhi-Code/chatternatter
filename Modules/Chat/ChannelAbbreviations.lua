local addonName, ChatterNatter = ...

-- Channel Abbreviations

local ChannelAbbreviations = {}
local reapplyToken = 0

local CHAT_TYPE_FORMATS = {
    CHAT_GUILD_GET = "Guild",
    CHAT_OFFICER_GET = "Officer",
    CHAT_PARTY_GET = "Party",
    CHAT_PARTY_LEADER_GET = "Party",
    CHAT_RAID_GET = "Raid",
    CHAT_RAID_LEADER_GET = "Raid",
    CHAT_RAID_WARNING_GET = "Raid",
    CHAT_INSTANCE_CHAT_GET = "Instance",
    CHAT_INSTANCE_CHAT_LEADER_GET = "Instance",
    CHAT_BATTLEGROUND_GET = "Battleground",
    CHAT_BATTLEGROUND_LEADER_GET = "Battleground",
}

local CHANNEL_ABBREVIATIONS = {
    ["General"] = "|cffffffff[|r|cffffcc00GEN|r|cffffffff]|r",
    ["Trade"] = "|cffffffff[|r|cffff6b26T|r|cffffffff]|r",
    ["LocalDefense"] = "|cffffffff[|r|cffff0000LD|r|cffffffff]|r",
    ["WorldDefense"] = "|cffffffff[|r|cffff4040WD|r|cffffffff]|r",
    ["LookingForGroup"] = "|cffffffff[|r|cffff8800LFG|r|cffffffff]|r",
    ["Guild"] = "|cffffffff[|r|cff40ff40G|r|cffffffff]|r",
    ["Officer"] = "|cffffffff[|r|cff40c040O|r|cffffffff]|r",
    ["Party"] = "|cffffffff[|r|cffaaaaffP|r|cffffffff]|r",
    ["Raid"] = "|cffffffff[|r|cffff7f00R|r|cffffffff]|r",
    ["Instance"] = "|cffffffff[|r|cffff7f00I|r|cffffffff]|r",
    ["Say"] = "|cffffffff[|r|cffffffffS|r|cffffffff]|r",
    ["Yell"] = "|cffffffff[|r|cffff2020Y|r|cffffffff]|r",
    ["Whisper"] = "|cffffffff[|r|cffff80ffW|r|cffffffff]|r",
    ["Emote"] = "|cffffffff[|r|cffffaa00E|r|cffffffff]|r",
    ["AFK"] = "|cffffffff[|r|cffffff00AFK|r|cffffffff]|r",
    ["DND"] = "|cffffffff[|r|cffff0000DND|r|cffffffff]|r",
    ["Battleground"] = "|cffffffff[|r|cffffaa00BG|r|cffffffff]|r",
    ["Battleground Leader"] = "|cffffffff[|r|cffffaa00BGL|r|cffffffff]|r",
    ["Arena"] = "|cffffffff[|r|cffff0000A|r|cffffffff]|r",
}

--  Zone in the tag
--
--  General and LocalDefense are per-zone, so "[GEN]" alone loses where the
--  line came from. The channel's display name carries the zone after " - "
--  ("1. General - Elwynn Forest"; the separator is the same in every
--  language), so we read it from there.
-- Channels whose name carries the zone you're in after " - ".
-- Trade is left out on purpose: its suffix is never your city ("Trade -
-- City" on Classic, a server label like "Trade - French 35" on Forever).
local ZONE_CHANNELS = { General = true, LocalDefense = true }
local BRACKET_CLOSE = "|cffffffff]|r"
local ZONE_COLOR = "|cffbbbbbb"
local GENERIC_FIRST = { Isle = true, Isles = true, Island = true, Mount = true }
local SHORT_ZONE_MAX = 12

local function ShortZone(zone)
    local z = zone:gsub("^The ", "")
    if #z <= SHORT_ZONE_MAX then return z end
    local first = z:match("^(%S+)")
    if first and GENERIC_FIRST[first] then
        local last = z:match("(%S+)$")
        if last and last ~= first then return last end
    end
    if first and #first >= 4 then return first end
    return z:sub(1, SHORT_ZONE_MAX)
end
ChannelAbbreviations.ShortZone = ShortZone

-- True while the line being processed is a channel notice ("Changed
-- Channel:", "Joined Channel:", "Left Channel:"). Set per line below.
local currentIsNotice = false

-- The words a notice starts with, from the game's own (translated) strings,
-- e.g. CHAT_YOU_CHANGED_NOTICE = "Changed Channel: |Hchannel:...".
local noticeStarts
local function NoticeStarts()
    if noticeStarts then return noticeStarts end
    noticeStarts = {}
    local seen = {}
    local function add(s)
        if type(s) ~= "string" then return end
        local lead = s:match("^(.-)|H") or s:match("^(.-)%%")
        if lead and #lead >= 3 and not seen[lead] then
            seen[lead] = true
            noticeStarts[#noticeStarts + 1] = lead
        end
    end
    add(_G.CHAT_YOU_CHANGED_NOTICE)
    add(_G.CHAT_YOU_JOINED_NOTICE)
    add(_G.CHAT_YOU_LEFT_NOTICE)
    add("Changed Channel: |H")
    add("Joined Channel: |H")
    add("Left Channel: |H")
    return noticeStarts
end

local function IsChannelNotice(text)
    local ctx = ChatterNatter.messageContext
    if ctx and ctx.event == "CHAT_MSG_CHANNEL_NOTICE" then return true end
    -- Classic: no event context; match the start of the line (a timestamp
    -- may already be in front, so look near the start, not only at it).
    local head = text:sub(1, 80)
    for _, lead in ipairs(NoticeStarts()) do
        local at = head:find(lead, 1, true)
        if at and at <= 40 then return true end
    end
    return false
end

-- Zone from a channel's display text ("1. General - Elwynn Forest"), or nil
-- if the zone option is off or the channel isn't a per-zone one.
--   short / full : on every General/LocalDefense tag
--   notices      : full zone, but only on "Changed Channel" type notices
local function ZoneFor(channelKey, displayText)
    if not ZONE_CHANNELS[channelKey] or type(displayText) ~= "string" then return nil end
    local mode = ChatterNatter:GetSetting("channelAbbrevZone")
    if mode == "notices" then
        if not currentIsNotice then return nil end
    elseif mode ~= "short" and mode ~= "full" then
        return nil
    end
    local zone = displayText:match(" %- (.+)$")
    if not zone or zone == "" then return nil end
    zone = zone:gsub("%s+$", "")
    if mode == "short" then zone = ShortZone(zone) end
    return zone
end

local function WithZone(abbrev, zone)
    if not zone or not abbrev then return abbrev end
    local n = #BRACKET_CLOSE
    if abbrev:sub(-n) ~= BRACKET_CLOSE then return abbrev end
    return abbrev:sub(1, -n - 1) .. " " .. ZONE_COLOR .. zone .. "|r" .. BRACKET_CLOSE
end

-- Built tag per channel, reused until that channel's settings change
-- (this runs for every chat line, so it shouldn't build strings each time).
local abbrevCache = {}

function ChannelAbbreviations:GetAbbreviation(channelName)
    if ChatterNatterDB and ChatterNatterDB.channelAbbreviations and ChatterNatterDB.channelAbbreviations[channelName] then
        local settings = ChatterNatterDB.channelAbbreviations[channelName]

        if not settings.enabled then
            return nil
        end

        local c = abbrevCache[channelName]
        if c and c.settings == settings and c.text == settings.text and c.color == settings.color then
            return c.value
        end
        local value = "|cffffffff[|r|c" .. tostring(settings.color) .. tostring(settings.text) .. "|r|cffffffff]|r"
        abbrevCache[channelName] = { settings = settings, text = settings.text, color = settings.color, value = value }
        return value
    end

    return CHANNEL_ABBREVIATIONS[channelName]
end

function ChannelAbbreviations:Initialize()
    self:UpdateChannelWatcher(ChatterNatter:GetSetting("useChannelAbbreviations"))
    self:SetupLootMessageFormatting()
    self:HookChatFrameHistory()
    self:SetupSpeechFilters()

    if not ChatterNatter:GetSetting("useChannelAbbreviations") then
        self:RestoreChatTypeFormats()
        return
    end

    ChatterNatter:RegisterAddMessageProcessor("ChannelAbbreviations", function(text)
        if ChatterNatter:GetSetting("useChannelAbbreviations") then
            return ChannelAbbreviations:ProcessChannelAbbreviations(text)
        end
        return text
    end, 10)

    self:ApplyChatTypeFormats()
end

function ChannelAbbreviations:HookChatFrameHistory()
    -- Hover tooltips are handled once, in ChatterNatter.lua (addon:HookTooltips)
    -- via ChatterNatter.Links:ShowTooltip. A second hook here used to show
    -- every tooltip twice and opened profession windows on "trade:" links.
end

function ChannelAbbreviations:SetupLootMessageFormatting()
    if self._lootFrameCreated then return end
    self._lootFrameCreated = true

    local frame = CreateFrame("FRAME", "ChatterNatterLootFrame")
    frame:RegisterEvent('PLAYER_ENTERING_WORLD')
    frame:RegisterEvent('ZONE_CHANGED_NEW_AREA')
    frame:RegisterEvent('PLAYER_DIFFICULTY_CHANGED')
    frame:RegisterEvent('GROUP_ROSTER_UPDATE')

    local function eventHandler()
        if ChatterNatter.LootCurrencyCustomizer then
            ChatterNatter.LootCurrencyCustomizer:ApplyCustomPrefixes()
        end
        if ChatterNatter:GetSetting("useChannelAbbreviations") then
            ChannelAbbreviations:QueueChatTypeFormatReapply()
        end
    end

    frame:SetScript("OnEvent", eventHandler)
    eventHandler()
end

function ChannelAbbreviations:QueueChatTypeFormatReapply()
    reapplyToken = reapplyToken + 1
    local token = reapplyToken

    local function ReapplyIfCurrent()
        if token == reapplyToken then
            ChannelAbbreviations:ApplyChatTypeFormats()
        end
    end

    if ChatterNatter.Performance and ChatterNatter.Performance.AfterDelay then
        ChatterNatter.Performance:AfterDelay(0.1, ReapplyIfCurrent)
        ChatterNatter.Performance:AfterDelay(1.0, ReapplyIfCurrent)
        ChatterNatter.Performance:AfterDelay(3.0, ReapplyIfCurrent)
    else
        C_Timer.After(0.1, ReapplyIfCurrent)
        C_Timer.After(1.0, ReapplyIfCurrent)
        C_Timer.After(3.0, ReapplyIfCurrent)
    end
end

function ChannelAbbreviations:EnableChannelAbbreviations()
    self:Initialize()
end

function ChannelAbbreviations:DisableChannelAbbreviations()
    self:UpdateChannelWatcher(false)
    ChatterNatter:UnregisterAddMessageProcessor("ChannelAbbreviations")
    self:RestoreChatTypeFormats()
end

function ChannelAbbreviations:GetFormatAbbreviation(channelName)
    local formatted = self:GetAbbreviation(channelName)
    if not formatted then
        return nil
    end

    return formatted:gsub("%%", "%%%%")
end

function ChannelAbbreviations:ApplyChatTypeFormats()
    -- Midnight-engine clients: CHAT_*_GET are read by Blizzard's secure chat
    -- handler. Overwriting them from addon code taints that handler (see
    -- ChatterNatter:IsSecureChatClient), so leave Blizzard's strings alone.
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() then
        return
    end

    self._originalChatTypeFormats = self._originalChatTypeFormats or {}

    for globalName, channelName in pairs(CHAT_TYPE_FORMATS) do
        if self._originalChatTypeFormats[globalName] == nil then
            self._originalChatTypeFormats[globalName] = _G[globalName]
        end

        local abbrev = self:GetFormatAbbreviation(channelName)
        if abbrev and _G[globalName] then
            _G[globalName] = abbrev .. " %s: "
        elseif not abbrev and self._originalChatTypeFormats[globalName] ~= nil then
            -- This channel's tag is off: put the game's own text back
            -- (otherwise an earlier "[G] %s: " stays until /reload).
            _G[globalName] = self._originalChatTypeFormats[globalName]
        end
    end
end

function ChannelAbbreviations:RestoreChatTypeFormats()
    if not self._originalChatTypeFormats then
        return
    end

    for globalName, originalValue in pairs(self._originalChatTypeFormats) do
        _G[globalName] = originalValue
    end
end

--  Language-independent channel matching
--
--  Channel NAMES are translated ("General" / "Allgemein" / "Général"), so
--  matching them only works on English clients. Every CHAT_MSG_CHANNEL event
--  also carries the channel's built-in type id (arg7), which is the same in
--  every language, plus the number the player types to talk in it (arg8, the
--  number inside the |Hchannel:channel:N|h link). We learn number -> type
--  from the events as they arrive, then abbreviate by type.
local CHANNEL_TYPE_KEYS = {
    [1]  = "General",
    [2]  = "Trade",
    [22] = "LocalDefense",
    [23] = "WorldDefense",
    [26] = "LookingForGroup",
}

local channelTypeByNumber = {}

local function LearnChannel(number, typeId)
    if ChatterNatter.SafeText and (ChatterNatter.SafeText:IsSecret(number) or ChatterNatter.SafeText:IsSecret(typeId)) then
        return
    end
    number, typeId = tonumber(number), tonumber(typeId)
    if number and number > 0 and typeId and typeId > 0 then
        channelTypeByNumber[number] = typeId
    end
end

local channelWatcher = CreateFrame("Frame")
function ChannelAbbreviations:UpdateChannelWatcher(enabled)
    channelWatcher:UnregisterAllEvents()
    wipe(channelTypeByNumber)
    if enabled then
        channelWatcher:RegisterEvent("CHAT_MSG_CHANNEL")
        channelWatcher:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
        channelWatcher:RegisterEvent("CHANNEL_UI_UPDATE")
    end
end
channelWatcher:SetScript("OnEvent", function(_, event, ...)
    if event == "CHANNEL_UI_UPDATE" then
        -- Channels were renumbered (joined/left): forget and relearn.
        wipe(channelTypeByNumber)
        return
    end
    local typeId, number = select(7, ...), select(8, ...)
    pcall(LearnChannel, number, typeId)
end)

-- Search patterns for the name pass, built once (they used to be rebuilt
-- for all channels on every chat line).
local namePatterns
local function NamePatterns()
    if namePatterns then return namePatterns end
    namePatterns = {}
    for channelName in pairs(CHANNEL_ABBREVIATIONS) do
        local e = channelName:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        namePatterns[#namePatterns + 1] = {
            name = channelName,
            link = "(|Hchannel:[^|]+|h)%[(%d*%.? *" .. e .. "[^%]]*)%](|h)",
            numbered = "%[(%d+[%.%,]%s*" .. e .. "[^%]]*)%]",
            simple = "%[" .. e .. "%]",
            simplePos = "()%[" .. e .. "%]",
        }
    end
    -- Longer names first, so "Battleground Leader" is tried before "Battleground"
    table.sort(namePatterns, function(a, b) return #a.name > #b.name end)
    return namePatterns
end

-- Abbreviate every |Hchannel:channel:N|h[...]|h whose type we know. The link
-- itself is kept, so clicking the short tag still opens that channel.
local function AbbreviateByChannelType(self, text)
    return (text:gsub("(|Hchannel:channel:(%d+)|h)%[([^%]]*)%](|h)", function(open, number, display, close)
        local key = CHANNEL_TYPE_KEYS[channelTypeByNumber[tonumber(number)]]
        local short = key and self:GetAbbreviation(key)
        if not short then return nil end -- unknown/custom channel: leave for the name pass
        return open .. WithZone(short, ZoneFor(key, display)) .. close
    end))
end

function ChannelAbbreviations:ProcessChannelAbbreviations(text)
    if not text then return text end
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.ToString then
        local safe = ChatterNatter.SafeText:ToString(text)
        if not safe then
            return text
        end
        text = safe
    end

    local processedText = text

    if text:match("has come online") or text:match("has gone offline") then
        return text
    end

    if text:match("^|Hachievement:") or text:match("^|Hitem:") or
       text:match("^|Hspell:") or text:match("^|Hquest:") then
        return text
    end

    -- The display engine passes the line's event arguments along; learn the
    -- channel type from them first (our own event listener fires after the
    -- chat frames, so it would miss a channel's very first line).
    local ctx = ChatterNatter.messageContext
    if ctx and type(ctx.args) == "table" then
        pcall(LearnChannel, ctx.args[8], ctx.args[7])
    end
    currentIsNotice = IsChannelNotice(text)
    processedText = AbbreviateByChannelType(self, processedText)

    -- Every name pass needs a "[" (quick exit for most system lines)
    if not processedText:find("[", 1, true) then
        return processedText
    end

    for _, entry in ipairs(NamePatterns()) do
        local channelName = entry.name
        -- Quick exit: this channel's name isn't in the line at all
        local customAbbrev = processedText:find(channelName, 1, true) and self:GetAbbreviation(channelName)

        if customAbbrev then
            -- Replacement keeps "%" literal and adds the zone for per-zone channels.
            local function Tagged(display)
                return WithZone(customAbbrev, ZoneFor(channelName, display))
            end

            -- Keep the channel link around the tag so it stays clickable
            -- (right-click menu, click to talk in that channel).
            if processedText:find(entry.link) then
                processedText = processedText:gsub(entry.link, function(open, display, close)
                    return open .. Tagged(display) .. close
                end)
            end

            if processedText:find(entry.numbered) then
                processedText = processedText:gsub(entry.numbered, Tagged)
            end

            if processedText:find(entry.simple) then
                processedText = processedText:gsub(entry.simplePos, function(pos)
                    if pos > 2 then
                        local preceding = processedText:sub(pos - 2, pos - 1)
                        if preceding == "|h" then
                            return nil
                        end
                    end
                    if pos > 1 then
                        local prevChar = processedText:sub(pos - 1, pos - 1)
                        if prevChar == ":" or prevChar:match("%d") then
                            return nil
                        end
                    end
                    return customAbbrev
                end)
            end
        end
    end

    return processedText
end

function ChannelAbbreviations:RefreshAll()
    -- Loot/currency formats follow the settings too (e.g. after a profile
    -- or share code changes the message style or prefixes).
    local lc = ChatterNatter.LootCurrencyCustomizer
    if lc and lc.ApplyCustomPrefixes then pcall(lc.ApplyCustomPrefixes, lc) end

    if ChatterNatter:GetSetting("useChannelAbbreviations") then
        self:EnableChannelAbbreviations()
    else
        self:DisableChannelAbbreviations()
    end
end

function ChannelAbbreviations:Disable()
    self:DisableChannelAbbreviations()
end

--  Say / Yell / Whisper / Emote tags
--
--  These lines have no "[Channel]" for the name pass to replace ("Bob says:
--  hi"), so the tag is put in front instead: "[S] Bob says: hi". Which kind
--  of line it is comes from the line's event:
--    * Retail/Forever: the display engine passes it (messageContext.event).
--    * Classic: a message filter notes the event and its sender/text just
--      before the game draws the line (filters run right before AddMessage,
--      per chat window); the processor then matches the line to that note.
--      The filter never changes the message.
--  Each tag's text, colour and on/off come from its channel row (Say, Yell,
--  Whisper, Emote); those rows are off by default.
local SPEECH_EVENTS = {
    CHAT_MSG_SAY = "Say",
    CHAT_MSG_YELL = "Yell",
    CHAT_MSG_WHISPER = "Whisper",
    CHAT_MSG_WHISPER_INFORM = "Whisper",
    CHAT_MSG_BN_WHISPER = "Whisper",
    CHAT_MSG_BN_WHISPER_INFORM = "Whisper",
    CHAT_MSG_EMOTE = "Emote",
    CHAT_MSG_TEXT_EMOTE = "Emote",
}

local pendingSpeech -- Classic: { key, body, sender, t }

local SPEECH_ROWS = { "Say", "Yell", "Whisper", "Emote" }
local function SpeechTagsOn()
    if not ChatterNatter:GetSetting("useChannelAbbreviations") then return false end
    local rows = ChatterNatterDB and ChatterNatterDB.channelAbbreviations
    if type(rows) ~= "table" then return false end
    for _, key in ipairs(SPEECH_ROWS) do
        if type(rows[key]) == "table" and rows[key].enabled then return true end
    end
    return false
end

local function SpeechFilter(_, event, msg, sender)
    if not SpeechTagsOn() then return false end
    local st = ChatterNatter.SafeText
    if st and (st:IsSecret(msg) or st:IsSecret(sender)) then return false end
    local key = SPEECH_EVENTS[event]
    if key then
        local short = type(sender) == "string" and sender:match("^([^%-]+)") or nil
        pendingSpeech = {
            key = key,
            body = type(msg) == "string" and msg or nil,
            sender = short,
            t = GetTime and GetTime() or 0,
        }
    end
    return false -- never change the message
end

-- Tag for a Say/Yell/Whisper/Emote line, or nil.
function ChannelAbbreviations:SpeechTagFor(key)
    if not key then return nil end
    -- Only a row the user switched on; never the built-in fallback table.
    local rows = ChatterNatterDB and ChatterNatterDB.channelAbbreviations
    if type(rows) ~= "table" or type(rows[key]) ~= "table" then return nil end
    return self:GetAbbreviation(key)
end

local function SpeechKeyForLine(text)
    local ctx = ChatterNatter.messageContext
    if ctx and ctx.event ~= nil then
        local st = ChatterNatter.SafeText
        if st and st:IsSecret(ctx.event) then return nil end
        return SPEECH_EVENTS[ctx.event]
    end
    local p = pendingSpeech
    if not p then return nil end
    if GetTime and (GetTime() - p.t) > 1 then
        pendingSpeech = nil
        return nil
    end
    local hit = (p.body and p.body ~= "" and text:find(p.body, 1, true))
        or (p.sender and p.sender ~= "" and text:find(p.sender, 1, true))
    if hit then
        pendingSpeech = nil
        return p.key
    end
    return nil
end

-- Priority 3: before timestamps (5), so the tag ends up after the time.
ChatterNatter:RegisterAddMessageProcessor("SpeechTags", function(text)
    if not SpeechTagsOn() or type(text) ~= "string" then return text end
    local key = SpeechKeyForLine(text)
    local tag = ChannelAbbreviations:SpeechTagFor(key)
    if tag then return tag .. " " .. text end
    return text
end, 3)

function ChannelAbbreviations:SetupSpeechFilters()
    if self._speechFilters then return end
    -- Retail/Forever get the event from the display engine; no filter needed.
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() then return end
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not addFilter then return end
    self._speechFilters = true
    for event in pairs(SPEECH_EVENTS) do
        pcall(addFilter, event, SpeechFilter)
    end
end

-- Register this module
ChatterNatter:RegisterModule("ChannelAbbreviations", ChannelAbbreviations)
