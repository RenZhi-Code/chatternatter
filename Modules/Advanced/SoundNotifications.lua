local addonName, ChatterNatter = ...

-- Sounds for whispers, mentions and chosen channels

local SoundNotifications = {}
ChatterNatter:RegisterModule("SoundNotifications", SoundNotifications)

-- Default sound files (built-in WoW sounds)
local DEFAULT_SOUNDS = {
    whisper = 3081,      -- TellMessage (whisper alert sound)
    mention = 12867,     -- RaidWarning (attention-grabbing)
    guild = 8959,        -- MapPing
    party = 8959,        -- MapPing
    raid = 8959,         -- MapPing
    system = 3333,       -- QuestComplete
}

-- Playback throttling.
local soundCooldowns = {}
local COOLDOWN_TIME = 0.3 -- minimum seconds between same sound type

local MIN_THROTTLE = 0.3
local MAX_THROTTLE = 1.2
local MENTION_THROTTLE = 0.8
local ADAPTIVE_WINDOW = 2.0
local messageTimes = {}
local adaptiveThrottle = MIN_THROTTLE

local soundQueue = {}
local isQueueProcessing = false
local soundQueueHead = 1
local soundQueueTail = 0

local myName = UnitName("player")
local myNameLower = myName and myName:lower()

local function GetSafeText(rawText)
    return ChatterNatter.SafeText:ToString(rawText)
end

function SoundNotifications:Initialize()
    self:RefreshAll()
end

-- Check if a sound is on cooldown
local function IsSoundOnCooldown(soundType)
    if soundCooldowns[soundType] and time() - soundCooldowns[soundType] < COOLDOWN_TIME then
        return true
    end
    return false
end

-- Only the thresholds 3 and 8 matter; the newest nine timestamps contain
-- all the information needed, even during arbitrarily large chat bursts.
local nextMessageTime = 1
local function UpdateAdaptiveThrottle(now)
    messageTimes[nextMessageTime] = now
    nextMessageTime = nextMessageTime % 9 + 1
    local count = 0
    for i = 1, #messageTimes do
        if now - messageTimes[i] <= ADAPTIVE_WINDOW then count = count + 1 end
    end
    if count <= 3 then
        adaptiveThrottle = MIN_THROTTLE
    elseif count <= 8 then
        adaptiveThrottle = 0.6
    else
        adaptiveThrottle = MAX_THROTTLE
    end
end

local function PlayNext()
    if soundQueueHead > soundQueueTail then
        soundQueueHead, soundQueueTail = 1, 0
        isQueueProcessing = false
        return
    end
    local soundID = soundQueue[soundQueueHead]
    soundQueue[soundQueueHead] = nil
    soundQueueHead = soundQueueHead + 1
    pcall(PlaySound, soundID, "Master")
    C_Timer.After(0.5, PlayNext)
end

local function ProcessQueue()
    if isQueueProcessing then return end
    isQueueProcessing = true
    PlayNext()
end
local function EnqueueSound(soundType, soundID)
    if not soundID then return false end
    if IsSoundOnCooldown(soundType) then
        return false
    end
    soundCooldowns[soundType] = time()
    soundQueueTail = soundQueueTail + 1
    soundQueue[soundQueueTail] = soundID
    ProcessQueue()
    return true
end

-- Check if text contains player's name
local function ContainsPlayerName(text)
    if not text then return false end

    if not myNameLower or myNameLower == "" then return false end

    local lower = text:lower()
    if lower:find("%f[%w]" .. myNameLower .. "%f[%W]") then
        return true
    end

    -- Also check for "Name-Realm" formats by only matching the character name prefix.
    local dashPos = myNameLower:find("-", 1, true)
    if dashPos then
        local short = myNameLower:sub(1, dashPos - 1)
        if short ~= "" and lower:find("%f[%w]" .. short .. "%f[%W]") then
            return true
        end
    end

    return false
end

-- Get sound ID for event type
function SoundNotifications:GetSoundForEvent(eventType)
    if ChatterNatterDB and ChatterNatterDB.customSounds and ChatterNatterDB.customSounds[eventType] then
        return ChatterNatterDB.customSounds[eventType]
    end

    return DEFAULT_SOUNDS[eventType]
end

-- "First whisper only": after a whisper from someone, stay quiet for their
-- next whispers until they have been silent for WHISPER_QUIET seconds.
local WHISPER_QUIET = 300
local lastWhisperAt = {}

local function IsFirstWhisper(key)
    if not ChatterNatter:GetSetting("soundWhisperFirstOnly") then return true end
    local st = ChatterNatter.SafeText
    -- Protected sender (12.x instances): can't tell who it is, so play.
    if key == nil or (st and st:IsSecret(key)) then return true end
    if type(key) ~= "string" and type(key) ~= "number" then return true end
    local now = GetTime()
    local last = lastWhisperAt[key]
    lastWhisperAt[key] = now
    return not last or (now - last) > WHISPER_QUIET
