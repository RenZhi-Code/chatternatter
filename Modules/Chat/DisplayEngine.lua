local addonName, ChatterNatter = ...

--  ChatterNatter Display Engine (Midnight-engine clients: Retail 12.x, Forever)
--
--  Why this exists
--    On these clients Blizzard's chat handler is secure code that works with
--    "secret" values. Replacing ChatFrame.AddMessage (the classic way to edit
--    chat lines) taints that handler and makes messages vanish, so the
--    processor chain in Core/Init.lua is never installed here. This engine
--    gives ChatterNatter its text features back WITHOUT touching Blizzard's
--    message pipeline.
--
--  How it works
--    * Blizzard's chat frames keep running exactly as stock. They still build
--      every line (class colours, player links, filters, whisper handling).
--    * Each open chat frame gets OUR ScrollingMessageFrame laid exactly over
--      Blizzard's text area. Blizzard's text is hidden by alpha only
--      (FontStringContainer:SetAlpha(0)) - its hyperlink hit-zones stay live
--      underneath and keep serving every link click from Blizzard's own
--      secure scripts.
--    * A hooksecurefunc post-hook on AddMessage (its wrapper reads as secure)
--      copies each finished line into our frame, running ChatterNatter's
--      text processors (timestamps, channel abbreviations, alt names,
--      keywords, URLs, ...) on the way.
--    * When a processor changes a line, the final text is also written back
--      into Blizzard's stored history entry, so Blizzard's invisible layout -
--      and therefore its link hit-zones - stays identical to what we draw.
--    * Blizzard's frame stays the scroll authority; scroll post-hooks copy
--      its offset into ours.
--
--  Taint rules (do not relax)
--    * Never replace a field on a Blizzard frame or a Blizzard global.
--    * Secret strings pass through whole: no compare, no gsub, no concat.
--    * Only bridge chat frames Blizzard has OPENED. Blizzard seeds pop-out and
--      temporary whisper windows in its own copy loop; a hook on an unopened
--      frame taints that loop and breaks the pop-out.
--    * Inside group instances (where secret chat occurs) text processing goes
--      dormant: lines are shown exactly as Blizzard built them, so both
--      surfaces stay aligned by construction.
--    * Combat log (ChatFrame2) is left to Blizzard entirely.

local DisplayEngine = {}

local IsSecret = ChatterNatter.IsSecret

local WINS = {}       -- [chatFrame] = { cf = chatFrame, smf = ourFrame }
local BRIDGED = {}    -- [chatFrame] = true once the post-hooks are installed
local OBSERVERS = {}  -- [chatFrame] = { fn, ... } post-AddMessage observers
-- Original (pre-processing) text of every history entry we rewrote, so a
-- rebuild re-processes from the source instead of stacking transforms.
local RAW = setmetatable({}, { __mode = "k" })

local displayActive = false
local protActive = false
local UpdateDrivers

-- Chat addons that draw their own chat. Running two engines over the same
-- frames would fight, so ours stays off while any of these is loaded.
local CONFLICTING_ADDONS = { "EllesmereUIChat", "Chattynator", "Prat-3.0" }

