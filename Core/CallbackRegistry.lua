local addonName, ChatterNatter = ...

-- Callback registry
-- Provides event-driven architecture for settings changes and other events

local CallbackRegistry = {}
ChatterNatter.CallbackRegistry = CallbackRegistry

-- Event registry storage
local events = {}
local recurseDepth = 0
local insertQueue = {}

-- Meta table for auto-creating event tables
local eventMeta = {
    __index = function(tbl, key)
        local newTbl = {}
        rawset(tbl, key, newTbl)
        return newTbl
    end
}
setmetatable(events, eventMeta)

-- Fire an event to all registered callbacks
function CallbackRegistry:TriggerEvent(eventName, ...)
    if not eventName or type(eventName) ~= "string" then
        return
    end
    
    local eventCallbacks = rawget(events, eventName)
    if not eventCallbacks or not next(eventCallbacks) then
        return
    end
    
    local oldRecurse = recurseDepth
    recurseDepth = recurseDepth + 1
    
    -- Call all registered callbacks
    for callbackName, callback in pairs(eventCallbacks) do
        local success, err = pcall(callback, eventName, ...)
        if not success then
            -- Error handling - don't break the chain
            if ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r Error in callback", callbackName, "for event", eventName, ":", tostring(err))
            end
        end
    end
    
    recurseDepth = oldRecurse
    
    -- Process any queued registrations
    if recurseDepth == 0 and insertQueue[eventName] then
        for callbackName, callback in pairs(insertQueue[eventName]) do
            if not events[eventName] then
                events[eventName] = {}
            end
            events[eventName][callbackName] = callback
        end
        insertQueue[eventName] = nil
    end
end

-- Register a callback for an event
function CallbackRegistry:RegisterCallback(eventName, callbackName, callback)
    if not eventName or type(eventName) ~= "string" then
        return false
    end
    
    if not callbackName or type(callbackName) ~= "string" then
        return false
    end
    
    if not callback or type(callback) ~= "function" then
        return false
    end
    
    -- If we're currently processing callbacks, queue this registration
    if recurseDepth > 0 then
        if not insertQueue[eventName] then
            insertQueue[eventName] = {}
        end
        insertQueue[eventName][callbackName] = callback
        return true
    end
    
    -- Normal registration
    if not events[eventName] then
        events[eventName] = {}
    end
    events[eventName][callbackName] = callback
    return true
end

-- Unregister a callback
function CallbackRegistry:UnregisterCallback(eventName, callbackName)
    if not eventName or not callbackName then
        return false
    end
    
    local eventCallbacks = rawget(events, eventName)
    if eventCallbacks and eventCallbacks[callbackName] then
        eventCallbacks[callbackName] = nil
        return true
    end
    
    -- Also check insert queue
    if insertQueue[eventName] and insertQueue[eventName][callbackName] then
        insertQueue[eventName][callbackName] = nil
        return true
    end
    
    return false
end

-- Unregister all callbacks for a specific callback name (across all events)
function CallbackRegistry:UnregisterAllCallbacks(callbackName)
    if not callbackName then
        return false
    end
    
    local unregistered = false
    
    -- Remove from active events
    for eventName, callbacks in pairs(events) do
        if callbacks[callbackName] then
            callbacks[callbackName] = nil
            unregistered = true
        end
    end
    
    -- Remove from insert queue
    for eventName, callbacks in pairs(insertQueue) do
        if callbacks[callbackName] then
            callbacks[callbackName] = nil
            unregistered = true
        end
    end
    
    return unregistered
end

-- Check if an event has any registered callbacks
function CallbackRegistry:HasCallbacks(eventName)
    local eventCallbacks = rawget(events, eventName)
    return eventCallbacks and next(eventCallbacks) ~= nil
end
