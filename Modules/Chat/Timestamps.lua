local addonName, ChatterNatter = ...

-- Timestamps Module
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
        -- Clickable timestamp link: "|Haddon:ChatterNatter:ts:12|h[12:34]|h"
        local linkOpen = text:match("^|Haddon:ChatterNatter:ts:%d+|h")
        if linkOpen then
            text = text:sub(#linkOpen + 1)
            changed = true
        end
    end

    return text
end

local LEADING_CODES = { H = "%d%d", M = "%d%d", S = "%d%d", I = "%d%d", p = "[AaPp][Mm]" }
local leadingFormat, leadingPattern
local function LeadingCode(code) return LEADING_CODES[code] or ".-" end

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

    -- The chosen format itself (e.g. 12-hour "[01:02 PM]"), so lines that
    -- already carry their own time (restored history) aren't stamped twice.
    local fmt = ChatterNatter:GetSetting("timestampFormat")
    if type(fmt) == "string" and fmt ~= "" then
        if leadingFormat ~= fmt then
            local pat = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
            leadingPattern = "^" .. pat:gsub("%%(%a)", LeadingCode)
            leadingFormat = fmt
        end
        local ok, found = pcall(string.match, s, leadingPattern)
        if ok and found then return true end
    end

    return false
end

-- Initialize Timestamps
function Timestamps:Initialize()
    self:RefreshAll()
end

-- Register this module
ChatterNatter:RegisterModule("Timestamps", Timestamps)

--  One timestamp style
--  Blizzard stamps only player chat (when its own timestamp option is on);
--  ChatterNatter stamps everything else, so the two styles mixed. With the
--  display engine running we recognise Blizzard's stamp (built from the
--  player's own Blizzard format) and replace it with ours on every line.
local STRFTIME_PIECES = {
    H = "%d%d?", I = "%d%d?", k = "%d%d?", l = "%d%d?",
    M = "%d%d", S = "%d%d",
    p = "[AaPp][Mm]",
}
local stampCache = { fmt = nil, pattern = nil }

local function BlizzardStampPattern()
    local ok, fmt = pcall(GetCVar, "showTimestamps")
    if not ok or type(fmt) ~= "string" or fmt == "" or fmt == "none" then return nil end
    if stampCache.fmt == fmt then return stampCache.pattern end

    local out, i = { "^" }, 1
    while i <= #fmt do
        local ch = fmt:sub(i, i)
        if ch == "%" and i < #fmt then
            local code = fmt:sub(i + 1, i + 1)
            local piece = STRFTIME_PIECES[code]
            if not piece then
                stampCache.fmt, stampCache.pattern = fmt, nil -- unknown code: do not guess
                return nil
            end
            out[#out + 1] = piece
            i = i + 2
        else
            out[#out + 1] = ch:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
            i = i + 1
        end
    end
    stampCache.fmt, stampCache.pattern = fmt, table.concat(out)
    return stampCache.pattern
end

function Timestamps:StripBlizzardStamp(text)
    local pattern = BlizzardStampPattern()
    if not pattern then return text end
    local s, e = text:find(pattern)
    if s then return text:sub(e + 1) end
    return text
end

-- The coloured timestamp, as a link that copies its line when
-- "Click timestamps to copy the line" is on.
function Timestamps:Stamp(timeStr)
    local te = ChatterNatter.TextExtras
    if ChatterNatter:GetSetting("clickableTimestamps") == true and te and te.StampLink then
        return te:StampLink(timeStr)
    end
    return "|cffFFFF00" .. timeStr .. "|r"
end

-- Enable timestamps for all chat frames
function Timestamps:EnableTimestamps()
    -- Timestamps are handled by the AddMessage processor, not by chat frame settings
    ChatterNatter:RegisterAddMessageProcessor("Timestamps", function(text, r, g, b, messageID, isHistory, historyTime, historyName)
        if not ChatterNatter:GetSetting("showTimestamps") then
            return text
        end

        -- Display engine: swap Blizzard's own stamp for ours (one style).
        local engine = ChatterNatter.DisplayEngine
        if engine and engine.IsActive and engine:IsActive() then
            text = Timestamps:StripBlizzardStamp(text)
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
                return Timestamps:Stamp(timeStr) .. " " .. text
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
            return Timestamps:Stamp(timeStr) .. " " .. text
        end

        return text
    end, 5) -- Priority 5 = first processor (before channel abbreviations)
end

-- Disable timestamps for all chat frames
function Timestamps:DisableTimestamps()
    ChatterNatter:UnregisterAddMessageProcessor("Timestamps")
end

-- Refresh all timestamps (called when settings change)
-- Midnight-engine clients: there is no processor chain, so hand the format
-- to Blizzard's own timestamp option instead. It is a CVar (stored by the
-- game, not a Lua global), so setting it cannot taint the chat handler.
-- Only applied while our timestamps are ON; turning ours off leaves the
-- player's Blizzard setting as it is. Blizzard may only pick up a changed
-- format after /reload.
function Timestamps:ApplyBlizzardTimestampCVar()
    if not (SetCVar and GetCVar) then return end
    local fmt = ChatterNatter:GetSetting("timestampFormat") or "[%H:%M]"
    local want = fmt .. " "
    local ok, current = pcall(GetCVar, "showTimestamps")
    if ok and current ~= want then
        pcall(SetCVar, "showTimestamps", want)
    end
end

function Timestamps:RefreshAll()
    local engine = ChatterNatter.DisplayEngine
    local engineOn = engine and engine.ShouldBeActive and engine:ShouldBeActive()
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() and not engineOn then
        -- No display engine (turned off, or another chat addon is loaded):
        -- fall back to Blizzard's own timestamp option.
        if ChatterNatter:GetSetting("showTimestamps") then
            self:ApplyBlizzardTimestampCVar()
        end
        return
    end

    if ChatterNatter:GetSetting("showTimestamps") then
        self:EnableTimestamps()
    else
        self:DisableTimestamps()
    end
end

function Timestamps:Disable()
    self:DisableTimestamps()
end
