local addonName, ChatterNatter = ...

--  Skins
--
--  A skin sets the look of the chat windows:
--    panel     background colour (its opacity is Appearance > Opacity)
--    fillTop / fillBottom   alpha multipliers for a vertical gradient
--    border    1px edge just outside the window   { r, g, b, a }
--    boxed     framed border instead             { r, g, b, a }
--    sheen     alpha of a thin light line along the top edge
--    shadow    alpha of a soft shadow around the window
--    accent    colour for the selected tab underline, glow and buttons
--    editBox   input box background/border when the custom input box
--              style (Appearance > Input Box) is off
--
--  Everything a skin draws is ChatterNatter's own textures and frames,
--  outside or behind the chat text. Nothing of Blizzard's is restyled, so
--  skins are safe on Retail/Forever as well as Classic.

local Skins = {}
ChatterNatter.Skins = Skins

local registered = {}
local order = {}
local decor = setmetatable({}, { __mode = "k" })   -- [chatFrame] = our frames
local topExtension = 0                             -- tab band height (Retail)

function Skins:Register(key, def)
    if not key or not def then return end
    if not registered[key] then order[#order + 1] = key end
    def.key = key
    registered[key] = def
end

function Skins:List()
    local items = {}
    for _, key in ipairs(order) do
        local def = registered[key]
        items[#items + 1] = { value = key, text = def.label or key, description = def.description }
    end
    return items
end

function Skins:GetCurrentKey()
    local key = ChatterNatter.GetSetting and ChatterNatter:GetSetting("chatSkin")
    if type(key) == "string" and registered[key] then return key end
    return "default"
end

function Skins:GetCurrent()
    return registered[self:GetCurrentKey()] or registered.default
end

function Skins:Get(key)
    return registered[key] or registered.default
end

function Skins:Initialize() end

--  Colours other modules read

-- Chat background colour and the alpha multiplier at the top edge (the tab
-- band continues the panel from there).
function Skins:PanelColor()
    local s = self:GetCurrent()
    local p = s.panel or { r = 0, g = 0, b = 0 }
    if s.noBackground then return p.r, p.g, p.b, 0 end
    return p.r, p.g, p.b, s.fillTop or 1
end

-- Input box look for the current skin, or nil to leave Blizzard's.
function Skins:EditBoxLook()
    return self:GetCurrent().editBox
end

--  Drawing
local OnePixel = ChatterNatter.FrameUtils.OnePixel

local function Gradient(tex, r, g, b, bottomA, topA)
    tex:SetColorTexture(1, 1, 1, 1)
    if CreateColor and tex.SetGradient then
        if pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r, g, b, bottomA), CreateColor(r, g, b, topA)) then
            return
        end
    end
    if tex.SetGradientAlpha then
        if pcall(tex.SetGradientAlpha, tex, "VERTICAL", r, g, b, bottomA, r, g, b, topA) then return end
    end
    tex:SetColorTexture(r, g, b, (bottomA + topA) / 2)
end

local function HGradient(tex, r, g, b, leftA, rightA)
    tex:SetColorTexture(1, 1, 1, 1)
    if CreateColor and tex.SetGradient then
        if pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(r, g, b, leftA), CreateColor(r, g, b, rightA)) then
            return
        end
    end
    if tex.SetGradientAlpha then
        if pcall(tex.SetGradientAlpha, tex, "HORIZONTAL", r, g, b, leftA, r, g, b, rightA) then return end
    end
    tex:SetColorTexture(r, g, b, (leftA + rightA) / 2)
end

