local addonName, ChatterNatter = ...

-- AccountSettings - Simple account-wide settings
-- Architecture:
-- - ChatterNatterGlobalDB.settings: Account-wide settings
-- - ChatterNatterDB.characterOverrides: Per-character overrides
-- Priority: Character override > Account-wide > Defaults

local AccountSettings = {}
ChatterNatter.AccountSettings = AccountSettings

-- Settings that should NEVER sync account-wide (always character-specific)
local CHARACTER_ONLY_SETTINGS = {
    -- Add any character-specific settings here
}

-- Check if a setting should be character-only
local function IsCharacterOnlySetting(key)
    for _, settingKey in ipairs(CHARACTER_ONLY_SETTINGS) do
        if key == settingKey then
            return true
        end
    end
    return false
end

--- Initialize account settings
function AccountSettings:Initialize()
    -- Initialize global database
    ChatterNatterGlobalDB = ChatterNatterGlobalDB or {
        version = 1,
        settings = {}
    }

    -- Initialize character overrides
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end
    ChatterNatterDB.characterOverrides = ChatterNatterDB.characterOverrides or {}
end

--- Get a setting value
-- Priority: Character override > Account-wide > Defaults
function AccountSettings:GetSetting(key)
    -- Ensure databases are initialized
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end
    if not ChatterNatterGlobalDB then
        ChatterNatterGlobalDB = {
            version = 1,
            settings = {}
        }
    end

    -- Check if this is a character-only setting
    if IsCharacterOnlySetting(key) then
        return ChatterNatterDB[key]
    end

    -- Check for character-specific override
    if ChatterNatterDB.characterOverrides and ChatterNatterDB.characterOverrides[key] ~= nil then
        return ChatterNatterDB.characterOverrides[key]
    end

    -- Check account-wide setting
    if ChatterNatterGlobalDB.settings and ChatterNatterGlobalDB.settings[key] ~= nil then
        return ChatterNatterGlobalDB.settings[key]
    end

    -- Fallback to character database (backward compatibility)
    if ChatterNatterDB[key] ~= nil then
        return ChatterNatterDB[key]
    end

    -- Final fallback to defaults
    if ChatterNatter.defaults and ChatterNatter.defaults[key] ~= nil then
        return ChatterNatter.defaults[key]
    end

    return nil
end

--- Set a setting value
-- @param key The setting key
-- @param value The setting value
-- @param scope "account" (default) or "character"
function AccountSettings:SetSetting(key, value, scope)
    scope = scope or "account"

    -- Force character-only settings to character scope
    if IsCharacterOnlySetting(key) then
        scope = "character"
    end

    -- Ensure databases are initialized
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end
    if not ChatterNatterGlobalDB then
        ChatterNatterGlobalDB = {
            version = 1,
            settings = {}
        }
    end

    if scope == "character" then
        -- Set as character-specific override
        ChatterNatterDB.characterOverrides = ChatterNatterDB.characterOverrides or {}
        ChatterNatterDB.characterOverrides[key] = value
        ChatterNatterDB[key] = value
    elseif scope == "account" then
        -- Set account-wide
        ChatterNatterGlobalDB.settings = ChatterNatterGlobalDB.settings or {}
        ChatterNatterGlobalDB.settings[key] = value
        
        -- Remove character override if it exists
        if ChatterNatterDB.characterOverrides and ChatterNatterDB.characterOverrides[key] ~= nil then
            ChatterNatterDB.characterOverrides[key] = nil
        end
    end
end

--- Check if account-wide settings are enabled
function AccountSettings:IsAccountWideEnabled()
    if not ChatterNatterGlobalDB then
        return false
    end
    return ChatterNatterGlobalDB.accountWideEnabled ~= false
end

--- Toggle account-wide settings mode
-- @param enabled Boolean to enable/disable account-wide mode
function AccountSettings:ToggleAccountWideSettings(enabled)
    if not ChatterNatterGlobalDB then
        ChatterNatterGlobalDB = {
            version = 1,
            settings = {}
        }
    end
    ChatterNatterGlobalDB.accountWideEnabled = enabled
end

--- Migrate current character settings to account-wide
function AccountSettings:MigrateToAccountWide()
    if not ChatterNatterDB then
        return
    end
    
    if not ChatterNatterGlobalDB then
        ChatterNatterGlobalDB = {
            version = 1,
            settings = {}
        }
    end
    
    ChatterNatterGlobalDB.settings = ChatterNatterGlobalDB.settings or {}
    
    local migrated = 0
    for key, value in pairs(ChatterNatterDB) do
        if key ~= "characterOverrides" and key ~= "migrated" and not IsCharacterOnlySetting(key) then
            if type(value) ~= "table" and type(value) ~= "function" then
                ChatterNatterGlobalDB.settings[key] = value
                migrated = migrated + 1
            end
        end
    end
    
    ChatterNatterGlobalDB.accountWideEnabled = true
    print("|cff00ff00ChatterNatter|r: Migrated " .. migrated .. " settings to account-wide")
end

--- Reset all account-wide settings
function AccountSettings:ResetAccountWide()
    if ChatterNatterGlobalDB then
        ChatterNatterGlobalDB.settings = {}
        print("|cff00ff00ChatterNatter|r: Reset all account-wide settings")
    end
end

--- Reset all character-specific overrides
function AccountSettings:ResetCharacterOverrides()
    if ChatterNatterDB then
        ChatterNatterDB.characterOverrides = {}
        print("|cff00ff00ChatterNatter|r: Reset all character-specific overrides")
    end
end