local function IsAddOnLoadedCompat(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(name)
    end
    return _G.IsAddOnLoaded and _G.IsAddOnLoaded(name)
end

function DisplayEngine:GetConflict()
    for _, name in ipairs(CONFLICTING_ADDONS) do
        local ok, loaded = pcall(IsAddOnLoadedCompat, name)
        if ok and loaded then return name end
    end
    return nil
end

local IsSecureClient = ChatterNatter.IsSecureClient

-- Whether the display layer should be running, from settings and
-- environment alone (safe to call before the engine has initialized).
function DisplayEngine:ShouldBeActive()
    if not IsSecureClient() then return false end
    if ChatterNatter:GetSetting("useDisplayEngine") == false then return false end
    if self:GetConflict() then return false end
    return true
end

function DisplayEngine:IsActive()
    return displayActive
end

--  Frame helpers
local IsCombatLogFrame = ChatterNatter.FrameUtils.IsCombatLog

-- A chat window is "live" once Blizzard has opened it: a whisper/pet-battle
-- temporary window while it is in use, a numbered window once it is shown or
-- sits in the dock. Unopened windows are left completely alone (Blizzard fills
-- new pop-outs inside its own copy loop; touching them early breaks that).
local function IsWindowLive(cf)
    if cf.isTemporary then
        return cf.inUse == true
    end
    local index = (cf.GetID and cf:GetID()) or 0
    if index < 1 or type(GetChatWindowInfo) ~= "function" then
        return cf:IsShown() and true or false
    end
    -- pcall result: ok, name, size, r, g, b, alpha, shown, locked, docked, ...
    local ok, _, _, _, _, _, _, shown, _, docked = pcall(GetChatWindowInfo, index)
    if not ok then
        return cf:IsShown() and true or false
    end
    return (shown or docked) and true or false
end

local ForEachChatFrame = ChatterNatter.FrameUtils.ForEachChatFrame

-- ChatterNatter.messageContext for the line being processed. One table is
-- reused for every line (processors only read it during their call), so a
-- busy chat doesn't create a table per message.
local CONTEXT = {}
local function SetContext(event, args, frame)
    CONTEXT.event, CONTEXT.args, CONTEXT.frame = event, args, frame
    ChatterNatter.messageContext = CONTEXT
end
local function ClearContext()
    CONTEXT.event, CONTEXT.args, CONTEXT.frame = nil, nil, nil
    ChatterNatter.messageContext = nil
end

--  Text processing (ChatterNatter's processor chain, run on our copy)
local function RunProcessors(text, r, g, b, isHistory, when)
    local list = ChatterNatter.addMessageProcessors
    if not list then return text end
    for i = 1, #list do
        local p = list[i]
        local ok, res = pcall(p.fn, text, r, g, b, nil, isHistory, when)
        if ok and type(res) == "string" and res ~= "" then
            text = res
        elseif not ok and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Display processor error in", p.name, tostring(res))
        end
    end
    return text
end

-- Final display form of a stored line. Secret or dormant -> unchanged.
local function DisplayText(msg, r, g, b, isHistory, when)
    if IsSecret(msg) then return msg end
    if type(msg) ~= "string" or msg == "" then return msg end
    if protActive then return msg end
    return RunProcessors(msg, r, g, b, isHistory, when)
end

-- Write the display form into Blizzard's stored entry so its invisible
-- layout (and link hit-zones) matches ours. Only rewrites an entry that
-- still holds exactly the text we were given.
local function WriteBack(entry, current, display)
    if not entry then return end
    if IsSecret(current) or type(current) ~= "string" then return end
    if type(display) ~= "string" or display == current then return end
    local stored = entry.message
    if IsSecret(stored) or type(stored) ~= "string" or stored ~= current then return end
    if RAW[entry] == nil then RAW[entry] = current end
    entry.message = display
end

--  Our window
local function SafeCall(obj, method, ...)
    local f = obj and obj[method]
    if type(f) ~= "function" then return nil end
    local ok, a, b2, c, d = pcall(f, obj, ...)
    if ok then return a, b2, c, d end
    return nil
end

local MIRRORED_PROPERTIES = {
    { "GetSpacing", "SetSpacing" },
    { "GetIndentedWordWrap", "SetIndentedWordWrap" },
    { "GetJustifyH", "SetJustifyH" },
    { "GetFading", "SetFading" },
    { "GetTimeVisible", "SetTimeVisible" },
    { "GetFadeDuration", "SetFadeDuration" },
    { "GetInsertMode", "SetInsertMode" },
}

-- Copy Blizzard's text settings onto ours (compare-gated: zero writes when
-- nothing changed). Identical font, spacing and wrap = identical layout,
-- which is what keeps Blizzard's link hit-zones under our glyphs.
local function SyncAppearance(win)
    local cf, smf = win.cf, win.smf

    local fontObj = SafeCall(cf, "GetFontObject")
    if fontObj and win.fontObj ~= fontObj then
        win.fontObj = fontObj
        SafeCall(smf, "SetFontObject", fontObj)
    end
    local f, s, fl = SafeCall(cf, "GetFont")
    if f then
        local of, os, ofl = SafeCall(smf, "GetFont")
        if of ~= f or os ~= s or (ofl or "") ~= (fl or "") then
            SafeCall(smf, "SetFont", f, s, fl or "")
        end
    end

    local sx, sy = SafeCall(cf, "GetShadowOffset")
    if sx then
        local ox, oy = SafeCall(smf, "GetShadowOffset")
        if ox ~= sx or oy ~= sy then SafeCall(smf, "SetShadowOffset", sx, sy) end
    end
    local r, g, b, a = SafeCall(cf, "GetShadowColor")
    if r then
        local or_, og, ob, oa = SafeCall(smf, "GetShadowColor")
        if or_ ~= r or og ~= g or ob ~= b or oa ~= a then SafeCall(smf, "SetShadowColor", r, g, b, a) end
    end

    for _, p in ipairs(MIRRORED_PROPERTIES) do
        local v = SafeCall(cf, p[1])
        if v ~= nil and SafeCall(smf, p[1]) ~= v then
            SafeCall(smf, p[2], v)
        end
    end

    local fsc = cf.FontStringContainer
    if fsc then
        -- Keep Blizzard's text hidden and ours above it.
        if displayActive and fsc:GetAlpha() ~= 0 then fsc:SetAlpha(0) end
        local want = fsc:GetFrameLevel() + 2
        if smf:GetFrameLevel() < want then smf:SetFrameLevel(want) end
    end
end

-- Space kept clear at the top of our layer (minimalist mode's buttons).
-- Chat lines are laid out from the bottom up, so shortening only the top of
-- our layer keeps every line exactly over Blizzard's (and its link zones).
local topInset = 0

local function AnchorWindow(win)
    local fsc = win.cf.FontStringContainer
    win.smf:ClearAllPoints()
    win.smf:SetPoint("TOPLEFT", fsc, "TOPLEFT", 0, -topInset)
    win.smf:SetPoint("BOTTOMRIGHT", fsc, "BOTTOMRIGHT", 0, 0)
end

function DisplayEngine:SetTopInset(px)
    px = tonumber(px) or 0
    if px == topInset then return end
    topInset = px
    for _, win in pairs(WINS) do AnchorWindow(win) end
end

local function CreateWindow(cf)
    local fsc = cf.FontStringContainer
    if not fsc then return nil end -- no container to hide: leave this frame stock

    local smf = CreateFrame("ScrollingMessageFrame", nil, cf)
    smf:SetFrameLevel(fsc:GetFrameLevel() + 2)
    -- Lua-created SMFs get no mouse dispatch anyway; keep it explicit so
    -- clicks and the wheel always reach Blizzard's frame underneath.
    smf:EnableMouse(false)
    smf:EnableMouseWheel(false)
    SafeCall(smf, "SetScrollAllowed", true)
    SafeCall(smf, "SetJustifyH", "LEFT")
    local maxLines = SafeCall(cf, "GetMaxLines")
    SafeCall(smf, "SetMaxLines", maxLines or 128)

    local win = { cf = cf, smf = smf }
    WINS[cf] = win
    AnchorWindow(win)
    SyncAppearance(win)
    return win
end

--  Rebuild our window from Blizzard's buffer (install, settings change,
--  protected-state flip, buffer cleared behind our back).
local function RebuildWindow(cf)
    local win = WINS[cf]
    if not win or not displayActive then return end
    local smf = win.smf
    smf:Clear()

    local hb = cf.historyBuffer
    if not (hb and hb.GetEntryAtIndex and hb.GetNumElements) then hb = nil end
    local nowT, nowG = time(), GetTime()

    local kh = ChatterNatter.KeywordHighlighting
    if kh then kh.suppressSounds = true end

    local tools = ChatterNatter.ChatTools
    local n = SafeCall(cf, "GetNumMessages") or 0
    for i = 1, n do
        local msg, r, g, b, chatTypeID, accessID, typeID, event, eventArgs = cf:GetMessageInfo(i)
        local entry = hb and hb:GetEntryAtIndex(hb:GetNumElements() - i + 1)
        if msg ~= nil and not (tools and tools.SuppressNow and tools:SuppressNow(event, entry)) then
            SetContext(event, eventArgs, cf)
            local source = msg
            if entry and RAW[entry] ~= nil and not IsSecret(msg) then
                source = RAW[entry]
            end
            local when
            if entry and type(entry.timestamp) == "number" then
                when = nowT - (nowG - entry.timestamp)
            end
            local display = DisplayText(source, r, g, b, true, when)
            WriteBack(entry, msg, display)
            smf:AddMessage(display, r, g, b, chatTypeID, accessID, typeID, event)
        end
    end
    ClearContext()

    if kh then kh.suppressSounds = false end

    smf:SetScrollOffset(cf:GetScrollOffset())
end

local rebuildQueued = {}
local function QueueRebuild(cf)
    if rebuildQueued[cf] then return end
    rebuildQueued[cf] = true
    C_Timer.After(0, function()
        rebuildQueued[cf] = nil
        pcall(RebuildWindow, cf)
    end)
end

-- Match each layer's line limit to its Blizzard frame (after the
-- scrollback setting raised it), then refill from Blizzard's buffer.
function DisplayEngine:SyncMaxLines()
    local changed = false
    for cf, win in pairs(WINS) do
        local want = SafeCall(cf, "GetMaxLines")
        if type(want) == "number" and SafeCall(win.smf, "GetMaxLines") ~= want then
            SafeCall(win.smf, "SetMaxLines", want)
            changed = true
        end
    end
    if changed then self:QueueRebuildAll() end
