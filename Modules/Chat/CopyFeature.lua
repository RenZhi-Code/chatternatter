local addonName, ChatterNatter = ...

--- Copy Feature Module (Simplified)
-- Implements the copy chat functionality via the micro bar button only.

local CopyFeature = {}

local function IsInCombat()
    if ChatterNatter and ChatterNatter.Performance and ChatterNatter.Performance.IsInCombatLockdown then
        return ChatterNatter.Performance:IsInCombatLockdown()
    end
    if InCombatLockdown then
        return InCombatLockdown()
    end
    if UnitAffectingCombat then
        return UnitAffectingCombat("player") or false
    end
    return false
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

--- Initialize Copy Feature
function CopyFeature:Initialize()
    self:RefreshAll()
end

--- Register this module
ChatterNatter:RegisterModule("CopyFeature", CopyFeature)

--- Create the copy chat frame
function CopyFeature:CreateCopyChatFrame()
    if ChatterNatter.copyFrame then return end

    local frame = CreateFrame("Frame", "ChatterNatterCopyFrame", UIParent, "BackdropTemplate")
    frame:SetSize(500, 400)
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

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    hint:SetText("|cffffd100In combat: click the box, then press Ctrl+C|r")
    hint:Hide()

    local searchLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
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

    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 16, -60)
    scrollFrame:SetPoint("BOTTOMRIGHT", -36, 16)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(scrollFrame:GetWidth())
    editBox:SetHeight(400)
    editBox:SetAutoFocus(false)
    editBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    scrollFrame:SetScrollChild(editBox)

    -- Smart text selection
    -- Double-click: select word, Triple-click: select line
    local clicks = {0, 0, 0}
    editBox:HookScript("OnMouseDown", function(self)
        local clickTime = GetTime()

        -- Check if this is a multi-click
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
    copyButton:SetScript("OnClick", function()
        if editBox:GetText() and editBox:GetText() ~= "" then
            pcall(editBox.HighlightText, editBox)
            if not IsInCombat() then
                pcall(editBox.SetFocus, editBox)
            end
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
    frame.combatHint = hint
    frame.searchBox = searchBox
    ChatterNatter.copyFrame = frame
end

--- Strip color codes and hyperlink markup from a chat message string
local function CleanupHyperlinks(text)
    if not text then return "" end

    local substitutions = {
        {"%f[|]|K.-%f[|]|k", "???"}, -- Encrypted text
        {"%f[|]|W.-%f[|]|w", "???"}, -- Whisper target
        {"%f[|]|T.-%f[|]|t", "???"}, -- Textures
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

--- Get the text content of a chat frame
function CopyFeature:GetChatText(frame)
    local text = ""

    -- First, try using MessageStorage if available and enabled
    if ChatterNatter.MessageStorage and ChatterNatter:GetSetting("storeMessages") then
        text = ChatterNatter.MessageStorage:GetMessageText(frame, 500, false)
        if text and text ~= "" then
            return text
        end
    end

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
                for i = 1, numMessages do
                    local msgSuccess, msg = pcall(function() return frame:GetMessageInfo(i) end)
                    if msgSuccess and msg then
                        msg = CleanupHyperlinks(msg)
                        text = text .. msg .. "\n"
                    end
                end
            end
        end
    end

    return text
end

--- Open the copy dialog populated with text from the given chat frame
function CopyFeature:OpenForFrame(chatFrame)
    if not ChatterNatter:GetSetting("useCopyFeature") then return end
    if not chatFrame then return end

    if not ChatterNatter.copyFrame then
        self:CreateCopyChatFrame()
    end
    if not ChatterNatter.copyFrame then return end

    local text = self:GetChatText(chatFrame)
    if text and text ~= "" and text ~= "\n" then
        ChatterNatter.copyFrame.editBox:SetText(text)
        ChatterNatter.copyFrame:Show()
        if ChatterNatter.copyFrame.combatHint then
            if IsInCombat() then
                ChatterNatter.copyFrame.combatHint:Show()
            else
                ChatterNatter.copyFrame.combatHint:Hide()
            end
        end
        pcall(ChatterNatter.copyFrame.editBox.HighlightText, ChatterNatter.copyFrame.editBox)
        if not IsInCombat() then
            pcall(ChatterNatter.copyFrame.editBox.SetFocus, ChatterNatter.copyFrame.editBox)
        end
    else
        if ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Copy: No text found for " .. (chatFrame:GetName() or "unknown frame"))
        end
        ChatterNatter.copyFrame.editBox:SetText("No chat messages found in this window.\n\nThis may happen if:\n- The chat window is empty\n- Message storage is disabled\n- The chat frame hasn't received any messages yet")
        ChatterNatter.copyFrame:Show()
        if ChatterNatter.copyFrame.combatHint then
            ChatterNatter.copyFrame.combatHint:Hide()
        end
    end
end

--- Refresh (called when settings change)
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
        if cf and cf._cnCopyBtn then
            if enabled then cf._cnCopyBtn:Show() else cf._cnCopyBtn:Hide() end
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
