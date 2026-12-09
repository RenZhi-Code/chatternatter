local addonName, ChatterNatter = ...

--  Tab Overlays (Midnight-engine clients: Retail 12.x, Forever)
--
--  Blizzard's chat tabs do a lot of secure work: selecting windows, the
--  right-click menu, drag to reorder / undock, and creating whisper tabs.
--  Any addon change to a tab (textures, fonts, colours, scripts, width,
--  fields) or any addon call that selects/creates/closes windows can taint
--  that work, and the next whisper window then fails to open.
--
--  So on these clients ChatterNatter never touches a tab. Instead:
--    * the dock that holds the docked tabs is faded to alpha 0 (alpha only:
--      the tabs stay fully clickable and Blizzard keeps handling every
--      click, drag and menu exactly as stock);
--    * each docked tab gets a ChatterNatter overlay drawn in the same place:
--      the tab's name, ChatterNatter's tab font and colours, the active
--      highlight, unread colour and a flash for new messages.
--  Overlays are anchored to the tabs, never parented to them, and ignore the
--  mouse - every click goes straight through to Blizzard's tab underneath.
--  Undocked (floating) windows keep Blizzard's own tab look.

local TabOverlays = {}

local overlays = {}       -- [tab] = overlay frame
local unread = {}         -- [chatFrame] = true when it has unseen lines
local running = false
local driver = CreateFrame("Frame")

local issecretvalue = _G.issecretvalue
local IsSecret = ChatterNatter.IsSecret

local IsSecureClient = ChatterNatter.IsSecureClient

function TabOverlays:ShouldRun()
    return IsSecureClient() and ChatterNatter:GetSetting("useTabOverlays") ~= false
end

function TabOverlays:IsRunning()
    return running
end

--  Look
-- Flat "island" tabs: a dark translucent body per tab, a crisp 1px accent
-- underline on the selected one, white labels (dimmed when idle) with a soft
-- shadow. Everything is configurable under Settings > Tabs > Tab Style; the
-- values are read once per tick into C.

local function Accent()
    local skins = ChatterNatter.Skins
    local skin = skins and skins.GetCurrent and skins:GetCurrent()
    local a = skin and skin.accent
    if a then return a.r or 1, a.g or 0.82, a.b or 0 end
    return 1, 0.82, 0
end

local function Color(key, r, g, b)
    local c = ChatterNatter:GetSetting(key)
    if type(c) == "table" and type(c.r) == "number" then
        return c.r, c.g or g, c.b or b
    end
    return r, g, b
end

local function Clamp(v, lo, hi, fallback)
    v = tonumber(v) or fallback
    return math.max(lo, math.min(hi, v))
end

local function ChatFontPath()
    local fo = ChatterNatter.chatFont
    if fo and fo.GetFont then
        local ok, p = pcall(fo.GetFont, fo)
        if ok and type(p) == "string" and p ~= "" then return p end
    end
    if GameFontNormal and GameFontNormal.GetFont then
        local ok, p = pcall(GameFontNormal.GetFont, GameFontNormal)
        if ok and type(p) == "string" and p ~= "" then return p end
    end
    return "Fonts\\FRIZQT__.TTF"
end

-- Tab font: its own pick, or the chat font (same family as the messages).
local function TabFont()
    local size = Clamp(ChatterNatter:GetSetting("chatTabFontSize"), 8, 24, 12)
    local name = ChatterNatter:GetSetting("chatTabFont")
    local path
    if type(name) == "string" and name ~= "" and name ~= "__chat" and ChatterNatter.MediaManager then
        path = ChatterNatter.MediaManager:GetFont(name)
    end
    local flags = ChatterNatter:GetSetting("chatTabFontOutline")
    if flags ~= "OUTLINE" and flags ~= "THICKOUTLINE" then flags = "" end
    return path or ChatFontPath(), size, flags
end