end

local rebuildAllQueued = false
function DisplayEngine:QueueRebuildAll()
    if rebuildAllQueued then return end
    rebuildAllQueued = true
    C_Timer.After(0, function()
        rebuildAllQueued = false
        for cf in pairs(WINS) do pcall(RebuildWindow, cf) end
    end)
end

local function UpdateProtectedState()
    if not displayActive then return end
    local prot = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() or false
    if prot == protActive then return end
    protActive = prot
    DisplayEngine:QueueRebuildAll()
end

--  Bridge: post-hooks on Blizzard's frame (secure wrappers, never replaced)
local function Tail(cf, msg, r, g, b, chatTypeID, accessID, typeID, event, eventArgs)
    local storage = ChatterNatter.MessageStorage
    if not displayActive and not OBSERVERS[cf] and not (storage and storage:IsNeeded()) then return end
    UpdateProtectedState()
    local secret = IsSecret(msg)

    -- (Skipped while this engine is active: Copy chat reads our layer.)
    local MS = ChatterNatter.MessageStorage
    if not secret and type(msg) == "string" and MS and MS:IsNeeded() then
        pcall(MS.AddMessage, MS, msg, r, g, b, { chatFrame = cf })
    end

    local win = displayActive and WINS[cf]
    -- "Hide addon login messages": keep login noise off our layer while
    -- logging in (Blizzard's copy is removed once login settles).
    local tools = ChatterNatter.ChatTools
    if win and tools and tools.SuppressNow and tools:SuppressNow(event) then win = nil end
    if win then
        local display = msg
        if not secret then
            -- Processors may read the originating event (channel type,
            -- sender GUID, ...) from here. Values inside may be secret.
            SetContext(event, eventArgs, cf)
            display = DisplayText(msg, r, g, b)
            ClearContext()
            local hb = cf.historyBuffer
            local entry = hb and hb.GetEntryAtIndex and hb:GetEntryAtIndex(1)
            WriteBack(entry, msg, display)
        end
        win.smf:AddMessage(display, r, g, b, chatTypeID, accessID, typeID, event)
        -- Blizzard's offset is the authority (its AddMessage may have pinned a
        -- scrolled-back view); copy it after our add.
        win.smf:SetScrollOffset(cf:GetScrollOffset())
        -- Blizzard cleared its buffer behind our back (reset, temp window
        -- reuse): resync from it.
        if cf:GetNumMessages() < win.smf:GetNumMessages() then
            QueueRebuild(cf)
        end
    end

    local obs = OBSERVERS[cf]
    if obs then
        for i = 1, #obs do
            pcall(obs[i], cf, msg, r, g, b, chatTypeID, accessID, typeID, event)
        end
    end
