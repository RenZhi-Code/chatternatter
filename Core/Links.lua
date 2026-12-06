local addonName, ChatterNatter = ...

--  Clickable ChatterNatter links
--
--  Links look like  |Haddon:ChatterNatter:<kind>:<payload>|h<label>|h
--
--  "addon:" is the link type Blizzard reserves for addons: a click on one is
--  handed to EventRegistry's "SetItemRef" callback and nothing else, so it
--  never opens a tooltip, never errors on an unknown link and never touches
--  Blizzard's secure chat code. That makes it safe on every client,
--  including Retail/Forever where the display engine writes these links into
--  Blizzard's own (invisible) copy of the line so the click lands there.
--
--  Modules register a handler per kind:
--      ChatterNatter.Links:Register("ts", function(payload, button, link, text, frame) ... end)
--  and build links with:
--      ChatterNatter.Links:Make("ts", "123", "[12:34]", "ffffff00")

local Links = {}
ChatterNatter.Links = Links

local PREFIX = "addon:ChatterNatter:"
local handlers = {}

-- Build a clickable link. `color` is an 8-digit hex colour ("ffrrggbb") or nil.
-- The payload must not contain "|" (it would end the link early).
function Links:Make(kind, payload, label, color)
    payload = tostring(payload or ""):gsub("|", "")
    local link = "|H" .. PREFIX .. kind .. ":" .. payload .. "|h" .. (label or "") .. "|h"
    if color then
        return "|c" .. color .. link .. "|r"
    end
    return link
end

-- Register `fn(payload, button, link, text, frame)` for links of `kind`.
function Links:Register(kind, fn)
    if type(kind) == "string" and type(fn) == "function" then
        handlers[kind] = fn
    end
end

-- Split a link string ("addon:ChatterNatter:kind:payload") into kind, payload.
function Links:Parse(link)
    if type(link) ~= "string" then return nil end
    if ChatterNatter.IsSecret(link) then return nil end
    if link:sub(1, #PREFIX) ~= PREFIX then return nil end
    local rest = link:sub(#PREFIX + 1)
    local kind, payload = rest:match("^([^:]+):?(.*)$")
    return kind, payload
end

-- Run the handler for `link` if it is one of ours. Returns true when handled.
-- Our own frames (search panel, loot tracker) call this directly from their
-- OnHyperlinkClick; Blizzard's chat frames reach it through EventRegistry.
local lastLink, lastTime = nil, 0
function Links:Dispatch(link, text, button, frame)
    local kind, payload = self:Parse(link)
    if not kind then return false end
    -- One click can arrive by two routes on some clients; run it once.
    local now = GetTime()
    if link == lastLink and (now - lastTime) < 0.05 then return true end
    lastLink, lastTime = link, now

    local fn = handlers[kind]
    if fn then
        local ok, err = pcall(fn, payload, button, link, text, frame)
        if not ok and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r link handler '" .. kind .. "': " .. tostring(err))
        end
    end
    return true
end

-- Blizzard's route for "addon:" links (all current clients).
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link, text, button, frame)
        Links:Dispatch(link, text, button, frame)
    end, Links)
elseif hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef", function(link, text, button, frame)
        Links:Dispatch(link, text, button, frame)
    end)
end

--  Hover tooltips for chat links
--
--  GameTooltip:SetHyperlink is NOT safe for every link type: "trade:" and
--  "profession:" links open the other player's profession window, and
--  battle pet / transmog / player links either error or show raw data.
--  Every chat hover hook goes through ShowTooltip, which only passes link
--  types that are known to just draw a tooltip.

local TOOLTIP_LINK_TYPES = {
    item = true, spell = true, achievement = true, quest = true,
    currency = true, talent = true, glyph = true, enchant = true,
    keystone = true, conduit = true, mawpower = true, instancelock = true,
    azessence = true, dungeonScore = true, unit = true, mount = true,
}

function Links:CanShowTooltip(link)
    if type(link) ~= "string" or Links.IsSecret(link) then return false end
    local linkType = link:match("^([^:]+):")
    return linkType ~= nil and TOOLTIP_LINK_TYPES[linkType] == true
end

-- Show the game tooltip for `link` anchored to `owner`. Returns true if shown.
function Links:ShowTooltip(owner, link)
    if not ChatterNatter:GetSetting("enableChatTooltips") then return false end
    if not self:CanShowTooltip(link) then return false end
    local ok = pcall(function()
        GameTooltip:SetOwner(owner or UIParent, "ANCHOR_CURSOR")
        GameTooltip:SetHyperlink(link)
        GameTooltip:Show()
    end)
    if not ok then GameTooltip:Hide() end
    return ok
end

--  Small shared helpers for text processors

Links.IsSecret = ChatterNatter.IsSecret

