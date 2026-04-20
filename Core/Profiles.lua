local addonName, ChatterNatter = ...

-- Account-wide settings profiles.

local Profiles = {}
ChatterNatter.Profiles = Profiles

local function DeepCopy(value, visited)
    if type(value) ~= "table" then
        return value
    end
    visited = visited or {}
    if visited[value] then
        return visited[value]
    end
    local copy = {}
    visited[value] = copy
    for k, v in pairs(value) do
        copy[DeepCopy(k, visited)] = DeepCopy(v, visited)
    end
    return copy
end

local function EnsureDB()
    ChatterNatterGlobalDB = ChatterNatterGlobalDB or { version = 1, settings = {} }
    ChatterNatterGlobalDB.profiles = ChatterNatterGlobalDB.profiles or {}
    ChatterNatterDB = ChatterNatterDB or {}
end

local PROFILE_SECTIONS = {
    "channelAbbreviations",
    "customAltMappings",
    "lootCurrencyPrefixes",
    "keywords",
    "chatFrameLayouts",
    "customSounds",
}

function Profiles:List()
    EnsureDB()
    local names = {}
    for name in pairs(ChatterNatterGlobalDB.profiles) do
        table.insert(names, name)
    end
    table.sort(names)
    return names
end

function Profiles:Save(name)
    EnsureDB()
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        return false, "Profile name is required."
    end

    local snapshot = {
        savedAt = time(),
        version = ChatterNatter.version,
        settings = {},
        sections = {},
    }

    if ChatterNatter.defaults then
        for key in pairs(ChatterNatter.defaults) do
            local value = ChatterNatter:GetSetting(key)
            if type(value) ~= "function" and type(value) ~= "userdata" and type(value) ~= "thread" then
                snapshot.settings[key] = DeepCopy(value)
            end
        end
    end

    for _, sectionKey in ipairs(PROFILE_SECTIONS) do
        local section = ChatterNatterDB[sectionKey]
        if type(section) == "table" then
            snapshot.sections[sectionKey] = DeepCopy(section)
        end
    end

    ChatterNatterGlobalDB.profiles[name] = snapshot
    ChatterNatterDB.activeProfile = name
    return true
end

function Profiles:Delete(name)
    EnsureDB()
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        return false, "Profile name is required."
    end
    if not ChatterNatterGlobalDB.profiles[name] then
        return false, "Profile not found."
    end
    ChatterNatterGlobalDB.profiles[name] = nil
    if ChatterNatterDB.activeProfile == name then
        ChatterNatterDB.activeProfile = nil
    end
    return true
end

function Profiles:Apply(name, scope)
    EnsureDB()
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        return false, "Profile name is required."
    end

    local profile = ChatterNatterGlobalDB.profiles[name]
    if not profile then
        return false, "Profile not found."
    end

    scope = scope or "account"

    if type(profile.settings) == "table" then
        for key, value in pairs(profile.settings) do
            pcall(ChatterNatter.SetSetting, ChatterNatter, key, DeepCopy(value), scope)
        end
    end

    if type(profile.sections) == "table" then
        for sectionKey, sectionValue in pairs(profile.sections) do
            if type(sectionValue) == "table" then
                ChatterNatterDB[sectionKey] = DeepCopy(sectionValue)
            end
        end
    end

    ChatterNatterDB.activeProfile = name
    pcall(ChatterNatter.RefreshAll, ChatterNatter)
    return true
end