end

-- A post-hook error would propagate into Blizzard's handler, so the whole
-- tail runs protected.
local function SafeTail(...)
    local ok, err = pcall(Tail, ...)
    ClearContext()
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r Display engine error:", tostring(err))
    end
end

-- Scrolling: Blizzard's frame keeps the authoritative position (every input -
-- wheel, keybinds, buttons, other addons - moves IT). Rather than hooking its
-- scroll functions, our own frame simply follows it: FollowScroll runs every
-- frame from the engine's OnUpdate and copies the offset when it differs.
local function FollowScroll(win)
    -- Hidden windows catch up on the first frame they're shown again
    if not win.cf:IsVisible() then return end
    local theirs = win.cf:GetScrollOffset()
    if win.smf:GetScrollOffset() ~= theirs then
        win.smf:SetScrollOffset(theirs)
    end
end

-- Mouse wheel for chat frames that have no wheel script at all (the case on
-- 12.x clients). ChatterNatter's own controls:
--   wheel         : 2 lines
--   Shift + wheel : one page
--   Ctrl + wheel  : jump to the oldest / newest line
-- It only moves Blizzard's frame; FollowScroll brings our view along.
local WHEEL_LINES = 2
local function OnChatWheel(cf, delta)
    local maxOffset = (cf.GetMaxScrollRange and cf:GetMaxScrollRange()) or 0
    local offset = cf:GetScrollOffset()
    if IsControlKeyDown() then
        offset = (delta > 0) and maxOffset or 0
    else
        local step = WHEEL_LINES
        if IsShiftKeyDown() then
            step = math.max(1, ((cf.GetNumVisibleLines and cf:GetNumVisibleLines()) or 10) - 1)
        end
        offset = offset + ((delta > 0) and step or -step)
    end
    if offset < 0 then offset = 0 elseif offset > maxOffset then offset = maxOffset end
    cf:SetScrollOffset(offset)
