local addonName, ChatterNatter = ...

--  Chat Visibility (every client)
--
--  Fades the whole chat window (text, background, buttons, tabs) when:
--    * idle      - no new chat, no mouse over it, not typing, for N seconds
--                  (setting chatFadeWhenIdle + chatIdleSeconds)
--    * in combat - hidden until you open the input box
--                  (setting chatHideInCombat)
--  It fades back in when you hover it, start typing, or (outside combat)
--  when a non-channel message arrives. Trade/General chatter does not wake it.
--
--  Only frame alpha is changed (SetAlpha on the chat windows). On
--  Midnight-engine clients the tabs are ChatterNatter overlays, which read
--  ChatterNatter.chatVisibilityAlpha; Blizzard's tabs/dock are not touched.
--  Classic clients also let clicks pass through a fully hidden window in
--  combat (restored afterwards).

local ChatVisibility = {}

ChatterNatter.chatVisibilityAlpha = 1

local IsSecret = ChatterNatter.IsSecret

local IsSecureClient = ChatterNatter.IsSecureClient

local FADE_OUT_TIME = 0.8  -- seconds from shown to faded
local FADE_IN_TIME = 0.15

local driver = CreateFrame("Frame")
local running = false
local current = 1
local lastActivity = 0
local inCombat = false
local mouseDisabled = {}   -- [chatFrame] = true while we turned its mouse off

--  Frames we fade
local EachChatFrame = ChatterNatter.FrameUtils.ForEachChatFrame
local AnyChatFrame = ChatterNatter.FrameUtils.AnyChatFrame

local function TabOverlaysRunning()
    local t = ChatterNatter.TabOverlays
    return t and t.IsRunning and t:IsRunning()
end

local function ApplyFrameAlpha(cf, a)
    if cf:GetAlpha() ~= a then cf:SetAlpha(a) end
end

local function ApplyAlpha(a)
    ChatterNatter.chatVisibilityAlpha = a
    EachChatFrame(ApplyFrameAlpha, a)
    -- Docked tabs: overlays read chatVisibilityAlpha on secure clients;
    -- otherwise fade Blizzard's dock container (alpha only).
    if not TabOverlaysRunning() and GeneralDockManager and not IsSecureClient() then
        -- Tabs-on-mouse-over multiplies in (Modules/UI/MouseoverFade.lua).
        local dockA = a * (ChatterNatter.tabsMouseoverAlpha or 1)
        if GeneralDockManager:GetAlpha() ~= dockA then GeneralDockManager:SetAlpha(dockA) end
    end
end

-- Classic only: let clicks reach the world through a hidden window.
local function DisableFrameMouse(cf)
    if cf:IsShown() and cf:IsMouseEnabled() and not mouseDisabled[cf] then
        mouseDisabled[cf] = true
        cf:EnableMouse(false)
    end
end

local function SetPassThrough(on)
    if IsSecureClient() then return end
    if on then
        EachChatFrame(DisableFrameMouse)
    else
        -- Usually empty: no need to enumerate every window on each idle tick.
        for cf in pairs(mouseDisabled) do
            mouseDisabled[cf] = nil
            cf:EnableMouse(true)
        end
    end
end

--  What counts as "in use"
local function FrameTyping(cf)
    local box = cf.editBox
    return box and box.HasFocus and box:HasFocus()
end

local function Typing()
    local getActive = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    local eb = getActive and getActive()
    if eb and eb.HasFocus and eb:HasFocus() then return true end
    return AnyChatFrame(FrameTyping)
end

local function FrameHovered(cf)
    -- Extra 30px above covers the tab strip.
    if cf:IsShown() and cf.IsMouseOver then
        local ok, isOver = pcall(cf.IsMouseOver, cf, 30, -10, -10, 10)
        return ok and isOver
    end
    return false
end

local function Hovered()
    return AnyChatFrame(FrameHovered)
end

