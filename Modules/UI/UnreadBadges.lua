local addonName, ChatterNatter = ...

--  Unread counters on chat tabs
--
--  A small number on a docked tab you are not looking at: how many lines
--  arrived there since you last viewed it ("99+" above 99). Viewing the tab
--  clears it.
--
--  Counting only observes lines after Blizzard has shown them (the same
--  post-hook the tab alerts use); it never reads the text, so protected
--  lines in instances count like any other.
--    * Retail/Forever: the tab overlays draw the badge (Blizzard's tabs are
--      never touched there).
--    * Classic: a small badge frame sits on the tab itself.

local UnreadBadges = {}

local counts = {}                                   -- [chatFrame] = n
local hooked = {}                                   -- [chatFrame] = true
local classicBadges = setmetatable({}, { __mode = "k" }) -- [tab] = badge frame
local quietUntil = 0

local SecureClient = ChatterNatter.IsSecureClient

function UnreadBadges:IsEnabled()
    return ChatterNatter:GetSetting("tabUnreadCount") == true
end

local SelectedFrame = ChatterNatter.FrameUtils.SelectedDockFrame

local IsCombatLog = ChatterNatter.FrameUtils.IsCombatLog
local AlertsOff = ChatterNatter.FrameUtils.AlertsOff

function UnreadBadges:GetCount(cf)
    return counts[cf] or 0
end

function UnreadBadges:BadgeText(n)
    if not n or n <= 0 then return nil end
    if n > 99 then return "99+" end
    return tostring(n)
end

--  Classic badge (on Blizzard's tab; Classic clients only)
local function UnreadColor()
    local c = ChatterNatter:GetSetting("tabUnreadColor")
    if type(c) == "table" and type(c.r) == "number" then return c.r, c.g or 0.85, c.b or 0.3 end
    return 1, 0.85, 0.3
end

-- Build a badge (used by both the Classic tab badge and the Retail overlay).
function UnreadBadges:CreateBadge(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(16, 12)
    b:EnableMouse(false)
    b.bg = b:CreateTexture(nil, "ARTWORK")
    b.bg:SetAllPoints()
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetPoint("CENTER", 0, 0)
    local ok = pcall(b.text.SetFont, b.text, "Fonts\\ARIALN.TTF", 9, "")
    if not ok then b.text:SetFontObject(GameFontHighlightSmall) end
    b.text:SetShadowOffset(1, -1)
    b.text:SetShadowColor(0, 0, 0, 0.8)
    b:Hide()
    return b
end

function UnreadBadges:PaintBadge(b, n)
    local label = self:BadgeText(n)
    if not label then
        if b:IsShown() then b:Hide() end
        return
    end
    local r, g, bl = UnreadColor()
    b.bg:SetColorTexture(r, g, bl, 0.9)
    b.text:SetTextColor(0.05, 0.05, 0.05, 1)
    b.text:SetText(label)
    b:SetWidth(math.max(12, (b.text:GetStringWidth() or 6) + 6))
    if not b:IsShown() then b:Show() end
end

local function UpdateClassic(cf)
    if SecureClient() then return end
    local tab = cf and _G[(cf:GetName() or "") .. "Tab"]
    if not tab then return end
    local b = classicBadges[tab]
    if not b then
        if not UnreadBadges:IsEnabled() then return end
        b = UnreadBadges:CreateBadge(tab)
        b:SetPoint("TOPRIGHT", tab, "TOPRIGHT", -2, -2)
        b:SetFrameLevel(tab:GetFrameLevel() + 5)
        classicBadges[tab] = b
    end
    local n = UnreadBadges:IsEnabled() and (cf ~= SelectedFrame()) and counts[cf] or 0
    UnreadBadges:PaintBadge(b, n)
end

--  Counting
function UnreadBadges:Clear(cf)
    if cf and counts[cf] then
        counts[cf] = nil
        UpdateClassic(cf)
    end
end

local function OnLine(cf)
    if not UnreadBadges:IsEnabled() then return end
    if GetTime() < quietUntil or ChatterNatter.restoringHistory then return end
    if IsCombatLog(cf) then return end
    -- Only docked windows hide behind a tab; a floating window is always seen.
    if cf.isDocked == false then return end
    if cf == SelectedFrame() or AlertsOff(cf) then return end
    counts[cf] = (counts[cf] or 0) + 1
    UpdateClassic(cf)
end

local function HookFrame(cf)
    if not cf or hooked[cf] then return end
    hooked[cf] = true
    ChatterNatter:HookAddMessagePost(cf, function(self) OnLine(self) end)
end

local function HookAll()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do HookFrame(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, name in ipairs(CHAT_FRAMES) do HookFrame(_G[name]) end
    end
end

function UnreadBadges:RefreshAll()
    if self:IsEnabled() then
        HookAll()
    else
        wipe(counts)
    end
    if not SecureClient() then
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            local cf = _G["ChatFrame" .. i]
            if cf then UpdateClassic(cf) end
        end
    end
end

function UnreadBadges:Initialize()
    -- The login burst (addon "loaded" lines, restored history) is not news.
    quietUntil = GetTime() + 6
    self:RefreshAll()
    if ChatterNatter.OnDockFrameSelected then
        ChatterNatter:OnDockFrameSelected(function(frame)
            local sel = SelectedFrame() or frame
            UnreadBadges:Clear(sel)
            if not SecureClient() then
                for cf in pairs(counts) do UpdateClassic(cf) end
            end
        end)
    end
    -- New whisper tabs / pop-out windows appear later.
    if ChatterNatter.ChatFrameMonitor and ChatterNatter.ChatFrameMonitor.Subscribe then
        ChatterNatter.ChatFrameMonitor:Subscribe("UnreadBadges", function()
            if UnreadBadges:IsEnabled() then C_Timer.After(0.5, HookAll) end
        end)
    end
end

ChatterNatter:RegisterModule("UnreadBadges", UnreadBadges)
