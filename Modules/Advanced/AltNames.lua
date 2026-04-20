local addonName, ChatterNatter = ...

local AltNames = {}
ChatterNatter:RegisterModule("AltNames", AltNames)

-- Store alt name mappings
AltNames.altMappings = {}

-- Store custom user-defined alt mappings
-- These take priority over guild note scanning
AltNames.customMappings = {}

-- Throttle scanning to prevent spam
AltNames.lastScanTime = 0
AltNames.lastScanCount = 0
AltNames.scanThrottle = 10 -- Minimum seconds between scans

function AltNames:Initialize()
    -- Load custom mappings from DB
    self:LoadCustomMappings()
    self:RefreshAll()
end

function AltNames:LoadCustomMappings()
    if ChatterNatterDB and ChatterNatterDB.customAltMappings then
        self.customMappings = ChatterNatterDB.customAltMappings
    else
        self.customMappings = {}
    end
end

function AltNames:SaveCustomMappings()
    if not ChatterNatterDB then
        ChatterNatterDB = {}
    end
    ChatterNatterDB.customAltMappings = self.customMappings
end

function AltNames:AddCustomMapping(altName, mainName)
    if not altName or not mainName or altName == "" or mainName == "" then
        print("ChatterNatter: Invalid alt/main name provided")
        return false
    end

    -- Normalize names
    altName = altName:lower()
    mainName = mainName:gsub("^%l", string.upper) -- Capitalize first letter

    self.customMappings[altName] = mainName
    self:SaveCustomMappings()

    print("ChatterNatter: Added alt mapping: " .. altName .. " -> " .. mainName)
    return true
end

function AltNames:RemoveCustomMapping(altName)
    if not altName or altName == "" then return false end

    altName = altName:lower()
    if self.customMappings[altName] then
        self.customMappings[altName] = nil
        self:SaveCustomMappings()
        print("ChatterNatter: Removed alt mapping for " .. altName)
        return true
    else
        print("ChatterNatter: No custom mapping found for " .. altName)
        return false
    end
end

function AltNames:ListCustomMappings()
    print("=== ChatterNatter Custom Alt Mappings ===")
    local count = 0
    for alt, main in pairs(self.customMappings) do
        print("  " .. alt .. " -> " .. main)
        count = count + 1
    end
    if count == 0 then
        print("  No custom mappings defined")
    else
        print("Total: " .. count .. " custom mappings")
    end
end

function AltNames:ScanGuildRoster(silent)
    if not IsInGuild() then return end
    
    -- Throttle scans to prevent spam
    local currentTime = GetTime() or time() or 0
    if not silent and self.lastScanTime > 0 and (currentTime - self.lastScanTime) < self.scanThrottle then
        return -- Skip scan if too soon
    end
    
    -- Request fresh guild roster data
    if C_GuildInfo and C_GuildInfo.GuildRoster then
        C_GuildInfo.GuildRoster()
    elseif _G.GuildRoster then
        _G.GuildRoster()
    end
    
    -- Clear existing mappings
    self.altMappings = {}
    
    -- Scan guild notes for alt information
    local numGuildMembers = GetNumGuildMembers()
    local foundCount = 0
    for i = 1, numGuildMembers do
        local name, _, _, _, _, _, publicNote, officerNote, _, _ = GetGuildRosterInfo(i)
        if name then
            -- Check both public note and officer note
            local notes = {publicNote or "", officerNote or ""}
            
            for _, note in ipairs(notes) do
                if note and note ~= "" then
                    -- Look for patterns like "Alt of Mainname" or "Main: Mainname"
                    local mainName = note:match("[Aa]lt [Oo]f ([%w]+)") or 
                                   note:match("[Mm]ain: ([%w]+)") or
                                   note:match("([^,]+),%s*[Aa]lt") or
                                   note:match("[Aa]lt: ([%w]+)") or
                                   note:match("([%w]+)%s+[Aa]lt") or
                                   note:match("[Aa]lt%-([%w]+)") or  -- Alt-Mainname
                                   note:match("([%w]+)%-[Aa]lt")    -- Mainname-Alt
                    
                    if mainName and mainName ~= "" then
                        -- Store the mapping (alt -> main)
                        local altNameOnly = name:match("([^%-]+)") or name  -- Strip realm
                        self.altMappings[altNameOnly:lower()] = mainName
                        foundCount = foundCount + 1
                        break  -- Found a match, stop checking notes for this character
                    end
                end
            end
        end
    end
    
    -- Only print in debug mode (avoid chat spam)
    if ChatterNatter:GetSetting("debug") and (not silent) and foundCount > 0 and foundCount ~= self.lastScanCount then
        print("|cff00ff00ChatterNatter:|r Scanned guild roster - found " .. foundCount .. " alt relationships")
    end
    
    -- Update tracking
    self.lastScanTime = currentTime
    self.lastScanCount = foundCount
