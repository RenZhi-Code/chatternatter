local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

-- Per-tab colours: ChatterNatterDB.tabColors[chatFrameIndex] = {r, g, b}
-- nil entry = use default colour.

local SWATCH_SIZE = 22
local ROW_HEIGHT  = 32
local LABEL_X     = 10
local SWATCH_X    = 200
local ALERTS_X    = 300

local function EnsureColorPickerFrame()
    if _G.ColorPickerFrame then return _G.ColorPickerFrame end

    -- 12.1.0 renamed UIParentLoadAddOn to LoadAddOnWithErrorHandling. Both take
    -- a single addon-name string. C_AddOns.LoadAddOn is the namespaced form and
    -- exists across retail and Classic; it is the reliable fallback.
    -- All are plain functions, so they are called with a dot, never a colon.
    local loader = _G.LoadAddOnWithErrorHandling
        or _G.UIParentLoadAddOn
        or (C_AddOns and C_AddOns.LoadAddOn)
        or _G.LoadAddOn

    if loader then
        local ok = pcall(loader, "Blizzard_ColorPickerFrame")
        -- Last resort: if the preferred loader errored (e.g. a signature change
        -- we did not anticipate), fall back to the namespaced API directly.
        if not ok and C_AddOns and C_AddOns.LoadAddOn and loader ~= C_AddOns.LoadAddOn then
            pcall(C_AddOns.LoadAddOn, "Blizzard_ColorPickerFrame")
        end
    end

    return _G.ColorPickerFrame
end

-- Wrapper around WoW's colour picker.  Detects API at call-time (not load-time)
-- because Blizzard's UI globals aren't all available when addon files first execute.
--
-- Handles all client generations:
--   Retail 10.0+ / TWW:  global OpenColorPicker(info)  [swatchFunc = live drag, cancelFunc = cancel]
--   Some DF builds:      ColorPickerFrame:SetupColorPickerAndOpen(info)
--   Classic / pre-10.0:  ColorPickerFrame.func / .cancelFunc fields
--
-- onPreview(r,g,b) - fired live while dragging
-- onAccept(r,g,b)  - fired when the user clicks OK / closes with a colour chosen
-- onCancel(r,g,b)  - fired when the user clicks Cancel; receives the original colour
local function OpenColorPicker(origR, origG, origB, onPreview, onAccept, onCancel)
    if not ColorPickerFrame then
        EnsureColorPickerFrame()
    end
    if not ColorPickerFrame then return end

    -- SetScript("OnHide") fires after both OK and Cancel in the modern API.
    -- We use a cancelled flag to tell them apart.  SetScript (not HookScript) so
    -- we replace any leftover handler from a previous open.
    local function ArmOnHide(cancelledRef)
        ColorPickerFrame:SetScript("OnHide", function()
            ColorPickerFrame:SetScript("OnHide", nil)
            if not cancelledRef[1] then
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                if onAccept then onAccept(nr, ng, nb) end
            end
        end)
    end

    -- Check globals at call-time so we pick up whatever the client has loaded.
    local wowOpen = _G.OpenColorPicker  -- retail 10.0+ global function

    if ColorPickerFrame.SetupColorPickerAndShow then
        local cancelled = {false}
        ColorPickerFrame:SetupColorPickerAndShow({
            r          = origR,
            g          = origG,
            b          = origB,
            hasOpacity = false,
            swatchFunc = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                if onPreview then onPreview(nr, ng, nb) end
            end,
            cancelFunc = function(prev)
                cancelled[1] = true
                local pr = (prev and prev.r) or origR
                local pg = (prev and prev.g) or origG
                local pb = (prev and prev.b) or origB
                if onCancel then onCancel(pr, pg, pb) end
            end,
        })
        ArmOnHide(cancelled)

    elseif wowOpen then
        local cancelled = {false}
        wowOpen({
            r          = origR,
            g          = origG,
            b          = origB,
            hasOpacity = false,
            swatchFunc = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                if onPreview then onPreview(nr, ng, nb) end
            end,
            cancelFunc = function(prev)
                cancelled[1] = true
                local pr = (prev and prev.r) or origR
                local pg = (prev and prev.g) or origG
                local pb = (prev and prev.b) or origB
                if onCancel then onCancel(pr, pg, pb) end
            end,
        })
        ArmOnHide(cancelled)

    elseif ColorPickerFrame.SetupColorPickerAndOpen then
        local cancelled = {false}
        ColorPickerFrame:SetupColorPickerAndOpen({
            r          = origR,
            g          = origG,
            b          = origB,
            hasOpacity = false,
            swatchFunc = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                if onPreview then onPreview(nr, ng, nb) end
            end,
            cancelFunc = function(prev)
                cancelled[1] = true
                local pr = (prev and prev.r) or origR
                local pg = (prev and prev.g) or origG
                local pb = (prev and prev.b) or origB
                if onCancel then onCancel(pr, pg, pb) end
            end,
        })
        ArmOnHide(cancelled)

    elseif ColorPickerFrame.SetColorRGB then
        -- Classic / pre-Dragonflight
        ColorPickerFrame:SetColorRGB(origR, origG, origB)
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.func = function()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            if onPreview then onPreview(nr, ng, nb) end
            if onAccept  then onAccept(nr, ng, nb)  end
        end
        ColorPickerFrame.cancelFunc = function()
            if onCancel then onCancel(origR, origG, origB) end
        end
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
    -- Unknown API: silently do nothing.
