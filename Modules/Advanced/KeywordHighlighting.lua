local addonName, ChatterNatter = ...

local KeywordHighlighting = {}
ChatterNatter:RegisterModule("KeywordHighlighting", KeywordHighlighting)

-- Weak keys let removed/replaced keyword settings be collected. Check the
-- values as well: the colour picker edits settings without refreshing us.
local compiledKeywords = setmetatable({}, { __mode = "k" })

local function CompileKeyword(info)
    local color = info.color
    local r = color and type(color[1]) == "number" and color[1] or 1
    local g = color and type(color[2]) == "number" and color[2] or 1
    local b = color and type(color[3]) == "number" and color[3] or 1
    local cached = compiledKeywords[info]
    if cached and cached.text == info.text and cached.r == r and cached.g == g and cached.b == b then
        return cached
    end
    local parts = {}
    for i = 1, #info.text do
        local char = info.text:sub(i, i)
        parts[i] = char:match("%a") and ("[" .. char:lower() .. char:upper() .. "]")
            or char:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    end
    local colorStr = string.format("|cff%02x%02x%02x",
        math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
    cached = {
        text = info.text, r = r, g = g, b = b,
        pattern = "%f[%w](" .. table.concat(parts) .. ")%f[%W]",
        replacement = colorStr .. "%1|r",
    }
    compiledKeywords[info] = cached
    return cached
end

-- Flag to suppress sounds during history restoration
KeywordHighlighting.suppressSounds = false

function KeywordHighlighting:Initialize()
    self:RefreshAll()
end

function KeywordHighlighting:LoadKeywords()
    ChatterNatterDB.keywords = ChatterNatterDB.keywords or {}

    -- Always include player name
    local playerName = UnitName("player")
    if playerName then
        ChatterNatterDB.keywords[playerName:lower()] = {
            text = playerName,
            color = {1, 1, 0, 1}, -- Yellow
            sound = true
        }
    end

    -- Add some common keywords if none exist
    if not ChatterNatterDB.keywords or not next(ChatterNatterDB.keywords) then
        self:AddDefaultKeywords()
    end
end

function KeywordHighlighting:AddDefaultKeywords()
    local defaults = {
        {text = "guild", color = {0, 1, 0, 1}}, -- Green
        {text = "raid", color = {1, 0.5, 0, 1}}, -- Orange
        {text = "help", color = {1, 0, 0, 1}}, -- Red
    }

    for _, keyword in ipairs(defaults) do
        if not ChatterNatterDB.keywords then
            ChatterNatterDB.keywords = {}
        end
        ChatterNatterDB.keywords[keyword.text:lower()] = keyword
    end
end

function KeywordHighlighting:ProcessKeywords(text)
    if not text or not ChatterNatterDB.keywords then return text end
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.ToString then
        local safe = ChatterNatter.SafeText:ToString(text)
        if not safe then
            return text
        end
        text = safe
    end

    -- Protect hyperlinks from keyword replacement by substituting them with placeholders.
    -- Without this, keyword patterns match inside |Hplayer:Name-Realm:...|h link data,
    -- inserting color codes that break WoW's hyperlink parser.
    local protected
    local processedText = text
    if text:find("|H", 1, true) then
        protected = {}
        processedText = text:gsub("(|H[^|]+|h.-|h)", function(link)
            local idx = #protected + 1
            protected[idx] = link
            return "\0LINK" .. idx .. "\0"
        end)
    end

    for keyword, info in pairs(ChatterNatterDB.keywords) do
        if info and info.text then
            local compiled = CompileKeyword(info)
            local matches
            processedText, matches = processedText:gsub(compiled.pattern, compiled.replacement)
            if matches > 0 and info.sound and not KeywordHighlighting.suppressSounds
                and keyword == (UnitName("player") or ""):lower() then
                PlaySound(SOUNDKIT.TELL_MESSAGE)
            end
        end
    end

    -- Restore protected hyperlinks
    if protected then
        processedText = processedText:gsub("\0LINK(%d+)\0", function(idx)
            return protected[tonumber(idx)] or ""
        end)
    end

    return processedText
end

function KeywordHighlighting:AddKeyword(text, color, sound)
    if not text or text == "" then return false end

    ChatterNatterDB.keywords = ChatterNatterDB.keywords or {}
    ChatterNatterDB.keywords[text:lower()] = {
        text = text,
        color = color or {1, 1, 0, 1}, -- Default yellow
        sound = sound or false
    }

    print("ChatterNatter: Added keyword '" .. text .. "'")
    return true
end

function KeywordHighlighting:RemoveKeyword(text)
    if not text or not ChatterNatterDB.keywords then return false end

    local key = text:lower()
    if ChatterNatterDB.keywords[key] then
        ChatterNatterDB.keywords[key] = nil
        print("ChatterNatter: Removed keyword '" .. text .. "'")
        return true
    end

    return false
end

function KeywordHighlighting:ListKeywords()
    if not ChatterNatterDB.keywords then
        print("ChatterNatter: No keywords configured")
        return
    end

    print("ChatterNatter: Current keywords:")
    for _, info in pairs(ChatterNatterDB.keywords) do
        if info and info.text then
            local soundStr = (info.sound == true) and " (with sound)" or ""
            print("  - " .. info.text .. soundStr)
        end
    end
end

function KeywordHighlighting:RefreshAll()
    if ChatterNatter:GetSetting("enableKeywordHighlighting") then
        self:LoadKeywords()
        -- Priority 8 = runs BEFORE channel abbreviations (10) which add color codes
        -- that break word boundary matching
        ChatterNatter:RegisterAddMessageProcessor("KeywordHighlighting", function(text)
            if ChatterNatter:GetSetting("enableKeywordHighlighting") then
                return KeywordHighlighting:ProcessKeywords(text)
            end
            return text
        end, 8)
    else
        -- Unregister the processor when disabled
        ChatterNatter:UnregisterAddMessageProcessor("KeywordHighlighting")
    end
end

function KeywordHighlighting:Disable()
    ChatterNatter:UnregisterAddMessageProcessor("KeywordHighlighting")
end

-- Slash commands for keyword management
SLASH_CNKEYWORD1 = "/cnkeyword"
SLASH_CNKEYWORD2 = "/keyword"
SlashCmdList["CNKEYWORD"] = function(msg)
    local command, text = msg:match("^(%S*)%s*(.*)")

    if command == "add" then
        if KeywordHighlighting:AddKeyword(text) then
            -- Refresh to apply changes
            KeywordHighlighting:RefreshAll()
        end
    elseif command == "remove" or command == "delete" then
        KeywordHighlighting:RemoveKeyword(text)
    elseif command == "list" then
        KeywordHighlighting:ListKeywords()
    else
        print("ChatterNatter Keyword Commands:")
        print("/keyword add <text> - Add a keyword to highlight")
        print("/keyword remove <text> - Remove a keyword")
        print("/keyword list - List all keywords")
    end
end
