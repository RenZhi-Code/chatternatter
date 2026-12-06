local addonName, ChatterNatter = ...

--  Edit Box Style
--
--  Position, size, background and border for the chat input boxes
--  (ChatFrame1EditBox ... ChatFrameNEditBox).
--
--  Positions:
--    BOTTOM - under its chat window (Blizzard-like, the default)
--    TOP    - above its chat window
--    CUSTOM - anywhere on screen; every input box sits on one movable anchor
--
--  Safe on Retail/Forever: the edit boxes are not protected frames, and this
--  module only moves/sizes them, fades their own art with SetAlpha, and draws
--  a separate backdrop frame underneath. Nothing is written into Blizzard's
--  tables or functions, and the text insets (owned by Blizzard's header
--  code) are left alone.

local EditBoxStyle = {}

local backdrops   = setmetatable({}, { __mode = "k" }) -- [editBox] = our backdrop frame
local origHeights = setmetatable({}, { __mode = "k" }) -- [editBox] = Blizzard's height
local fadedArt    = setmetatable({}, { __mode = "k" }) -- [texture] = true while faded by us

local holder       -- movable anchor for CUSTOM position
local unlocked = false

local function Get(key) return ChatterNatter:GetSetting(key) end

local function Num(key, fallback)
    local v = Get(key)
    if type(v) ~= "number" then return fallback end
    return v
end

local function Color(key, fr, fg, fb)
    local c = Get(key)
    if type(c) == "table" and type(c.r) == "number" then
        return c.r, c.g or fg, c.b or fb
    end
    return fr, fg, fb
end

function EditBoxStyle:GetPositionMode()
    local mode = Get("editBoxPosition")
    if mode == "TOP" or mode == "BOTTOM" or mode == "CUSTOM" then return mode end
    return Get("inputBoxOnTop") and "TOP" or "BOTTOM"
end

local function EachEditBox(fn)
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if cf and eb then fn(i, cf, eb) end
    end
end

--  Custom-position anchor
local function SaveHolderPosition(h)
    local left, bottom = h:GetLeft(), h:GetBottom()
    if not left or not bottom then return end
    local scale = h:GetEffectiveScale() / UIParent:GetEffectiveScale()
    left, bottom = left * scale, bottom * scale
    ChatterNatter:SetSetting("editBoxCustomX", math.floor(left + 0.5))
    ChatterNatter:SetSetting("editBoxCustomY", math.floor(bottom + 0.5))
end

local function GetHolder()
    if holder then return holder end

    local h = CreateFrame("Frame", "ChatterNatterEditBoxAnchor", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    h:SetFrameStrata("DIALOG")
    h:SetMovable(true)
    h:SetClampedToScreen(true)
    if h.SetDontSavePosition then pcall(h.SetDontSavePosition, h, true) end
    h:EnableMouse(false)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function(self) self:StartMoving() end)
    h:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveHolderPosition(self)
        EditBoxStyle:Apply()
    end)

    -- Visible only while unlocked.
    local overlay = CreateFrame("Frame", nil, h, BackdropTemplateMixin and "BackdropTemplate" or nil)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(h:GetFrameLevel() + 5)
    if overlay.SetBackdrop then
        overlay:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        overlay:SetBackdropColor(0.1, 0.5, 1.0, 0.35)
        overlay:SetBackdropBorderColor(0.3, 0.7, 1.0, 1)
    end
    local label = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    label:SetText("ChatterNatter input box - drag to move")
    overlay:Hide()
    h.overlay = overlay

    holder = h
    return h
end

local function PlaceHolder(width, height)
    local h = GetHolder()
    local x, y = Get("editBoxCustomX"), Get("editBoxCustomY")
    if type(x) ~= "number" or type(y) ~= "number" then
        -- First use: start where the main input box sits now.
        local cf = ChatFrame1
        x = (cf and cf:GetLeft()) or 50
        y = ((cf and cf:GetBottom()) or 200) - height - 6
        if y < 0 then y = 0 end
    end
    h:ClearAllPoints()
    h:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    h:SetSize(width, height)
    h:Show()
    return h
end

function EditBoxStyle:IsUnlocked()
    return unlocked
end

function EditBoxStyle:SetUnlocked(state)
    unlocked = state and true or false
    local h = GetHolder()
    h:EnableMouse(unlocked)
    if unlocked then h.overlay:Show() else h.overlay:Hide() end
    self:Apply()
end

function EditBoxStyle:ResetCustomPosition()
    ChatterNatter:SetSetting("editBoxCustomX", nil)
    ChatterNatter:SetSetting("editBoxCustomY", nil)
    self:Apply()
end

--  Position and size
local function ApplyHeight(eb, height)
    if not origHeights[eb] then
        origHeights[eb] = eb:GetHeight()
    end
    if height and height > 0 then
        eb:SetHeight(height)
    elseif origHeights[eb] and origHeights[eb] > 0 then
        eb:SetHeight(origHeights[eb])
    end
end

