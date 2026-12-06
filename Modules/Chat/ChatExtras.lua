local addonName, ChatterNatter = ...

--  Chat Extras (display-engine processors)
--
--  * Sender level   - "[(12) Name]": the sender's level before their name,
--                     in their class colour. Retail/Forever read it from the
--                     sender GUID (ChatterNatter.messageContext); every client
--                     also uses a cache of players seen in group, guild,
--                     friends, target/mouseover, nameplates and /who.
--  * Group names    - names of your party/raid members written inside a
--                     message are shown in their class colour.
--
--  Both are off by default (settings: showPlayerLevel, colorNamesInMessages).
--  Neither ever reads or edits a protected (secret) value.

local ChatExtras = {}

local IsSecret = ChatterNatter.IsSecret
local Context = ChatterNatter.Links.Context

--  Sender level
local LEVEL_COLOR = "|cffa8a8a8"

-- Name -> { level, class } cache, filled from every source the client gives
-- us (group, target/mouseover, nameplates, guild roster, friends, /who).
-- Classic clients have no sender GUID / GUID level, so this is their only
-- source; on Retail/Forever it is the fallback when the GUID lookup fails.
local levelCache = {}   -- lower-case "name" and "name-realm" -> { level, class }

local function Usable(v, kind)
    return v ~= nil and not IsSecret(v) and type(v) == kind
end

-- Localized class name -> class token ("Paladin" -> "PALADIN").
local classTokenByName
local function ClassToken(class)
    if not Usable(class, "string") or class == "" then return nil end
    if RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then return class end
    if not classTokenByName then
        classTokenByName = {}
        for _, tbl in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for token, name in pairs(tbl) do classTokenByName[name] = token end
        end
    end
    return classTokenByName[class]
end

-- How much each source can be trusted. Live units (group, target, mouse-
-- over, nameplates) are read from the game right now; the guild roster and
-- friends list are refreshed by the server; /who is a snapshot.
local SRC_LIVE, SRC_ROSTER, SRC_WHO = 3, 2, 1
local SRC_NAMES = { [SRC_LIVE] = "seen live (group/target/mouse-over/nameplate)",
    [SRC_ROSTER] = "guild roster / friends list", [SRC_WHO] = "/who" }