end

local function InstallBridge(cf)
    if BRIDGED[cf] then return false end
    if not IsWindowLive(cf) then return false end
    BRIDGED[cf] = true
    hooksecurefunc(cf, "AddMessage", SafeTail)
    -- Only fill an EMPTY wheel slot - never replace another addon's handler
    -- (SmoothScrolling sets its own).
    if not IsCombatLogFrame(cf) and cf:GetScript("OnMouseWheel") == nil then
        cf:SetScript("OnMouseWheel", OnChatWheel)
        cf:EnableMouseWheel(true)
    end
    return true
end

-- The lines currently on our layer for `cf`, oldest first, as plain strings
-- (protected lines left out). nil when the engine does not draw this frame.
function DisplayEngine:GetDisplayedLines(cf)
    local win = displayActive and WINS[cf]
    if not win then return nil end
    local out = {}
    for i = 1, (win.smf:GetNumMessages() or 0) do
        local line = win.smf:GetMessageInfo(i)
        if line ~= nil and not IsSecret(line) and type(line) == "string" then
            out[#out + 1] = line
        end
    end
    return out
end

-- Like GetDisplayedLines but with each line's colour:
-- { { text, r, g, b }, ... } oldest first. nil when the engine is off.
function DisplayEngine:GetDisplayedMessages(cf)
    local win = displayActive and WINS[cf]
    if not win then return nil end
    local out = {}
    for i = 1, (win.smf:GetNumMessages() or 0) do
        local line, r, g, b = win.smf:GetMessageInfo(i)
        if line ~= nil and not IsSecret(line) and type(line) == "string" then
            out[#out + 1] = { line, r, g, b }
        end
    end
    return out
end

-- Our text layer for `cf` (the frame the player actually sees), or nil.
function DisplayEngine:GetLayer(cf)
    local win = displayActive and WINS[cf]
    return win and win.smf or nil
end

-- Rewrite already-shown lines of `cf`: every line whose text makes
-- `predicate(text)` true becomes `rewrite(text)`. Applied to our layer and
-- to Blizzard's stored entry (and its saved source, so a rebuild keeps the
-- change). Protected lines are never touched. Lines are visited newest
-- first; `limit` (optional) stops after that many changes per buffer.
-- Returns the number of lines changed on our layer.
function DisplayEngine:RewriteLines(cf, predicate, rewrite, limit)
    local win = displayActive and WINS[cf]
    if not win then return 0 end
    local changed = 0

    local function Apply(hb, count)
        if not (hb and hb.GetEntryAtIndex and hb.GetNumElements) then return end
        local done = 0
        for i = 1, hb:GetNumElements() do
            if limit and done >= limit then return end
            local entry = hb:GetEntryAtIndex(i)
            local msg = entry and entry.message
            if msg ~= nil and not IsSecret(msg) and type(msg) == "string" and predicate(msg) then
                local new = rewrite(msg)
                if type(new) == "string" and new ~= msg then
                    entry.message = new
                    local raw = RAW[entry]
                    if type(raw) == "string" and predicate(raw) then
                        RAW[entry] = rewrite(raw)
                    end
                    done = done + 1
                    if count then changed = changed + 1 end
                end
            end
        end
    end

    Apply(cf.historyBuffer, false)
    Apply(win.smf.historyBuffer, true)
    -- Our own frame: redraw now. Blizzard's picks the change up on its next
    -- layout (the change is only ever text appended at the end of a line).
    if win.smf.MarkDisplayDirty then
        pcall(win.smf.MarkDisplayDirty, win.smf)
    elseif win.smf.RefreshDisplay then
        pcall(win.smf.RefreshDisplay, win.smf)
    end
    return changed
end

-- Register `fn(chatFrame, text, r, g, b, ...)` to run after every line the
-- frame displays. `text` may be secret. Used by Core/Init.lua's
-- HookAddMessagePost on Midnight-engine clients.
function DisplayEngine:AddObserver(cf, fn)
    if not (cf and type(fn) == "function") then return end
    OBSERVERS[cf] = OBSERVERS[cf] or {}
    table.insert(OBSERVERS[cf], fn)
    if self._initialized then UpdateDrivers() end
    -- Bridge now if the frame is open; otherwise the next integrate pass will.
    pcall(InstallBridge, cf)
end

--  Integration pass: bring every open chat frame under management.
--  Driven only from our own events/timers, never from inside Blizzard code.
local function IntegrateFrame(cf)
    local storage = ChatterNatter.MessageStorage
    if not displayActive and not OBSERVERS[cf] and not (storage and storage:IsNeeded()) then return end
    local newlyBridged = InstallBridge(cf)
    if not BRIDGED[cf] then return end
    if IsCombatLogFrame(cf) then return end

    local win = WINS[cf]
    if displayActive then
        if not win then
            win = CreateWindow(cf)
            if win then RebuildWindow(cf) end
            return
        end
        if newlyBridged and win.smf:GetNumMessages() == 0 then
            RebuildWindow(cf)
        elseif cf:GetNumMessages() < win.smf:GetNumMessages() then
            RebuildWindow(cf)
        end
    end
end

local function SafeIntegrateFrame(cf)
    local ok, err = pcall(IntegrateFrame, cf)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r Display integrate error:", tostring(err))
    end
end

function DisplayEngine:IntegrateAll()
    if not IsSecureClient() then return end
    ForEachChatFrame(SafeIntegrateFrame)
end

--  Enable / disable the display layer (bridges stay; they cost nothing)
local function ShowLayer()
    for cf, win in pairs(WINS) do
        local fsc = cf.FontStringContainer
        if fsc then fsc:SetAlpha(0) end
        win.smf:Show()
    end
end

local function HideLayer()
    for cf, win in pairs(WINS) do
        local fsc = cf.FontStringContainer
        if fsc then fsc:SetAlpha(1) end
        win.smf:Hide()
        win.smf:Clear()
    end
end

function DisplayEngine:Apply()
    -- Loot/currency formats are rendered by a processor on this client;
    -- rebuild its readers so customizer edits show up immediately.
    local lc = ChatterNatter.LootCurrencyCustomizer
    if lc and lc.ApplyCustomPrefixes then pcall(lc.ApplyCustomPrefixes, lc) end

    local want = self:ShouldBeActive()
    if want then
        protActive = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() or false
    end
    if want ~= displayActive then
        displayActive = want
        if want then ShowLayer() else HideLayer() end
    end
    UpdateDrivers()
    self:IntegrateAll()
    if displayActive then self:QueueRebuildAll() end
end

--  Events and the light sync tick (own frames only)
local eventFrame = CreateFrame("Frame")
local function RecolorWindows(chatType, r, g, b)
    if type(chatType) ~= "string" then return end
    local key = strupper(chatType)
    local info = (ChatTypeInfo and ChatTypeInfo[key]) or (ChatAdditionalColors and ChatAdditionalColors[key])
    if not info or not info.id then return end
    local targetID = info.id
    for _, win in pairs(WINS) do
        SafeCall(win.smf, "AdjustMessageColors", function(_, _, _, _, chatTypeID)
            if chatTypeID == targetID then return true, r, g, b end
            return false
        end)
    end
end

local integrationQueued = false
local function IntegrateNextFrame()
    integrationQueued = false
    UpdateProtectedState()
    DisplayEngine:IntegrateAll()
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if not IsSecureClient() then return end
    if event == "UPDATE_CHAT_COLOR" then
        local chatType, r, g, b = ...
        if not IsSecret(chatType) then
            RecolorWindows(chatType, r, g, b)
            if type(chatType) == "string" and strupper(chatType) == "WHISPER" then
                RecolorWindows("REPLY", r, g, b)
            end
        end
    elseif event == "CAUTIONARY_CHAT_MESSAGE" or event == "PLAYER_REPORT_SUBMITTED" then
        DisplayEngine:QueueRebuildAll()
    else
        -- Window open/close, login, whisper (may open a temp window):
        -- integrate on the next frame, after Blizzard has finished.
        if not integrationQueued then
            integrationQueued = true
            C_Timer.After(0, IntegrateNextFrame)
        end
    end
end)