end

function AltNames:HookChatFrames()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            self:HookChatFrame(chatFrame)
        end
    end
end

function AltNames:HookChatFrame(chatFrame)
    if not chatFrame then return end

    -- Use the centralized processor system instead of direct hook
    -- This avoids conflicts with other AddMessage hooks
    if ChatterNatter and ChatterNatter.RegisterAddMessageProcessor then
        ChatterNatter:RegisterAddMessageProcessor("AltNames", function(text)
            if text and ChatterNatter:GetSetting("enableAltNames") then
                return AltNames:ProcessAltNames(text)
            end
            return text
        end, 30) -- Process after timestamps/abbreviations but before display
    end
end

function AltNames:ProcessAltNames(text)
    if not text then return text end

    -- Merge custom mappings with guild roster mappings
    -- Custom mappings take priority
    local allMappings = {}

    -- First add guild roster mappings
    for alt, main in pairs(self.altMappings) do
        allMappings[alt] = main
    end

    -- Override with custom mappings (these have priority)
    for alt, main in pairs(self.customMappings) do
        allMappings[alt] = main
    end

    if not next(allMappings) then return text end

    -- WoW chat messages use hyperlink format:
    --   |Hplayer:Name-Realm|h[Name]|h: message
    -- We match [Name] inside the hyperlink and replace with [Main (alt)]
    for altName, mainName in pairs(allMappings) do
        -- altName is stored lowercase; capitalize first letter for display matching
        local displayAlt = altName:gsub("^%l", string.upper)
        -- Escape special pattern characters in the name
        local escapedAlt = displayAlt:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")

        -- Replace [Altname] within player hyperlinks:
        --   |Hplayer:...|h[Altname]|h  →  |Hplayer:...|h[Mainname (alt)]|h
        text = text:gsub(
            "(|Hplayer:[^|]+|h)%[" .. escapedAlt .. "%](|h)",
            "%1[" .. mainName .. " (alt)]%2"
        )
    end

    return text
end

function AltNames:RefreshAll()
    if ChatterNatter:GetSetting("enableAltNames") then
        -- Initial scan (not silent on first load)
        self:ScanGuildRoster(false)
        
        -- Register for guild events with throttling
        ChatterNatter:RegisterEventCallback("GUILD_ROSTER_UPDATE", "AltNames", function(event, ...)
            if ChatterNatter:GetSetting("enableAltNames") then
                -- Throttle: only scan if enough time has passed
                local currentTime = GetTime() or time() or 0
                if AltNames.lastScanTime == 0 or (currentTime - AltNames.lastScanTime) >= AltNames.scanThrottle then
                    C_Timer.After(1, function() -- Delay to ensure roster is fully loaded
                        AltNames:ScanGuildRoster(true) -- Silent scan on updates
                    end)
                end
            end
        end)
        
        self:HookChatFrames()
    else
        self:Disable()
    end
end

function AltNames:Disable()
    -- Unregister from processor system
    if ChatterNatter and ChatterNatter.UnregisterAddMessageProcessor then
        ChatterNatter:UnregisterAddMessageProcessor("AltNames")
    end

    -- Unregister events
    ChatterNatter:UnregisterEventCallback("GUILD_ROSTER_UPDATE", "AltNames")
end

-- Alt name management is done via settings UI
-- Custom mappings can be managed programmatically via:
-- ChatterNatter.AltNames:AddCustomMapping(alt, main)
-- ChatterNatter.AltNames:RemoveCustomMapping(alt)
-- ChatterNatter.AltNames:ListCustomMappings()

-- Slash command to manually scan guild roster
SLASH_CNALTSCAN1 = "/cnaltscan"
SLASH_CNALTSCAN2 = "/cnscan"
SlashCmdList["CNALTSCAN"] = function()
    if not IsInGuild() then
        print("|cffff0000ChatterNatter:|r You must be in a guild to scan for alts")
        return
    end
    
    print("|cff00ff00ChatterNatter:|r Scanning guild roster for alt relationships...")
    -- Force scan (not silent) when manually triggered - reset throttle
    AltNames.lastScanTime = 0
    AltNames:ScanGuildRoster(false)
    
    -- Show found mappings
    local count = 0
    for alt, main in pairs(AltNames.altMappings) do
        count = count + 1
    end
    
    if count == 0 then
        print("|cff00ff00ChatterNatter:|r No alt relationships found in guild notes")
        print("|cff00ff00ChatterNatter:|r Supported patterns: 'Alt of Name', 'Main: Name', 'Alt: Name', 'Alt-Name', 'Name-Alt'")
    end
end
