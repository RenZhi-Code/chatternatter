local addonName, ChatterNatter = ...

--  Mention pop-ups
--
--  When someone says your character's name in guild, party, raid, instance,
--  say/yell/emote (and optionally public channels like Trade), a pop-up card
--  shows who it was, where, and the start of the line. It reuses the whisper
--  pop-up cards (same position, same look). Left-click whispers them.
--
--  Protected chat (inside instances on Retail/Forever) can't be read, so no
--  pop-up there.

local Mentions = {}

local Links = ChatterNatter.Links
local IsSecret = ChatterNatter.IsSecret
local function Get(key) return ChatterNatter:GetSetting(key) end

local REPEAT_GAP = 4   -- seconds: same person, same line -> one card

-- event -> { chat type for the colour, label }
local EVENTS = {
    CHAT_MSG_GUILD                = { "GUILD",         GUILD or "Guild" },
    CHAT_MSG_OFFICER              = { "OFFICER",       OFFICER or "Officer" },
    CHAT_MSG_PARTY                = { "PARTY",         PARTY or "Party" },
    CHAT_MSG_PARTY_LEADER         = { "PARTY_LEADER",  PARTY or "Party" },
    CHAT_MSG_RAID                 = { "RAID",          RAID or "Raid" },
    CHAT_MSG_RAID_LEADER          = { "RAID_LEADER",   RAID or "Raid" },
    CHAT_MSG_RAID_WARNING         = { "RAID_WARNING",  RAID_WARNING or "Raid Warning" },
    CHAT_MSG_INSTANCE_CHAT        = { "INSTANCE_CHAT", INSTANCE_CHAT or "Instance" },
    CHAT_MSG_INSTANCE_CHAT_LEADER = { "INSTANCE_CHAT_LEADER", INSTANCE_CHAT or "Instance" },
    CHAT_MSG_SAY                  = { "SAY",           SAY or "Say" },
    CHAT_MSG_YELL                 = { "YELL",          YELL or "Yell" },
    CHAT_MSG_EMOTE                = { "EMOTE",         EMOTE or "Emote" },
    CHAT_MSG_CHANNEL              = { "CHANNEL",       CHANNEL or "Channel" },
}

local myName, myPattern
local function MyPattern()
    local name = UnitName("player")
    if name ~= myName then
        myName = name
        myPattern = nil
        if type(name) == "string" and name ~= "" then
            -- Whole word, any case (letters only are made case-blind).
            local p = name:gsub("%a", function(c) return "[" .. c:lower() .. c:upper() .. "]" end)
            myPattern = "%f[%w]" .. p .. "%f[%W]"
        end
    end
    return myPattern
end

local function ShortName(name)
    if type(name) ~= "string" then return nil end
    local ok, short = pcall(Ambiguate, name, "short")
    if ok and type(short) == "string" then return short end
    return name:match("^([^%-]+)") or name
end

local lastKey, lastAt = nil, 0

local function OnEvent(_, event, msg, sender, _, channelString, _, _, _, _, channelBaseName, _, _, guid)
    if Get("mentionToasts") ~= true then return end
    local info = EVENTS[event]
    if not info then return end
    if event == "CHAT_MSG_CHANNEL" and Get("mentionToastsChannels") ~= true then return end

    -- Protected values (instances on 12.x): never read them.
    if IsSecret(msg) or IsSecret(sender) or IsSecret(guid)
        or IsSecret(channelBaseName) or IsSecret(channelString) then return end
    if type(msg) ~= "string" or type(sender) ~= "string" then return end
    if ChatterNatter.restoringHistory then return end

    local who = ShortName(sender)
    if who and who == myName then return end   -- yourself

    local pattern = MyPattern()
    if not pattern then return end
    -- Only the words people typed: whole links (items, achievements...) and
    -- colour codes are taken out first, so "[Brondin's Axe]" doesn't count.
    local typed = msg:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if not typed:find(pattern) then return end

    local key = sender .. "\0" .. msg
    local now = GetTime()
    if key == lastKey and (now - lastAt) < REPEAT_GAP then return end
    lastKey, lastAt = key, now

    local where = info[2]
    if event == "CHAT_MSG_CHANNEL" then
        local ch = (type(channelBaseName) == "string" and channelBaseName ~= "" and channelBaseName)
            or (type(channelString) == "string" and channelString:gsub("^%d+%.%s*", ""))
        if ch and ch ~= "" then where = ch end
    end

    local toasts = ChatterNatter.WhisperToasts
    if toasts and toasts.ShowMention then
        toasts:ShowMention({ sender = sender, msg = msg, guid = guid, where = where, chatType = info[1] })
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(...)
    local ok, err = pcall(OnEvent, ...)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r mention pop-up: " .. tostring(err))
    end
end)

function Mentions:RefreshAll()
    eventFrame:UnregisterAllEvents()
    if Get("mentionToasts") == true then
        for event in pairs(EVENTS) do pcall(eventFrame.RegisterEvent, eventFrame, event) end
    end
end

function Mentions:Initialize()
    self:RefreshAll()
end

ChatterNatter:RegisterModule("Mentions", Mentions)