-- Per-tick snapshot of the tab look.
local C = {}
local cfgVersion = 0
local function ReadConfig()
    cfgVersion = cfgVersion + 1
    C.height = Clamp(ChatterNatter:GetSetting("tabHeight"), 16, 40, 24)
    C.padX = Clamp(ChatterNatter:GetSetting("tabPaddingX"), 0, 30, 6)
    C.fontPath, C.fontSize, C.fontFlags = TabFont()
    C.textR, C.textG, C.textB = Color("tabTextColor", 1, 1, 1)
    C.activeR, C.activeG, C.activeB = Color("tabTextColorActive", 1, 1, 1)
    C.idleA = Clamp(ChatterNatter:GetSetting("tabTextIdleAlpha"), 0, 100, 65) / 100
    C.bgR, C.bgG, C.bgB = Color("tabBgColor", 0.03, 0.045, 0.05)
    C.bgA = Clamp(ChatterNatter:GetSetting("tabBgAlpha"), 0, 100, 44) / 100
    C.bgActiveA = Clamp(ChatterNatter:GetSetting("tabBgActiveAlpha"), 0, 100, 65) / 100
    C.accentR, C.accentG, C.accentB = Accent()
    C.underline = ChatterNatter:GetSetting("tabUnderline") ~= false
    if ChatterNatter:GetSetting("tabUnderlineUseAccent") ~= false then
        C.lineR, C.lineG, C.lineB = C.accentR, C.accentG, C.accentB
    else
        C.lineR, C.lineG, C.lineB = Color("tabUnderlineColor", C.accentR, C.accentG, C.accentB)
    end
    C.glow = ChatterNatter:GetSetting("enableMinimalistTabGlow") ~= false
    C.unreadR, C.unreadG, C.unreadB = Color("tabUnreadColor", 1, 0.85, 0.3)
    C.colorChange = ChatterNatter:GetSetting("enableTabColorChange") and true or false
    C.flashing = ChatterNatter:GetSetting("enableTabFlashing") and true or false
    -- Whispers-only alerts need the line's event: those still come from
    -- TabAlerts' observer instead of the tick's own new-line check.
    C.whispersOnly = ChatterNatter:GetSetting("tabAlertWhispersOnly") and true or false
end

-- The login burst (addon "loaded" lines, restored history) is not news.
local quietUntil = GetTime() + 8
ReadConfig()

-- One physical pixel in UI units at the overlay's effective scale.
local OnePixel = ChatterNatter.FrameUtils.OnePixel

-- "Tabs inside chat panel": the chat background extends up behind the tab
-- row so tabs and messages read as one panel. Tabs then drop their own
-- bodies (the active one gets a faint lift) and thin dividers separate them.
local inside = false   -- latched once per tick
local SEP_A     = 0.08
local LIFT_A    = 0.06
local DIVIDER_A = 0.08

local function InsidePanel()
    return ChatterNatter:GetSetting("tabsInsidePanel") ~= false
end

-- Same alpha as the chat frame's own background (ChatterNatter.lua / Init.lua).
local PanelAlpha = ChatterNatter.FrameUtils.ChatBackgroundAlpha

local function SetVerticalGradient(tex, r, g, b, bottomA, topA)
    tex:SetColorTexture(1, 1, 1, 1)
    if CreateColor and tex.SetGradient then
        local ok = pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r, g, b, bottomA), CreateColor(r, g, b, topA))
        if ok then return end
    end
    if tex.SetGradientAlpha then
        pcall(tex.SetGradientAlpha, tex, "VERTICAL", r, g, b, bottomA, r, g, b, topA)
        return
    end
    tex:SetColorTexture(r, g, b, bottomA * 0.5)
end

local SelectedDockFrame = ChatterNatter.FrameUtils.SelectedDockFrame
local AlertsOff = ChatterNatter.FrameUtils.AlertsOff

-- Is this tab inside Blizzard's dock (the container we fade)?
local function InDock(tab)
    local dock = GeneralDockManager
    if not dock then return false end
    local parent = tab:GetParent()
    while parent do
        if parent == dock then return true end
        parent = parent:GetParent()
    end
    return false
end

local function TabLabel(tab)
    local name = tab:GetName()
    return tab.Text or (name and _G[name .. "Text"]) or (tab.GetFontString and tab:GetFontString())
end

