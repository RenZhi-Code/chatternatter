local addonName, ChatterNatter = ...

--  Chat Search
--
--  A search panel that opens over a chat window and filters its lines as you
--  type. Matches are highlighted, links in the results still work (hover for
--  the tooltip, click to open, shift-click to link in chat), and the results
--  follow new lines while the panel is open.
--
--  The panel is ChatterNatter's own frame on top of the chat. The chat window
--  underneath is never changed, so closing the panel simply shows it again.
--  Lines come from what is on screen (the display engine's layer on
--  Retail/Forever, the chat window itself on Classic); protected lines inside
--  instances on Retail/Forever cannot be read and are left out.
--
--  Open it with the magnifier button on the chat window, the chat window's
--  ChatterNatter menu, /cn search [words], or a key binding.

local ChatSearch = {}

local Links = ChatterNatter.Links
local panel
local targetFrame
local lastSignature
local HIGHLIGHT = "|cffffd200"

local IsSecret = ChatterNatter.IsSecret

local SecureClient = ChatterNatter.IsSecureClient

local function ActiveChatFrame()
    if GeneralDockManager and GeneralDockManager.selected then return GeneralDockManager.selected end
    if FCF_GetCurrentChatFrame then
        local ok, f = pcall(FCF_GetCurrentChatFrame)
        if ok and f then return f end
    end
    return SELECTED_DOCK_FRAME or SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME or ChatFrame1
end

