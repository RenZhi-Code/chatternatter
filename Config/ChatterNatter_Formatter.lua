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
    
    return text:gsub("^(|cffffff00%[%d+%. .-%]|r%s)(%[)(%d*%.?%s*)([^%]]+)(%])", function(timestamp, left, num, tag, right)
        return timestamp .. left .. num .. tag .. right
    end):gsub("(%[)(%d*%.?%s*)([^%]]+)(%])", function(left, num, tag, right)
        if tag:find("|Hplayer:") then
            return left .. num .. tag .. right
        end
        
        if tag:find("|c%x%x%x%x%x%x%x%x") and tag:find("|r") then
            return left .. num .. tag .. right
        end
        
        local tagKey = addon.SimplifyTag(tag)
        local color = addon.tagColors[tagKey] or "|cffffffff"
        
        if tagStyle == "Short" then
            local short = addon.shortTags[tagKey] or tagKey
            return color .. "[" .. short .. "]|r"
        elseif tagStyle == "Normal" then
            local cleanTag = addon.StripColors(tag)
            return color .. "[" .. cleanTag .. "]|r"
        end
        return left .. num .. tag .. right
    end)
end

-- Strip color codes from inside player hyperlink display names.
-- WoW sometimes sends |Hplayer:...|h[|cffXXXXXXName|r]|h — the embedded color code
-- prevents WoW's hyperlink renderer from parsing the link, showing raw |Hplayer: text.
-- We clean it to |Hplayer:...|h[Name]|h so WoW renders it correctly.
function addon.SanitizePlayerLinks(text)
    return text:gsub("(|Hplayer:[^|]+|h)%[(.-)%](|h)", function(linkData, displayName, closeTag)
        local clean = displayName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        return linkData .. "[" .. clean .. "]" .. closeTag
    end)
end

function addon.HighlightPlayerNames(text)
    text = text:gsub("(|Hplayer:([^:]+):([%d%-]+):([%d]+):.-|h)(.-)(|h)", function(link, nameRealm, _, guid, displayText, close)
        local name = nameRealm:match("^([^-]+)")
        local color = "80c0ff"
        local _, class
        if guid and guid ~= "" then _, class = GetPlayerInfoByGUID(guid) end
        if not class and name then _, class = UnitClass(name) end
        if class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
            color = RAID_CLASS_COLORS[class].colorStr:sub(3)
        end
        return link .. "|cff" .. color .. displayText .. "|r" .. close
    end)
    return text
end


