local addonName, ChatterNatter = ...

--  Trade / LFG tab
--
--  Turning it on makes a "Trade" chat tab that shows the public trade
--  channels (Trade, LookingForGroup, Services) and takes those channels out
--  of your other tabs, so General stays readable. Turning it off puts the
--  channels back exactly where they were and closes the tab.
--
--  It only changes your normal chat-window settings (the same ones you'd set
--  by right-clicking a tab > Settings), so the game remembers them itself.
--  On Retail/Forever a /reload afterwards lets the game rebuild the chat
--  windows cleanly.
--
--  Saved per character in ChatterNatterDB.tradeTab:
--    { frameID = n, removed = { [frameID] = { "Trade", ... } } }

local TradeTab = {}

local TAB_NAME = "Trade"
local COMBAT_LOG_ID = 2
local DEFAULT_CHANNELS = { "Trade", "LookingForGroup", "Services" }

local function Msg(text, isError)
    print((isError and "|cffff0000" or "|cff00ff00") .. "ChatterNatter:|r " .. text)
end

local function IsTradeChannel(name)
    if type(name) ~= "string" then return false end
    local l = name:lower()
    return l:find("^trade") ~= nil or l:find("lookingforgroup", 1, true) ~= nil
        or l:find("^services") ~= nil
end

