local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

--  Settings search
--
--  A search box in the settings window's title bar. It looks through the
--  text of every option on every page (checkboxes, sliders, dropdown labels,
--  section titles, notes) plus the editor pages' names. Pick a result to
--  jump to that page; the option is scrolled into view and flashes.

local box, results
local index            -- { { page, text, lower, widget, pageText }, ... }
local MAX_RESULTS = 14

-- Editor pages (built on open) and extra words people might search for.
local EXTRA = {
    Overview = "overview status summary what is on off enabled disabled glance",
    ChannelAbbreviations = "channel abbreviations short names trade general lfg [gen] [t] zone name changed channel",
    LootCurrency = "loot currency prefix xp reputation honor money format system messages blizzard default vanilla style custom layout template restyle",
    SoundAlerts = "sound alerts whisper sound mention guild party raid notification ping",
    AltNames = "alt names main character alts mains",
    AppTabColors = "tab colours colors per tab",
    KWHighlighting = "keywords highlight name mention words",
    WhisperToasts = "whisper mention popup pop-up toast notification name said",
    CFTools = "clear scrollback lines history trade lfg looking for group services tab channel login messages spam loaded addon played",
}

--  Index
local function Clean(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("\n", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if #text < 3 or text:match("^[%d%.%%px%s%-]+$") then return nil end
    return text
end

local function Walk(frame, visit, depth)
    if depth > 12 or not frame then return end
    if frame.GetRegions then
        for _, r in ipairs({ frame:GetRegions() }) do
            if r and r.GetObjectType and r:GetObjectType() == "FontString" then visit(r) end
        end
    end
    if frame.GetChildren then
        for _, c in ipairs({ frame:GetChildren() }) do Walk(c, visit, depth + 1) end
    end
end

local function BuildIndex()
    index = {}
    local pageText = {}
    for _, item in ipairs(UI:GetSidebarItems()) do pageText[item.name] = item.text end

    local category
    for _, item in ipairs(UI:GetSidebarItems()) do
        if item.type == "category" then
            category = item.text
        else
            local label = (category and (category .. " > ") or "") .. item.text
            -- The page itself.
            index[#index + 1] = { page = item.name, text = item.text, label = label,
                lower = (item.text .. " " .. (EXTRA[item.name] or "")):lower(), isPage = true }
            if item.type == "sub" and not item.noIndex then
                local f = UI:EnsureSubFrame(item.name)
                local seen = {}
                Walk(f, function(fs)
                    local okT, raw = pcall(fs.GetText, fs)
                    local text = okT and Clean(raw)
                    if text and not seen[text] then
                        seen[text] = true
                        index[#index + 1] = { page = item.name, text = text, label = label,
                            lower = text:lower(), widget = fs }
                    end
                end, 0)
            end
        end
    end
end

--  Jump to a result
local flash
local function Flash(widget)
    if not widget then return end
    if not flash then
        flash = CreateFrame("Frame", nil, UIParent)
        flash.tex = flash:CreateTexture(nil, "OVERLAY")
        flash.tex:SetAllPoints()
        flash.tex:SetColorTexture(1, 0.82, 0, 0.25)
        flash.anim = flash:CreateAnimationGroup()
        local a = flash.anim:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(0.45)
        if flash.anim.SetLooping then flash.anim:SetLooping("REPEAT") end
    end
    local host = widget:GetParent()
    flash:SetParent(host)
    flash:SetFrameLevel((host.GetFrameLevel and host:GetFrameLevel() or 1) + 5)
    flash:ClearAllPoints()
    flash:SetPoint("TOPLEFT", widget, "TOPLEFT", -6, 4)
    flash:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 6, -4)
    flash:Show()
    flash.anim:Stop()
    flash.anim:Play()
    -- Four pulses, then stop (a timer: loop callbacks differ by game version).
    flash.token = (flash.token or 0) + 1
    local token = flash.token
    C_Timer.After(1.8, function()
        if flash.token ~= token then return end
        flash.anim:Stop()
        flash:Hide()
    end)
end

local function ScrollTo(widget)
    -- Find the scroll frame the option sits in and bring it into view.
    local f = widget and widget:GetParent()
    while f and not (f.GetObjectType and f:GetObjectType() == "ScrollFrame") do
        f = f:GetParent()
    end
    if not f then return end
    local child = f:GetScrollChild()
    local top, wtop = child and child:GetTop(), widget:GetTop()
    if not (top and wtop) then return end
    local offset = math.max(0, (top - wtop) - 40)
    local maxScroll = f:GetVerticalScrollRange() or offset
    pcall(f.SetVerticalScroll, f, math.min(offset, maxScroll))
end

local function Go(entry)
    results:Hide()
    box:ClearFocus()
    local item
    for _, si in ipairs(UI:GetSidebarItems()) do
        if si.name == entry.page then item = si end
    end
    if not item then return end
    if item.type == "sub" then
        UI:ShowSubItem(item.name)
    else
        UI:ShowSubmenuCustomizer(item.name, item.customizer)
        UI:UpdateSidebarSelection(item.name)
    end
    if entry.widget then
        -- Let the page lay out first.
        C_Timer.After(0, function()
            ScrollTo(entry.widget)
            C_Timer.After(0, function() Flash(entry.widget) end)
        end)
    end
end

--  Results list
local rows = {}
local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, results)
    r:SetHeight(30)
    r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 31)
    r:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 31)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", 6, -3)
    r.text:SetPoint("RIGHT", -6, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.where = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.where:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
    r.where:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self) if self.entry then Go(self.entry) end end)
    rows[i] = r
    return r
