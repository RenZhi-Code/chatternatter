local addonName, ChatterNatter = ...

--  Text Extras (chat text processors, all off by default)
--
--  * Realm names        "[Name-Ravencrest]" -> "[Name]" or "[Name-Rav]"
--  * Battle.net icons   which game a Battle.net friend is in, before the name
--  * Link icons         small icon before item / spell / achievement /
--                       currency links, and the item level inside gear links
--  * Invite words       "inv" / "invite" in someone's message becomes a link
--                       that invites them
--  * Achievements       a [Grats] link after achievement announcements, and
--                       the date you earned an achievement next to its link
--  * Hover highlight    hovering a player's name fades everyone else's lines
--  * Clickable times    clicking a line's timestamp opens it for copying
--                       (the link itself is added by Modules/Chat/Timestamps)
--
--  Like every ChatterNatter text feature these run on the display engine on
--  Retail/Forever (dormant inside instances, where lines are protected) and
--  on the chat windows directly on Classic. Protected values are never read.

local TextExtras = {}

local Links = ChatterNatter.Links
local IsSecret = Links.IsSecret

local function Get(key) return ChatterNatter:GetSetting(key) end

local function Guarded(fn)
    return function(text, r, g, b)
        if IsSecret(text) or type(text) ~= "string" or text == "" then return text end
        return fn(text, r, g, b)
    end
end

local PLAYER_NAME
local function IsMe(name)
    if type(name) ~= "string" then return false end
    PLAYER_NAME = PLAYER_NAME or UnitName("player")
    local short = name:match("^([^%-]+)") or name
    return short == PLAYER_NAME
end

local function Short(name)
    return (type(name) == "string" and name:match("^([^%-]+)")) or name
end

--  Realm names
-- First `n` characters of a UTF-8 string.
local function Utf8Prefix(s, n)
    local out, count = {}, 0
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > n then break end
        out[#out + 1] = ch
    end
    return table.concat(out)
end

local function RealmNames(text)
    local mode = Get("realmNameMode")
    if mode ~= "hide" and mode ~= "short" then return text end
    if not text:find("|Hplayer:", 1, true) then return text end
    return (text:gsub("(|Hplayer:[^|]*|h)(.-)(|h)", function(open, label, close)
        label = label:gsub("%-([^|%]]+)", function(realm)
            if mode == "hide" then return "" end
            return "-" .. Utf8Prefix(realm, 3)
        end, 1)
        return open .. label .. close
    end))
end

--  Battle.net client icons
local function ClientIcon(bnID)
    if not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then return nil end
    local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnID)
    if not ok or type(info) ~= "table" then return nil end
    local game = info.gameAccountInfo
    local client = game and game.clientProgram
    if IsSecret(client) or type(client) ~= "string" or client == "" then return nil end
    if game.isOnline == false then return nil end
    if type(BNet_GetClientEmbeddedTexture) == "function" then
        local okT, tex = pcall(BNet_GetClientEmbeddedTexture, client, 14, 14)
        if okT and type(tex) == "string" and tex ~= "" then return tex .. " " end
    end
    if type(BNet_GetClientTexture) == "function" then
        local okP, path = pcall(BNet_GetClientTexture, client)
        if okP and path then return "|T" .. tostring(path) .. ":14:14:0:0|t " end
    end
    return nil
end

local function BNetIcons(text)
    if Get("bnetClientIcons") ~= true then return text end
    if not text:find("|HBNplayer:", 1, true) then return text end
    return (text:gsub("(|HBNplayer:[^:|]*:(%d+)[^|]*|h)(.-)(|h)", function(open, id, label, close)
        local icon = ClientIcon(tonumber(id))
        if not icon then return nil end
        if label:sub(1, 1) == "[" then
            label = "[" .. icon .. label:sub(2)
        else
            label = icon .. label
        end
        return open .. label .. close
    end))
end

--  Link icons and item level
local ICON_FMT = "|T%s:0:0:0:0:64:64:5:59:5:59|t"

local function ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, id)
        if ok and icon then return icon end
    end
    if GetItemIcon then
        local ok, icon = pcall(GetItemIcon, id)
        if ok and icon then return icon end
    end
    return nil
end

