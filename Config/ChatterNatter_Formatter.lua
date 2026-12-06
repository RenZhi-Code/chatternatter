local addonName, addon = ...

addon.fontPathMap = {
    ["Friz Quadrata"] = "Fonts\\FRIZQT__.TTF",
    ["Arial Narrow"]  = "Fonts\\ARIALN.TTF",
    ["Roboto"]        = "Interface\\AddOns\\ChatterNatter\\fonts\\Roboto-Regular.ttf",
    ["Open Sans"]     = "Interface\\AddOns\\ChatterNatter\\fonts\\OpenSans-Regular.ttf",
    ["Montserrat"]    = "Interface\\AddOns\\ChatterNatter\\fonts\\Montserrat-Regular.ttf",
    ["Quazzi"]        = "Interface\\AddOns\\ChatterNatter\\fonts\\Quazii.ttf",
}

addon.shortTags = {
    Guild="G", Party="P", Raid="R", Instance="I",
    Whisper="W", Officer="O", Say="S", Yell="Y",
    General="Gen", Trade="T", LocalDefense="LD", LookingForGroup="LFG",
    Battleground="BG", Custom="C", WorldDefense="WD", Recruitment="Rec",
}

addon.tagColors = {
    Guild="|cff40ff40", Party="|cffaaaaff", Raid="|cffff7f7f", Instance="|cffff7f7f",
    Whisper="|cffffaaff", Officer="|cffffff88", Say="|cffffffff", Yell="|cffff0000",
    Loot="|cffff4444", Currency="|cffffff00", Money="|cff00ff00",
    General="|cffffcc00", Trade="|cffffb000", LocalDefense="|cffffcc00",
    LookingForGroup="|cffffcc00", Battleground="|cffffcc00", Custom="|cffffcc00",
    WorldDefense="|cffffcc00", Recruitment="|cffffcc00",
}

addon.DEFAULTS = {
    font            = "Friz Quadrata",
    fontSize        = 14,
    fontStyle       = "NONE",
    showTimestamps  = true,
    timestampFormat = "[%H:%M]",
    tagStyle        = "Default",
    opacity         = 30,
    inputBoxOnTop   = false,
}

function addon.StripColors(str)
    return str:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

function addon.SimplifyTag(tag)
    local cleanTag = addon.StripColors(tag)
    return cleanTag:match("^(%a+)") or cleanTag
end

function addon.ReplaceChannelTags(text)
    if type(text) ~= "string" then return text end
    if ChatterNatter and ChatterNatter.IsSecret(text) then
        return text
    end

    -- Use modular settings system if available, otherwise fallback to legacy
    local tagStyle
    if ChatterNatter and ChatterNatter.GetSetting then
        tagStyle = ChatterNatter:GetSetting("tagStyle")
    else
        local s = ChatterNatter_Settings or addon.DEFAULTS
        tagStyle = s.tagStyle
    end

    if not tagStyle or tagStyle == "Default" then
        return text
    end

    local result = text:gsub("()(%[)(%d*%.?%s*)([^%]]+)(%])", function(pos, left, num, tag, right)
        local original = left .. num .. tag .. right

        -- Never touch hyperlink display text (|h[Name]|h). Player names in
        -- chat/ping lines live here; recolouring them injected a colour code
        -- inside the link, which breaks rendering and hid the sender's name.
        -- Channel links (|Hchannel:...|h[2. Trade]|h) are still abbreviated.
        if pos > 2 and text:sub(pos - 2, pos - 1) == "|h" then
            local linkType = text:sub(1, pos - 1):match("|H(%a+):[^|]*|h$")
            if linkType ~= "channel" then
                return original
            end
        end

        if tag:find("|H") or tag:find("|A") or tag:find("|T") then
            return original
        end

        if tag:find("|c%x%x%x%x%x%x%x%x") and tag:find("|r") then
            return original
        end

        local tagKey = addon.SimplifyTag(tag)
        -- Only rewrite known channel tags, not arbitrary bracketed words.
        if not (addon.shortTags[tagKey] or addon.tagColors[tagKey]) then
            return original
        end
        local color = addon.tagColors[tagKey] or "|cffffffff"

        if tagStyle == "Short" then
            local short = addon.shortTags[tagKey] or tagKey
            return color .. "[" .. short .. "]|r"
        elseif tagStyle == "Normal" then
            local cleanTag = addon.StripColors(tag)
            return color .. "[" .. cleanTag .. "]|r"
        end
        return original
    end)
    return result
end

-- Strip color codes from inside player hyperlink display names.
-- WoW sometimes sends |Hplayer:...|h[|cffXXXXXXName|r]|h - the embedded color code
-- prevents WoW's hyperlink renderer from parsing the link, showing raw |Hplayer: text.
-- We clean it to |Hplayer:...|h[Name]|h so WoW renders it correctly.
function addon.SanitizePlayerLinks(text)
    if type(text) ~= "string" then return text end
    if ChatterNatter and ChatterNatter.IsSecret(text) then
        return text
    end
    return text:gsub("(|Hplayer:[^|]+|h)%[(.-)%](|h)", function(linkData, displayName, closeTag)
        local clean = displayName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        return linkData .. "[" .. clean .. "]" .. closeTag
    end)
end

function addon.HighlightPlayerNames(text)
    if type(text) ~= "string" then return text end
    if ChatterNatter and ChatterNatter.IsSecret(text) then
        return text
    end

    text = text:gsub("(|Hplayer:([^:]+):([%d%-]+):([%d]+):.-|h)(.-)(|h)", function(link, nameRealm, _, guid, displayText, close)
        local name = nameRealm:match("^([^-]+)")
        local color = "80c0ff"
        local _, class

        -- Patch 12+: guard the GUID/name lookups. A secret value here would
        -- otherwise be used as a table key in RAID_CLASS_COLORS, which throws
        -- "table index is secret". pcall keeps a failed lookup from breaking
        -- the whole message; the name simply falls back to the default colour.
        local isSecret = ChatterNatter and ChatterNatter.SafeText
            and ChatterNatter.SafeText.IsSecret

        if guid and guid ~= "" and GetPlayerInfoByGUID then
            if not (isSecret and ChatterNatter.SafeText:IsSecret(guid)) then
                local ok, _class = pcall(function() return select(2, GetPlayerInfoByGUID(guid)) end)
                if ok then class = _class end
            end
        end
        if not class and name and UnitClass then
            if not (isSecret and ChatterNatter.SafeText:IsSecret(name)) then
                local ok, _class = pcall(function() return select(2, UnitClass(name)) end)
                if ok then class = _class end
            end
        end

        if class and type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
            local colorStr = RAID_CLASS_COLORS[class].colorStr
            if type(colorStr) == "string" then
                color = colorStr:sub(3)
            end
        end
        return link .. "|cff" .. color .. displayText .. "|r" .. close
    end)
    return text
end