-- Paint the chat background texture (ChatterNatter's own, behind the text).
function Skins:PaintFill(tex, alpha)
    local s = self:GetCurrent()
    if s.noBackground then
        tex:SetColorTexture(0, 0, 0, 0)
        return
    end
    local p = s.panel or { r = 0, g = 0, b = 0 }
    local top, bottom = s.fillTop or 1, s.fillBottom or 1
    if top == bottom then
        tex:SetColorTexture(p.r, p.g, p.b, math.min(1, alpha * top))
    else
        Gradient(tex, p.r, p.g, p.b, math.min(1, alpha * bottom), math.min(1, alpha * top))
    end
end

local SHADOW_SIZE = 6

local function BuildDecor(cf)
    local d = {}
    -- Edges and shadow sit OUTSIDE the window, so they never cover text.
    local f = CreateFrame("Frame", nil, cf, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:EnableMouse(false)
    f:SetFrameLevel(math.max(0, cf:GetFrameLevel() - 1))
    d.frame = f

    d.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = f:CreateTexture(nil, "BORDER")
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
        d.edges[side] = t
    end
    d.shadows = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        d.shadows[side] = f:CreateTexture(nil, "BACKGROUND")
    end
    d.sheen = f:CreateTexture(nil, "ARTWORK")
    if d.sheen.SetSnapToPixelGrid then d.sheen:SetSnapToPixelGrid(false); d.sheen:SetTexelSnappingBias(0) end

    -- Framed border (Gilded Frame).
    d.box = CreateFrame("Frame", nil, cf, BackdropTemplateMixin and "BackdropTemplate" or nil)
    d.box:EnableMouse(false)
    d.box:SetFrameLevel(math.max(0, cf:GetFrameLevel() - 1))
    decor[cf] = d
    return d
end

local function HideDecor(d)
    d.frame:Hide()
    d.box:Hide()
end

local function LayoutDecor(cf, d, s)
    local px = OnePixel(cf)
    local ext = 0
    -- Retail: the tab band continues the docked panel upwards; wrap it too.
    if topExtension > 0 and cf.isDocked ~= false and cf ~= _G.ChatFrame2 then ext = topExtension end

    local f = d.frame
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", cf, "TOPLEFT", 0, ext)
    f:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 0, 0)

    -- 1px border just outside.
    local e = d.edges
    if s.border then
        local c = s.border
        for side, t in pairs(e) do
            t:ClearAllPoints()
            t:SetColorTexture(c.r, c.g, c.b, c.a or 1)
            if side == "TOP" then
                t:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -px, 0)
                t:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", px, 0)
                t:SetHeight(px)
            elseif side == "BOTTOM" then
                t:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -px, 0)
                t:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", px, 0)
                t:SetHeight(px)
            elseif side == "LEFT" then
                t:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0)
                t:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 0, 0)
                t:SetWidth(px)
            else
                t:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0)
                t:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 0)
                t:SetWidth(px)
            end
            t:Show()
        end
    else
        for _, t in pairs(e) do t:Hide() end
    end

    -- Soft shadow fading outwards.
    local sh = d.shadows
    local a = s.shadow or 0
    if a > 0 then
        local o = s.border and px or 0
        sh.TOP:ClearAllPoints()
        sh.TOP:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -o - SHADOW_SIZE, o)
        sh.TOP:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", o + SHADOW_SIZE, o)
        sh.TOP:SetHeight(SHADOW_SIZE)
        Gradient(sh.TOP, 0, 0, 0, a, 0)
        sh.BOTTOM:ClearAllPoints()
        sh.BOTTOM:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -o - SHADOW_SIZE, -o)
        sh.BOTTOM:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", o + SHADOW_SIZE, -o)
        sh.BOTTOM:SetHeight(SHADOW_SIZE)
        Gradient(sh.BOTTOM, 0, 0, 0, 0, a)
        sh.LEFT:ClearAllPoints()
        sh.LEFT:SetPoint("TOPRIGHT", f, "TOPLEFT", -o, o)
        sh.LEFT:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", -o, -o)
        sh.LEFT:SetWidth(SHADOW_SIZE)
        HGradient(sh.LEFT, 0, 0, 0, 0, a)
        sh.RIGHT:ClearAllPoints()
        sh.RIGHT:SetPoint("TOPLEFT", f, "TOPRIGHT", o, o)
        sh.RIGHT:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", o, -o)
        sh.RIGHT:SetWidth(SHADOW_SIZE)
        HGradient(sh.RIGHT, 0, 0, 0, a, 0)
        for _, t in pairs(sh) do t:Show() end
    else
        for _, t in pairs(sh) do t:Hide() end
    end

    -- Light line along the top edge (just inside, above the text area).
    if (s.sheen or 0) > 0 then
        d.sheen:ClearAllPoints()
        d.sheen:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        d.sheen:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        d.sheen:SetHeight(px)
        d.sheen:SetColorTexture(1, 1, 1, s.sheen)
        d.sheen:Show()
    else
        d.sheen:Hide()
    end
    f:Show()

    -- Framed box (Gilded Frame).
    if s.boxed and d.box.SetBackdrop then
        d.box:ClearAllPoints()
        d.box:SetPoint("TOPLEFT", f, "TOPLEFT", -5, 5)
        d.box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 5, -5)
        d.box:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        local c = s.boxed
        d.box:SetBackdropBorderColor(c.r, c.g, c.b, c.a or 1)
        d.box:Show()
    else
        d.box:Hide()
    end