-- The cache gets an entry for every player seen (nameplates, mouse-over,
-- group, guild, /who), so it's capped: past MAX_CACHED entries, ones not
-- refreshed for 10 minutes are dropped, and if that isn't enough it starts
-- over (it refills from what's around you).
local MAX_CACHED, STALE_AFTER = 2000, 600
local cacheSize = 0

local function PruneCache()
    local now, n = GetTime(), 0
    for key, e in pairs(levelCache) do
        if now - (e.at or 0) > STALE_AFTER then
            levelCache[key] = nil
        else
            n = n + 1
        end
    end
    if n > MAX_CACHED then
        wipe(levelCache)
        n = 0
    end
    cacheSize = n
end

local function SetCached(key, entry)
    if levelCache[key] == nil then
        if cacheSize >= MAX_CACHED then PruneCache() end
        cacheSize = cacheSize + 1
    end
    levelCache[key] = entry
end

local function Store(key, entry)
    local old = levelCache[key]
    -- Never let a weaker source overwrite a fresher, stronger one.
    if old and old.src > entry.src and (GetTime() - old.at) < 600 then return end
    SetCached(key, entry)
end

local function Remember(name, level, class, src)
    if not Usable(name, "string") or name == "" then return end
    if not Usable(level, "number") or level <= 0 then return end
    local lower = name:lower()
    local token, source = ClassToken(class), src or SRC_WHO
    -- Same player seen again with nothing new (nameplates do this a lot):
    -- just mark it fresh instead of making a new entry.
    local cur = levelCache[lower]
    if cur and cur.level == level and cur.class == token and cur.src == source then
        cur.at = GetTime()
        return
    end
    local entry = { level = level, class = token, src = source, at = GetTime() }
    Store(lower, entry)
    local short = lower:match("^([^%-]+)%-")
    if short then
        -- Same-realm players appear in chat without the realm suffix.
        local myRealm = GetRealmName and GetRealmName()
        local realm = name:match("%-(.+)$")
        if Usable(myRealm, "string") and realm and realm:gsub("%s", ""):lower() == myRealm:gsub("%s", ""):lower() then
            Store(short, entry)
        elseif not levelCache[short] then
            SetCached(short, entry)
        end
    end
end

local function RememberUnit(unit)
    if not UnitExists(unit) or not UnitIsPlayer(unit) then return end
    local name, realm = UnitName(unit)
    if not Usable(name, "string") then return end
    if Usable(realm, "string") and realm ~= "" then name = name .. "-" .. realm end
    local _, class = UnitClass(unit)
    Remember(name, UnitLevel(unit), class, SRC_LIVE)
end

local function ScanGroup()
    RememberUnit("player")
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do RememberUnit("raid" .. i) end
    else
        for i = 1, 4 do RememberUnit("party" .. i) end
    end
end

local function ScanGuild()
    if not (IsInGuild and IsInGuild()) or not GetGuildRosterInfo then return end
    local n = GetNumGuildMembers and GetNumGuildMembers() or 0
    for i = 1, n do
        local name, _, _, level, _, _, _, _, _, _, classFile = GetGuildRosterInfo(i)
        Remember(name, level, classFile, SRC_ROSTER)
    end
end

local function ScanFriends()
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        for i = 1, (C_FriendList.GetNumFriends() or 0) do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info then Remember(info.name, info.level, info.className, SRC_ROSTER) end
        end
    elseif GetNumFriends and GetFriendInfo then
        for i = 1, (GetNumFriends() or 0) do
            local name, level, class = GetFriendInfo(i)
            Remember(name, level, class, SRC_ROSTER)
        end
    end
end

local function ScanWho()
    if C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo then
        for i = 1, (C_FriendList.GetNumWhoResults() or 0) do
            local info = C_FriendList.GetWhoInfo(i)
            if info then Remember(info.fullName, info.level, info.filename or info.classStr, SRC_WHO) end
        end
    elseif GetNumWhoResults and GetWhoInfo then
        for i = 1, (GetNumWhoResults() or 0) do
            local name, _, level, _, class, _, classFile = GetWhoInfo(i)
            Remember(name, level, classFile or class, SRC_WHO)
        end
    end
end

local cacheFrame = CreateFrame("Frame")
cacheFrame:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_TARGET_CHANGED" then pcall(RememberUnit, "target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(RememberUnit, "mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then pcall(RememberUnit, unit)
    elseif event == "GUILD_ROSTER_UPDATE" then pcall(ScanGuild)
    elseif event == "FRIENDLIST_UPDATE" then pcall(ScanFriends)
    elseif event == "WHO_LIST_UPDATE" then pcall(ScanWho)
    elseif event == "PLAYER_LEVEL_UP" then
        C_Timer.After(0, function() pcall(RememberUnit, "player") end)
    else -- GROUP_ROSTER_UPDATE, PLAYER_ENTERING_WORLD
        C_Timer.After(0, function() pcall(ScanGroup) end)
    end
end)

local CACHE_EVENTS = {
    "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_LEVEL_UP",
    "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
    "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "WHO_LIST_UPDATE",
}

-- The guild roster only updates when asked; ask every minute while on so
-- guildmates' levels follow their level-ups (the server throttles this).
local rosterTicker
local function RequestRoster()
    if not (IsInGuild and IsInGuild()) then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
end

local function SetCacheEnabled(on)
    cacheFrame:UnregisterAllEvents()
    if rosterTicker then rosterTicker:Cancel(); rosterTicker = nil end
    if not on then return end
    if C_Timer and C_Timer.NewTicker then rosterTicker = C_Timer.NewTicker(60, RequestRoster) end
    for _, ev in ipairs(CACHE_EVENTS) do pcall(cacheFrame.RegisterEvent, cacheFrame, ev) end
    pcall(ScanGroup)
    pcall(ScanGuild)
    pcall(ScanFriends)
    -- Ask the server for the guild roster (answers with GUILD_ROSTER_UPDATE).
    if IsInGuild and IsInGuild() then
        if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
        elseif GuildRoster then pcall(GuildRoster) end
    end
end

-- Sender name from the first player link: "|Hplayer:Name-Realm:..."
local function LinkName(text)
    local name = text:match("|Hplayer:([^:|]+)")
    if name and name ~= "" then return name end
    return nil
end

local function CachedEntry(name)
    if not name then return nil end
    local lower = name:lower()
    return levelCache[lower] or levelCache[lower:match("^([^%-]+)") or lower]
end

local function CachedLevel(name)
    local e = CachedEntry(name)
    if e then return e.level, e.class end
    return nil
end

local function SenderLevel(text)
    -- Trusted sources first: guild roster, friends, group, target, mouse-
    -- over and nameplates are current. The GUID lookup below reads the game
    -- client's own player cache, which keeps the level it had when it first
    -- saw that player and can be many levels out of date.
    local trusted = CachedEntry(LinkName(text))
    if trusted and trusted.src >= SRC_ROSTER then
        return trusted.level, trusted.class
    end

    -- Retail/Forever: the display engine passes the sender GUID.
    local ctx = Context()
    local guid = ctx and ctx.args[12]
    if Usable(guid, "string") and guid ~= "" and type(GetPlayerInfoByGUID) == "function" then
        -- Newer clients return the level as the 8th value.
        local result = { pcall(GetPlayerInfoByGUID, guid) }
        if result[1] then
            -- 3rd return value is the English class token ("WARRIOR", ...).
            local class = result[3]
            if not Usable(class, "string") then class = nil end
            local level = result[9]
            if Usable(level, "number") and level > 0 then
                return level, class
            end
            -- No level from the GUID (Classic): use the cache, keep the class.
            local cLevel, cClass = CachedLevel(LinkName(text))
            if cLevel then return cLevel, class or cClass end
            return nil
        end
    end
    -- Every client: fall back to what we have seen of this player.
    return CachedLevel(LinkName(text))
end

-- Class colour code for the level, matching the name; grey if unknown.
local function ClassColorCode(class)
    if not class then return LEVEL_COLOR end
    local colors = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)
    local c = colors and colors[class]
    if not c then return LEVEL_COLOR end
    if c.colorStr then return "|c" .. c.colorStr end
    if c.r then
        return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
    end
    return LEVEL_COLOR