--  Overlay frames
local function BuildOverlay(tab, chatFrame)
    local o = CreateFrame("Frame", nil, UIParent)
    o:EnableMouse(false)
    -- Bottom-aligned to the tab at a fixed height (Blizzard's tab rect is
    -- taller than the visible tab); widths and the 1-unit gaps between tabs
    -- stay Blizzard's, so each tab reads as its own island.
    o:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    o:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    o:SetHeight(C.height)

    o.bg = o:CreateTexture(nil, "BACKGROUND")
    o.bg:SetAllPoints(o)

    -- Optional soft accent wash rising from the underline (active tab only).
    o.shade = o:CreateTexture(nil, "BORDER")
    o.shade:SetAllPoints(o)
    o.shade:Hide()

    o.line = o:CreateTexture(nil, "OVERLAY", nil, 7)
    o.line:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", 0, 0)
    o.line:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 0, 0)
    o.line:SetHeight(1)
    if o.line.SetSnapToPixelGrid then
        o.line:SetSnapToPixelGrid(false)
        o.line:SetTexelSnappingBias(0)
    end
    o.line:Hide()

    -- Divider at the tab's right edge (inside-panel mode only).
    o.sep = o:CreateTexture(nil, "ARTWORK")
    o.sep:SetPoint("TOPRIGHT", o, "TOPRIGHT", 0, -6)
    o.sep:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 0, 6)
    o.sep:SetWidth(1)
    o.sep:Hide()

    o.text = o:CreateFontString(nil, "OVERLAY")
    -- Edge-anchored (set in Paint): long names ellipsis-truncate.
    o.text:SetJustifyH("CENTER")
    o.text:SetWordWrap(false)
    o.text:SetShadowColor(0, 0, 0, 0.9)
    o.text:SetShadowOffset(1, -1)

    -- New-message alert: Blizzard's tab glow art, desaturated and tinted,
    -- breathing on our own animation (never UIFrameFlash / Blizzard regions).
    o.glow = o:CreateTexture(nil, "OVERLAY", nil, 6)
    o.glow:SetTexture("Interface\\ChatFrame\\ChatFrameTab-NewMessage")
    o.glow:SetBlendMode("ADD")
    o.glow:SetDesaturated(true)
    o.glow:SetPoint("TOPLEFT", o, "TOPLEFT", 6, -10)
    o.glow:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", -6, 0)
    o.glow:Hide()

    o.pulse = o.glow:CreateAnimationGroup()
    o.pulse:SetLooping("BOUNCE")
    local fade = o.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.25)
    fade:SetToAlpha(0.8)
    fade:SetDuration(0.5)

    -- Unread counter (Modules/UI/UnreadBadges.lua).
    local ub = ChatterNatter.UnreadBadges
    if ub and ub.CreateBadge then
        o.badge = ub:CreateBadge(o)
        o.badge:SetPoint("TOPRIGHT", o, "TOPRIGHT", -1, -1)
        o.badge:SetFrameLevel(o:GetFrameLevel() + 2)
    end

    o.tab, o.cf = tab, chatFrame
    o.fontKey = nil
    return o
end

-- Unread-count badge for one tab (called through pcall from Paint).
local function PaintBadgeFor(o, cf, isActive, ub)
    if isActive then ub:Clear(cf) end
    local n = (not isActive) and ub:IsEnabled() and ub:GetCount(cf) or 0
    if o.badgeCount ~= n then
        o.badgeCount = n
        ub:PaintBadge(o.badge, n)
    end
end

