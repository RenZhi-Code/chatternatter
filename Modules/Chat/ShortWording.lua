local addonName, ChatterNatter = ...

--  Short Wording (display processor, every client)
--
--  "[Name] says: hi"      -> "[Name]: hi"
--  "[Name] whispers: hi"  -> "[Name]: hi"     (also Battle.net whispers)
--  "Guard Thomas says: hi" -> "Guard Thomas: hi" (NPC say / whisper)
--
--  The verb text is taken from the client's own chat format strings
--  (CHAT_SAY_GET etc.), so it follows the game language. Yells, emotes and
--  "To [Name]:" are left alone - they carry meaning.
--
--  Setting: shortenChatText (off by default). Read-only use of Blizzard's
--  globals; nothing of Blizzard's is written. Secret lines never get here.

local ShortWording = {}

local issecretvalue = _G.issecretvalue
local IsSecret = ChatterNatter.IsSecret

-- The part of a "%s says: " style format after the name, and what replaces
-- it (keeps the language's own colon spacing: ": " or " : ").
local function SplitFormat(fmt)
    if type(fmt) ~= "string" then return nil end
    fmt = fmt:gsub("%%%d%$s", "%%s")
    local first, last = fmt:find("%s", 1, true)
    if first ~= 1 or fmt:find("%s", last + 1, true) then return nil end
    local tail = fmt:sub(last + 1)
    if tail == "" or tail:find("|", 1, true) then return nil end
    local sep = tail:match("(%s?:%s*)$") or tail:match("(：%s*)$") -- ASCII or fullwidth colon
    if not sep then return nil end
    return tail, sep
end

local linkRules, npcRules

local function BuildRules()
    linkRules, npcRules = {}, {}
    for _, key in ipairs({ "CHAT_SAY_GET", "CHAT_WHISPER_GET", "CHAT_BN_WHISPER_GET" }) do
        local tail, sep = SplitFormat(_G[key])
        if tail then
            -- Say and whisper often share wording; keep one rule per text.
            local dup = false
            for _, r in ipairs(linkRules) do
                if r.tail == tail then dup = true break end
            end
            if not dup then linkRules[#linkRules + 1] = { tail = tail, sep = sep } end
        end
    end
    local npc = {
        { key = "CHAT_MONSTER_SAY_GET", event = "CHAT_MSG_MONSTER_SAY", color = "MONSTER_SAY" },
        { key = "CHAT_MONSTER_WHISPER_GET", event = "CHAT_MSG_MONSTER_WHISPER", color = "MONSTER_WHISPER" },
    }
    for _, n in ipairs(npc) do
        local tail, sep = SplitFormat(_G[n.key])
        if tail then
            npcRules[#npcRules + 1] = { tail = tail, sep = sep, event = n.event, color = n.color }
        end
    end
end

-- End position of the first player / Battle.net player link, plus any colour
-- resets straight after it. nil when the line has no such link.
local function SenderLinkEnd(text)
    local s = text:find("|HB?N?player:")
    if not s then return nil, nil end
    local dataEnd = text:find("|h", s + 2, true)
    local labelEnd = dataEnd and text:find("|h", dataEnd + 2, true)
    if not labelEnd then return nil, nil end
    local pos = labelEnd + 1
    while text:sub(pos + 1, pos + 2) == "|r" do pos = pos + 2 end
    return s, pos
end

local function SameColor(r, g, b, info)
    if not (info and r and g and b) then return false end
    if IsSecret(r) or IsSecret(g) or IsSecret(b) then return false end
    return math.abs(r - info.r) < 0.01 and math.abs(g - info.g) < 0.01 and math.abs(b - info.b) < 0.01
end

local function Shorten(text, r, g, b)
    if not ChatterNatter:GetSetting("shortenChatText") then return text end
    if IsSecret(text) or type(text) ~= "string" then return text end
    if not linkRules then BuildRules() end

    -- Player lines: the verb follows the sender's link directly.
    local linkStart, linkEnd = SenderLinkEnd(text)
    if linkEnd then
        for _, rule in ipairs(linkRules) do
            local n = #rule.tail
            if text:sub(linkEnd + 1, linkEnd + n) == rule.tail then
                return text:sub(1, linkEnd) .. rule.sep .. text:sub(linkEnd + n + 1)
            end
        end
    end

    -- NPC lines: plain-text name, so only act when the line is known to be
    -- an NPC line (its event, or its chat colour when no event is known).
    local ctx = ChatterNatter.messageContext
    local event = ctx and ctx.event
    if IsSecret(event) then return text end
    for _, rule in ipairs(npcRules) do
        local isThis
        if event then
            isThis = (event == rule.event)
        else
            isThis = SameColor(r, g, b, ChatTypeInfo and ChatTypeInfo[rule.color])
        end
        if isThis then
            local s, e = text:find(rule.tail, 1, true)
            -- A player link before the verb means this is not an NPC name.
            if s and s > 1 and not (linkStart and linkStart < s) then
                return text:sub(1, s - 1) .. rule.sep .. text:sub(e + 1)
            end
        end
    end
    return text
end

function ShortWording:Initialize() end

-- After sender level (26), so the link label is final.
ChatterNatter:RegisterAddMessageProcessor("ShortWording", function(text, r, g, b)
    return Shorten(text, r, g, b)
end, 28)

ChatterNatter:RegisterModule("ShortWording", ShortWording)
