local addonName, ChatterNatter = ...

-- Centralized Chat Frame Monitor
-- Consolidates UPDATE_CHAT_WINDOWS and PLAYER_ENTERING_WORLD event handling
-- Modules subscribe to chat frame changes instead of creating their own event frames

local ChatFrameMonitor = {}
ChatterNatter.ChatFrameMonitor = ChatFrameMonitor

-- Subscribers to chat frame changes
local subscribers = {}

-- Debounce state
local refreshPending = false
local refreshTimer = nil

-- Initialize the monitor
function ChatFrameMonitor:Initialize()
    -- Register events on the main event frame
    ChatterNatter:RegisterEventCallback("UPDATE_CHAT_WINDOWS", "ChatFrameMonitor", function()
        self:OnChatWindowsUpdate()
    end)
    
    ChatterNatter:RegisterEventCallback("PLAYER_ENTERING_WORLD", "ChatFrameMonitor", function()
        self:OnPlayerEnteringWorld()
    end)
end

-- Subscribe to chat frame updates
-- @param name string - Unique identifier for the subscriber
-- @param callback function - Called when chat frames change
-- @param delay number - Optional delay in seconds before calling callback
function ChatFrameMonitor:Subscribe(name, callback, delay)
    if not name or not callback then return false end
    
    subscribers[name] = {
        callback = callback,
        delay = delay or 0
    }
    
    return true
end

-- Unsubscribe from chat frame updates
function ChatFrameMonitor:Unsubscribe(name)
    if subscribers[name] then
        subscribers[name] = nil
        return true
    end
    return false
end

-- Handle UPDATE_CHAT_WINDOWS with debouncing
function ChatFrameMonitor:OnChatWindowsUpdate()
    -- Debounce rapid updates
    if refreshTimer then
        refreshTimer:Cancel()
    end
    
    refreshPending = true
    
    refreshTimer = C_Timer.NewTimer(ChatterNatter.Constants.DELAY.REFRESH_MEDIUM, function()
        if refreshPending then
            self:NotifySubscribers("UPDATE_CHAT_WINDOWS")
            refreshPending = false
        end
        refreshTimer = nil
    end)
end

-- Handle PLAYER_ENTERING_WORLD
function ChatFrameMonitor:OnPlayerEnteringWorld()
    -- Immediate notification for initial load
    self:NotifySubscribers("PLAYER_ENTERING_WORLD")
end

-- Notify all subscribers
function ChatFrameMonitor:NotifySubscribers(event)
    for name, subscriber in pairs(subscribers) do
        if subscriber.callback then
            if subscriber.delay and subscriber.delay > 0 then
                C_Timer.After(subscriber.delay, function()
                    local success, err = pcall(subscriber.callback, event)
                    if not success and ChatterNatter:GetSetting("debug") then
                        print("|cffff0000ChatterNatter:|r Error in ChatFrameMonitor subscriber " .. name .. ": " .. tostring(err))
                    end
                end)
            else
                local success, err = pcall(subscriber.callback, event)
                if not success and ChatterNatter:GetSetting("debug") then
                    print("|cffff0000ChatterNatter:|r Error in ChatFrameMonitor subscriber " .. name .. ": " .. tostring(err))
                end
            end
        end
    end
end

-- Get all chat frames (utility function)
function ChatFrameMonitor:IterateChatFrames(callback)
    if not callback or type(callback) ~= "function" then return end
    
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            local success, err = pcall(callback, chatFrame, i)
            if not success and ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r Error iterating chat frame " .. i .. ": " .. tostring(err))
            end
        end
    end
end

-- Don't initialize on load - Events.lua hasn't loaded yet
-- Will be initialized by Events.lua after the event system is ready
