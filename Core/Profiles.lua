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
    "systemMessageTemplates",
    "keywords",
    "chatFrameLayouts",
    "customSounds",
    "tabColors",
    "tabAlertsOff",
}

-- Settings that describe this character's state, not a preference:
-- never saved into or applied from a profile or share code.
local NOT_IN_PROFILES = { debug = true, tradeTab = true }

function Profiles:List()
    EnsureDB()
    local names = {}
    for name in pairs(ChatterNatterGlobalDB.profiles) do
        table.insert(names, name)
    end
    table.sort(names)
    return names
end

local function Snapshot()
    local snapshot = {
        savedAt = time(),
        version = ChatterNatter.version,
        settings = {},
        sections = {},
    }

    if ChatterNatter.defaults then
        for key in pairs(ChatterNatter.defaults) do
            local value = (not NOT_IN_PROFILES[key]) and ChatterNatter:GetSetting(key) or nil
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
    return snapshot
end

function Profiles:Save(name)
    EnsureDB()
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        return false, "Profile name is required."
    end

    ChatterNatterGlobalDB.profiles[name] = Snapshot()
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
            if not NOT_IN_PROFILES[key] then
                pcall(ChatterNatter.SetSetting, ChatterNatter, key, DeepCopy(value), scope)
            end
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
    -- Settings pages show the old values until rebuilt
    if ChatterNatter.UI and ChatterNatter.UI.InvalidatePages then
        pcall(ChatterNatter.UI.InvalidatePages, ChatterNatter.UI)
    end
    pcall(ChatterNatter.RefreshAll, ChatterNatter)
    return true
end

--  Share codes: export the current settings as one line of text, import one

-- The current settings as a share code (or a saved profile's, by name).
function Profiles:Export(name)
    EnsureDB()
    local snapshot
    if name and name ~= "" then
        snapshot = ChatterNatterGlobalDB.profiles[name]
        if not snapshot then return nil, "Profile not found." end
    else
        snapshot = Snapshot()
    end
    if not ChatterNatter.ShareCode then return nil, "Share codes are not available." end
    return ChatterNatter.ShareCode.Encode(snapshot)
end

-- Keep only what ChatterNatter knows, with the right types. Imported codes
-- come from other people: nothing unexpected gets through.
local function Clean(data)
    if type(data) ~= "table" then return nil end
    local clean = { savedAt = time(), version = ChatterNatter.version, settings = {}, sections = {} }
    local count = 0
    if type(data.settings) == "table" and ChatterNatter.defaults then
        for key, value in pairs(data.settings) do
            local default = ChatterNatter.defaults[key]
            if type(key) == "string" and default ~= nil and type(value) == type(default)
                and not NOT_IN_PROFILES[key] then
                clean.settings[key] = DeepCopy(value)
                count = count + 1
            end
        end
    end
    if type(data.sections) == "table" then
        for _, sectionKey in ipairs(PROFILE_SECTIONS) do
            if type(data.sections[sectionKey]) == "table" then
                clean.sections[sectionKey] = DeepCopy(data.sections[sectionKey])
                count = count + 1
            end
        end
    end
    if count == 0 then return nil end
    return clean
end

-- Read a share code. Saves it as profile `name` when given, otherwise
-- applies it straight away. Returns ok, error.
function Profiles:Import(code, name)
    EnsureDB()
    if not ChatterNatter.ShareCode then return false, "Share codes are not available." end
    local data, err = ChatterNatter.ShareCode.Decode(code)
    if not data then return false, err end
    local clean = Clean(data)
    if not clean then return false, "That code has no ChatterNatter settings in it." end

    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then name = "Imported" end
    ChatterNatterGlobalDB.profiles[name] = clean
    return self:Apply(name, "account")
end
