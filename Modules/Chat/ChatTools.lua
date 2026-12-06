local addonName, ChatterNatter = ...

--  Chat tools
--
--  /clear       empties the chat tab you're looking at (/clear all: every tab)
--  Scrollback   how many lines each chat tab keeps (the game keeps ~128).
--               Raised once at login, before the saved chat history is put
--               back; never lowered while playing (that would wipe lines).

local ChatTools = {}

local COMBAT_LOG_ID = 2

local function Engine() return ChatterNatter.DisplayEngine end

local function SafeNum(cf)
    local ok, n = pcall(cf.GetNumMessages, cf)
    return ok and type(n) == "number" and n or nil
end

local function Windows()
    local out = {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and i ~= COMBAT_LOG_ID then out[#out + 1] = cf end
    end
    return out
end

--  Scrollback
function ChatTools:GetScrollback()
    local n = tonumber(ChatterNatter:GetSetting("chatScrollback")) or 0
    if n < 0 then n = 0 elseif n > 5000 then n = 5000 end
    return n
end

local applied = false
function ChatTools:ApplyScrollback()
    local want = self:GetScrollback()
    if want == 0 then return end
    local changed = false
    for _, cf in ipairs(Windows()) do
        local ok, have = pcall(cf.GetMaxLines, cf)
        if ok and type(have) == "number" and have < want then
            if pcall(cf.SetMaxLines, cf, want) then changed = true end
        end
    end
    -- Keep the display engine's layer the same size (it mirrors these frames).
    local engine = Engine()
    if changed and engine and engine.SyncMaxLines then pcall(engine.SyncMaxLines, engine) end
end

--  /clear
-- The tab you're looking at. Docked tabs all share ChatFrame1's input box, so
-- the input box's chatFrame is only trusted for an undocked window; for the
-- dock, the selected tab wins. Each lookup is guarded (names moved between
-- game versions).
local function Usable(f)
    return f and f.Clear and f.GetID and f:GetID() ~= COMBAT_LOG_ID
end

local function DockSelected()
    if _G.FCFDock_GetSelectedWindow and _G.GENERAL_CHAT_DOCK then
        local ok, f = pcall(_G.FCFDock_GetSelectedWindow, _G.GENERAL_CHAT_DOCK)
        if ok and Usable(f) then return f end
    end
end

local function CurrentFrame()
    local getActive = _G.ChatEdit_GetActiveWindow
        or (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow)
    if getActive then
        local ok, eb = pcall(getActive)
        local f = ok and eb and eb.chatFrame
        if Usable(f) and not f.isDocked then return f end
    end
    local f = DockSelected()
    if f then return f end
    if Usable(_G.SELECTED_CHAT_FRAME) then return _G.SELECTED_CHAT_FRAME end
    if _G.FCF_GetCurrentChatFrame then
        local ok, cf = pcall(_G.FCF_GetCurrentChatFrame)
        if ok and Usable(cf) then return cf end
    end
    return _G.DEFAULT_CHAT_FRAME
end

local function ClearFrame(cf)
    if not (cf and cf.Clear) then return false end
    local ok, err = pcall(cf.Clear, cf)
    if not ok then
        print("|cffff0000ChatterNatter:|r /clear couldn't empty that tab: " .. tostring(err))
        return false
    end
    -- Our layer on Retail/Forever.
    local engine = Engine()
    local layer = engine and engine.GetLayer and engine:GetLayer(cf)
    if layer and layer.Clear then pcall(layer.Clear, layer) end
    -- Don't bring the cleared lines back with the saved chat history.
    local id = cf.GetID and cf:GetID()
    if type(id) == "number" and ChatterNatterDB and type(ChatterNatterDB.chatHistory) == "table" then
        ChatterNatterDB.chatHistory[id] = nil
    end
    return true
end

function ChatTools:Clear(which)
    which = type(which) == "string" and which:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if which == "all" then
        for _, cf in ipairs(Windows()) do ClearFrame(cf) end
        if _G.DEFAULT_CHAT_FRAME then
            pcall(_G.DEFAULT_CHAT_FRAME.AddMessage, _G.DEFAULT_CHAT_FRAME, "All chat tabs cleared.", 0.6, 0.6, 0.6)
        end
    else
        local cf = CurrentFrame()
        if ClearFrame(cf) then
            pcall(cf.AddMessage, cf, "Chat cleared.", 0.6, 0.6, 0.6)
        end
    end
end

-- /clear (and /cn clear). /cls as a spare in case another addon takes /clear.
SLASH_CHATTERNATTERCLEAR1 = "/clear"
SLASH_CHATTERNATTERCLEAR2 = "/cls"
SlashCmdList["CHATTERNATTERCLEAR"] = function(msg) ChatTools:Clear(msg) end

--  Hide login messages
--  Run once, when the login burst has gone quiet (PerFrameHistory's timer,
--  just before saved history is put back). Removes every line that arrived
--  without a chat event: addon "loaded" lines, guide/addon prints, played
--  time. Real chat (CHAT_MSG_*: guild, say, system...) and the guild message
--  of the day stay.
local KEEP_EVENTS = { GUILD_MOTD = true }

local function IsLoginNoise(event)
    if event == nil then return true end
    if type(event) ~= "string" then return false end
    if KEEP_EVENTS[event] then return false end
    return event:find("^CHAT_MSG_") == nil
end

-- Set when the login burst is over (PerFrameHistory's timer), just before
-- HideLoginMessages runs. Until then the display engine leaves login noise
-- off screen, so it never shows on Retail/Forever.
ChatTools.loginSettled = false

local function IsHistory(entry, text)
    if ChatterNatter.restoringHistory then return true end
    local h = ChatterNatter.PerFrameHistory
    return h and h.IsHistoryLine and h:IsHistoryLine(entry, text) or false
end

-- `entry` (Blizzard's stored line) is optional; restored chat history is
-- never suppressed.
function ChatTools:SuppressNow(event, entry)
    return not self.loginSettled and ChatterNatter:GetSetting("hideLoginMessages") == true
        and IsLoginNoise(event) and not IsHistory(entry)
end

function ChatTools:HideLoginMessages()
    if not ChatterNatter:GetSetting("hideLoginMessages") then return 0 end
    local removed = 0
    for _, cf in ipairs(Windows()) do
        if cf.RemoveMessagesByPredicate then
            -- The predicate is handed either the stored entry or the line's
            -- text first (differs by game version), so key on both.
            local hb = cf.historyBuffer
            if not (hb and hb.GetEntryAtIndex and hb.GetNumElements) then hb = nil end
            local total = hb and hb:GetNumElements() or 0
            local drop, n = {}, 0
            for i = 1, (SafeNum(cf) or 0) do
                local ok, msg, _, _, _, _, _, _, event = pcall(cf.GetMessageInfo, cf, i)
                if ok and IsLoginNoise(event) then
                    local plain = type(msg) == "string" and not (ChatterNatter.IsSecret(msg))
                    local entry = hb and hb:GetEntryAtIndex(total - i + 1)
                    if IsHistory(entry, plain and msg or nil) then
                        -- restored chat history: keep
                    elseif plain or entry then
                        if plain then drop[msg] = true end
                        if entry then drop[entry] = true end
                        n = n + 1
                    end
                end
            end
            if n > 0 then
                local before = SafeNum(cf) or 0
                pcall(cf.RemoveMessagesByPredicate, cf, function(first)
                    return first ~= nil and drop[first] == true
                end)
                removed = removed + math.max(0, before - (SafeNum(cf) or before))
            end
        end
    end
    if removed > 0 then
        local engine = Engine()
        if engine and engine.QueueRebuildAll then pcall(engine.QueueRebuildAll, engine) end
    end
    if ChatterNatter:GetSetting("debug") then
        print("|cff00ff00ChatterNatter:|r Hid " .. removed .. " login message(s).")
    end
    return removed
end

function ChatTools:Initialize()
    if not applied then
        applied = true
        self:ApplyScrollback()
        -- Fallback in case the login timer (PerFrameHistory) never fires: never
        -- keep hiding lines past the first 30 seconds.
        C_Timer.After(30, function()
            if ChatTools.loginSettled then return end
            ChatTools.loginSettled = true
            pcall(ChatTools.HideLoginMessages, ChatTools)
        end)
    end
end

ChatterNatter:RegisterModule("ChatTools", ChatTools)