end

function Skins:ApplyToChatFrame(chatFrame)
    if not chatFrame then return end
    local s = self:GetCurrent()
    local d = decor[chatFrame]
    local wants = s.border or s.boxed or (s.shadow or 0) > 0 or (s.sheen or 0) > 0
    if not wants then
        if d then HideDecor(d) end
        return
    end
    d = d or BuildDecor(chatFrame)
    local ok, err = pcall(LayoutDecor, chatFrame, d, s)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r skin: " .. tostring(err))
    end
end

-- Retail/Forever: height of the tab band that continues the docked chat
-- panel upwards (Modules/UI/TabOverlays.lua). Skin edges wrap it too.
function Skins:SetPanelTopExtension(px)
    px = math.floor((tonumber(px) or 0) + 0.5)
    if px == topExtension then return end
    topExtension = px
    local s = self:GetCurrent()
    for cf, d in pairs(decor) do
        if d.frame:IsShown() then pcall(LayoutDecor, cf, d, s) end
    end
end

function Skins:ApplyToEditBox(editBox)
    -- Input boxes are styled by Modules/UI/EditBoxStyle.lua, which asks
    -- EditBoxLook() when its own custom style is off.
end

function Skins:ApplyToTab(tab, isActive)
    local skin = self:GetCurrent()
    if not skin or not tab then return end
    if not skin.applyTab then return end
    pcall(skin.applyTab, skin, tab, isActive)
end

--  Classic tab look (Retail/Forever draw tabs with Modules/UI/TabOverlays.lua)
local tabParts = setmetatable({}, { __mode = "k" })