--  Source lines
local function SourceLines(cf)
    local engine = ChatterNatter.DisplayEngine
    if engine and engine.GetDisplayedMessages then
        local lines = engine:GetDisplayedMessages(cf)
        if lines and #lines > 0 then return lines end
    end
    local out = {}
    if not (cf and cf.GetNumMessages and cf.GetMessageInfo) then return out end
    local okN, n = pcall(cf.GetNumMessages, cf)
    if not okN or type(n) ~= "number" then return out end
    for i = 1, n do
        local ok, msg, r, g, b = pcall(cf.GetMessageInfo, cf, i)
        if ok and msg ~= nil and not IsSecret(msg) and type(msg) == "string" then
            out[#out + 1] = { msg, r, g, b }
        end
    end
    return out
end

--  Matching and highlighting
local function Terms(query)
    local terms = {}
    for word in (query or ""):lower():gmatch("%S+") do
        terms[#terms + 1] = word
    end
    return terms
end

local function Matches(plainLower, terms)
    for _, t in ipairs(terms) do
        if not plainLower:find(t, 1, true) then return false end
    end
    return true
end

-- Wrap each search term found in a plain-text run. After the highlight the
-- colour that was active before it is re-opened, so coloured text keeps its
-- colour around the match.
local function HighlightRun(run, terms, active)
    local lower = run:lower()
    local marks = {}
    for _, t in ipairs(terms) do
        local from = 1
        while true do
            local s, e = lower:find(t, from, true)
            if not s then break end
            marks[#marks + 1] = { s, e }
            from = e + 1
        end
    end
    if #marks == 0 then return run end
    table.sort(marks, function(a, b) return a[1] < b[1] end)
    local out, pos = {}, 1
    for _, m in ipairs(marks) do
        if m[1] >= pos then
            out[#out + 1] = run:sub(pos, m[1] - 1)
            out[#out + 1] = HIGHLIGHT .. run:sub(m[1], m[2]) .. "|r" .. (active or "")
            pos = m[2] + 1
        end
    end
    out[#out + 1] = run:sub(pos)
    return table.concat(out)
end

local function Highlight(text, terms)
    local parts, i, plainStart, len = {}, 1, 1, #text
    local active
    while i <= len do
        if text:byte(i) == 124 then -- "|"
            if i > plainStart then
                parts[#parts + 1] = HighlightRun(text:sub(plainStart, i - 1), terms, active)
            end
            local n = Links.EscapeLength(text, i)
            local esc = text:sub(i, i + n - 1)
            local code = esc:sub(2, 2)
            if code == "c" then active = esc elseif code == "r" then active = nil end
            parts[#parts + 1] = esc
            i = i + n
            plainStart = i
        else
            i = i + 1
        end
    end
    if plainStart <= len then
        parts[#parts + 1] = HighlightRun(text:sub(plainStart), terms, active)
    end
    return table.concat(parts)
end

--  Panel
local function OnHyperlinkClick(self, link, text, button)
    if type(link) ~= "string" or IsSecret(link) then return end
    if Links:Dispatch(link, text, button, self) then return end
    local linkType = link:match("^(%a+):")
    if linkType == "url" then
        local ud = ChatterNatter.URLDetection
        if ud and ud.HandleURLClick then pcall(ud.HandleURLClick, ud, link:sub(5)) end
        return
    end
    -- Retail/Forever: name links belong to Blizzard's own chat (its player
    -- menu and whisper box); close the search and use the name there.
    if SecureClient() and (linkType == "player" or linkType == "BNplayer" or linkType == "playerCommunity") then
        return
    end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and type(text) == "string" then
        local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
        if insert then pcall(insert, text) end
        return
    end
    pcall(SetItemRef, link, text, button, self)
end

local TOOLTIP_TYPES = {
    item = true, spell = true, achievement = true, currency = true, quest = true,
    talent = true, enchant = true, keystone = true, mount = true, battlepet = true,
    instancelock = true, transmogillusion = true, transmogappearance = true,
}

local function OnHyperlinkEnter(self, link)
    if type(link) ~= "string" or IsSecret(link) then return end
    local linkType = link:match("^(%a+):")
    if not TOOLTIP_TYPES[linkType] then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
        GameTooltip:Show()
    else
        GameTooltip:Hide()
    end
end

local function SetCount(text)
    if panel then panel.count:SetText(text or "") end
end

local function Refresh(force)
    if not (panel and panel:IsShown() and targetFrame) then return end
    local query = panel.input:GetText() or ""
    local terms = Terms(query)
    local lines = SourceLines(targetFrame)

    -- Skip the work when nothing changed (new line, new query).
    local newest = lines[#lines] and lines[#lines][1] or ""
    local signature = query .. "\0" .. #lines .. "\0" .. newest
    if not force and signature == lastSignature then return end
    lastSignature = signature

    local smf = panel.results
    smf:Clear()
    if #terms == 0 then
        panel.hint:Show()
        SetCount("")
        return
    end
    panel.hint:Hide()

    local hits = 0
    for _, l in ipairs(lines) do
        local text = l[1]
        if Matches(Links.PlainText(text):lower(), terms) then
            hits = hits + 1
            local ok, shown = pcall(Highlight, text, terms)
            smf:AddMessage(ok and shown or text, l[2] or 1, l[3] or 1, l[4] or 1)
        end
    end
    smf:ScrollToBottom()
    if hits == 0 then
        SetCount("|cffff6060no matches|r")
    else
        SetCount(hits .. (hits == 1 and " match" or " matches"))
    end
end

local function BuildPanel()
    if panel then return panel end
    local BD = BackdropTemplateMixin and "BackdropTemplate" or nil

    local p = CreateFrame("Frame", "ChatterNatterSearchPanel", UIParent, BD)
    p:EnableMouse(true)
    p:Hide()

    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.bg:SetColorTexture(0.02, 0.02, 0.03, 0.92)

    -- Header: search box, match count, close.
    local header = CreateFrame("Frame", nil, p)
    header:SetPoint("TOPLEFT", 4, -3)
    header:SetPoint("TOPRIGHT", -4, -3)
    header:SetHeight(22)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 2, 0)
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    icon:SetVertexColor(0.8, 0.8, 0.8)

    local input = CreateFrame("EditBox", nil, header, "InputBoxTemplate")
    input:SetAutoFocus(false)
    input:SetFontObject(ChatFontNormal)
    input:SetHeight(20)
    input:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    input:SetPoint("RIGHT", header, "RIGHT", -140, 0)
    input:SetScript("OnEscapePressed", function() ChatSearch:Close() end)
    input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local pending
    input:SetScript("OnTextChanged", function()
        if pending then return end
        pending = true
        C_Timer.After(0.15, function()
            pending = false
            Refresh(true)
        end)
    end)
    p.input = input

    local count = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("LEFT", input, "RIGHT", 8, 0)
    count:SetJustifyH("LEFT")
    p.count = count

    local close = CreateFrame("Button", nil, header)
    close:SetSize(18, 18)
    close:SetPoint("RIGHT", header, "RIGHT", -60, 0)
    local x = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    x:SetPoint("CENTER")
    x:SetText("x")
    x:SetTextColor(0.7, 0.7, 0.7)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 0.82, 0) end)
    close:SetScript("OnLeave", function() x:SetTextColor(0.7, 0.7, 0.7) end)
    close:SetScript("OnClick", function() ChatSearch:Close() end)

    local divider = p:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
    divider:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -2)
    divider:SetHeight(1)
    divider:SetColorTexture(1, 1, 1, 0.12)

    -- Results
    local smf = CreateFrame("ScrollingMessageFrame", nil, p)
    smf:SetPoint("TOPLEFT", divider, "BOTTOMLEFT", 2, -4)
    smf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -6, 4)
    smf:SetFading(false)
    smf:SetMaxLines(1000)
    smf:SetFontObject(ChatFontNormal)
    -- After the font object (it carries its own centred justification).
    smf:SetJustifyH("LEFT")
    smf:SetHyperlinksEnabled(true)
    smf:EnableMouse(true)
    smf:EnableMouseWheel(true)
    smf:SetScript("OnMouseWheel", function(self, delta)
        local step = IsShiftKeyDown() and 10 or 3
        if delta > 0 then
            for _ = 1, step do self:ScrollUp() end
        else
            for _ = 1, step do self:ScrollDown() end
        end
    end)
    smf:SetScript("OnHyperlinkClick", OnHyperlinkClick)
    smf:SetScript("OnHyperlinkEnter", OnHyperlinkEnter)
    smf:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    p.results = smf

    local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    hint:SetPoint("CENTER", smf, "CENTER", 0, 0)
    hint:SetText("Type to search this chat tab")
    p.hint = hint

    -- Follow new lines while open.
    local acc = 0
    p:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        if targetFrame and not targetFrame:IsVisible() then
            ChatSearch:Close()
            return
        end
        Refresh(false)
    end)

    panel = p
    return p
end

-- Copy the chat's font so results look like the chat they came from.
local function MatchFont(cf)
    local smf = panel.results
    local ok, f, s, fl = pcall(cf.GetFont, cf)
    if ok and f then pcall(smf.SetFont, smf, f, s, fl or "") end
    local okS, sx, sy = pcall(cf.GetShadowOffset, cf)
    if okS and sx then pcall(smf.SetShadowOffset, smf, sx, sy) end
    smf:SetJustifyH("LEFT")
end

--  API
function ChatSearch:Open(cf, query)
    cf = cf or ActiveChatFrame()
    if not cf then return end
    local p = BuildPanel()
    targetFrame = cf
    lastSignature = nil
    p:SetParent(cf)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", cf, "TOPLEFT", -2, 2)
    p:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 2, -2)
    p:SetFrameStrata(cf:GetFrameStrata())
    p:SetFrameLevel(cf:GetFrameLevel() + 20)
    MatchFont(cf)
    p:Show()
    if type(query) == "string" and query ~= "" then
        p.input:SetText(query)
    end
    Refresh(true)
    if not InCombatLockdown() then
        pcall(p.input.SetFocus, p.input)
        p.input:HighlightText()
    end
end

function ChatSearch:Close()
    if not panel then return end
    panel.input:ClearFocus()
    panel:Hide()
    panel.results:Clear()
    targetFrame = nil
    lastSignature = nil
    GameTooltip:Hide()
end

function ChatSearch:IsOpen()
    return panel and panel:IsShown() or false
end

function ChatSearch:Toggle(cf)
    cf = cf or ActiveChatFrame()
    if self:IsOpen() and targetFrame == cf then
        self:Close()
    else
        self:Open(cf)
    end
end

--  Magnifier button on each chat window (next to copy / settings)
local BTN_SIZE, GAP = 18, 2

local function MakeButton(cf)
    local btn = CreateFrame("Button", nil, cf, "BackdropTemplate")
    btn:SetSize(BTN_SIZE, BTN_SIZE)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel(600)
    btn:SetBackdrop({
        bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    btn:SetBackdropColor(0.1, 0.1, 0.1, 0.85)
    btn:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.9)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.82, 0, 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Search this tab", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.9)
        GameTooltip:Hide()
    end)
    btn:SetScript("OnClick", function() ChatSearch:Toggle(cf) end)
    return btn
end

local function PlaceButtons()
    local want = ChatterNatter:GetSetting("showSearchButton") ~= false
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and i ~= 2 then
            local btn = ChatterNatter.GetMark(cf, "_cnSearchBtn")
            local settingsBtn = ChatterNatter.GetMark(cf, "_cnSettingsBtn")
            if want and settingsBtn then
                if not btn then
                    btn = MakeButton(cf)
                    ChatterNatter.SetMark(cf, "_cnSearchBtn", btn)
                end
                local copyBtn = ChatterNatter.GetMark(cf, "_cnCopyBtn")
                local anchor = (copyBtn and copyBtn:IsShown()) and copyBtn or settingsBtn
                btn:ClearAllPoints()
                btn:SetPoint("RIGHT", anchor, "LEFT", -GAP, 0)
                btn:SetAlpha(ChatterNatter.tabsMouseoverAlpha or 1)
                btn:Show()
            elseif btn then
                btn:Hide()
            end
        end
    end
end

function ChatSearch:RefreshAll()
    -- The settings/copy buttons are created a moment after login.
    PlaceButtons()
    C_Timer.After(0.2, PlaceButtons)
end

function ChatSearch:Initialize()
    C_Timer.After(2, PlaceButtons)
    C_Timer.After(4.5, PlaceButtons)
    if ChatterNatter.OnDockFrameSelected then
        ChatterNatter:OnDockFrameSelected(function()
            if ChatSearch:IsOpen() then ChatSearch:Close() end
        end)
    end
end

ChatterNatter:RegisterModule("ChatSearch", ChatSearch)
