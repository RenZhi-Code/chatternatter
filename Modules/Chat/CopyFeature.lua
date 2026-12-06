local addonName, ChatterNatter = ...

-- Copy Feature Module (Simplified)
-- Implements the copy chat functionality via the micro bar button only.

local CopyFeature = {}

local function IsInCombat()
    return ChatterNatter.Performance:IsInCombatLockdown()
end

function CopyFeature:AfterCombat(workFunc)
    if not workFunc then return end

    if not IsInCombat() then
        local ok, err = pcall(workFunc)
        if not ok and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r CopyFeature after-combat error:", tostring(err))
        end
        return
    end

    if ChatterNatter and ChatterNatter.Performance and ChatterNatter.Performance.AfterCombat then
        ChatterNatter.Performance:AfterCombat(workFunc)
        return
    end

    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    eventFrame:SetScript("OnEvent", function(self, event)
        self:UnregisterEvent(event)
        local ok, err = pcall(workFunc)
        if not ok and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r CopyFeature after-combat error:", tostring(err))
        end
    end)
end

-- Initialize Copy Feature
function CopyFeature:Initialize()
    self:RefreshAll()
end

-- Register this module
ChatterNatter:RegisterModule("CopyFeature", CopyFeature)

-- Create the copy chat frame
function CopyFeature:CreateCopyChatFrame()
    if ChatterNatter.copyFrame then return end

    local FRAME_W, FRAME_H = 600, 440
    local frame = CreateFrame("Frame", "ChatterNatterCopyFrame", UIParent, "BackdropTemplate")
    frame:SetSize(FRAME_W, FRAME_H)
    frame:SetPoint("CENTER")
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    frame:SetBackdropColor(0, 0, 0, 1)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()

    frame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    frame:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ChatterNatter - Copy Chat")

    -- Footer line: combat hint, or "selected - press Ctrl+C" after Copy.
    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 20, 16)
    hint:SetText("|cffffd100In combat: click the box, then press Ctrl+C|r")
    hint:Hide()

    -- Fixed row under the title (never anchored to the hint, which hides).
    local searchLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("TOPLEFT", 20, -50)
    searchLabel:SetText("Find:")

    local searchBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    searchBox:SetSize(240, 20)
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 6, 0)
    searchBox:SetAutoFocus(false)

    local prevButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    prevButton:SetSize(54, 20)
    prevButton:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)
    prevButton:SetText("Prev")

    local nextButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    nextButton:SetSize(54, 20)
    nextButton:SetPoint("LEFT", prevButton, "RIGHT", 4, 0)
    nextButton:SetText("Next")

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", -4, -4)

    -- Text area: a dark inset panel below the Find row, above the footer.
    local textBg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    textBg:SetPoint("TOPLEFT", 16, -78)
    textBg:SetPoint("BOTTOMRIGHT", -16, 34)
    textBg:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    textBg:SetBackdropColor(0, 0, 0, 0.55)
    textBg:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", textBg, "TOPLEFT", 6, -6)
    scrollFrame:SetPoint("BOTTOMRIGHT", textBg, "BOTTOMRIGHT", -26, 6)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    -- The scroll frame has no resolved size yet (frame is hidden and not laid
    -- out), so GetWidth() returns 0 here. A zero-width multiline EditBox
    -- renders no text at all; use the known inner width and resync on resize.
    editBox:SetWidth(FRAME_W - 16 - 16 - 6 - 26)
    editBox:SetHeight(FRAME_H)
    editBox:SetAutoFocus(false)
    editBox:EnableMouse(true)
    if editBox.SetMaxLetters then editBox:SetMaxLetters(0) end -- 0 = unlimited
    if editBox.SetMaxBytes then editBox:SetMaxBytes(0) end
    editBox:SetTextColor(1, 1, 1, 1)
    editBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    scrollFrame:SetScrollChild(editBox)
    scrollFrame:SetScript("OnSizeChanged", function(self, w)
        if w and w > 0 then editBox:SetWidth(w) end
    end)
    -- Clicking empty space below the text should still focus the box
    scrollFrame:EnableMouse(true)
    scrollFrame:SetScript("OnMouseDown", function()
        pcall(editBox.SetFocus, editBox)
    end)

    -- Smart text selection
    -- Double-click: select word, Triple-click: select line
    local clicks = {0, 0, 0}
    editBox:HookScript("OnMouseDown", function(self)
        local clickTime = GetTime()

        if clickTime - clicks[#clicks] < 0.5 then
            local pattern = "[%s%p]" -- Whitespace or punctuation
            local cursorPosition = self:GetCursorPosition()
            local text = self:GetText()

            -- Triple-click: select entire line
            if clicks[#clicks] - clicks[#clicks - 1] < 0.5 then
                pattern = "\n"
            end

            -- Adjust cursor if on separator
            if text:sub(cursorPosition + 1, cursorPosition + 1):match(pattern) then
                if cursorPosition > 0 then
                    cursorPosition = cursorPosition - 1
                else
                    cursorPosition = cursorPosition + 1
                end
            end

            -- Find word/line boundaries
            local startPos = cursorPosition
            local endPos = cursorPosition

            -- Search backward for start
            while startPos > 0 and not text:sub(startPos, startPos):match(pattern) do
                startPos = startPos - 1
            end

            -- Search forward for end
            while endPos < #text and not text:sub(endPos + 1, endPos + 1):match(pattern) do
                endPos = endPos + 1
            end

            -- Highlight the selection
            C_Timer.After(0, function()
                self:HighlightText(startPos, endPos)
            end)
        end

        -- Track click times
        table.insert(clicks, clickTime)
        if #clicks > 3 then
            table.remove(clicks, 1)
        end
    end)

    local copyButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    copyButton:SetPoint("TOPRIGHT", -40, -15)
    copyButton:SetSize(80, 22)
    copyButton:SetText("Copy")
    copyButton:SetText("Select All")
    copyButton:SetWidth(96)
    copyButton:SetScript("OnClick", function()
        if editBox:GetText() and editBox:GetText() ~= "" then
            pcall(editBox.HighlightText, editBox)
            if not IsInCombat() then
                pcall(editBox.SetFocus, editBox)
                hint:SetText("|cff33ff99All text selected - press Ctrl+C to copy|r")
            else
                hint:SetText("|cffffd100In combat: click the box, then press Ctrl+C|r")
            end
            hint:Show()
        end
    end)

    local function Trim(s)
        return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
    end

    local function HighlightMatch(startIndex, endIndex)
        frame._lastMatchStart = startIndex
        frame._lastMatchEnd = endIndex

        -- EditBox cursor APIs are 0-based, string.find is 1-based.
        local start0 = math.max(0, (startIndex or 1) - 1)
        local end0 = math.max(start0, endIndex or startIndex or 1)

        pcall(editBox.SetCursorPosition, editBox, end0)
        pcall(editBox.HighlightText, editBox, start0, end0)
    end

    local function FindNext(direction)
        local needle = Trim(searchBox:GetText())
        if needle == "" then return end

        local haystack = editBox:GetText() or ""
        if haystack == "" then return end

        local haystackLower = haystack:lower()
        local needleLower = needle:lower()

        direction = direction or 1

        if direction >= 0 then
            local startAt = (frame._lastMatchEnd and (frame._lastMatchEnd + 1)) or 1
            local s, e = haystackLower:find(needleLower, startAt, true)
            if not s then
                s, e = haystackLower:find(needleLower, 1, true)
            end
            if s and e then
                HighlightMatch(s, e)
            end
            return
        end

        local limit = (frame._lastMatchStart and (frame._lastMatchStart - 1)) or #haystackLower
        if limit < 1 then limit = #haystackLower end

        local lastS, lastE
        local pos = 1
        while true do
            local s, e = haystackLower:find(needleLower, pos, true)
            if not s or s > limit then break end
            lastS, lastE = s, e
            pos = s + 1
        end

        if not lastS then
            pos = 1
            while true do
                local s, e = haystackLower:find(needleLower, pos, true)
                if not s then break end
                lastS, lastE = s, e
                pos = s + 1
            end
        end

        if lastS and lastE then
            HighlightMatch(lastS, lastE)
        end
    end

    searchBox:SetScript("OnEnterPressed", function()
        FindNext(1)
        if not IsInCombat() then
            pcall(editBox.SetFocus, editBox)
        end
    end)

    prevButton:SetScript("OnClick", function() FindNext(-1) end)
    nextButton:SetScript("OnClick", function() FindNext(1) end)

    frame:SetScript("OnShow", function()
        frame._lastMatchStart = nil
        frame._lastMatchEnd = nil
    end)

    frame.editBox = editBox
    frame.scrollFrame = scrollFrame
    frame.combatHint = hint
    frame.searchBox = searchBox
    ChatterNatter.copyFrame = frame
end

-- Strip color codes and hyperlink markup from a chat message string
local function CleanupHyperlinks(text)
    if not text then return "" end

    local substitutions = {
        {"%f[|]|K.-%f[|]|k", "???"}, -- Encrypted text
        {"%f[|]|W.-%f[|]|w", "???"}, -- Whisper target
        {"%f[|]|T.-%f[|]|t", ""}, -- Textures (icons) are left out
        {"%f[|]|A:Professions%-ChatIcon%-Quality%-Tier(%d):.-%f[|]|a", "%1*"}, -- Profession quality
        {"%f[|]|A.-%f[|]|a", "???"}, -- Atlas textures
        {"%f[|]|H.-%f[|]|h(.-)%f[|]|h", "%1"} -- Hyperlinks (extract visible text)
    }

    for _, pattern in ipairs(substitutions) do
        text = text:gsub(pattern[1], pattern[2])
    end

    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|C%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|H.-|h", "")
    text = text:gsub("|h", "")
    text = text:gsub("|n", "\n")
    text = text:gsub("|t", "\t")

    return text
end

-- Get the text content of a chat frame
function CopyFeature:GetChatText(frame)
    local text = ""

    -- Retail/Forever with the display engine: copy exactly what is on screen
    -- (our layer, already abbreviated and timestamped). Protected lines are
    -- skipped.
    local engine = ChatterNatter.DisplayEngine
    if frame and engine and engine.GetDisplayedLines then
        local lines = engine:GetDisplayedLines(frame)
        -- An empty layer (not filled yet) falls through instead of showing
        -- "no messages".
        if lines and #lines > 0 then
            for i = 1, #lines do
                lines[i] = CleanupHyperlinks(lines[i])
            end
            return table.concat(lines, "\n")
        end
    end

    -- ChatterNatter's message log, with timestamps when chat shows them
    -- ("Include timestamps when copying" can strip them afterwards).
    if ChatterNatter.MessageStorage and ChatterNatter:GetSetting("storeMessages") then
        local withStamps = ChatterNatter:GetSetting("showTimestamps") ~= false
        text = ChatterNatter.MessageStorage:GetMessageText(frame, 500, withStamps)
        if text and text ~= "" then
            return text
        end
    end

    local isSecret = ChatterNatter.SafeText and function(v) return ChatterNatter.SafeText:IsSecret(v) end
        or function() return false end

    if frame then
        local hasGetNumMessages = false
        local hasGetMessageInfo = false
        if ChatterNatter.VersionCompat then
            hasGetNumMessages = ChatterNatter.VersionCompat:HasFeature("hasGetNumMessages")
            hasGetMessageInfo = ChatterNatter.VersionCompat:HasFeature("hasGetMessageInfo")
        else
            hasGetNumMessages = (frame.GetNumMessages ~= nil)
            hasGetMessageInfo = (frame.GetMessageInfo ~= nil)
        end

        if hasGetNumMessages and hasGetMessageInfo then
            local success, numMessages = pcall(function() return frame:GetNumMessages() end)
            if success and numMessages and numMessages > 0 then
                local out = {}
                for i = 1, numMessages do
                    local msgSuccess, msg = pcall(function() return frame:GetMessageInfo(i) end)
                    -- Protected (secret) lines cannot be read as text: skip.
                    if msgSuccess and msg and not isSecret(msg) and type(msg) == "string" then
                        out[#out + 1] = CleanupHyperlinks(msg)
                    end
                end
                text = table.concat(out, "\n")
            end
        end
    end

    return text
end

-- Make text safe for an EditBox: any leftover/malformed escape sequence
-- ("|x...") can stop the whole box from rendering, so strip every escape
-- code that survived CleanupHyperlinks while keeping typed pipes ("||").
local function SanitizeForEditBox(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("||", "\1")      -- protect literal (escaped) pipes
    -- Grammar codes Blizzard's text renders itself:
    --   "|4day:days;" picks singular/plural from the number before it
    --   ("0 |4day:days;" -> "0 days"), "|1a;an;" picks by the next word.
    text = text:gsub("(%d+)(%s*)|4([^:;|]*):([^;|]*);", function(n, sp, one, many)
        return n .. sp .. (tonumber(n) == 1 and one or many)
    end)
    text = text:gsub("|4[^:;|]*:([^;|]*);", "%1")
    text = text:gsub("|1([^;|]*);([^;|]*);", "%2")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|C%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|%a", "")        -- any other single-letter code
    text = text:gsub("|", "")          -- lone pipes
    text = text:gsub("\1", "||")
    return text
end

-- Lua pattern matching a timestamp written with the chosen strftime format,
-- e.g. "[%H:%M]" -> "%[%d%d:%d%d%]".
local STAMP_CODES = {
    H = "%d%d", M = "%d%d", S = "%d%d", I = "%d%d", p = "[AaPp][Mm]",
    X = "%d%d:%d%d:%d%d", R = "%d%d:%d%d", T = "%d%d:%d%d:%d%d",
}
local function StampPattern(fmt)
    local out, i = {}, 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" and i < #fmt then
            local code = fmt:sub(i + 1, i + 1)
            out[#out + 1] = STAMP_CODES[code] or ".-"
            i = i + 2
        else
            if c:match("[%^%$%(%)%%%.%[%]%*%+%-%?]") then c = "%" .. c end
            out[#out + 1] = c
            i = i + 1
        end
    end
    return "^" .. table.concat(out) .. "%s*"
end

-- Remove ChatterNatter's timestamp from the start of every line.
local function StripTimestamps(text)
    local fmt = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]"
    local ok, pattern = pcall(StampPattern, fmt)
    if not ok then return text end
    local lines = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = (line:gsub(pattern, "", 1))
    end
    return table.concat(lines, "\n")
end

local function Debug(...)
    if ChatterNatter:GetSetting("debug") then
        print("|cff33ff99ChatterNatter Copy:|r", ...)
    end
end

-- Open the copy dialog populated with text from the given chat frame
function CopyFeature:OpenForFrame(chatFrame)
    if not ChatterNatter:GetSetting("useCopyFeature") then return end
    if not chatFrame then return end

    if not ChatterNatter.copyFrame then
        self:CreateCopyChatFrame()
    end
    local cframe = ChatterNatter.copyFrame
    if not cframe then return end
    local editBox = cframe.editBox

    local ok, text = pcall(self.GetChatText, self, chatFrame)
    if not ok then
        Debug("GetChatText error:", tostring(text))
        text = nil
    end
    text = SanitizeForEditBox(text)
    if ChatterNatter:GetSetting("copyIncludeTimestamps") == false then
        local okStrip, stripped = pcall(StripTimestamps, text)
        if okStrip and type(stripped) == "string" then text = stripped end
    end
    local hasText = text:find("%S") ~= nil
    if not hasText then
        text = "No chat messages found in this window.\n\nThis may happen if:\n- The chat window is empty\n- Message storage is disabled\n- The chat frame hasn't received any messages yet"
    end
    Debug("frame", chatFrame:GetName() or "?", "chars", #text, "hasText", tostring(hasText))

    -- Show first so the scroll frame has a real size, then fit the box to it.
    cframe:Show()
    local w = cframe.scrollFrame and cframe.scrollFrame:GetWidth() or 0
    if w and w > 0 then editBox:SetWidth(w) end

    editBox:SetText(text)
    pcall(editBox.SetCursorPosition, editBox, 0)
    if cframe.scrollFrame then
        pcall(cframe.scrollFrame.SetVerticalScroll, cframe.scrollFrame, 0)
    end

    if cframe.combatHint then
        if hasText and IsInCombat() then
            cframe.combatHint:SetText("|cffffd100In combat: click the box, then press Ctrl+C|r")
            cframe.combatHint:Show()
        elseif hasText then
            cframe.combatHint:SetText("|cffaaaaaaSelect text with the mouse, or click Select All, then Ctrl+C|r")
            cframe.combatHint:Show()
        else
            cframe.combatHint:Hide()
        end
    end

    -- No select-all on open: a fully highlighted box is hard to read.
    -- Focus it (out of combat) so a mouse selection + Ctrl+C just works.
    if hasText and not IsInCombat() then
        pcall(editBox.SetFocus, editBox)
        pcall(editBox.HighlightText, editBox, 0, 0)
    end
end

-- Refresh (called when settings change)
function CopyFeature:RefreshAll()
    if IsInCombat() then
        if self._pendingRefreshAll then return end
        self._pendingRefreshAll = true
        self:AfterCombat(function()
            self._pendingRefreshAll = nil
            self:RefreshAll()
        end)
        return
    end

    local enabled = ChatterNatter:GetSetting("useCopyFeature")

    -- Show/hide the per-frame copy buttons (created by MinimalistMode)
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and ChatterNatter.GetMark(cf, "_cnCopyBtn") then
            if enabled then ChatterNatter.GetMark(cf, "_cnCopyBtn"):Show() else ChatterNatter.GetMark(cf, "_cnCopyBtn"):Hide() end
        end
    end

    if enabled then
        self:CreateCopyChatFrame()
    else
        if ChatterNatter.copyFrame then
            ChatterNatter.copyFrame:Hide()
        end
    end
end