end

local function AddSenderLevel(text)
    if not ChatterNatter:GetSetting("showPlayerLevel") then return text end
    local level, class = SenderLevel(text)
    if not level then return text end
    local tag = ClassColorCode(class) .. "(" .. level .. ")|r "
    -- First player link on the line is the sender: put the level inside its
    -- label, after the opening bracket if it has one: "[(12) Name]".
    return (text:gsub("(|Hplayer:[^|]*|h)(.-)(|h)", function(open, label, close)
        if label:sub(1, 1) == "[" then
            label = "[" .. tag .. label:sub(2)
        else
            label = tag .. label
        end
        return open .. label .. close
    end, 1))
end

--  Group member names in class colour
local groupColors = {}   -- lower-case name -> "ffrrggbb"

local function AddUnit(unit)
    if not UnitExists(unit) then return end
    local name = UnitName(unit)
    if IsSecret(name) or type(name) ~= "string" or name == "" then return end
    local _, class = UnitClass(unit)
    if IsSecret(class) or type(class) ~= "string" then return end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c and c.colorStr then
        groupColors[name:lower()] = c.colorStr
    end
end

local function RebuildGroup()
    wipe(groupColors)
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do
            AddUnit("raid" .. i)
        end
    else
        AddUnit("player")
        for i = 1, 4 do AddUnit("party" .. i) end
    end
end

local rosterFrame = CreateFrame("Frame")
rosterFrame:SetScript("OnEvent", function()
    C_Timer.After(0, function() pcall(RebuildGroup) end)
end)

-- Player chat only (system/loot lines are left alone).
local NAME_EVENTS = {
    CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_EMOTE = true,
    CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
    CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true,
    CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
    CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true,
    CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true,
    CHAT_MSG_CHANNEL = true,
}

local WORD = "%f[%w\128-\255]([%w\128-\255]+)%f[^%w\128-\255]"

local function ColourWord(word)
    local color = groupColors[word:lower()]
    if color then return "|c" .. color .. word .. "|r" end
end

local function ColourWords(plain)
    return (plain:gsub(WORD, ColourWord))
end

local function ColourGroupNames(text)
    if not ChatterNatter:GetSetting("colorNamesInMessages") then return text end
    if next(groupColors) == nil then return text end
    local ctx = Context()
    local event = ctx and ctx.event
    if IsSecret(event) or not NAME_EVENTS[event] then return text end

    return ChatterNatter.Links.MapPlain(text, ColourWords)
end

--  Registration
function ChatExtras:RefreshAll()
    SetCacheEnabled(ChatterNatter:GetSetting("showPlayerLevel") and true or false)
    if ChatterNatter:GetSetting("colorNamesInMessages") then
        rosterFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
        rosterFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
        pcall(RebuildGroup)
    else
        rosterFrame:UnregisterAllEvents()
        wipe(groupColors)
    end
end

-- /cn level Name: where the shown level for a player comes from.
function ChatExtras:Describe(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        print("|cff00ff00ChatterNatter:|r /cn level <name>")
        return
    end
    local e = CachedEntry(name)
    if e then
        print(string.format("|cff00ff00ChatterNatter:|r %s is level %d (from %s, %d s ago).",
            name, e.level, SRC_NAMES[e.src] or "?", math.floor(GetTime() - e.at)))
    else
        print("|cff00ff00ChatterNatter:|r No trusted level for " .. name .. " yet; chat falls back to the game's player cache, which can be out of date. Target or mouse-over them, or /who them.")
    end
end

function ChatExtras:Initialize()
    self:RefreshAll()
end

local function Guarded(fn)
    return function(text)
        if IsSecret(text) or type(text) ~= "string" then return text end
        return fn(text)
    end
end

-- After channel abbreviations (10) and URL detection (20), before alt names (30).
ChatterNatter:RegisterAddMessageProcessor("GroupNameColours", Guarded(ColourGroupNames), 24)
ChatterNatter:RegisterAddMessageProcessor("SenderLevel", Guarded(AddSenderLevel), 26)

ChatterNatter:RegisterModule("ChatExtras", ChatExtras)
