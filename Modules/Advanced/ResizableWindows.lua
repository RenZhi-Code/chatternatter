local addonName, ChatterNatter = ...

--- Resizable Chat Windows Module
-- Adds resize handles to chat windows
-- Allows players to resize and reposition chat frames
local ResizableWindows = {}
ChatterNatter:RegisterModule("ResizableWindows", ResizableWindows)

-- Storage for resize widgets
local resizeWidgets = {}
local MIN_WIDTH = 240
local MIN_HEIGHT = 120

function ResizableWindows:Initialize()
    if not ChatterNatter:GetSetting("enableResizableWindows") then
        return
    end

    -- Clear any previously saved layouts for non-primary frames.
    -- These frames are now anchored to ChatFrame1 via SetAllPoints,
    -- so individual saved positions would conflict.
    if ChatterNatterDB and ChatterNatterDB.chatFrameLayouts then
        for i = 2, NUM_CHAT_WINDOWS do
            ChatterNatterDB.chatFrameLayouts[i] = nil
        end
    end

    -- Add resize capability to chat frames (only ChatFrame1)
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            self:MakeChatFrameResizable(chatFrame, i)
        end
    end
end

--- Make a chat frame resizable
function ResizableWindows:MakeChatFrameResizable(chatFrame, frameIndex)
    if not chatFrame or chatFrame.ChatterNatter_Resizable then
        return -- Already made resizable
    end

    -- Non-primary frames are anchored to ChatFrame1 via SetAllPoints
    -- in EnableTabStyle. Making them individually movable would fight
    -- that anchoring and cause frames to appear in the wrong position.
    if frameIndex > 1 then
        return
    end

    -- Mark as resizable
    chatFrame.ChatterNatter_Resizable = true

    -- Make the frame movable and resizable
    chatFrame:SetMovable(true)
    chatFrame:SetResizable(true)
    chatFrame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT)
    chatFrame:SetClampedToScreen(true)

    -- Create resize widget (bottom-right corner)
    local resizeButton = CreateFrame("Button", "ChatterNatter_ResizeButton" .. frameIndex, chatFrame)
    resizeButton:SetSize(16, 16)
    resizeButton:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -4, 4)
    resizeButton:EnableMouse(true)
    resizeButton:RegisterForDrag("LeftButton")

    -- Create visual indicator for resize handle
    local texture = resizeButton:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(0.5, 0.5, 0.5, 0.5)

    -- Resize behavior
    resizeButton:SetScript("OnDragStart", function()
        chatFrame:StartSizing("BOTTOMRIGHT")
    end)

    resizeButton:SetScript("OnDragStop", function()
        chatFrame:StopMovingOrSizing()
        self:SaveChatFrameSize(chatFrame, frameIndex)
    end)

    -- Make title bar draggable for moving
    if not chatFrame.ChatterNatter_DragHandle then
        -- Use the chat tab as drag handle
        local tab = _G["ChatFrame" .. frameIndex .. "Tab"]
        if tab then
            tab:SetScript("OnDragStart", function(self)
                if not ChatterNatter:GetSetting("lockChatFrames") then
                    chatFrame:StartMoving()
                end
            end)

            tab:SetScript("OnDragStop", function(self)
                chatFrame:StopMovingOrSizing()
                ResizableWindows:SaveChatFramePosition(chatFrame, frameIndex)
            end)

            tab:RegisterForDrag("LeftButton")
            chatFrame.ChatterNatter_DragHandle = tab
        end
    end

    -- Store widget reference
    resizeWidgets[frameIndex] = resizeButton

    -- Load saved size and position
    self:LoadChatFrameLayout(chatFrame, frameIndex)

    -- Show/hide based on lock setting
    self:UpdateResizeWidgetVisibility()
end

--- Save chat frame size to settings
function ResizableWindows:SaveChatFrameSize(chatFrame, frameIndex)
    if not chatFrame then return end

    local width, height = chatFrame:GetSize()

    -- Initialize storage if needed
    if not ChatterNatterDB.chatFrameLayouts then
        ChatterNatterDB.chatFrameLayouts = {}
    end

    if not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        ChatterNatterDB.chatFrameLayouts[frameIndex] = {}
    end

    ChatterNatterDB.chatFrameLayouts[frameIndex].width = width
    ChatterNatterDB.chatFrameLayouts[frameIndex].height = height
end

--- Save chat frame position to settings
function ResizableWindows:SaveChatFramePosition(chatFrame, frameIndex)
    if not chatFrame then return end

    local point, relativeTo, relativePoint, xOffset, yOffset = chatFrame:GetPoint(1)

    -- Initialize storage if needed
    if not ChatterNatterDB.chatFrameLayouts then
        ChatterNatterDB.chatFrameLayouts = {}
    end

    if not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        ChatterNatterDB.chatFrameLayouts[frameIndex] = {}
    end

    ChatterNatterDB.chatFrameLayouts[frameIndex].point = point
    ChatterNatterDB.chatFrameLayouts[frameIndex].relativeTo = relativeTo and relativeTo:GetName() or "UIParent"
    ChatterNatterDB.chatFrameLayouts[frameIndex].relativePoint = relativePoint
    ChatterNatterDB.chatFrameLayouts[frameIndex].xOffset = xOffset
    ChatterNatterDB.chatFrameLayouts[frameIndex].yOffset = yOffset
end

--- Load saved chat frame layout
function ResizableWindows:LoadChatFrameLayout(chatFrame, frameIndex)
    if not chatFrame or not ChatterNatterDB.chatFrameLayouts or not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        return
    end

    local layout = ChatterNatterDB.chatFrameLayouts[frameIndex]

    -- Restore size
    if layout.width and layout.height then
        chatFrame:SetSize(layout.width, layout.height)
    end

    -- Restore position
    if layout.point then
        chatFrame:ClearAllPoints()
        local relativeTo = _G[layout.relativeTo] or UIParent
        chatFrame:SetPoint(
            layout.point,
            relativeTo,
            layout.relativePoint or layout.point,
            layout.xOffset or 0,
            layout.yOffset or 0
        )
    end
end

--- Update visibility of resize widgets based on lock setting
function ResizableWindows:UpdateResizeWidgetVisibility()
    local locked = ChatterNatter:GetSetting("lockChatFrames")

    for frameIndex, widget in pairs(resizeWidgets) do
        if widget then
            widget:SetShown(not locked)
        end
    end
end

--- Reset a chat frame to default layout
function ResizableWindows:ResetChatFrameLayout(frameIndex)
    if not ChatterNatterDB.chatFrameLayouts then
        ChatterNatterDB.chatFrameLayouts = {}
    end

    ChatterNatterDB.chatFrameLayouts[frameIndex] = nil

    -- Reset to Blizzard defaults
    local chatFrame = _G["ChatFrame" .. frameIndex]
    if chatFrame and FCF_ResetChatWindows then
        FCF_ResetChatWindows()
    end
end

--- Reset all chat frames to default layout
function ResizableWindows:ResetAllLayouts()
    ChatterNatterDB.chatFrameLayouts = {}

    if FCF_ResetChatWindows then
        FCF_ResetChatWindows()
    end

    print("|cff00ff00ChatterNatter|r: Chat window layouts reset to defaults")
end

-- Add slash command
SlashCmdList["CHATTERNATTER_RESETWINDOWS"] = function()
    ResizableWindows:ResetAllLayouts()
end
SLASH_CHATTERNATTER_RESETWINDOWS1 = "/cnresetwindows"

return ResizableWindows