-- Is this a channel line (General, Trade, custom channels)? Those do not wake
-- the chat. Uses the event when known, otherwise the line's colour.
local function IsChannelLine(event, r, g, b)
    if event ~= nil then
        if IsSecret(event) then return false end
        return event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_COMMUNITIES_CHANNEL"
    end
    if not ChatTypeInfo or r == nil or IsSecret(r) or IsSecret(g) or IsSecret(b) then return false end
    for i = 1, 20 do
        local info = ChatTypeInfo["CHANNEL" .. i]
        if info and info.r and math.abs(info.r - r) < 0.01 and math.abs(info.g - g) < 0.01
            and math.abs(info.b - b) < 0.01 then
            return true
        end
    end
    return false
end

local hooked = {}
local function OnLine(cf, _, r, g, b, ...)
    if not running or cf == ChatFrame2 then return end -- combat log never wakes
    -- Secure clients pass (chatTypeID, accessID, typeID, event); classic
    -- hooks see the raw AddMessage args, where no event is available.
    local event
    if IsSecureClient() then event = select(4, ...) end
    if IsChannelLine(event, r, g, b) then return end
    lastActivity = GetTime()
end

local function HookFrames()
    EachChatFrame(function(cf)
        if not hooked[cf] then
            hooked[cf] = true
            ChatterNatter:HookAddMessagePost(cf, function(...) pcall(OnLine, ...) end)
        end
    end)
end

--  Driver
local function TargetAlpha()
    if Typing() then
        lastActivity = GetTime()
        return 1, false
    end
    if inCombat and ChatterNatter:GetSetting("chatHideInCombat") then
        return 0, true
    end
    if Hovered() then
        lastActivity = GetTime()
        return 1, false
    end
    if ChatterNatter:GetSetting("chatFadeWhenIdle") then
        local idle = tonumber(ChatterNatter:GetSetting("chatIdleSeconds")) or 30
        if GetTime() - lastActivity >= idle then
            local faded = (tonumber(ChatterNatter:GetSetting("chatFadedOpacity")) or 0) / 100
            return math.max(0, math.min(1, faded)), false
        end
    end
    return 1, false
end

local acc = 0
local function Tick(_, elapsed)
    acc = acc + elapsed
    if acc < 0.03 then return end
    local dt = acc
    acc = 0

    local target, combatHidden = TargetAlpha()
    if current ~= target then
        if target > current then
            current = math.min(target, current + dt / FADE_IN_TIME)
        else
            current = math.max(target, current - dt / FADE_OUT_TIME)
        end
        ApplyAlpha(current)
    end
    SetPassThrough(combatHidden and current <= 0.01)
end

local function Start()
    if running then return end
    running = true
    lastActivity = GetTime()
    HookFrames()
    driver:SetScript("OnUpdate", Tick)
end

local function Stop()
    if not running then return end
    running = false
    driver:SetScript("OnUpdate", nil)
    SetPassThrough(false)
    current = 1
    ApplyAlpha(1)
end

driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        lastActivity = GetTime() -- show the chat again right after combat
    elseif event == "PLAYER_ENTERING_WORLD" then
        inCombat = InCombatLockdown and InCombatLockdown() or false
        if running then HookFrames() end
    elseif event == "UPDATE_CHAT_WINDOWS" or event == "UPDATE_FLOATING_CHAT_WINDOWS" then
        if running then HookFrames() end
    end
end)
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("UPDATE_CHAT_WINDOWS")
driver:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS")

-- Wake the chat (e.g. from other modules or a keybind).
function ChatVisibility:Wake()
    lastActivity = GetTime()
end

function ChatVisibility:RefreshAll()
    if ChatterNatter:GetSetting("chatFadeWhenIdle") or ChatterNatter:GetSetting("chatHideInCombat") then
        Start()
    else
        Stop()
    end
end

function ChatVisibility:Initialize()
    self:RefreshAll()
end

ChatterNatter:RegisterModule("ChatVisibility", ChatVisibility)
