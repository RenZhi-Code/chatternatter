local addonName, ChatterNatter = ...

-- Public API
-- Allows other addons to extend ChatterNatter functionality

ChatterNatter.API = ChatterNatter.API or {}
local API = ChatterNatter.API

-- Dynamic modifier functions (for message processing)
local dynamicModFuncToWrapper = {}
local dynamicModFuncQueue = {}

-- Add a message modifier function
-- Permits non-destructive modification of messages before display
function API.AddModifier(func)
    if not func or type(func) ~= "function" then
        return false
    end

    local wrapper
    wrapper = function(data)
        local success, err = pcall(func, data)
        if not success then
            -- Error occurred, remove the modifier
            if ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter API Error:|r Modifier failed: " .. tostring(err))
            end
            API.RemoveModifier(func)
        end
    end

    dynamicModFuncToWrapper[func] = wrapper

    -- Queue if message system not ready
    if not ChatterNatter.MessageStorage then
        table.insert(dynamicModFuncQueue, wrapper)
    else
        ChatterNatter:RegisterAddMessageProcessor("API_Modifier_" .. tostring(func), wrapper, 100)
    end

    return true
end

-- Remove a message modifier function
function API.RemoveModifier(func)
    if not func then return false end

    local wrapper = dynamicModFuncToWrapper[func]
    if wrapper then
        -- Remove from queue if present
        for i = #dynamicModFuncQueue, 1, -1 do
            if dynamicModFuncQueue[i] == wrapper then
                table.remove(dynamicModFuncQueue, i)
            end
        end

        -- Unregister from processor system
        ChatterNatter:UnregisterAddMessageProcessor("API_Modifier_" .. tostring(func))

        dynamicModFuncToWrapper[func] = nil
        return true
    end

    return false
end

-- Invalidate a processed message cache
-- Forces a message to be reprocessed
function API.InvalidateMessage(id)
    if not id or type(id) ~= "string" then
        return false
    end

    if ChatterNatter.MessageStorage then
        ChatterNatter.MessageStorage:InvalidateProcessedMessage(id)
        return true
    end

    return false
end

-- Get hyperlink handler frame
function API.GetHyperlinkHandler()
    return ChatterNatter.hyperlinkHandler
end

-- Register a filter function
-- Filters determine which messages are shown in which tabs
function API.AddFilter(func, windowIndex, tabIndex)
    if not func or type(func) ~= "function" then
        return false
    end

    -- Store filter for later use (when we implement tab filtering)
    if not API.filters then
        API.filters = {}
    end

    local filterKey = tostring(windowIndex or "global") .. "_" .. tostring(tabIndex or "global")
    if not API.filters[filterKey] then
        API.filters[filterKey] = {}
    end

    table.insert(API.filters[filterKey], func)
    return true
end

-- Remove a filter function
function API.RemoveFilter(func, windowIndex, tabIndex)
    if not func or not API.filters then
        return false
    end

    local filterKey = tostring(windowIndex or "global") .. "_" .. tostring(tabIndex or "global")
    if API.filters[filterKey] then
        for i = #API.filters[filterKey], 1, -1 do
            if API.filters[filterKey][i] == func then
                table.remove(API.filters[filterKey], i)
                return true
            end
        end
    end

    return false
end

-- Get a setting value
function API.GetSetting(key)
    return ChatterNatter:GetSetting(key)
end

-- Set a setting value
function API.SetSetting(key, value)
    ChatterNatter:SetSetting(key, value)
end

-- Register a callback for an event
function API.RegisterCallback(eventName, callback)
    if not eventName or not callback then
        return false
    end

    if ChatterNatter.CallbackRegistry then
        return ChatterNatter.CallbackRegistry:RegisterCallback(eventName, "API_" .. tostring(callback), callback)
    end

    return false
end

-- Unregister a callback
function API.UnregisterCallback(eventName, callback)
    if not eventName or not callback then
        return false
    end

    if ChatterNatter.CallbackRegistry then
        return ChatterNatter.CallbackRegistry:UnregisterCallback(eventName, "API_" .. tostring(callback))
    end

    return false
end

-- Process queued modifiers when message system is ready
local function ProcessQueuedModifiers()
    if ChatterNatter.MessageStorage and #dynamicModFuncQueue > 0 then
        for _, wrapper in ipairs(dynamicModFuncQueue) do
            -- Find the original func
            for func, w in pairs(dynamicModFuncToWrapper) do
                if w == wrapper then
                    ChatterNatter:RegisterAddMessageProcessor("API_Modifier_" .. tostring(func), wrapper, 100)
                    break
                end
            end
        end
        dynamicModFuncQueue = {}
    end
end

-- Process queue when message storage initializes
if ChatterNatter.MessageStorage then
    ProcessQueuedModifiers()
else
    -- Wait for initialization
    local initFrame = CreateFrame("Frame")
    initFrame:RegisterEvent("ADDON_LOADED")
    initFrame:SetScript("OnEvent", function(self, event, addon)
        if addon == addonName and ChatterNatter.MessageStorage then
            ProcessQueuedModifiers()
            self:UnregisterEvent("ADDON_LOADED")
        end
    end)
end

-- Expose globally for other addons
_G.ChatterNatter = ChatterNatter

return API
