local addonName, ChatterNatter = ...

local URLDetection = {}
ChatterNatter:RegisterModule("URLDetection", URLDetection)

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

-- URL patterns for detection
local URL_PATTERNS = {
    -- More comprehensive URL patterns
    "https?://[%w%-%.]+%.%w+[%w%-%._%?%&%=%#%+%%%/~]*",  -- http/https URLs
    "www%.[%w%-%.]+%.%w+[%w%-%._%?%&%=%#%+%%%/~]*",      -- www URLs
    "ftp://[%w%-%.]+%.%w+[%w%-%._%?%&%=%#%+%%%/~]*",     -- FTP URLs
    "[%w%-%._%+]+@[%w%-%.]+%.%w+",                       -- Email addresses
    -- Common gaming/streaming platforms
    "twitch%.tv/[%w%-_]+",
    "youtube%.com/watch%?v=[%w%-_]+",
    "youtu%.be/[%w%-_]+",
    "discord%.gg/[%w%-_]+",
    "discord%.com/invite/[%w%-_]+",
}

function URLDetection:Initialize()
    self:RefreshAll()
end

function URLDetection:ProcessURLs(text)
    if not text then return text end
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.ToString then
        local safe = ChatterNatter.SafeText:ToString(text)
        if not safe then
            return text
        end
        text = safe
    end

    -- Don't process if the text contains WoW hyperlinks (item, achievement, spell, etc.)
    if text:find("|H") then
        -- Text contains WoW hyperlinks, only process URLs outside of hyperlinks
        local result = ""
        local lastPos = 1

        -- Find all WoW hyperlinks and preserve them
        for hyperlinkStart, hyperlinkEnd in text:gmatch("()|H[^|]+|h%[.-%]|h()") do
            -- Process text before the hyperlink
            local beforeHyperlink = text:sub(lastPos, hyperlinkStart - 1)
            for _, pattern in ipairs(URL_PATTERNS) do
                beforeHyperlink = beforeHyperlink:gsub(pattern, function(url)
                    return self:CreateClickableURL(url)
                end)
            end
            result = result .. beforeHyperlink

            -- Add the hyperlink unchanged
            result = result .. text:sub(hyperlinkStart, hyperlinkEnd - 1)
            lastPos = hyperlinkEnd
        end

        -- Process remaining text after last hyperlink
        local remaining = text:sub(lastPos)
        for _, pattern in ipairs(URL_PATTERNS) do
            remaining = remaining:gsub(pattern, function(url)
                return self:CreateClickableURL(url)
            end)
        end
        result = result .. remaining

        return result
    else
        -- No WoW hyperlinks, process normally
        local processedText = text
        for _, pattern in ipairs(URL_PATTERNS) do
            processedText = processedText:gsub(pattern, function(url)
                return self:CreateClickableURL(url)
            end)
        end
        return processedText
    end
end

function URLDetection:CreateClickableURL(url)
    -- Create a clickable link with color and underline
    local coloredURL = "|cff00ccff|Hurl:" .. url .. "|h[" .. url .. "]|h|r"
    return coloredURL
end

-- Hook hyperlink clicking properly
local function HookSetItemRef()
    -- Hook the SetItemRef function instead of overriding it
    hooksecurefunc("SetItemRef", function(link, text, button)
        if link and link:sub(1, 4) == "url:" then
            local url = link:sub(5)
            if url then
                URLDetection:HandleURLClick(url)
            end
        end
    end)
end

function URLDetection:HandleURLClick(url)
    -- Create a popup window for URL handling with an edit box
    local popup = StaticPopup_Show("CHATTERNATTER_URL_POPUP")
    if popup then
        popup.data = url
        -- Create edit box if it doesn't exist
        if not popup.editBox then
            local editBox = CreateFrame("EditBox", nil, popup, "InputBoxTemplate")
            editBox:SetSize(400, 20)
            editBox:SetPoint("TOP", popup.Text, "BOTTOM", 0, -10)
            editBox:SetAutoFocus(false)
            editBox:SetFontObject(ChatFontNormal)
            editBox:SetScript("OnEscapePressed", function(eb)
                eb:GetParent():Hide()
            end)
            popup.editBox = editBox
        end

        if IsInCombat() then
            popup.Text:SetText("URL detected. In combat: click the box, then press Ctrl+C:\n")
        else
            popup.Text:SetText("URL detected. Press Ctrl+C to copy:\n")
        end

        popup.editBox:SetText(url)
        pcall(popup.editBox.HighlightText, popup.editBox)
        if not IsInCombat() then
            pcall(popup.editBox.SetFocus, popup.editBox)
        end
    end
end

-- Create static popup for URL handling
StaticPopupDialogs["CHATTERNATTER_URL_POPUP"] = {
    text = "",
    button1 = "Close",
    OnAccept = function(self)
        -- Just close the dialog
        self:Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    hasEditBox = false, -- We'll create our own edit box
}

function URLDetection:RefreshAll()
    if ChatterNatter:GetSetting("enableURLDetection") then
        -- Register with central AddMessage processor system
        ChatterNatter:RegisterAddMessageProcessor("URLDetection", function(text)
            if ChatterNatter:GetSetting("enableURLDetection") then
                return URLDetection:ProcessURLs(text)
            end
            return text
        end, 20) -- Priority 20 = second (after channel abbreviations)
    else
        -- Unregister the processor when disabled
        ChatterNatter:UnregisterAddMessageProcessor("URLDetection")
    end
end

-- Hook SetItemRef when the module is loaded
HookSetItemRef()