local function FlatTab(self, tab, isActive)
    -- Hide Blizzard artwork/regions (keep the label visible).
    if tab.GetNormalTexture and tab:GetNormalTexture() then tab:GetNormalTexture():SetAlpha(0) end
    if tab.GetHighlightTexture and tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(0) end
    if tab.GetPushedTexture and tab:GetPushedTexture() then tab:GetPushedTexture():SetAlpha(0) end
    if tab.GetDisabledTexture and tab:GetDisabledTexture() then tab:GetDisabledTexture():SetAlpha(0) end
    local parts = tabParts[tab]
    if tab.GetRegions then
        for _, region in ipairs({ tab:GetRegions() }) do
            if region and region.GetObjectType and region:GetObjectType() == "Texture" and region.SetAlpha
                and not (parts and (region == parts.underline))
                and region ~= tab.glow then   -- keep the new-message flash visible
                region:SetAlpha(0)
            end
        end
    end
    -- Older versions created these on the tab.
    if tab._cnSkin then
        if tab._cnSkin.bg then tab._cnSkin.bg:Hide() end
        if tab._cnSkin.border then tab._cnSkin.border:Hide() end
        if tab._cnSkin.underline then tab._cnSkin.underline:Hide() end
    end

    if not parts then
        parts = {}
        parts.underline = tab:CreateTexture(nil, "BORDER", nil, 1)
        tabParts[tab] = parts
    end
    local underline = parts.underline
    underline:ClearAllPoints()
    underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 6, 1)
    underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -6, 1)
    underline:SetHeight(2)
    local a = self.accent
    local hasUnread = (not isActive) and (tab.hasUnread == true)
    if isActive then
        underline:SetColorTexture(a.r, a.g, a.b, 0.9)
    elseif hasUnread then
        underline:SetColorTexture(1.0, 1.0, 0.0, 0.55)
    else
        underline:SetColorTexture(a.r, a.g, a.b, 0)
    end
    underline:SetAlpha(1)
    underline:Show()

    local tabText = tab.Text or (tab.GetFontString and tab:GetFontString())
    if tabText and tabText.SetTextColor then
        if isActive then
            tabText:SetTextColor(a.r, a.g, a.b)
        elseif hasUnread then
            tabText:SetTextColor(1.0, 1.0, 0.0)
        else
            tabText:SetTextColor(0.78, 0.78, 0.78)
        end
    end
    if tabText and tabText.SetAlpha then
        tabText:SetAlpha((isActive or hasUnread) and 1 or 0.75)
    end
    if tab.SetAlpha then
        tab:SetAlpha((isActive or hasUnread) and 1 or 0.75)
    end
end

--  Built-in skins
Skins:Register("default", {
    label = "Nightfall",
    description = "See-through black panel, gold accents (the original look).",
    accent = { r = 1.0, g = 0.82, b = 0.0 },
    panel = { r = 0, g = 0, b = 0 },
    applyTab = FlatTab,
})

Skins:Register("slate", {
    label = "Slate",
    description = "Deep slate panel with a crisp edge and a soft shadow, blue accents.",
    accent = { r = 0.35, g = 0.72, b = 1.0 },
    panel = { r = 0.07, g = 0.075, b = 0.09 },
    fillTop = 1.0, fillBottom = 1.15,
    border = { r = 0, g = 0, b = 0, a = 0.9 },
    sheen = 0.06,
    shadow = 0.35,
    editBox = {
        bg = { r = 0.07, g = 0.075, b = 0.09, a = 0.92 },
        border = { r = 0, g = 0, b = 0, a = 0.95 },
    },
    applyTab = FlatTab,
})

Skins:Register("frostveil", {
    label = "Frostveil",
    description = "Cool tinted glass that fades towards the top, light edge and glow.",
    accent = { r = 0.55, g = 0.82, b = 1.0 },
    panel = { r = 0.12, g = 0.145, b = 0.19 },
    fillTop = 0.6, fillBottom = 1.1,
    border = { r = 1, g = 1, b = 1, a = 0.12 },
    sheen = 0.25,
    shadow = 0.45,
    editBox = {
        bg = { r = 0.12, g = 0.145, b = 0.19, a = 0.8 },
        border = { r = 1, g = 1, b = 1, a = 0.16 },
    },
    applyTab = FlatTab,
})

Skins:Register("gilded", {
    label = "Gilded Frame",
    description = "Near-black panel in a gold-edged frame.",
    accent = { r = 1.0, g = 0.82, b = 0.0 },
    panel = { r = 0.03, g = 0.03, b = 0.03 },
    boxed = { r = 0.78, g = 0.62, b = 0.28, a = 1 },
    editBox = {
        bg = { r = 0.03, g = 0.03, b = 0.03, a = 0.9 },
        border = { r = 0.78, g = 0.62, b = 0.28, a = 1 },
        tooltip = true,
    },
    applyTab = FlatTab,
})

Skins:Register("bare", {
    label = "Bare Text",
    description = "No background at all - just the text. White accents.",
    accent = { r = 1, g = 1, b = 1 },
    panel = { r = 0, g = 0, b = 0 },
    noBackground = true,
    editBox = {
        bg = { r = 0, g = 0, b = 0, a = 0.4 },
    },
    applyTab = FlatTab,
})

return Skins
