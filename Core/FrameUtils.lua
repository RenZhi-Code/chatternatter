local addonName, ChatterNatter = ...

-- Frame Utility Functions
-- Centralized helpers for frame creation, anchoring, and management

local FrameUtils = {}
ChatterNatter.FrameUtils = FrameUtils

-- Anchor a frame to a chat frame with proper layering
-- @param frame Frame - The frame to anchor
-- @param chatFrame Frame - The chat frame to anchor to
-- @param point string - Anchor point (e.g., "TOPRIGHT")
-- @param relativePoint string - Relative point on chat frame
-- @param xOffset number - X offset
-- @param yOffset number - Y offset
-- @param levelOffset number - Frame level offset (uses Constants.FRAME_LEVEL)
function FrameUtils:AnchorToChatFrame(frame, chatFrame, point, relativePoint, xOffset, yOffset, levelOffset)
    if not frame or not chatFrame then return false end
    
    levelOffset = levelOffset or 0
    
    -- Set parent first
    frame:SetParent(chatFrame)
    frame:SetClampedToScreen(false) -- Parent handles clamping
    
    -- Clear existing points
    frame:ClearAllPoints()
    
    -- Set anchor point
    frame:SetPoint(point or "TOPRIGHT", chatFrame, relativePoint or "TOPRIGHT", xOffset or 0, yOffset or 0)
    
    -- Set frame strata and level
    frame:SetFrameStrata(chatFrame:GetFrameStrata())
    frame:SetFrameLevel(chatFrame:GetFrameLevel() + levelOffset)
    
    return true
end

-- Safe accessor for nested frame properties
-- @param frame Frame - The frame to access
-- @param path string - Dot-separated path (e.g., "tab.Text")
-- @return value or nil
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
-- @param button Button - The button to set texture on
-- @param texture string|nil - Texture path, or nil/"" to clear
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

-- Create a styled button with consistent appearance
-- @param parent Frame - Parent frame
-- @param name string - Frame name (optional)
-- @param template string - Template to use (defaults to BackdropTemplate)
-- @return Button
function FrameUtils:CreateStyledButton(parent, name, template)
    template = template or "BackdropTemplate"
    local button = CreateFrame("Button", name, parent, template)
    
    -- Apply standard styling
    if button.SetBackdrop then
        button:SetBackdrop({
            bgFile = "Interface\\Buttons\\UI-Silver-Button",
            edgeFile = "Interface\\Buttons\\UI-Silver-Button",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 }
        })
        button:SetBackdropColor(0.2, 0.2, 0.2, 1)
    end
    
    return button
end

return FrameUtils