end

-- Handle incoming whisper
function SoundNotifications:OnWhisperReceived(event, message, sender)
    if not ChatterNatter:GetSetting("enableSoundNotifications") then return end
    if not ChatterNatter:GetSetting("soundOnWhisper") then return end
    if not IsFirstWhisper(sender) then return end

    local soundID = self:GetSoundForEvent("whisper")
    if soundID then
        EnqueueSound("whisper", soundID)
    end
end

-- Handle incoming Battle.net whisper
function SoundNotifications:OnBNWhisperReceived(event, message, sender, ...)
    if not ChatterNatter:GetSetting("enableSoundNotifications") then return end
    if not ChatterNatter:GetSetting("soundOnWhisper") then return end
    -- Battle.net account ID is event arg 13 (message, sender = args 1-2).
    local bnID = select(11, ...)
    if not IsFirstWhisper(bnID ~= nil and bnID or sender) then return end

    local soundID = self:GetSoundForEvent("whisper")
    if soundID then
        EnqueueSound("whisper", soundID)
    end
end

-- Handle chat messages (for mentions and channel sounds)
function SoundNotifications:OnChatMessage(event, message, sender, ...)
    if not ChatterNatter:GetSetting("enableSoundNotifications") then return end

    local safeMsg = GetSafeText(message)
    if not safeMsg then return end

    local safeSender = GetSafeText(sender)
    local ignoreSelf = ChatterNatter:GetSetting("soundIgnoreSelf") ~= false
    if ignoreSelf and safeSender and myName and safeSender == myName then
        return
    end

    local now = GetTime()
    UpdateAdaptiveThrottle(now)

    if ChatterNatter:GetSetting("soundOnMention") and ContainsPlayerName(safeMsg) then
        self._lastMentionSound = self._lastMentionSound or 0
        if (now - self._lastMentionSound) >= MENTION_THROTTLE then
            local soundID = self:GetSoundForEvent("mention")
            if soundID then
                EnqueueSound("mention", soundID)
                self._lastMentionSound = now
            end
        end
        return -- Don't play channel sound if we already played mention sound
    end

    if event == "CHAT_MSG_GUILD" and ChatterNatter:GetSetting("soundOnGuild") then
        local soundID = self:GetSoundForEvent("guild")
        if soundID then
            self._lastNormalSound = self._lastNormalSound or 0
            if (now - self._lastNormalSound) >= adaptiveThrottle then
                EnqueueSound("guild", soundID)
                self._lastNormalSound = now
            end
        end
    elseif event == "CHAT_MSG_PARTY" and ChatterNatter:GetSetting("soundOnParty") then
        local soundID = self:GetSoundForEvent("party")
        if soundID then
            self._lastNormalSound = self._lastNormalSound or 0
            if (now - self._lastNormalSound) >= adaptiveThrottle then
                EnqueueSound("party", soundID)
                self._lastNormalSound = now
            end
        end
    elseif event == "CHAT_MSG_RAID" and ChatterNatter:GetSetting("soundOnRaid") then
        local soundID = self:GetSoundForEvent("raid")
        if soundID then
            self._lastNormalSound = self._lastNormalSound or 0
            if (now - self._lastNormalSound) >= adaptiveThrottle then
                EnqueueSound("raid", soundID)
                self._lastNormalSound = now
            end
        end
    end
end

function SoundNotifications:RefreshAll()
    if not ChatterNatter:GetSetting("enableSoundNotifications") then
        -- Unregister all event callbacks
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_WHISPER", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_BN_WHISPER", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_GUILD", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_PARTY", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_RAID", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_SAY", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_YELL", "SoundNotifications")
        ChatterNatter:UnregisterEventCallback("CHAT_MSG_EMOTE", "SoundNotifications")
        return
    end

    ChatterNatter:RegisterEventCallback("CHAT_MSG_WHISPER", "SoundNotifications", function(event, ...)
        SoundNotifications:OnWhisperReceived(event, ...)
    end)

    ChatterNatter:RegisterEventCallback("CHAT_MSG_BN_WHISPER", "SoundNotifications", function(event, ...)
        SoundNotifications:OnBNWhisperReceived(event, ...)
    end)

    -- Register chat message events for mentions and channel sounds
    local chatEvents = {
        "CHAT_MSG_GUILD",
        "CHAT_MSG_PARTY",
        "CHAT_MSG_RAID",
        "CHAT_MSG_SAY",
        "CHAT_MSG_YELL",
        "CHAT_MSG_EMOTE",
    }

    for _, event in ipairs(chatEvents) do
        ChatterNatter:RegisterEventCallback(event, "SoundNotifications", function(evt, ...)
            SoundNotifications:OnChatMessage(evt, ...)
        end)
    end
end