local function Paint(o)
    local tab, cf = o.tab, o.cf
    local show = tab:IsShown() and tab:IsVisible() and InDock(tab)
    if not show then
        if o:IsShown() then o:Hide() end
        if o.pulse:IsPlaying() then o.pulse:Stop() end
        return
    end
    if not o:IsShown() then o:Show() end

    -- Sit just above the tab, follow Blizzard's tab fade.
    local strata = tab:GetFrameStrata()
    if o:GetFrameStrata() ~= strata then o:SetFrameStrata(strata) end
    local level = tab:GetFrameLevel() + 3
    if o:GetFrameLevel() ~= level then o:SetFrameLevel(level) end
    -- Blizzard parks idle tabs at ~20-40% alpha, which turns custom colours
    -- to mud; keep them readable but still hide when Blizzard hides the tab.
    local alpha = tab:GetAlpha()
    if alpha > 0.05 then alpha = math.max(alpha, 0.85) end
    -- Whole-chat fade (Modules/UI/ChatVisibility.lua).
    alpha = alpha * (ChatterNatter.chatVisibilityAlpha or 1)
    -- Tabs-on-mouse-over (Modules/UI/MouseoverFade.lua).
    alpha = alpha * (ChatterNatter.tabsMouseoverAlpha or 1)
    if o:GetAlpha() ~= alpha then o:SetAlpha(alpha) end

    -- Geometry and font (only re-set when a setting changes).
    if o.height ~= C.height then
        o.height = C.height
        o:SetHeight(C.height)
    end
    if o.padX ~= C.padX then
        o.padX = C.padX
        o.text:ClearAllPoints()
        o.text:SetPoint("LEFT", o, "LEFT", C.padX, 0)
        o.text:SetPoint("RIGHT", o, "RIGHT", -C.padX, 0)
    end
    local key = C.fontPath .. C.fontSize .. C.fontFlags
    if o.fontKey ~= key then
        o.fontKey = key
        if not pcall(o.text.SetFont, o.text, C.fontPath, C.fontSize, C.fontFlags) then
            o.text:SetFont("Fonts\\FRIZQT__.TTF", C.fontSize, C.fontFlags)
        end
        -- An outline replaces the soft shadow.
        o.text:SetShadowOffset(C.fontFlags == "" and 1 or 0, C.fontFlags == "" and -1 or 0)
    end
    local px = OnePixel(o)
    if o.px ~= px then
        o.px = px
        o.line:SetHeight(px)
        o.sep:SetWidth(px)
    end
    if o.sepInside ~= inside then
        o.sepInside = inside
        if inside then
            o.sep:SetColorTexture(1, 1, 1, SEP_A)
            o.sep:Show()
        else
            o.sep:Hide()
        end
    end

    -- Name: read from Blizzard's label; may be secret (SetText accepts it).
    local label = TabLabel(tab)
    local name = label and label:GetText()
    if IsSecret(name) or name ~= o.lastName then
        o.lastName = (not IsSecret(name)) and name or nil
        o.text:SetText(name or "")
    end

    local isActive = (SelectedDockFrame() == cf)
    local muted = AlertsOff(cf)
    if isActive or muted then unread[cf] = nil end

    -- New-line detection of our own: has this window's newest stored line
    -- changed since the last tick? Compares only the entry table itself
    -- (never its text), so protected lines count too. This does not depend
    -- on any hook into Blizzard's chat, so every docked tab is covered.
    -- Both ends of the buffer plus its size, so it works whichever end the
    -- client stores the newest line at, and once the buffer is full.
    -- (Compared as values, not joined into a string: this runs 20 times a
    -- second for every tab, and building a string each time is garbage.)
    local hb = cf.historyBuffer
    local sigN, sigFirst, sigLast
    if hb and hb.GetEntryAtIndex and hb.GetNumElements then
        local n = hb:GetNumElements() or 0
        if n > 0 then
            sigN, sigFirst, sigLast = n, hb:GetEntryAtIndex(1), hb:GetEntryAtIndex(n)
        end
    end
    if sigN == nil and cf.GetNumMessages then
        local ok, n = pcall(cf.GetNumMessages, cf)
        if ok and type(n) == "number" then sigN = n end
    end
    local sig = sigN -- nil when nothing could be read
    if sigN ~= o.lastSigN or sigFirst ~= o.lastSigFirst or sigLast ~= o.lastSigLast then
        local fresh = o.lastSigN ~= nil
        o.lastSigN, o.lastSigFirst, o.lastSigLast = sigN, sigFirst, sigLast
        if fresh and sig and not isActive and not muted and (C.flashing or C.colorChange)
            and not C.whispersOnly and GetTime() >= quietUntil
            and not ChatterNatter.restoringHistory then
            unread[cf] = true
        end
    end

    local ub = ChatterNatter.UnreadBadges
    if o.badge and ub then
        pcall(PaintBadgeFor, o, cf, isActive or muted, ub)
    end
    local blizzFlash = tab.glow and tab.glow.IsShown and tab.glow:IsShown()
    local hasUnread = (not isActive) and (not muted) and (unread[cf] or blizzFlash)

    local custom = ChatterNatterDB and ChatterNatterDB.tabColors and cf.GetID and ChatterNatterDB.tabColors[cf:GetID()]

    -- Colours only need re-applying when something they depend on changed;
    -- re-setting identical colours on every tab 20 times a second was the
    -- bulk of this module's idle CPU.
    local paintKey = (isActive and 1 or 0) + (hasUnread and 2 or 0) + (inside and 4 or 0)
    if o.paintKey == paintKey and o.paintCfg == cfgVersion and o.paintCustom == custom then
        local wantPulse = hasUnread and (C.flashing or blizzFlash)
        if wantPulse and not o.pulse:IsPlaying() then
            o.glow:Show()
            o.pulse:Play()
        elseif not wantPulse and o.pulse:IsPlaying() then
            o.pulse:Stop()
            o.glow:Hide()
        end
        return
    end
    o.paintKey, o.paintCfg, o.paintCustom = paintKey, cfgVersion, custom

    -- Label colour: a tab's own colour wins, then whisper colour for
    -- conversation tabs, then the active / idle text colour settings.
    local tr, tg, tb
    if custom then
        tr, tg, tb = custom.r or 1, custom.g or 1, custom.b or 1
    elseif cf.isTemporary then
        local info = ChatTypeInfo and ChatTypeInfo[cf.chatType == "BN_WHISPER" and "BN_WHISPER" or "WHISPER"]
        if info then tr, tg, tb = info.r or 1, info.g or 0.5, info.b or 1 end
    end
    if not tr then
        if isActive then
            tr, tg, tb = C.activeR, C.activeG, C.activeB
        else
            tr, tg, tb = C.textR, C.textG, C.textB
        end
    end

    if isActive then
        o.text:SetTextColor(tr, tg, tb, 1)
        if inside then
            o.bg:SetColorTexture(1, 1, 1, LIFT_A)
        else
            o.bg:SetColorTexture(C.bgR, C.bgG, C.bgB, C.bgActiveA)
        end
        if C.underline then
            o.line:SetColorTexture(C.lineR, C.lineG, C.lineB, 1)
            o.line:Show()
        else
            o.line:Hide()
        end
        if C.glow then
            local shadeKey = C.lineR .. C.lineG .. C.lineB
            if o.shadeKey ~= shadeKey then
                o.shadeKey = shadeKey
                SetVerticalGradient(o.shade, C.lineR, C.lineG, C.lineB, 0.14, 0)
            end
            o.shade:Show()
        else
            o.shade:Hide()
        end
    else
        o.bg:SetColorTexture(C.bgR, C.bgG, C.bgB, inside and 0 or C.bgA)
        o.line:Hide()
        o.shade:Hide()
        if hasUnread and C.colorChange then
            tr, tg, tb = C.unreadR, C.unreadG, C.unreadB
            o.text:SetTextColor(tr, tg, tb, 1)
        else
            o.text:SetTextColor(tr, tg, tb, C.idleA)
        end
    end
    o.glow:SetVertexColor(tr, tg, tb)

    local wantPulse = hasUnread and (C.flashing or blizzFlash)
    if wantPulse and not o.pulse:IsPlaying() then
        o.glow:Show()
        o.pulse:Play()
    elseif not wantPulse and o.pulse:IsPlaying() then
        o.pulse:Stop()
        o.glow:Hide()
    end