local function ApplyPosition()
    local mode   = EditBoxStyle:GetPositionMode()
    local width  = Num("editBoxWidth", 0)
    local height = Num("editBoxHeight", 0)
    local gap    = Num("editBoxGap", 4)
    local offX   = Num("editBoxOffsetX", 0)

    local customHolder
    if mode == "CUSTOM" then
        local w = width > 0 and width or ((ChatFrame1 and ChatFrame1:GetWidth()) or 400)
        local refBox = ChatFrame1EditBox
        local h = height > 0 and height
            or (refBox and (origHeights[refBox] or refBox:GetHeight())) or 32
        customHolder = PlaceHolder(w, h)
    elseif holder then
        holder:Hide()
    end

    EachEditBox(function(_, cf, eb)
        ApplyHeight(eb, height)
        eb:ClearAllPoints()
        if mode == "CUSTOM" then
            eb:SetPoint("TOPLEFT", customHolder, "TOPLEFT", 0, 0)
            eb:SetPoint("BOTTOMRIGHT", customHolder, "BOTTOMRIGHT", 0, 0)
        elseif mode == "TOP" then
            eb:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", offX, gap)
            if width > 0 then
                eb:SetWidth(width)
            else
                eb:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", offX, gap)
            end
        else
            eb:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", offX, -gap)
            if width > 0 then
                eb:SetWidth(width)
            else
                eb:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", offX, -gap)
            end
        end
    end)
end

--  Background and border
local function BlizzardArt(eb)
    local list = {}
    local name = eb.GetName and eb:GetName()
    if name then
        for _, part in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
            local tex = _G[name .. part]
            if tex then list[#list + 1] = tex end
        end
    end
    for _, key in ipairs({ "focusLeft", "focusMid", "focusRight" }) do
        local tex = eb[key]
        if tex then list[#list + 1] = tex end
    end
    return list
end

local function FadeBlizzardArt(eb, fade)
    for _, tex in ipairs(BlizzardArt(eb)) do
        if fade then
            if tex.SetAlpha then
                tex:SetAlpha(0)
                fadedArt[tex] = true
            end
        elseif fadedArt[tex] then
            tex:SetAlpha(1)
            fadedArt[tex] = nil
        end
    end
end

local function GetBackdrop(eb)
    local bd = backdrops[eb]
    if not bd then
        bd = CreateFrame("Frame", nil, eb, BackdropTemplateMixin and "BackdropTemplate" or nil)
        bd:EnableMouse(false)
        backdrops[eb] = bd
    end
    bd:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
    return bd
end

local function ApplyBackdrop(eb)
    local bd = GetBackdrop(eb)
    if not bd.SetBackdrop then return end
    local mm = ChatterNatter.MediaManager

    local bgFile   = mm and mm:FetchMedia("background", Get("editBoxBgTexture"))
    local edgeFile = mm and mm:FetchMedia("border", Get("editBoxBorderTexture"))
    local edgeSize = math.max(1, Num("editBoxBorderSize", 1))
    local inset    = Num("editBoxBgInset", 0)
    local pad      = Num("editBoxPadding", 0)

    bd:ClearAllPoints()
    bd:SetPoint("TOPLEFT", eb, "TOPLEFT", -pad, pad)
    bd:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", pad, -pad)

    bd:SetBackdrop({
        bgFile   = bgFile,
        edgeFile = edgeFile,
        tile     = false,
        edgeSize = edgeFile and edgeSize or nil,
        insets   = { left = inset, right = inset, top = inset, bottom = inset },
    })

    local r, g, b = Color("editBoxBgColor", 0, 0, 0)
    bd:SetBackdropColor(r, g, b, Num("editBoxBgAlpha", 60) / 100)
    r, g, b = Color("editBoxBorderColor", 0.3, 0.3, 0.3)
    bd:SetBackdropBorderColor(r, g, b, Num("editBoxBorderAlpha", 100) / 100)
    bd:Show()
end

-- The chosen skin's input box look (used while the custom style is off).
local function ApplySkinBackdrop(eb, look)
    local bd = GetBackdrop(eb)
    if not bd.SetBackdrop then return end
    bd:ClearAllPoints()
    bd:SetPoint("TOPLEFT", eb, "TOPLEFT", 0, 0)
    bd:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 0, 0)
    local edge
    if look.border then
        edge = look.tooltip and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8"
    end
    local inset = look.tooltip and 3 or 0
    bd:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = edge,
        edgeSize = edge and (look.tooltip and 12 or 1) or nil,
        insets   = { left = inset, right = inset, top = inset, bottom = inset },
    })
    local c = look.bg or { r = 0, g = 0, b = 0, a = 0.6 }
    bd:SetBackdropColor(c.r, c.g, c.b, c.a or 0.6)
    if look.border then
        local e = look.border
        bd:SetBackdropBorderColor(e.r, e.g, e.b, e.a or 1)
    end
    bd:Show()
end

local function ApplyStyle()
    local enabled = Get("editBoxStyleEnabled") == true
    local skins = ChatterNatter.Skins
    local look = (not enabled) and skins and skins.EditBoxLook and skins:EditBoxLook() or nil
    EachEditBox(function(_, _, eb)
        if enabled then
            FadeBlizzardArt(eb, true)
            ApplyBackdrop(eb)
        elseif look then
            FadeBlizzardArt(eb, true)
            ApplySkinBackdrop(eb, look)
        else
            FadeBlizzardArt(eb, false)
            if backdrops[eb] then backdrops[eb]:Hide() end
        end
    end)
end

--  Module API
function EditBoxStyle:Apply()
    local ok, err = pcall(ApplyPosition)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r input box position: " .. tostring(err))
    end
    ok, err = pcall(ApplyStyle)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r input box style: " .. tostring(err))
    end
end

function EditBoxStyle:Initialize()
    -- Older saves only have the "inputBoxOnTop" checkbox.
    if ChatterNatterDB and ChatterNatterDB.editBoxPosition == nil then
        ChatterNatterDB.editBoxPosition = ChatterNatterDB.inputBoxOnTop and "TOP" or "BOTTOM"
    end
    self:Apply()
end

function EditBoxStyle:RefreshAll()
    self:Apply()
end

ChatterNatter:RegisterModule("EditBoxStyle", EditBoxStyle)
