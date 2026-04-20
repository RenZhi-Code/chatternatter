local addonName, ChatterNatter = ...

-- Helpers for protected chat values on 12.0+ clients.

local SafeText = {}
ChatterNatter.SafeText = SafeText

local tostring = tostring
local type = type
local gsub = string.gsub
local upper = string.upper

function SafeText:IsSecret(value)
    if value == nil then return false end
    if issecretvalue ~= nil then
        local ok, result = pcall(issecretvalue, value)
        if ok then
            return result == true
        end
    end
    return false
end

function SafeText:ToString(value)
    if value == nil then return nil end
    if self:IsSecret(value) then return nil end

    local valueType = type(value)
    if valueType == "string" then
        return value
    end
    if valueType == "number" then
        return tostring(value)
    end

    -- Avoid calling tostring() on some userdata that may be secret-tainted in edge cases.
    local ok, s = pcall(tostring, value)
    if ok and type(s) == "string" and s ~= "" then
        return s
    end

    return nil
end

function SafeText:NormalizeForMatch(text)
    local s = self:ToString(text)
    if not s then return "" end

    -- Strip common chat markup for stable matching
    s = gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    s = gsub(s, "|r", "")
    s = gsub(s, "|H.-|h.-|h", "")
    s = gsub(s, "[%s%p%c]", "")
    return upper(s)
end

return SafeText