local syncElapsed, integrateElapsed = 0, 0
local syncFrame = CreateFrame("Frame")
local function OnSyncUpdate(_, elapsed)
    syncElapsed = syncElapsed + elapsed
    integrateElapsed = integrateElapsed + elapsed
    if syncElapsed >= 0.5 then
        syncElapsed = 0
        if displayActive then
            for _, win in pairs(WINS) do pcall(SyncAppearance, win) end
        end
        UpdateProtectedState()
    end
    if displayActive then
        for _, win in pairs(WINS) do pcall(FollowScroll, win) end
    end
    if integrateElapsed >= 2 then
        integrateElapsed = 0
        DisplayEngine:IntegrateAll()
    end
end

-- Shared observers need window events even without the display layer.
UpdateDrivers = function()
    if not DisplayEngine._initialized then return end
    eventFrame:UnregisterAllEvents()
    local storage = ChatterNatter.MessageStorage
    if displayActive or next(OBSERVERS) or (storage and storage:IsNeeded()) then
        for _, event in ipairs({
            "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS",
            "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
        }) do
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    if displayActive then
        for _, event in ipairs({
            "UPDATE_CHAT_COLOR", "CAUTIONARY_CHAT_MESSAGE", "PLAYER_REPORT_SUBMITTED",
        }) do
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    syncElapsed, integrateElapsed = 0, 0
    syncFrame:SetScript("OnUpdate", displayActive and OnSyncUpdate or nil)
end

--  Module lifecycle
function DisplayEngine:Initialize()
    if not IsSecureClient() then return end
    if self._initialized then return end
    self._initialized = true

    local conflict = self:GetConflict()
    if conflict and ChatterNatter:GetSetting("useDisplayEngine") ~= false then
        print("|cff00ff00ChatterNatter:|r " .. conflict .. " is loaded and draws its own chat, so ChatterNatter's display engine is off. Text features like channel abbreviations need it.")
    end

    protActive = ChatterNatter.IsChatRestricted and ChatterNatter:IsChatRestricted() or false
    self:Apply()
end

function DisplayEngine:RefreshAll()
    if not self._initialized then return end
    -- Settings changed: re-apply on/off and re-render existing lines so
    -- toggles (abbreviations, timestamps, ...) affect the scrollback too.
    self:Apply()
end

function DisplayEngine:Disable()
    if displayActive then
        displayActive = false
        HideLayer()
    end
    UpdateDrivers()
end

ChatterNatter:RegisterModule("DisplayEngine", DisplayEngine)
