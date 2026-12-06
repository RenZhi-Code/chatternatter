local addonName, ChatterNatter = ...

--  Tabs & buttons on mouse-over
--
--  When on, the chat tabs and ChatterNatter's chat buttons (settings / copy)
--  fade out while the mouse is away from the chat and fade back in when it
--  comes over a chat window or its tab row, or while you're typing.
--
--  Alpha only, and only on ChatterNatter's own frames:
--    * Retail/Forever: the tab overlays read ChatterNatter.tabsMouseoverAlpha
--      (Blizzard's dock there is already at alpha 0 under the overlays, and
--      its tabs stay clickable whatever their alpha).
--    * Classic: the tab dock's alpha, the same thing chat visibility fades.

local MouseoverFade = {}

ChatterNatter.tabsMouseoverAlpha = 1

local FADE_IN   = 0.15   -- seconds to fully show
local FADE_OUT  = 0.5    -- seconds to fully hide
local LINGER    = 1.0    -- stay shown this long after the mouse leaves

local driver = CreateFrame("Frame")
local running = false
local current = 1
local lastActive = 0

local IsSecureClient = ChatterNatter.IsSecureClient

local function Enabled()
    return ChatterNatter:GetSetting("tabsOnMouseover") == true
end

local AnyChatFrame = ChatterNatter.FrameUtils.AnyChatFrame
local BUTTON_KEYS = { "_cnSettingsBtn", "_cnCopyBtn", "_cnSearchBtn" }

local function FrameActive(cf)
    -- Extra 30px above covers the tab row.
    if cf:IsShown() and cf.IsMouseOver then
        local ok, over = pcall(cf.IsMouseOver, cf, 30, -10, -10, 10)
        if ok and over then return true end
    end
    local eb = cf.editBox
    return eb and eb.HasFocus and eb:HasFocus()
end

local function Active()
    return AnyChatFrame(FrameActive)
end

local function ApplyAlpha(a)
    ChatterNatter.tabsMouseoverAlpha = a
    -- ChatterNatter's own buttons on each chat window.
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf then
            for _, key in ipairs(BUTTON_KEYS) do
                local btn = ChatterNatter.GetMark(cf, key)
                if btn and btn:GetAlpha() ~= a then btn:SetAlpha(a) end
            end
        end
    end
    -- Classic: the docked tab strip (Retail/Forever overlays read the value).
    if not IsSecureClient() and GeneralDockManager then
        local want = a * (ChatterNatter.chatVisibilityAlpha or 1)
        if GeneralDockManager:GetAlpha() ~= want then GeneralDockManager:SetAlpha(want) end
    end
end

local acc = 0
local function Tick(_, elapsed)
    acc = acc + elapsed
    if acc < 0.03 then return end
    local dt = acc
    acc = 0

    local now = GetTime()
    if Active() then lastActive = now end
    local target = (now - lastActive <= LINGER) and 1 or 0

    if current < target then
        current = math.min(target, current + dt / FADE_IN)
    elseif current > target then
        current = math.max(target, current - dt / FADE_OUT)
    else
        return
    end
    ApplyAlpha(current)
end

local function Start()
    if running then return end
    running = true
    lastActive = GetTime()
    driver:SetScript("OnUpdate", Tick)
end

local function Stop()
    if not running then return end
    running = false
    driver:SetScript("OnUpdate", nil)
    current = 1
    ApplyAlpha(1)
end

function MouseoverFade:RefreshAll()
    if Enabled() then Start() else Stop() end
end

function MouseoverFade:Initialize()
    self:RefreshAll()
end

ChatterNatter:RegisterModule("MouseoverFade", MouseoverFade)