local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, icon = pcall(C_Spell.GetSpellTexture, id)
        if ok and icon then return icon end
    end
    if GetSpellTexture then
        local ok, icon = pcall(GetSpellTexture, id)
        if ok and icon then return icon end
    end
    return nil
end

local function AchievementIcon(id)
    if not GetAchievementInfo then return nil end
    local ok, _, _, _, _, _, _, _, _, _, icon = pcall(GetAchievementInfo, id)
    if ok and icon then return icon end
    return nil
end

local function CurrencyIcon(id)
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
        if ok and type(info) == "table" and info.iconFileID then return info.iconFileID end
    end
    return nil
end

local ICON_FOR = {
    item = ItemIcon, spell = SpellIcon, achievement = AchievementIcon, currency = CurrencyIcon,
}

local function IsGear(id)
    local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not info then return false end
    local ok, _, _, _, equipLoc, _, classID = pcall(info, id)
    if not ok then return false end
    if classID == 2 or classID == 4 then
        return type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE"
            and equipLoc ~= "INVTYPE_BAG" and equipLoc ~= "INVTYPE_TABARD" and equipLoc ~= "INVTYPE_BODY"
    end
    return false
end

local function ItemLevel(link)
    local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    if not fn then return nil end
    local ok, level = pcall(fn, link)
    if ok and type(level) == "number" and level > 1 then return level end
    return nil
end

local function LinkIcons(text)
    local icons = Get("linkIcons") == true
    local ilvl = Get("linkItemLevel") == true
    if not (icons or ilvl) then return text end
    if not text:find("|H", 1, true) then return text end

    if ilvl and text:find("|Hitem:", 1, true) then
        text = text:gsub("(|Hitem:([^|]+)|h)%[(.-)%](|h)", function(open, data, name, close)
            local id = tonumber(data:match("^(%d+)"))
            if not id or not IsGear(id) then return nil end
            local level = ItemLevel("|cffffffff" .. open .. "[" .. name .. "]" .. close .. "|r")
            if not level then return nil end
            return open .. "[" .. name .. " (" .. level .. ")]" .. close
        end)
    end

    if icons then
        text = text:gsub("|H(%a+):(%d+)", function(ltype, id)
            local fn = ICON_FOR[ltype]
            local icon = fn and fn(tonumber(id))
            if not icon then return nil end
            return ICON_FMT:format(tostring(icon)) .. "|H" .. ltype .. ":" .. id
        end)
    end
    return text
end

--  Clickable invite words
local PLAYER_EVENTS = {
    CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_WHISPER = true,
    CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true, CHAT_MSG_CHANNEL = true,
    CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
    CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true,
    CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
    CHAT_MSG_COMMUNITIES_CHANNEL = true,
}

local inviteWords, inviteWordsSource
local function InviteWordSet()
    local src = Get("inviteWordsText")
    if type(src) ~= "string" then src = "inv, invite" end
    if src ~= inviteWordsSource then
        inviteWordsSource = src
        inviteWords = {}
        for w in src:gmatch("[^,%s]+") do inviteWords[w:lower()] = true end
    end
    return inviteWords
end

local function InviteLinks(text)
    if Get("clickableInvites") ~= true then return text end
    local ctx = Links.Context()
    if ctx then
        local event = ctx.event
        if IsSecret(event) or not PLAYER_EVENTS[event] then return text end
    elseif not text:find("|Hplayer:", 1, true) then
        return text
    end
    local sender = Links.Sender(text)
    if not sender or IsMe(sender) then return text end
    local words = InviteWordSet()
    if not next(words) then return text end

    -- Leave the line's start (timestamp, channel, sender) alone: only the
    -- message itself, after the first player link.
    local _, linkEnd = text:find("|Hplayer:.-|h.-|h")
    local head, body = "", text
    if linkEnd then head, body = text:sub(1, linkEnd), text:sub(linkEnd + 1) end
    body = Links.MapPlain(body, function(plain)
        return (plain:gsub("%f[%w]([%w]+)%f[^%w]", function(word)
            if words[word:lower()] then
                return Links:Make("inv", sender, word, "ff66ccff")
            end
            return nil
        end))
    end)
    return head .. body
end

