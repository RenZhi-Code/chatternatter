local addonName, ChatterNatter = ...

--- Timestamps Module
-- Implements timestamp formatting and display

local Timestamps = {}

local function StripLeadingColorCodes(text)
    if type(text) ~= "string" then return text end

    local changed = true
    while changed do
        changed = false
        if text:match("^|c%x%x%x%x%x%x%x%x") then
            text = text:sub(11)
            changed = true
        end
        if text:match("^|r") then
            text = text:sub(3)
            changed = true
        end
    end

    return text
end

local function HasLeadingTimestamp(text)
    if type(text) ~= "string" then return false end

    local s = StripLeadingColorCodes(text)

    -- Bracketed: [15:52] or [15:52:51]
    if s:match("^%[%d%d:%d%d:%d%d%]") or s:match("^%[%d%d:%d%d%]") then
        return true
    end

    -- Bare: 15:52:51 or 15:52
    if s:match("^%d%d:%d%d:%d%d") or s:match("^%d%d:%d%d") then
        return true
    end

    return false
end

--- Initialize Timestamps
function Timestamps:Initialize()
    self:RefreshAll()
end

--- Register this module
ChatterNatter:RegisterModule("Timestamps", Timestamps)

--- Enable timestamps for all chat frames
function Timestamps:EnableTimestamps()
    -- Timestamps are handled by the AddMessage processor, not by chat frame settings
    -- Register with central AddMessage processor system
    ChatterNatter:RegisterAddMessageProcessor("Timestamps", function(text, r, g, b, messageID, isHistory, historyTime, historyName)
        if not ChatterNatter:GetSetting("showTimestamps") then
            return text
        end

        -- Skip if text already has a timestamp (avoid duplicates)
        if text and HasLeadingTimestamp(text) then
            return text
        end

        -- Get timestamp format from settings (includes brackets, e.g. "[%H:%M]")
        local fmt = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]"

        -- If this is a history message with a stored timestamp, format it
        if isHistory and historyTime and historyTime > 0 then
            local timeStr = date(fmt, historyTime)
            if timeStr and timeStr ~= "" then
                return "|cffFFFF00" .. timeStr .. "|r " .. text
            end
        end

        -- For regular messages, get current time
        -- In WoW, date() can be called with just format (uses current time) or with format + time
        -- Try GetServerTime() first for server time, fallback to time()
        local currentTime
        if GetServerTime then
            currentTime = GetServerTime()
        end
        
        -- Fallback to time() if GetServerTime() didn't work or isn't available
        if not currentTime or currentTime == 0 then
            currentTime = time()
        end
        
        -- If we still don't have a valid time, use date() with just format (WoW will use current time)
        local timeStr
        if currentTime and currentTime > 0 then
            timeStr = date(fmt, currentTime)
        else
            -- Fallback: call date() with just format - WoW will use current time automatically
            timeStr = date(fmt)
        end

        if timeStr and timeStr ~= "" then
            return "|cffFFFF00" .. timeStr .. "|r " .. text
        end

        return text
    end, 5) -- Priority 5 = first processor (before channel abbreviations)
end

--- Disable timestamps for all chat frames
function Timestamps:DisableTimestamps()
    ChatterNatter:UnregisterAddMessageProcessor("Timestamps")
end

--- Refresh all timestamps (called when settings change)
function Timestamps:RefreshAll()
    if ChatterNatter:GetSetting("showTimestamps") then
        self:EnableTimestamps()
    else
        self:DisableTimestamps()
    end
end

function Timestamps:Disable()
    self:DisableTimestamps()
end