end

local function Score(entry, terms)
    local score = 0
    for _, t in ipairs(terms) do
        local s = entry.lower:find(t, 1, true)
        if not s then return nil end
        score = score + (s == 1 and 3 or 1)
    end
    if entry.isPage then score = score + 2 end
    return score
end

local function Update()
    local query = (box:GetText() or ""):lower()
    local terms = {}
    for w in query:gmatch("%S+") do terms[#terms + 1] = w end
    if #terms == 0 or #query < 2 then
        results:Hide()
        return
    end
    if not index then BuildIndex() end

    local found = {}
    for _, e in ipairs(index) do
        local s = Score(e, terms)
        if s then found[#found + 1] = { e = e, s = s } end
    end
    table.sort(found, function(a, b)
        if a.s ~= b.s then return a.s > b.s end
        return a.e.text < b.e.text
    end)

    local n = math.min(#found, MAX_RESULTS)
    for i = 1, n do
        local r = Row(i)
        local e = found[i].e
        r.entry = e
        r.text:SetText(e.isPage and ("|cffffd200" .. e.text .. "|r  (page)") or e.text)
        r.where:SetText(e.label)
        r:Show()
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    if n == 0 then
        local r = Row(1)
        r.entry = nil
        r.text:SetText("|cff888888No settings match \"" .. query .. "\"|r")
        r.where:SetText("")
        r:Show()
        n = 1
    end
    results:SetHeight(12 + n * 31)
    results:Show()
end

--  Build into the settings window
local function AddSearch(self)
    local frame = self.settingsFrame
    if not frame or box then return end

    box = CreateFrame("EditBox", "ChatterNatterSettingsSearch", frame, "InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetSize(230, 20)
    box:SetPoint("TOP", frame, "TOP", 40, -14)
    box:SetFontObject(ChatFontNormal)
    box:SetTextInsets(18, 4, 0, 0)

    local icon = box:CreateTexture(nil, "OVERLAY")
    icon:SetSize(12, 12)
    icon:SetPoint("LEFT", 2, 0)
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    icon:SetVertexColor(0.7, 0.7, 0.7)

    local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    hint:SetPoint("LEFT", 18, 0)
    hint:SetText("Search settings...")

    results = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    results:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -4)
    results:SetWidth(380)
    results:SetFrameLevel(frame:GetFrameLevel() + 50)
    if results.SetBackdrop then
        results:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        results:SetBackdropColor(0.06, 0.06, 0.08, 0.98)
        results:SetBackdropBorderColor(1, 0.82, 0, 0.6)
    end
    results:EnableMouse(true)
    results:Hide()

    local pending
    box:SetScript("OnTextChanged", function(self)
        hint:SetShown(self:GetText() == "")
        if pending then return end
        pending = true
        C_Timer.After(0.12, function() pending = false; Update() end)
    end)
    box:SetScript("OnEnterPressed", function()
        local first = rows[1]
        if results:IsShown() and first and first:IsShown() and first.entry then Go(first.entry) end
    end)
    box:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
        results:Hide()
    end)
    box:SetScript("OnEditFocusGained", function() if box:GetText() ~= "" then Update() end end)
    frame:HookScript("OnHide", function() results:Hide() end)
end

local origCreate = UI.CreateSettingsWindow
UI.CreateSettingsWindow = function(self, ...)
    origCreate(self, ...)
    local ok, err = pcall(AddSearch, self)
    if not ok and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r settings search: " .. tostring(err))
    end
end
