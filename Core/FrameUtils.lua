local addonName, ChatterNatter = ...

-- Frame Utility Functions
-- Centralized helpers for frame creation, anchoring, and management

local FrameUtils = {}
ChatterNatter.FrameUtils = FrameUtils

-- Anchor a frame to a chat frame with proper layering
function FrameUtils:AnchorToChatFrame(frame, chatFrame, point, relativePoint, xOffset, yOffset, levelOffset)
    if not frame or not chatFrame then return false end

    levelOffset = levelOffset or 0

    -- Set parent first
    frame:SetParent(chatFrame)
    frame:SetClampedToScreen(false) -- Parent handles clamping

    -- Clear existing points
    frame:ClearAllPoints()

    frame:SetPoint(point or "TOPRIGHT", chatFrame, relativePoint or "TOPRIGHT", xOffset or 0, yOffset or 0)

    frame:SetFrameStrata(chatFrame:GetFrameStrata())
    frame:SetFrameLevel(chatFrame:GetFrameLevel() + levelOffset)

    return true
end

-- Safe accessor for nested frame properties
function FrameUtils:SafeGet(frame, path)
    if not frame or not path then return nil end

    local parts = {strsplit(".", path)}
    local current = frame

    for _, part in ipairs(parts) do
        if current and type(current) == "table" then
            current = current[part]
        else
            return nil
        end
    end

    return current
end

-- Safe SetNormalTexture with Patch 12.0.0 compatibility
function FrameUtils:SafeSetNormalTexture(button, texture)
    if not button or not button.SetNormalTexture then return false end

    -- In Patch 12.0.0, SetNormalTexture requires a string, not nil
    local texturePath = texture or ""

    local success, err = pcall(function()
        button:SetNormalTexture(texturePath)
    end)

    if not success and ChatterNatter:GetSetting("debug") then
        print("|cffff0000ChatterNatter:|r Failed to set normal texture: " .. tostring(err))
    end

    return success
end

-- Chat frame helpers shared by the modules (plain functions, no self)

-- Reuse traversal scratch space, including for nested calls. Always release
-- it on callback errors so a failed module cannot retain chat frames forever.
local traversalPool, frameNames = {}, {}
local function WalkFrames(seen, fn, context, stopOnMatch)
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local name = frameNames[i]
        if not name then name = "ChatFrame" .. i; frameNames[i] = name end
        local cf = _G[name]
        if cf and not seen[cf] then
            seen[cf] = true
            local matched = fn(cf, context)
            if stopOnMatch and matched then return true end
        end
    end
    if type(CHAT_FRAMES) == "table" then
        for _, name in ipairs(CHAT_FRAMES) do
            local cf = _G[name]
            if cf and not seen[cf] then
                seen[cf] = true
                local matched = fn(cf, context)
                if stopOnMatch and matched then return true end
            end
        end
    end
    return false
end

local function VisitFrames(fn, context, stopOnMatch)
    local seen = table.remove(traversalPool) or {}
    local ok, result = pcall(WalkFrames, seen, fn, context, stopOnMatch)
    for cf in pairs(seen) do seen[cf] = nil end
    traversalPool[#traversalPool + 1] = seen
    if not ok then error(result, 0) end
    return result
end

-- Calls fn(chatFrame, context) once per window, including temporary windows.
function FrameUtils.ForEachChatFrame(fn, context)
    VisitFrames(fn, context, false)
end

function FrameUtils.AnyChatFrame(predicate, context)
    return VisitFrames(predicate, context, true)
end
function FrameUtils.IsCombatLog(cf)
    if _G.IsCombatLog then
        local ok, r = pcall(_G.IsCombatLog, cf)
        if ok then return r == true end
    end
    return cf == _G.ChatFrame2
end

function FrameUtils.SelectedDockFrame()
    if GeneralDockManager and GeneralDockManager.selected then
        return GeneralDockManager.selected
    end
    return SELECTED_DOCK_FRAME
end

-- New-message alerts switched off for this window (Tabs > Tab Colours)
function FrameUtils.AlertsOff(cf)
    local off = ChatterNatterDB and ChatterNatterDB.tabAlertsOff
    return (off and cf and cf.GetID and off[cf:GetID()]) == true
end

-- One physical pixel in this frame's coordinates
function FrameUtils.OnePixel(frame)
    local _, h = GetPhysicalScreenSize()
    local scale = frame:GetEffectiveScale()
    if h and h > 0 and scale and scale > 0 then return 768 / h / scale end
    return 1
end

-- The chat background alpha from the Opacity setting (0-1)
function FrameUtils.ChatBackgroundAlpha()
    local opacity = tonumber(ChatterNatter:GetSetting("opacity")) or 30
    return math.max(0, math.min(1, opacity / 100))
end

return FrameUtils
