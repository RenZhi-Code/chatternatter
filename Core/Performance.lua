local addonName, ChatterNatter = ...

-- Performance helpers
-- Provides OnUpdate deferral, batch processing, and combat checks

local Performance = {}
ChatterNatter.Performance = Performance

-- Pending work queue
local pendingWork = {}
local updateFrame = nil
local afterCombatFrame = nil
local afterCombatQueue = {}

function Performance:Initialize()
    if not updateFrame then
        updateFrame = CreateFrame("Frame")
        updateFrame:Hide()

        updateFrame:SetScript("OnUpdate", function(self, elapsed)
            self.accumulatedTime = (self.accumulatedTime or 0) + elapsed

            -- Process pending work in batches
            if self.accumulatedTime >= 0.016 then  -- ~60fps
                self.accumulatedTime = 0
                Performance:ProcessPendingWork()
            end
        end)
    end
end

-- Defer work until next frame (or later)
function Performance:DeferWork(workFunc, priority)
    if type(workFunc) ~= "function" then
        return
    end

    priority = priority or 50

    table.insert(pendingWork, {
        func = workFunc,
        priority = priority,
        timestamp = GetTime()
    })

    if updateFrame then
        updateFrame:Show()
    end
end

-- Process pending work
function Performance:ProcessPendingWork()
    if #pendingWork == 0 then
        if updateFrame then
            updateFrame:Hide()
        end
        return
    end

    local bestIndex = 1
    local bestPriority = pendingWork[1].priority or 50
    for i = 2, #pendingWork do
        local priority = pendingWork[i].priority or 50
        if priority < bestPriority then
            bestPriority = priority
            bestIndex = i
        end
    end

    local work = table.remove(pendingWork, bestIndex)
    if work and work.func then
        local success, err = pcall(work.func)
        if not success then
            if ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r Error in deferred work:", tostring(err))
            end
        end
    end

    if #pendingWork == 0 and updateFrame then
        updateFrame:Hide()
    end
end

function Performance:IsInCombatLockdown()
    if InCombatLockdown then
        return InCombatLockdown()
    end
    -- Fallback: check combat status via UnitAffectingCombat
    return UnitAffectingCombat("player") or false
end

-- Execute work after combat ends
function Performance:AfterCombat(workFunc)
    if type(workFunc) ~= "function" then
        return
    end

    local inCombat = false
    if InCombatLockdown then
        inCombat = InCombatLockdown()
    end

    if not inCombat then
        -- Execute immediately
        local success, err = pcall(workFunc)
        if not success and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Error in after-combat work:", tostring(err))
        end
        return
    end

    table.insert(afterCombatQueue, workFunc)

    if not afterCombatFrame then
        afterCombatFrame = CreateFrame("Frame")
        afterCombatFrame:SetScript("OnEvent", function(self, event)
            self:UnregisterEvent(event)
            local queue = afterCombatQueue
            afterCombatQueue = {}
            for i = 1, #queue do
                local success, err = pcall(queue[i])
                if not success and ChatterNatter:GetSetting("debug") then
                    print("|cffff0000ChatterNatter:|r Error in after-combat work:", tostring(err))
                end
            end
        end)
    end

    if not afterCombatFrame:IsEventRegistered("PLAYER_REGEN_ENABLED") then
        afterCombatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

function Performance:AfterDelay(delay, workFunc)
    if type(workFunc) ~= "function" then
        return
    end

    delay = tonumber(delay) or 0

    if C_Timer and C_Timer.After then
        C_Timer.After(delay, workFunc)
    else
        self:DeferWork(workFunc, 50)
    end
end

-- Safe call with error handling
function Performance:SafeCall(func, ...)
    local success, result = pcall(func, ...)
    if not success then
        if ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Error in safe call:", tostring(result))
        end
        return nil, result
    end
    return result
end

Performance:Initialize()