-- Channel names on chat window `id` (as the chat settings store them).
local function WindowChannels(id)
    local out = {}
    if GetChatWindowChannels then
        local list = { pcall(GetChatWindowChannels, id) }
        if list[1] then
            for i = 2, #list, 2 do
                if type(list[i]) == "string" then out[#out + 1] = list[i] end
            end
            return out
        end
    end
    -- Fallback: the frame's own list (read only).
    local cf = _G["ChatFrame" .. id]
    if cf and type(cf.channelList) == "table" then
        for _, n in ipairs(cf.channelList) do
            if type(n) == "string" then out[#out + 1] = n end
        end
    end
    return out
end

local function AddChannel(cf, name)
    if cf.AddChannel and pcall(cf.AddChannel, cf, name) then return true end
    if _G.ChatFrame_AddChannel and pcall(_G.ChatFrame_AddChannel, cf, name) then return true end
    if _G.AddChatWindowChannel and pcall(_G.AddChatWindowChannel, cf:GetID(), name) then return true end
    return false
end

local function RemoveChannel(cf, name)
    if cf.RemoveChannel and pcall(cf.RemoveChannel, cf, name) then return true end
    if _G.ChatFrame_RemoveChannel and pcall(_G.ChatFrame_RemoveChannel, cf, name) then return true end
    if _G.RemoveChatWindowChannel and pcall(_G.RemoveChatWindowChannel, cf:GetID(), name) then return true end
    return false
end

local function RemoveAllGroups(cf)
    if cf.RemoveAllMessageGroups then
        pcall(cf.RemoveAllMessageGroups, cf)
    elseif _G.ChatFrame_RemoveAllMessageGroups then
        pcall(_G.ChatFrame_RemoveAllMessageGroups, cf)
    end
end

-- A chat window's tab name. Several sources, since GetChatWindowInfo isn't
-- on every game version (on Forever it wasn't, so the tab was never found
-- again and every click made another one).
local function Named(v)
    return type(v) == "string" and v ~= "" and v or nil
end

local function FrameName(id)
    local fns = { _G.GetChatWindowInfo, _G.FCF_GetChatWindowInfo,
                  _G.C_ChatInfo and _G.C_ChatInfo.GetChatWindowInfo }
    for i = 1, 3 do -- not ipairs: missing ones leave holes
        local fn = fns[i]
        if type(fn) == "function" then
            local ok, name = pcall(fn, id)
            if ok and Named(name) then return name end
        end
    end
    local cf = _G["ChatFrame" .. id]
    if cf and Named(cf.name) then return cf.name end
    local tab = _G["ChatFrame" .. id .. "Tab"]
    if tab then
        local texts = { tab.Text, _G["ChatFrame" .. id .. "TabText"] }
        for i = 1, 2 do
            local fs = texts[i]
            if fs and fs.GetText then
                local ok, text = pcall(fs.GetText, fs)
                if ok and Named(text) then return text end
            end
        end
        if tab.GetText then
            local ok, text = pcall(tab.GetText, tab)
            if ok and Named(text) then return text end
        end
    end
    return nil
end

-- Open = docked as a tab, or shown on its own. Closed windows are neither.
local function IsOpen(cf)
    if not cf then return false end
    if cf.isDocked then return true end
    if _G.FCF_IsChatWindowIndexActive and cf.GetID then
        local ok, active = pcall(_G.FCF_IsChatWindowIndexActive, cf:GetID())
        if ok and active then return true end
    end
    local ok, shown = pcall(cf.IsShown, cf)
    return ok and shown or false
end

-- Every open chat window called "Trade" (General and the combat log never).
local function TradeFrames()
    local out = {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if i ~= 1 and i ~= COMBAT_LOG_ID and IsOpen(cf) and FrameName(i) == TAB_NAME then
            out[#out + 1] = cf
        end
    end
    return out
end

local function State()
    local s = ChatterNatterDB and ChatterNatterDB.tradeTab
    return type(s) == "table" and s or nil
end

-- The Trade tab we made: the remembered window if it's still open (and not
-- renamed to something else), otherwise the first open Trade tab. A brand-new
-- tab's name can't always be read straight away (Forever), so an unknown name
-- counts as ours.
-- A Trade tab that's open counts as "on" even if we lost track of it
-- (made by an earlier version, or forgotten when its name couldn't be read).
local function OurFrame()
    local s = State()
    local id = s and s.frameID
    local cf = type(id) == "number" and id ~= 1 and id ~= COMBAT_LOG_ID and _G["ChatFrame" .. id]
    if cf and IsOpen(cf) then
        local name = FrameName(id)
        if name == nil or name == TAB_NAME then return cf end
    end
    return TradeFrames()[1]
end

function TradeTab:IsOn()
    return OurFrame() ~= nil
end

-- Short status for the settings page: text, isOn.
function TradeTab:Status()
    local cf = OurFrame()
    if cf then
        local extra = #TradeFrames() - 1
        local text = "Active: chat tab \"" .. TAB_NAME .. "\""
        if extra > 0 then text = text .. " (+" .. extra .. " duplicate" .. (extra > 1 and "s" or "") .. ")" end
        return text, true
    end
    return "Off", false
end

-- Close every Trade tab except `keep`. Returns how many were closed.
local function CloseExtras(keep)
    local closed = 0
    if not _G.FCF_Close then return 0 end
    for _, cf in ipairs(TradeFrames()) do
        if cf ~= keep and pcall(_G.FCF_Close, cf) then closed = closed + 1 end
    end
    return closed
end

-- The change works straight away and the game saves it. On Retail/Forever a
-- tab made by an addon can occasionally look off (spacing, tab name) until the
-- game redraws its tabs; addons can't reload the UI there, so just mention it.
local function OfferReload()
    if not (ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()) then return end
    Msg("Done. If the chat tabs look out of place, type |cffffd100/reload|r to tidy them up (not needed otherwise).")
end

-- Create the tab (or reuse an existing Trade tab) and move the trade
-- channels into it. Returns ok.
function TradeTab:Enable()
    if InCombatLockdown and InCombatLockdown() then
        Msg("Can't change chat tabs in combat. Try again after the fight.", true)
        return false
    end
    local existing = TradeFrames()[1]
    if not existing and not _G.FCF_OpenNewWindow then
        Msg("This game version can't make new chat tabs from addons.", true)
        return false
    end

    -- Which names to move: whatever the current tabs call them, plus the
    -- standard ones so they land in the new tab when you join them later.
    local names, seen = {}, {}
    local function addName(n)
        if n and not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end
    end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        if i ~= COMBAT_LOG_ID then
            for _, n in ipairs(WindowChannels(i)) do
                if IsTradeChannel(n) then addName(n) end
            end
        end
    end
    for _, n in ipairs(DEFAULT_CHANNELS) do addName(n) end

    local cf, created = existing, false
    if not cf then
        local ok, made = pcall(_G.FCF_OpenNewWindow, TAB_NAME)
        cf = ok and made or TradeFrames()[1]
        created = cf ~= nil
    end
    if not cf then
        Msg("Couldn't make a new chat tab (the game allows 10 at most).", true)
        return false
    end
    local newID = cf:GetID()

    -- Only one Trade tab.
    local closed = CloseExtras(cf)

    -- The Trade tab: trade channels only.
    if created then RemoveAllGroups(cf) end
    for _, n in ipairs(names) do AddChannel(cf, n) end

    -- Take them out of every other tab, remembering where they were (added
    -- to what an earlier run already remembered, so nothing is forgotten).
    local old = State()
    local removed = (old and type(old.removed) == "table") and old.removed or {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local other = _G["ChatFrame" .. i]
        if other and i ~= newID and i ~= COMBAT_LOG_ID and IsOpen(other) and FrameName(i) ~= TAB_NAME then
            for _, n in ipairs(WindowChannels(i)) do
                if IsTradeChannel(n) and RemoveChannel(other, n) then
                    removed[i] = removed[i] or {}
                    table.insert(removed[i], n)
                end
            end
        end
    end

    ChatterNatterDB.tradeTab = { frameID = newID, removed = removed }

    -- Stay on the tab you were reading.
    if _G.FCF_SelectDockFrame and _G.ChatFrame1 then pcall(_G.FCF_SelectDockFrame, _G.ChatFrame1) end

    if created then
        Msg("Made a \"" .. TAB_NAME .. "\" tab with Trade, LookingForGroup and Services.")
    else
        Msg("Using your existing \"" .. TAB_NAME .. "\" tab for Trade, LookingForGroup and Services.")
    end
    if closed > 0 then
        Msg("Closed " .. closed .. " extra \"" .. TAB_NAME .. "\" tab" .. (closed > 1 and "s" or "") .. ".")
    end
    OfferReload()
    return true
end

-- Put the channels back where they were and close the tab.
function TradeTab:Disable()
    local s = State()
    if not s then
        -- A Trade tab we'd lost track of: still close it and restore channels.
        if not TradeFrames()[1] then return true end
        s = { removed = {} }
    end
    if InCombatLockdown and InCombatLockdown() then
        Msg("Can't change chat tabs in combat. Try again after the fight.", true)
        return false
    end

    -- Close every Trade tab first, so channels aren't "restored" into one.
    local tradeIDs = {}
    for _, cf in ipairs(TradeFrames()) do
        tradeIDs[cf:GetID()] = true
        if _G.FCF_Close then pcall(_G.FCF_Close, cf) end
    end

    local restoredSomewhere = false
    if type(s.removed) == "table" then
        for id, list in pairs(s.removed) do
            local other = type(id) == "number" and not tradeIDs[id] and _G["ChatFrame" .. id]
            if other and IsOpen(other) and type(list) == "table" then
                for _, n in ipairs(list) do
                    if AddChannel(other, n) then restoredSomewhere = true end
                end
            end
        end
    end
    -- Where they came from was lost (older version): put them in General.
    if not restoredSomewhere and _G.ChatFrame1 then
        local have = {}
        for _, n in ipairs(WindowChannels(1)) do have[n:lower()] = true end
        for _, n in ipairs(DEFAULT_CHANNELS) do
            if not have[n:lower()] then AddChannel(_G.ChatFrame1, n) end
        end
    end

    ChatterNatterDB.tradeTab = nil
    Msg("Removed the \"" .. TAB_NAME .. "\" tab and put the trade channels back.")
    OfferReload()
    return true
end

-- Called by the settings toggle. Returns the resulting state.
function TradeTab:Set(on)
    if on then self:Enable() else self:Disable() end
    local now = self:IsOn()
    ChatterNatter:SetSetting("tradeTab", now)
    return now
end

function TradeTab:Initialize()
    -- Chat windows are set up a moment after login; check after that.
    C_Timer.After(3, function()
        local cf = OurFrame()
        if not cf then
            -- No Trade tab open. Only forget it if it's really gone (a window
            -- that's still open but whose name we couldn't read is kept).
            local s = State()
            local id = s and s.frameID
            local f = type(id) == "number" and _G["ChatFrame" .. id]
            if not (f and IsOpen(f)) then ChatterNatterDB.tradeTab = nil end
        else
            -- Adopt a Trade tab we'd lost track of; keep where channels came from.
            if not State() then ChatterNatterDB.tradeTab = { removed = {} } end
            ChatterNatterDB.tradeTab.frameID = cf:GetID()
            -- Tidy up duplicates left by an earlier version.
            if not (InCombatLockdown and InCombatLockdown()) then
                local closed = CloseExtras(cf)
                if closed > 0 then
                    Msg("Closed " .. closed .. " extra \"" .. TAB_NAME .. "\" tab" .. (closed > 1 and "s" or "") .. ".")
                end
            end
        end
        ChatterNatter:SetSetting("tradeTab", self:IsOn())
    end)
end

ChatterNatter:RegisterModule("TradeTab", TradeTab)