-- Length of the escape sequence starting at `i` (text:sub(i,i) == "|"), so
-- colour codes, links, textures and atlases can be skipped whole.
function Links.EscapeLength(text, i)
    local code = text:sub(i + 1, i + 1)
    local stopAt
    if code == "c" then
        if text:sub(i + 2, i + 2) == "n" then        -- |cnNAME:
            local colon = text:find(":", i + 3, true)
            return colon and (colon - i + 1) or 2
        end
        return 10                                    -- |cAARRGGBB
    elseif code == "H" then                          -- |H...|h label |h
        local first = text:find("|h", i + 2, true)
        local second = first and text:find("|h", first + 2, true)
        stopAt = second and (second + 1) or (first and first + 1)
    elseif code == "T" then stopAt = select(2, text:find("|t", i + 2, true))
    elseif code == "A" then stopAt = select(2, text:find("|a", i + 2, true))
    elseif code == "K" then stopAt = select(2, text:find("|k", i + 2, true))
    else
        return 2                                     -- |r, ||, others
    end
    return stopAt and (stopAt - i + 1) or 2
end

-- Rewrite only the plain-text parts of `text` (outside links, colour codes,
-- textures). `fn(plain)` returns the replacement for each plain run.
function Links.MapPlain(text, fn)
    if text == "" then return text end
    local i = text:find("|", 1, true)
    if not i then return (fn(text)) end
    local parts, plainStart, len = {}, 1, #text
    while i and i <= len do
        if i > plainStart then parts[#parts + 1] = fn(text:sub(plainStart, i - 1)) end
        local n = Links.EscapeLength(text, i)
        parts[#parts + 1] = text:sub(i, i + n - 1)
        plainStart = i + n
        i = text:find("|", plainStart, true)
    end
    if plainStart <= len then parts[#parts + 1] = fn(text:sub(plainStart)) end
    return table.concat(parts)
end

-- The originating chat event of the line being processed, when the display
-- engine knows it (Retail/Forever). nil on classic clients.
function Links.Context()
    local ctx = ChatterNatter.messageContext
    if ctx and type(ctx.args) == "table" then return ctx end
    return nil
end

-- Sender of the line: the event's author when known, otherwise the name in
-- the first player link ("|Hplayer:Name-Realm:...").
function Links.Sender(text)
    local ctx = Links.Context()
    local author = ctx and ctx.args[2]
    if author ~= nil and not Links.IsSecret(author) and type(author) == "string" and author ~= "" then
        return author
    end
    local name = text:match("|Hplayer:([^:|]+)")
    if name and name ~= "" then return name end
    return nil
end

-- A small copy box for one line of text (URL-style popup, our own frame).
local copyBox
function Links:ShowCopyBox(title, text)
    if not copyBox then
        local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
        local f = CreateFrame("Frame", "ChatterNatterLineCopy", UIParent, BD)
        f:SetSize(520, 96)
        f:SetPoint("CENTER", 0, 120)
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            f:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
            f:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
        end
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.title:SetPoint("TOPLEFT", 12, -10)
        f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.hint:SetPoint("BOTTOMLEFT", 12, 10)
        f.hint:SetText("Ctrl+C to copy, Esc to close")
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal)
        eb:SetPoint("TOPLEFT", 16, -32)
        eb:SetPoint("TOPRIGHT", -14, -32)
        eb:SetHeight(24)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnEnterPressed", function() f:Hide() end)
        -- Keep the text as given (typing would change what gets copied).
        eb:SetScript("OnTextChanged", function(self, userInput)
            if userInput and f.text then self:SetText(f.text); self:HighlightText() end
        end)
        f.editBox = eb
        tinsert(UISpecialFrames, "ChatterNatterLineCopy")
        copyBox = f
    end
    copyBox.text = text or ""
    copyBox.title:SetText(title or "Copy")
    copyBox.editBox:SetText(copyBox.text)
    copyBox:Show()
    if not InCombatLockdown() then pcall(copyBox.editBox.SetFocus, copyBox.editBox) end
    copyBox.editBox:HighlightText()
    pcall(copyBox.editBox.SetCursorPosition, copyBox.editBox, 0)
    copyBox.editBox:HighlightText()
end

-- Plain text of a chat line: links reduced to their label, colours and
-- textures removed.
function Links.PlainText(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("||", "\1")
    text = text:gsub("|H.-|h(.-)|h", "%1")
    text = text:gsub("|T.-|t", "")
    text = text:gsub("|A.-|a", "")
    text = text:gsub("|K.-|k", "?")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|cn[^:]*:", "")
    text = text:gsub("|r", "")
    text = text:gsub("(%d+)(%s*)|4([^:;|]*):([^;|]*);", function(n, sp, one, many)
        return n .. sp .. (tonumber(n) == 1 and one or many)
    end)
    text = text:gsub("|4[^:;|]*:([^;|]*);", "%1")
    text = text:gsub("|%a", "")
    text = text:gsub("|", "")
    text = text:gsub("\1", "|")
    return text
end

return Links
