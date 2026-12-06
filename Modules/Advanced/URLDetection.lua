local addonName, ChatterNatter = ...

local URLDetection = {}
ChatterNatter:RegisterModule("URLDetection", URLDetection)

local function IsInCombat()
    return ChatterNatter.Performance:IsInCombatLockdown()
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

function URLDetection:CreateClickableURL(url)
    return "|cff00ccff|Hurl:" .. url .. "|h[" .. url .. "]|h|r"
end

-- Match only the original plain text. Running gsub repeatedly on generated
-- links could match www/Discord/email text inside a link just inserted above.
local function ProcessPlain(self, text)
    if not text:find(".", 1, true) then return text end
    local parts, position = nil, 1
    while position <= #text do
        local first, last
        for _, pattern in ipairs(URL_PATTERNS) do
            local s, e = text:find(pattern, position)
            if s and (not first or s < first) then
                first, last = s, e
            end
        end
        if not first then break end
        parts = parts or {}
        parts[#parts + 1] = text:sub(position, first - 1)
        parts[#parts + 1] = self:CreateClickableURL(text:sub(first, last))
        position = last + 1
    end
    if not parts then return text end
    parts[#parts + 1] = text:sub(position)
    return table.concat(parts)
end

function URLDetection:ProcessURLs(text)
    if not text then return text end
    local safe = ChatterNatter.SafeText:ToString(text)
    if not safe then return text end
    text = safe
    if not text:find(".", 1, true) then return text end
    if not text:find("|H", 1, true) then return ProcessPlain(self, text) end

    local parts, position = {}, 1
    -- Link labels need not be bracketed (player/channel links, for example).
    for first, after in text:gmatch("()|H[^|]+|h.-|h()") do
        parts[#parts + 1] = ProcessPlain(self, text:sub(position, first - 1))
        parts[#parts + 1] = text:sub(first, after - 1)
        position = after
    end
    parts[#parts + 1] = ProcessPlain(self, text:sub(position))
    return table.concat(parts)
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
