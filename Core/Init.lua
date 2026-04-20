local addonName, ChatterNatter = ...

-- ChatterNatter Core Initialization
-- Follows Blizzard addon standards

-- Initialize addon namespace
ChatterNatter = ChatterNatter or {}
ChatterNatter.version = "20.04.26.60"
ChatterNatter.addonName = addonName

-- Module registry
ChatterNatter.modules = {}

-- Simple event frame
local eventFrame = CreateFrame("Frame")
ChatterNatter.eventFrame = eventFrame

-- AddMessage hook processor registry
ChatterNatter.addMessageProcessors = {}
ChatterNatter.addMessageHooksInitialized = false

--- Register a module
function ChatterNatter:RegisterModule(name, module)
    if name and module then
        self.modules[name] = module
        self[name] = module -- Also accessible as ChatterNatter.ModuleName
    end
end

--- Initialize all registered modules
function ChatterNatter:InitializeModules()
    for name, module in pairs(self.modules) do
        if module.Initialize and type(module.Initialize) == "function" then
            local success, err = pcall(module.Initialize, module)
            if not success then
                if self:GetSetting("debug") then
                    print("|cffff0000ChatterNatter:|r Error initializing " .. name .. ": " .. tostring(err))
                end
            end
        end
    end
end

-- GetSetting and SetSetting are now in Database.lua with enhanced features

--- Register an AddMessage processor
-- Processors are called in order and can modify chat text
function ChatterNatter:RegisterAddMessageProcessor(name, processor, priority)
    if not name or not processor then return end

    -- Remove existing processor with same name
    for i = #self.addMessageProcessors, 1, -1 do
        if self.addMessageProcessors[i].name == name then
            table.remove(self.addMessageProcessors, i)
        end
    end

    -- Add new processor
    table.insert(self.addMessageProcessors, {
        name = name,
        fn = processor,
        priority = priority or 50
    })

    -- Sort by priority (lower number = higher priority)
    table.sort(self.addMessageProcessors, function(a, b)
        return a.priority < b.priority
    end)
end

--- Unregister an AddMessage processor
function ChatterNatter:UnregisterAddMessageProcessor(name)
    if not name then return end

    for i = #self.addMessageProcessors, 1, -1 do
        if self.addMessageProcessors[i].name == name then
            table.remove(self.addMessageProcessors, i)
            return true
        end
    end
    return false
end

--- Initialize AddMessage hooks (called once)
--- Patch 12.0+ (Midnight) introduces "secret" values that can throw on string ops.
--- Replacing ChatFrame:AddMessage on that path can suppress chat/loot output,
--- even when secret text is passed through unchanged.
function ChatterNatter:InitializeAddMessageHooks()
    if self.addMessageHooksInitialized then return end

    local useSecretSafePath = self.VersionCompat and self.VersionCompat.HasSecretValues
    if useSecretSafePath then
        self.addMessageHooksInitialized = true
        return
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            do
                -- Pre–Patch 12: replace AddMessage with processor chain
                if not chatFrame.ChatterNatter_OriginalAddMessage then
                    chatFrame.ChatterNatter_OriginalAddMessage = chatFrame.AddMessage

                    chatFrame.AddMessage = function(self, text, r, g, b, ...)
                        if not text then
                            return self:ChatterNatter_OriginalAddMessage(text, r, g, b, ...)
                        end

                        if ChatterNatter.MessageStorage and ChatterNatter:GetSetting("storeMessages") then
                            local metadata = {
                                source = "CHAT",
                                event = "UNKNOWN",
                                chatFrame = self,
                                timestamp = time(),
                            }
                            pcall(function()
                                ChatterNatter.MessageStorage:AddMessage(text, r, g, b, metadata)
                            end)
                        end

                        if ChatterNatter.addMessageProcessors then
                            for _, processor in ipairs(ChatterNatter.addMessageProcessors) do
                                local _cnBefore = text
                                local success, result = pcall(processor.fn, text, r, g, b, ...)
                                if success then
                                    local canCheckNil = pcall(function() return result == nil end)
                                    if canCheckNil and result == nil then
                                    elseif canCheckNil and result == false then
                                    else
                                        text = result
                                    end
                                else
                                    if ChatterNatter:GetSetting("debug") then
                                        local errorStr, errorMsg = pcall(function() return tostring(result) end)
                                        if errorStr then
                                            print("|cffff0000ChatterNatter:|r Error in processor", processor.name, ":", errorMsg)
                                        else
                                            print("|cffff0000ChatterNatter:|r Error in processor", processor.name)
                                        end
                                    end
                                end
                            end
                        end

                        local textValid = pcall(function() return text ~= nil end)
                        if not textValid or not text then
                            if ChatterNatter:GetSetting("debug") then
                                print("|cffff0000ChatterNatter:|r Warning: text became invalid after processing, attempting recovery")
                            end
                            text = ""
                        end

                        return self:ChatterNatter_OriginalAddMessage(text, r, g, b, ...)
                    end
                end
            end
        end
    end

    self.addMessageHooksInitialized = true
end

--- Refresh all chat frames
--- Refresh all modules (call RefreshAll on each module)
function ChatterNatter:RefreshAll()
    -- Refresh all registered modules
    for name, module in pairs(self.modules) do
        if module.RefreshAll and type(module.RefreshAll) == "function" then
            local success, err = pcall(module.RefreshAll, module)
            if not success and self:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r Error refreshing " .. name .. ": " .. tostring(err))
            end
        end
    end
    
    -- Also refresh chat frames (font, opacity, etc.)
    self:RefreshChatFrames()