Links:Register("inv", function(name)
    if not name or name == "" then return end
    if InCombatLockdown and InCombatLockdown() and IsInInstance and select(2, IsInInstance()) == "arena" then return end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if not invite then return end
    local ok = pcall(invite, name)
    if ok then
        print("|cff00ff00ChatterNatter:|r Inviting " .. Short(name) .. ".")
    end
end)

--  Achievements: [Grats] link and your completion date
local function SameColor(r, g, b, info)
    if type(r) ~= "number" or not info or type(info.r) ~= "number" then return false end
    return math.abs(info.r - r) < 0.01 and math.abs(info.g - g) < 0.01 and math.abs(info.b - b) < 0.01
end

local function AchievementKind(text, r, g, b)
    local ctx = Links.Context()
    if ctx then
        local event = ctx.event
        if IsSecret(event) then return nil end
        if event == "CHAT_MSG_GUILD_ACHIEVEMENT" then return "GUILD" end
        if event == "CHAT_MSG_ACHIEVEMENT" then return "NEAR" end
        return nil
    end
    if not (text:find("|Hachievement:", 1, true) and text:find("|Hplayer:", 1, true)) then return nil end
    if SameColor(r, g, b, ChatTypeInfo and ChatTypeInfo.GUILD_ACHIEVEMENT) then return "GUILD" end
    if SameColor(r, g, b, ChatTypeInfo and ChatTypeInfo.ACHIEVEMENT) then return "NEAR" end
    return nil
end

local function FormatDate(day, month, year)
    if type(FormatShortDate) == "function" then
        local ok, s = pcall(FormatShortDate, day, month, year)
        if ok and type(s) == "string" then return s end
    end
    return string.format("%d/%d/%02d", day, month, year % 100)
end

local function Achievements(text, r, g, b)
    local grats = Get("achievementGrats") == true
    local dates = Get("achievementDates") == true
    if not (grats or dates) then return text end
    if not text:find("|Hachievement:", 1, true) then return text end

    if dates and GetAchievementInfo then
        text = text:gsub("(|Hachievement:(%d+)[^|]*|h.-|h)", function(link, id)
            local ok, _, _, _, completed, month, day, year = pcall(GetAchievementInfo, tonumber(id))
            if not ok or not completed or type(day) ~= "number" or type(month) ~= "number" or type(year) ~= "number" then
                return nil
            end
            return link .. " |cff9d9d9d(" .. FormatDate(day, month, year) .. ")|r"
        end)
    end

    if grats then
        local kind = AchievementKind(text, r, g, b)
        local sender = kind and Links.Sender(text)
        if sender and not IsMe(sender) then
            text = text .. " " .. Links:Make("gz", kind .. ":" .. sender, "[Grats]", "ff66ccff")
        end
    end
    return text
end