end

-- Shared with other settings pages (e.g. the input box colours).
UI.OpenColorPicker = OpenColorPicker

-- Apply a colour to tab i's text, or restore default if r is nil.
local function ApplyTabColor(i, r, g, b)
    -- Retail/Forever: TabOverlays reads ChatterNatterDB.tabColors itself;
    -- Blizzard's tab text is never recoloured there.
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() then return end
    local tab = _G["ChatFrame" .. i .. "Tab"]
    if not tab then return end
    local text = tab.Text or (tab.GetFontString and tab:GetFontString())
    if not text then return end
    if r then
        text:SetTextColor(r, g, b)
    else
        text:SetTextColor(0.6, 0.6, 0.6)
    end
end

-- Classic clients: Blizzard recolours every tab's text whenever a tab is
-- selected or alerts (FCFTab_UpdateColors), wiping ours. Re-apply after it.
-- (Secure clients draw colours on TabOverlays and never touch Blizzard tabs.)
if not (ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient())
    and type(FCFTab_UpdateColors) == "function" and hooksecurefunc then
    hooksecurefunc("FCFTab_UpdateColors", function(tab)
        if not tab or not ChatterNatterDB or not ChatterNatterDB.tabColors then return end
        local id = tab.GetID and tab:GetID()
        local c = id and ChatterNatterDB.tabColors[id]
        if c then
            local text = tab.Text or (tab.GetFontString and tab:GetFontString())
            if text then text:SetTextColor(c.r, c.g, c.b) end
        end
    end)
end