end

function ChatterNatter:RefreshChatFrames()
    local activeId = nil
    if FCF_GetCurrentChatFrame then
        local f = FCF_GetCurrentChatFrame()
        if f and f.GetID then
            activeId = f:GetID()
        end
    elseif SELECTED_DOCK_FRAME and SELECTED_DOCK_FRAME.GetID then
        activeId = SELECTED_DOCK_FRAME:GetID()
    elseif DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.GetID then
        activeId = DEFAULT_CHAT_FRAME:GetID()
    end

    local skinKey = nil
    if self.Skins and self.Skins.GetCurrentKey then
        skinKey = self.Skins:GetCurrentKey()
    end
    local useSkins = (self.Skins and self.Skins.ApplyToChatFrame and skinKey and skinKey ~= "default")

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            -- Apply font settings
            local fontName = self:GetSetting("font") or "Friz Quadrata"
            local fontSize = self:GetSetting("fontSize") or 14

            -- Get the correct font path from MediaManager
            local fontPath
            if self.MediaManager then
                fontPath = self.MediaManager:GetFont(fontName)
            end

            -- Fallback if font not found in MediaManager
            if not fontPath then
                fontPath = "Fonts\\FRIZQT__.TTF"  -- Default WoW font
            end

            -- Get current font flags from the font object
            local fontObject = chatFrame.fontObject or chatFrame:GetFontObject()
            local _, _, currentFlags = fontObject:GetFont()
            local flags = currentFlags or ""

            -- Try to set the font on the font object
            local fontSuccess = pcall(function()
                fontObject:SetFont(fontPath, fontSize, flags)
                -- Also apply to the chat frame directly for compatibility
                chatFrame:SetFontObject(fontObject)
            end)
            if not fontSuccess then
                -- Fallback to default font if custom font fails
                local fallbackSuccess = pcall(function()
                    fontObject:SetFont("Fonts\\FRIZQT__.TTF", fontSize, flags)
                    chatFrame:SetFontObject(fontObject)
                end)
            end

            -- Apply opacity settings
            local opacity = self:GetSetting("opacity") or 30
            if type(opacity) == "number" then
                local alpha = math.max(0, math.min(1, opacity / 100))
                local bg = _G["ChatFrame" .. i .. "Background"]
                if bg then
                    bg:Hide()
                    bg:SetAlpha(0)
                end
                
                if not self.chatBG then
                    self.chatBG = {}
                end
                if not self.chatBG[i] then
                    self.chatBG[i] = chatFrame:CreateTexture(nil, "BACKGROUND", nil, -8)
                    self.chatBG[i]:SetPoint("TOPLEFT")
                    self.chatBG[i]:SetPoint("BOTTOMRIGHT")
                end
                if useSkins then
                    self.chatBG[i]:Hide()
                else
                    self.chatBG[i]:SetColorTexture(0, 0, 0, alpha)
                    self.chatBG[i]:Show()
                end
            end

            -- Apply skin (chat frame, edit box, tabs) if enabled
            if self.Skins and self.Skins.ApplyToChatFrame then
                if useSkins then
                    pcall(self.Skins.ApplyToChatFrame, self.Skins, chatFrame)
                end

                if chatFrame.editBox and self.Skins.ApplyToEditBox then
                    pcall(self.Skins.ApplyToEditBox, self.Skins, chatFrame.editBox)
                end

                local tab = _G["ChatFrame" .. i .. "Tab"]
                if tab and self.Skins.ApplyToTab then
                    pcall(self.Skins.ApplyToTab, self.Skins, tab, (activeId ~= nil and i == activeId) or false)
                end
            end
            
            -- Apply line spacing settings
            local lineSpacing = self:GetSetting("lineSpacing")
            if type(lineSpacing) == "number" then
                pcall(chatFrame.SetSpacing, chatFrame, lineSpacing)
            else
                pcall(chatFrame.SetSpacing, chatFrame, 0)
            end
            
            -- Apply fading settings
            local enableFading = self:GetSetting("enableFadingMessages")
            if type(enableFading) == "boolean" then
                chatFrame:SetFading(enableFading)
                if enableFading then
                    local fadeTime = self:GetSetting("messageFadeTime") or 120
                    if type(fadeTime) == "number" then
                        chatFrame:SetTimeVisible(fadeTime)
                    end
                end
            end
            
            -- Apply alpha gradient edges (if available and not Mac)
            if not (IsMacClient and IsMacClient()) and chatFrame.SetAlphaGradient then
                local edgeFadeTop = 20
                local edgeFadeLeft = 0
                local edgeFadeRight = 0
                local edgeFadeBottom = 0
                
                -- Only apply if gradient is enabled (can add setting later)
                if self:GetSetting("enableAlphaGradient") ~= false then
                    pcall(function()
                        chatFrame:SetAlphaGradient(0, CreateVector2D(edgeFadeLeft, edgeFadeTop))
                        chatFrame:SetAlphaGradient(1, CreateVector2D(edgeFadeRight, edgeFadeBottom))
                    end)
                end
            end
        end
    end
end

-- Expose globally
_G[addonName] = ChatterNatter