local lastGrats = 0
Links:Register("gz", function(payload)
    local kind, name = (payload or ""):match("^(%a+):(.+)$")
    if not name then return end
    local now = GetTime()
    if now - lastGrats < 2 then return end
    lastGrats = now

    local msg = Get("gratsText")
    if type(msg) ~= "string" or msg:gsub("%s", "") == "" then msg = "Congrats %s!" end
    local short = Short(name)
    msg = msg:gsub("%%s", function() return short end)

    local chatType, target = "WHISPER", name
    if kind == "GUILD" then
        chatType, target = "GUILD", nil
    elseif UnitInRaid and UnitInRaid(short) then
        chatType, target = (IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "RAID", nil
    elseif UnitInParty and UnitInParty(short) then
        chatType, target = (IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY", nil
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if send then pcall(send, msg, chatType, nil, target) end
end)

--  Clickable timestamps: open the line for copying
local stampSeq = 0

-- Wrap a timestamp in a link that copies its line (used by Timestamps).
function TextExtras:StampLink(timeStr)
    stampSeq = stampSeq + 1
    return Links:Make("ts", stampSeq, timeStr, "ffffff00")
end

local function FindLine(frame, tag)
    if not (frame and frame.GetNumMessages and frame.GetMessageInfo) then return nil end
    local okN, n = pcall(frame.GetNumMessages, frame)
    if not okN or type(n) ~= "number" then return nil end
    for i = n, 1, -1 do
        local ok, msg = pcall(frame.GetMessageInfo, frame, i)
        if ok and type(msg) == "string" and not IsSecret(msg) and msg:find(tag, 1, true) then
            return msg
        end
    end
    return nil
end

Links:Register("ts", function(id, button, link, text, frame)
    local tag = "ts:" .. id .. "|h"
    local line = FindLine(frame, tag)
    if not line and frame then
        local engine = ChatterNatter.DisplayEngine
        local layer = engine and engine.GetLayer and engine:GetLayer(frame)
        line = FindLine(layer, tag)
    end
    if not line then
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            line = FindLine(_G["ChatFrame" .. i], tag)
            if line then break end
        end
    end
    if line then
        Links:ShowCopyBox("Copy chat line", Links.PlainText(line))
    end
end)

--  Hover highlight: fade every line that is not from the hovered player
local DIM = 0.3
local dimmed = {}       -- [entry] = { r, g, b }
local dimmedFrame

local function TargetFrame(cf)
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() then
        local engine = ChatterNatter.DisplayEngine
        return engine and engine.GetLayer and engine:GetLayer(cf) or nil
    end
    return cf
end

local function Redraw(smf)
    if smf.MarkDisplayDirty then pcall(smf.MarkDisplayDirty, smf)
    elseif smf.RefreshDisplay then pcall(smf.RefreshDisplay, smf) end
end

local function Restore()
    if not dimmedFrame then return end
    for entry, c in pairs(dimmed) do
        entry.r, entry.g, entry.b = c[1], c[2], c[3]
    end
    wipe(dimmed)
    Redraw(dimmedFrame)
    dimmedFrame = nil
end

local function Highlight(cf, link)
    Restore()
    if Get("hoverHighlightPlayer") ~= true then return end
    if type(link) ~= "string" or IsSecret(link) then return end
    local ltype, name = link:match("^(%a+):([^:]+)")
    if ltype ~= "player" and ltype ~= "BNplayer" then return end
    local smf = TargetFrame(cf)
    local hb = smf and smf.historyBuffer
    if not (hb and hb.GetEntryAtIndex and hb.GetNumElements) then return end

    local open = "|H" .. ltype .. ":" .. name
    for i = 1, hb:GetNumElements() do
        local entry = hb:GetEntryAtIndex(i)
        local msg = entry and entry.message
        if type(msg) == "string" and not IsSecret(msg) and type(entry.r) == "number" then
            local mine = msg:find(open .. ":", 1, true) or msg:find(open .. "|h", 1, true)
            if not mine then
                dimmed[entry] = { entry.r, entry.g, entry.b }
                entry.r, entry.g, entry.b = entry.r * DIM, entry.g * DIM, entry.b * DIM
            end
        end
    end
    dimmedFrame = smf
    Redraw(smf)
end

local hoverHooked = {}
local function HookHover(cf)
    if not cf or hoverHooked[cf] or not cf.HookScript then return end
    hoverHooked[cf] = true
    cf:HookScript("OnHyperlinkEnter", function(self, link)
        pcall(Highlight, self, link)
    end)
    cf:HookScript("OnHyperlinkLeave", function()
        pcall(Restore)
    end)
    cf:HookScript("OnHide", function()
        pcall(Restore)
    end)
end

local function HookAllHover()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do HookHover(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, name in ipairs(CHAT_FRAMES) do HookHover(_G[name]) end
    end
end

--  Registration
function TextExtras:RefreshAll()
    if Get("hoverHighlightPlayer") == true then
        HookAllHover()
    else
        pcall(Restore)
    end
end

function TextExtras:Initialize()
    self:RefreshAll()
end

-- Link icons after URL detection (20); invite words before group-name
-- colours (24); realm/BN labels before sender level (26); achievements last.
ChatterNatter:RegisterAddMessageProcessor("LinkIcons", Guarded(LinkIcons), 21)
ChatterNatter:RegisterAddMessageProcessor("InviteLinks", Guarded(InviteLinks), 23)
ChatterNatter:RegisterAddMessageProcessor("RealmNames", Guarded(RealmNames), 25)
ChatterNatter:RegisterAddMessageProcessor("BNetIcons", Guarded(BNetIcons), 25)
ChatterNatter:RegisterAddMessageProcessor("Achievements", Guarded(Achievements), 29)

ChatterNatter:RegisterModule("TextExtras", TextExtras)