local function RebuildRows(container, rowFrames)
    for _, row in ipairs(rowFrames) do
        row:Hide()
        row:SetParent(nil)
    end
    wipe(rowFrames)

    ChatterNatterDB.tabColors = ChatterNatterDB.tabColors or {}

    local yOffset = 0
    local count   = NUM_CHAT_WINDOWS or 10

    for i = 1, count do
        local cf  = _G["ChatFrame" .. i]
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if not cf or not tab then break end

        local tabTextFS = tab.Text or (tab.GetFontString and tab:GetFontString())
        local tabName   = (tabTextFS and tabTextFS:GetText()) or ""
        if tabName == "" then tabName = "Frame " .. i end

        local saved     = ChatterNatterDB.tabColors[i]
        local cr, cg, cb = (saved and saved.r) or 0.6, (saved and saved.g) or 0.6, (saved and saved.b) or 0.6

        local row = CreateFrame("Frame", nil, container)
        row:SetSize(460, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, yOffset)

        local badge = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        badge:SetPoint("LEFT", 0, 0)
        badge:SetWidth(20)
        badge:SetJustifyH("RIGHT")
        badge:SetText(i .. ".")
        badge:SetTextColor(0.5, 0.5, 0.5)

        local nameLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameLabel:SetPoint("LEFT", badge, "RIGHT", 6, 0)
        nameLabel:SetWidth(155)
        nameLabel:SetJustifyH("LEFT")
        nameLabel:SetText(tabName)

        local swatch = CreateFrame("Button", nil, row, "BackdropTemplate")
        swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
        swatch:SetPoint("LEFT", SWATCH_X, 0)
        swatch:SetBackdrop({
            bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 8, edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        swatch:SetBackdropColor(cr, cg, cb, 1)
        swatch:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        swatch:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(1, 0.82, 0, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Click to change colour", 1, 1, 1)
            GameTooltip:Show()
        end)
        swatch:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
            GameTooltip:Hide()
        end)

        local frameIndex = i  -- capture for closures
        swatch:SetScript("OnClick", function()
            local oldEntry = ChatterNatterDB.tabColors[frameIndex]
            local or_, og, ob = (oldEntry and oldEntry.r) or 0.6,
                                (oldEntry and oldEntry.g) or 0.6,
                                (oldEntry and oldEntry.b) or 0.6

            OpenColorPicker(or_, og, ob,
                function(nr, ng, nb)  -- live preview
                    ApplyTabColor(frameIndex, nr, ng, nb)
                    swatch:SetBackdropColor(nr, ng, nb, 1)
                end,
                function(nr, ng, nb)  -- accepted
                    ChatterNatterDB.tabColors[frameIndex] = { r = nr, g = ng, b = nb }
                    ApplyTabColor(frameIndex, nr, ng, nb)
                    swatch:SetBackdropColor(nr, ng, nb, 1)
                end,
                function(pr, pg, pb)  -- cancelled — restore
                    ChatterNatterDB.tabColors[frameIndex] = oldEntry
                    if oldEntry then
                        ApplyTabColor(frameIndex, pr, pg, pb)
                    else
                        ApplyTabColor(frameIndex, nil)
                    end
                    swatch:SetBackdropColor(or_, og, ob, 1)
                end
            )
        end)

        local resetBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
        resetBtn:SetSize(50, 20)
        resetBtn:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
        if ChatterNatter.UI then ChatterNatter.UI:StyleSidebarButton(resetBtn) end
        local resetText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        resetText:SetPoint("CENTER")
        resetText:SetText("Reset")
        resetBtn:SetScript("OnClick", function()
            ChatterNatterDB.tabColors[frameIndex] = nil
            swatch:SetBackdropColor(0.6, 0.6, 0.6, 1)
            ApplyTabColor(frameIndex, nil)
        end)

        -- unchecked = no flash, highlight or unread count on this tab
        local alerts = UI.NewCheckbox(row, "")
        alerts:SetPoint("LEFT", ALERTS_X, 0)
        alerts:SetChecked(not ChatterNatterDB.tabAlertsOff[frameIndex])
        alerts:SetScript("OnClick", function(self)
            ChatterNatterDB.tabAlertsOff[frameIndex] = (not self:GetChecked()) or nil
            local ub = ChatterNatter.UnreadBadges
            if ub then ub:Clear(cf) end
        end)

        table.insert(rowFrames, row)
        yOffset = yOffset - ROW_HEIGHT
    end

    container:SetHeight(math.abs(yOffset) + 4)
end

function UI:CreateApp_TabColors(parent)
    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT",     0,  0)
    scrollFrame:SetPoint("BOTTOMRIGHT", -20, 0)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(scrollFrame:GetWidth() - 20, 1)
    scrollFrame:SetScrollChild(scrollChild)

    local title = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", LABEL_X, -10)
    title:SetText("Tab Colours")

    local desc = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    desc:SetText("Set a custom colour for each chat tab. Untick Alerts to stop a tab flashing for new messages.")
    desc:SetTextColor(0.7, 0.7, 0.7)

    -- Column headers
    local hdrName = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hdrName:SetPoint("TOPLEFT", LABEL_X + 26, -54)
    hdrName:SetText("Tab Name")
    hdrName:SetTextColor(0.5, 0.5, 0.5)

    local hdrColour = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hdrColour:SetPoint("TOPLEFT", LABEL_X + SWATCH_X, -54)
    hdrColour:SetText("Colour")
    hdrColour:SetTextColor(0.5, 0.5, 0.5)

    local hdrAlerts = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hdrAlerts:SetPoint("TOPLEFT", LABEL_X + ALERTS_X, -54)
    hdrAlerts:SetText("Alerts")
    hdrAlerts:SetTextColor(0.5, 0.5, 0.5)

    local sep = scrollChild:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("TOPLEFT",  LABEL_X, -68)
    sep:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -LABEL_X, -68)
    sep:SetHeight(1)
    sep:SetColorTexture(0.3, 0.3, 0.3, 0.8)

    -- Refresh button
    local refreshBtn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    refreshBtn:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -LABEL_X, -10)
    refreshBtn:SetSize(70, 22)
    if ChatterNatter.UI then ChatterNatter.UI:StyleSidebarButton(refreshBtn) end
    local refreshText = refreshBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    refreshText:SetPoint("CENTER")
    refreshText:SetText("Refresh")

    -- Row container anchored below the header
    local container = CreateFrame("Frame", nil, scrollChild)
    container:SetPoint("TOPLEFT", LABEL_X, -74)
    container:SetWidth(460)
    container:SetHeight(1)

    local rowFrames = {}

    refreshBtn:SetScript("OnClick", function()
        RebuildRows(container, rowFrames)
        scrollChild:SetHeight(74 + container:GetHeight() + 10)
    end)

    RebuildRows(container, rowFrames)
    scrollChild:SetHeight(74 + container:GetHeight() + 10)
end