end

-- The dock's overflow ("more tabs") button sits in the faded dock too.
local overflowOverlay
local function PaintOverflow()
    local btn = _G.GeneralDockManagerOverflowButton
    if not btn then return end
    if not overflowOverlay then
        overflowOverlay = CreateFrame("Frame", nil, UIParent)
        overflowOverlay:EnableMouse(false)
        overflowOverlay:SetAllPoints(btn)
        overflowOverlay.text = overflowOverlay:CreateFontString(nil, "OVERLAY")
        overflowOverlay.text:SetPoint("CENTER")
        overflowOverlay.text:SetText(">>")
    end
    local show = btn:IsVisible()
    overflowOverlay:SetShown(show)
    if show then
        local key = C.fontPath .. C.fontSize .. C.fontFlags
        if overflowOverlay.fontKey ~= key then
            overflowOverlay.fontKey = key
            if not pcall(overflowOverlay.text.SetFont, overflowOverlay.text, C.fontPath, C.fontSize, C.fontFlags) then
                overflowOverlay.text:SetFont("Fonts\\FRIZQT__.TTF", C.fontSize, C.fontFlags)
            end
            overflowOverlay.text:SetShadowOffset(C.fontFlags == "" and 1 or 0, C.fontFlags == "" and -1 or 0)
        end
        overflowOverlay.text:SetTextColor(C.lineR, C.lineG, C.lineB)
        overflowOverlay:SetFrameStrata(btn:GetFrameStrata())
        overflowOverlay:SetFrameLevel(btn:GetFrameLevel() + 3)
        overflowOverlay:SetAlpha((ChatterNatter.chatVisibilityAlpha or 1) * (ChatterNatter.tabsMouseoverAlpha or 1))
    end
end

--  Panel band: the chat background continued up behind the docked tab row.
--  Anchored to the dock's primary frame (every docked window shares its
--  rect); its height is the gap up to the tabs plus the tab height. Reads
--  only - nothing is written to Blizzard's frames.
local band

local function Num(v)
    if v == nil or IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

local function BuildBand()
    band = CreateFrame("Frame", nil, UIParent)
    band:EnableMouse(false)
    band.bg = band:CreateTexture(nil, "BACKGROUND", nil, -8)
    band.bg:SetAllPoints(band)
    band.divider = band:CreateTexture(nil, "ARTWORK")
    band.divider:SetHeight(1)
    if band.divider.SetSnapToPixelGrid then
        band.divider:SetSnapToPixelGrid(false)
        band.divider:SetTexelSnappingBias(0)
    end
    band:Hide()
end

local function PaintBand()
    if not inside then
        if band then band:Hide() end
        return
    end
    if not band then BuildBand() end

    local dock = GENERAL_CHAT_DOCK
    local primary = (dock and dock.primary) or _G.ChatFrame1
    local list = dock and dock.DOCKED_CHAT_FRAMES
    local firstCF = type(list) == "table" and list[1]
    local tab = firstCF and _G[firstCF:GetName() .. "Tab"]
    local sel = SelectedDockFrame()
    if not (primary and tab and sel and sel:IsVisible() and tab:IsShown()) then
        band:Hide()
        return
    end

    -- Distance from the chat frame's top to the bottom of the tab row, in
    -- the band's coordinate space.
    local bandScale = band:GetEffectiveScale()
    local cfTop = Num(primary:GetTop())
    local tabBottom = Num(tab:GetBottom())
    if not (cfTop and tabBottom and bandScale and bandScale > 0) then
        band:Hide()
        return
    end
    local gap = (tabBottom * tab:GetEffectiveScale() - cfTop * primary:GetEffectiveScale()) / bandScale
    if gap < -2 or gap > 40 then
        -- Unusual layout (e.g. the input box moved between tabs and chat):
        -- leave the tabs as islands rather than draw a wrong-sized band.
        band:Hide()
        return
    end

    if not band.anchored or band.anchoredTo ~= primary then
        band:ClearAllPoints()
        band:SetPoint("BOTTOMLEFT", primary, "TOPLEFT", 0, 0)
        band:SetPoint("BOTTOMRIGHT", primary, "TOPRIGHT", 0, 0)
        band.anchored, band.anchoredTo = true, primary
    end
    band:SetHeight(math.max(1, gap + C.height))
    local dy = math.max(0, gap)
    if band.dividerY ~= dy then
        band.dividerY = dy
        band.divider:ClearAllPoints()
        band.divider:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 0, dy)
        band.divider:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", 0, dy)
    end
    band.divider:SetHeight(OnePixel(band))
    band.divider:SetColorTexture(1, 1, 1, DIVIDER_A)
    -- Continue the chat panel in the skin's colour (top-edge alpha).
    local skins = ChatterNatter.Skins
    if skins and skins.PanelColor then
        local r, g, b, mul = skins:PanelColor()
        band.bg:SetColorTexture(r, g, b, math.min(1, PanelAlpha() * (mul or 1)))
        if skins.SetPanelTopExtension then skins:SetPanelTopExtension(band:GetHeight()) end
    else
        band.bg:SetColorTexture(0, 0, 0, PanelAlpha())
    end

    local strata = tab:GetFrameStrata()
    if band:GetFrameStrata() ~= strata then band:SetFrameStrata(strata) end
    local level = math.max(0, tab:GetFrameLevel() + 1)
    if band:GetFrameLevel() ~= level then band:SetFrameLevel(level) end
    local a = ChatterNatter.chatVisibilityAlpha or 1
    if band:GetAlpha() ~= a then band:SetAlpha(a) end
    if not band:IsShown() then band:Show() end
end

--  Driver
-- Walks every chat tab once. Runs 20 times a second, so it reuses one
-- table and makes no new functions (both used to be created every tick).
local eachSeen = {}
local eachFn
local function EachVisit(cf)
    if cf and not eachSeen[cf] then
        eachSeen[cf] = true
        local name = cf:GetName()
        local tab = name and _G[name .. "Tab"]
        if tab then eachFn(tab, cf) end
    end
end
local function EachChatTab(fn)
    wipe(eachSeen)
    eachFn = fn
    for i = 1, (NUM_CHAT_WINDOWS or 10) do EachVisit(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, name in ipairs(CHAT_FRAMES) do EachVisit(_G[name]) end
    end
    eachFn = nil
end

local function PaintTab(tab, cf)
    local o = overlays[tab]
    if not o then
        o = BuildOverlay(tab, cf)
        overlays[tab] = o
    end
    local ok, err = pcall(Paint, o)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r Tab overlay error:", tostring(err))
    end
end

--  Combat log filter bar ("My actions", "What happened to me?")
--  Blizzard parents CombatLogQuickButtonFrame_Custom to the combat log's
--  TAB so it inherits the tab's fade. That tab lives in the dock we fade to
--  alpha 0, which made the bar invisible. The bar is not a tab and none of
--  Blizzard's secure chat code reads its alpha, so it is told to ignore its
--  parent's alpha and is given the tab's own (readable) alpha instead.
local combatBarFixed = false
local function PaintCombatLogBar()
    local bar = _G.CombatLogQuickButtonFrame_Custom
    if not (bar and bar.SetIgnoreParentAlpha) then return end
    if not combatBarFixed then
        bar:SetIgnoreParentAlpha(true)
        combatBarFixed = true
    end
    local parent = bar:GetParent()
    local alpha = (parent and parent.GetAlpha and parent:GetAlpha()) or 1
    if alpha > 0.05 then alpha = math.max(alpha, 0.85) end
    alpha = alpha * (ChatterNatter.chatVisibilityAlpha or 1)
    if bar:GetAlpha() ~= alpha then bar:SetAlpha(alpha) end
end

local function RestoreCombatLogBar()
    local bar = _G.CombatLogQuickButtonFrame_Custom
    if combatBarFixed and bar and bar.SetIgnoreParentAlpha then
        bar:SetIgnoreParentAlpha(false)
        bar:SetAlpha(1)
    end
    combatBarFixed = false
end

-- Settings are re-read when one changes (SettingChanged) and, as a fallback
-- for profile loads / skin changes that bypass SetSetting, once a second.
local configDirty = true
local sinceConfig = 0
if ChatterNatter.CallbackRegistry and ChatterNatter.CallbackRegistry.RegisterCallback then
    ChatterNatter.CallbackRegistry:RegisterCallback("SettingChanged", "TabOverlays", function()
        configDirty = true
    end)
end

local elapsedSince = 0
local function Tick(_, elapsed)
    elapsedSince = elapsedSince + elapsed
    if elapsedSince < 0.05 then return end
    sinceConfig = sinceConfig + elapsedSince
    elapsedSince = 0

    local dock = GeneralDockManager
    if dock and dock:GetAlpha() ~= 0 then dock:SetAlpha(0) end

    if configDirty or sinceConfig >= 1 then
        configDirty, sinceConfig = false, 0
        pcall(ReadConfig)
    end
    pcall(PaintCombatLogBar)
    inside = InsidePanel()
    local okBand, bandErr = pcall(PaintBand)
    if not okBand then
        inside = false
        if band then band:Hide() end
        if ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Tab band error:", tostring(bandErr))
        end
    end
    -- No band drawn (unusual layout): tabs fall back to their own bodies.
    if inside and not (band and band:IsShown()) then inside = false end
    if not (band and band:IsShown()) and ChatterNatter.Skins and ChatterNatter.Skins.SetPanelTopExtension then
        ChatterNatter.Skins:SetPanelTopExtension(0)
    end

    EachChatTab(PaintTab)
    pcall(PaintOverflow)
end

local function Start()
    if running then return end
    running = true
    driver:SetScript("OnUpdate", Tick)
end

local function Stop()
    if not running then return end
    running = false
    driver:SetScript("OnUpdate", nil)
    if GeneralDockManager then GeneralDockManager:SetAlpha(1) end
    if ChatterNatter.Skins and ChatterNatter.Skins.SetPanelTopExtension then
        ChatterNatter.Skins:SetPanelTopExtension(0)
    end
    for _, o in pairs(overlays) do
        o.pulse:Stop()
        o:Hide()
    end
    if overflowOverlay then overflowOverlay:Hide() end
    if band then band:Hide() end
    pcall(RestoreCombatLogBar)
end

-- Mark a chat window as having unseen lines (called by TabAlerts).
function TabOverlays:MarkUnread(chatFrame)
    if chatFrame and SelectedDockFrame() ~= chatFrame and not AlertsOff(chatFrame) then
        unread[chatFrame] = true
    end
end

-- /cn flashtest: mark every docked tab you aren't viewing as having new
-- messages, so the alert look can be checked straight away.
function TabOverlays:Test()
    if not (ChatterNatter:GetSetting("enableTabFlashing") or ChatterNatter:GetSetting("enableTabColorChange")) then
        print("|cff00ff00ChatterNatter:|r Tab flashing and tab colour change are both off. Turn one on under Tabs > Tab Style > New Messages.")
        return
    end
    if not running then
        print("|cff00ff00ChatterNatter:|r ChatterNatter's tab style is off (Tabs > Tab Style), so Blizzard's own tabs are shown.")
        return
    end
    local n = 0
    local sel = SelectedDockFrame()
    EachChatTab(function(tab, cf)
        if cf ~= sel and tab:IsShown() and InDock(tab) then
            unread[cf] = true
            n = n + 1
        end
    end)
    print("|cff00ff00ChatterNatter:|r Marked " .. n .. " tab(s) as having new messages. Click a tab to clear it.")
    local function onoff(v) return v and "|cff00ff00on|r" or "|cffff6060off|r" end
    print("  Tab flashing: " .. onoff(ChatterNatter:GetSetting("enableTabFlashing"))
        .. "   Tab colour change: " .. onoff(ChatterNatter:GetSetting("enableTabColorChange"))
        .. "   Whispers only: " .. onoff(ChatterNatter:GetSetting("tabAlertWhispersOnly")))
    if ChatterNatter:GetSetting("tabAlertWhispersOnly") then
        print("  |cffffd200\"Only flash/highlight tabs for whispers\" is on, so normal chat won't flash.|r")
    end
end

function TabOverlays:Initialize()
    self:RefreshAll()
end

function TabOverlays:RefreshAll()
    configDirty = true
    if self:ShouldRun() then Start() else Stop() end
end

function TabOverlays:Disable()
    Stop()
end

ChatterNatter:RegisterModule("TabOverlays", TabOverlays)
