local addonName, ChatterNatter = ...

-- ChatterNatter core

ChatterNatter = ChatterNatter or {}
ChatterNatter.version = "08.12.26"
ChatterNatter.addonName = addonName

-- Module registry
ChatterNatter.modules = {}

-- Simple event frame
local eventFrame = CreateFrame("Frame")
ChatterNatter.eventFrame = eventFrame

-- AddMessage hook processor registry
ChatterNatter.addMessageProcessors = {}
ChatterNatter.addMessageHooksInitialized = false

-- Register a module
-- Per-frame markers ("already hooked", saved originals, our buttons) kept in
-- OUR table, keyed by the frame. Nothing is written onto Blizzard frames:
-- on Retail/Forever even an unused field on a Blizzard frame is avoided.
local frameMarks = setmetatable({}, { __mode = "k" })

function ChatterNatter.GetMark(frame, key)
    local m = frame and frameMarks[frame]
    return m and m[key]
end

function ChatterNatter.SetMark(frame, key, value)
    if not frame then return end
    local m = frameMarks[frame]
    if not m then
        if value == nil then return end
        m = {}
        frameMarks[frame] = m
    end
    m[key] = value
end

function ChatterNatter:RegisterModule(name, module)
    if name and module then
        self.modules[name] = module
        self[name] = module -- Also accessible as ChatterNatter.ModuleName
    end
end

-- Initialize all registered modules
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

-- Register an AddMessage processor
-- Processors are called in order and can modify chat text
function ChatterNatter:RegisterAddMessageProcessor(name, processor, priority)
    if not name or not processor then return end

    -- Remove existing processor with same name
    for i = #self.addMessageProcessors, 1, -1 do
        if self.addMessageProcessors[i].name == name then
            table.remove(self.addMessageProcessors, i)
        end
    end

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

-- Unregister an AddMessage processor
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

-- AddMessage processor chain (classic-engine clients only -- see
-- ChatterNatter:IsSecureChatClient for why it is never installed on
-- Midnight-engine clients).
local function ProcessedAddMessage(self, text, r, g, b, ...)
    if not text then
        return self:ChatterNatter_OriginalAddMessage(text, r, g, b, ...)
    end

    -- Keep the untouched original. If processing produces
    -- anything other than a usable string we fall back to
    -- this rather than blanking the line.
    local originalText = text

    -- Patch 12+: a secret message must reach Blizzard's
    -- AddMessage completely untouched. Storing or processing
    -- it would perform string ops on a secret value and
    -- suppress the message. Pass it straight through.
    if ChatterNatter.IsSecret(text) then
        return self:ChatterNatter_OriginalAddMessage(text, r, g, b, ...)
    end

    local MS = ChatterNatter.MessageStorage
    if MS and MS:IsNeeded() then
        pcall(MS.AddMessage, MS, text, r, g, b, { chatFrame = self })
    end

    if ChatterNatter.addMessageProcessors then
        for _, processor in ipairs(ChatterNatter.addMessageProcessors) do
            local success, result = pcall(processor.fn, text, r, g, b, ...)
            if success then
                -- Only accept a non-empty string. A processor
                -- returning nil/false/"" means "no change",
                -- never "replace the message with nothing".
                if type(result) == "string" and result ~= "" then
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

    -- Never emit an empty line: if processing lost the text,
    -- restore the original rather than blanking the message.
    -- (The old code assigned text = "" here, which rendered
    -- a timestamp with no body.)
    if type(text) ~= "string" or text == "" then
        if ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r Warning: text became invalid after processing, restoring original")
        end
        text = originalText
    end

    return self:ChatterNatter_OriginalAddMessage(text, r, g, b, ...)
end

-- True while inside a group instance (dungeon/raid/scenario/arena/BG), which
-- is where Midnight-engine clients deliver secret chat payloads.
local function IsInRestrictedInstance()
    if type(IsInInstance) ~= "function" then return false end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok or not inInstance then return false end
    return instanceType == "party" or instanceType == "raid" or instanceType == "scenario"
        or instanceType == "arena" or instanceType == "pvp"
end

-- True on Midnight-engine clients (Retail 12.x and Forever).
-- Taint rule for these clients (confirmed on Forever):
-- NEVER write fields onto Blizzard chat frames or chat globals -- not even
-- function fields. A replaced ChatFrame.AddMessage taints Blizzard's secure
-- MessageEventHandler that reads it; the handler then dies on secret values
-- (e.g. SetLastTellTarget on a secret whisper sender) and messages vanish.
-- Putting the original back does NOT clean it: the slot stays addon-written.
-- So on these clients the processor chain is never installed; ChatterNatter
-- only observes chat through hooksecurefunc post-hooks (whose wrapper stays
-- secure) and changes message text only through Blizzard's message filters.
function ChatterNatter:IsSecureChatClient()
    return (self.VersionCompat and self.VersionCompat.HasSecretValues) and true or false
end

-- Plain-function forms of the two checks every module needs. Modules take a
-- local alias (local IsSecret = ChatterNatter.IsSecret) instead of keeping
-- their own copy.
function ChatterNatter.IsSecureClient()
    return ChatterNatter:IsSecureChatClient()
end

function ChatterNatter.IsSecret(v)
    if v == nil or not issecretvalue then return false end
    local ok, r = pcall(issecretvalue, v)
    return ok and r == true
end

-- True when message filters should stand down: a Midnight-engine client
-- inside a group instance. Always false on classic-engine clients.
function ChatterNatter:IsChatRestricted()
    return (self:IsSecureChatClient() and IsInRestrictedInstance()) and true or false
end

-- Register a function to run whenever IsChatRestricted() flips (entering or
-- leaving a group instance). Modules use it to add/remove their chat filters.
ChatterNatter.chatRestrictionCallbacks = {}
function ChatterNatter:OnChatRestrictionChanged(fn)
    if type(fn) == "function" then
        table.insert(self.chatRestrictionCallbacks, fn)
    end
end

local lastRestricted = nil
local restrictionFrame = CreateFrame("Frame")
restrictionFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
restrictionFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
restrictionFrame:SetScript("OnEvent", function()
    if not ChatterNatter:IsSecureChatClient() then return end
    local restricted = ChatterNatter:IsChatRestricted()
    if restricted == lastRestricted then return end
    lastRestricted = restricted
    for _, fn in ipairs(ChatterNatter.chatRestrictionCallbacks) do
        pcall(fn, restricted)
    end
end)

-- Run `fn(chatFrame, text, ...)` after every line the frame displays.
-- Use this instead of hooking AddMessage directly. hooksecurefunc's wrapper
-- reads as secure, so this is safe on every client. `text` may be a secret
-- value on Midnight-engine clients: check SafeText:IsSecret before using it.
function ChatterNatter:HookAddMessagePost(chatFrame, fn)
    if not (chatFrame and fn) then return end
    -- Midnight-engine clients: route through the display engine's single
    -- bridge, which only hooks chat frames Blizzard has OPENED (hooking an
    -- unopened frame taints Blizzard's pop-out/whisper-window copy loop).
    if self:IsSecureChatClient() and self.DisplayEngine and self.DisplayEngine.AddObserver then
        self.DisplayEngine:AddObserver(chatFrame, fn)
        return
    end
    hooksecurefunc(chatFrame, "AddMessage", fn)
end

-- Run `fn(chatFrame)` whenever the selected docked chat tab changes.
-- Classic-engine clients: hooksecurefunc on FCF_SelectDockFrame.
-- Midnight-engine clients: hooking FCF_* functions is a field-measured taint
-- source on these clients, so instead a watcher on OUR OWN
-- frame polls the selected tab and fires on change. Nothing Blizzard owns is
-- touched.
local dockSelectCallbacks = {}
local dockWatcher
function ChatterNatter:OnDockFrameSelected(fn)
    if type(fn) ~= "function" then return end

    if not self:IsSecureChatClient() then
        if FCF_SelectDockFrame then
            hooksecurefunc("FCF_SelectDockFrame", fn)
        end
        return
    end

    table.insert(dockSelectCallbacks, fn)
    if dockWatcher then return end

    dockWatcher = CreateFrame("Frame")
    local lastSelected = nil
    local elapsedSince = 0
    dockWatcher:SetScript("OnUpdate", function(_, elapsed)
        elapsedSince = elapsedSince + elapsed
        if elapsedSince < 0.1 then return end
        elapsedSince = 0

        local selected = (GeneralDockManager and GeneralDockManager.selected) or SELECTED_DOCK_FRAME
        if selected ~= lastSelected then
            lastSelected = selected
            for _, cb in ipairs(dockSelectCallbacks) do
                pcall(cb, selected)
            end
        end
    end)
end

-- Install the processor chain (classic-engine clients only; see
-- IsSecureChatClient). Installed once and never removed.
function ChatterNatter:InitializeAddMessageHooks()
    self.addMessageHooksInitialized = true
    if self:IsSecureChatClient() then return end

    local function Install(chatFrame)
        if chatFrame and chatFrame.AddMessage and chatFrame.ChatterNatter_OriginalAddMessage == nil then
            chatFrame.ChatterNatter_OriginalAddMessage = chatFrame.AddMessage
            chatFrame.AddMessage = ProcessedAddMessage
        end
    end

    for i = 1, NUM_CHAT_WINDOWS do
        Install(_G["ChatFrame" .. i])
    end

    -- Whisper / pet battle pop-out windows (ChatFrame11+) are made later,
    -- when first needed; give them the same processing as they appear.
    if hooksecurefunc and type(_G.FCF_OpenTemporaryWindow) == "function" and not self._tempWindowHook then
        self._tempWindowHook = true
        hooksecurefunc("FCF_OpenTemporaryWindow", function()
            if type(CHAT_FRAMES) == "table" then
                for _, name in ipairs(CHAT_FRAMES) do
                    Install(_G[name])
                end
            end
        end)
    end
end

-- Refresh all chat frames
-- Refresh all modules (call RefreshAll on each module)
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

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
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
            local okFlags, _, _, currentFlags = pcall(fontObject.GetFont, fontObject)
            local flags = (okFlags and currentFlags) or ""
            local style = self:GetSetting("fontStyle")
            if style and style ~= "NONE" then flags = style end

            -- Prefer the script-fallback font family (12.x clients); it keeps
            -- CJK text readable with a custom font.
            local usedFamily = self.MediaManager and self.MediaManager.ApplyChatFont
                and self.MediaManager:ApplyChatFont(chatFrame, fontPath, fontSize, flags)

            -- Try to set the font on the font object
            local fontSuccess = usedFamily or pcall(function()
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

            -- Text shadow (on by default, like Blizzard's chat). The display
            -- engine copies the frame's shadow onto its own text layer.
            local shadowOn = self:GetSetting("chatFontShadow") ~= false
            pcall(chatFrame.SetShadowOffset, chatFrame, shadowOn and 1 or 0, shadowOn and -1 or 0)
            if shadowOn then pcall(chatFrame.SetShadowColor, chatFrame, 0, 0, 0, 1) end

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
                -- Background colour/gradient comes from the chosen skin.
                if self.Skins and self.Skins.PaintFill then
                    pcall(self.Skins.PaintFill, self.Skins, self.chatBG[i], alpha)
                else
                    self.chatBG[i]:SetColorTexture(0, 0, 0, alpha)
                end
                self.chatBG[i]:Show()
            end

            -- Apply skin (edges, shadow, input box, tabs)
            if self.Skins and self.Skins.ApplyToChatFrame then
                pcall(self.Skins.ApplyToChatFrame, self.Skins, chatFrame)

                if chatFrame.editBox and self.Skins.ApplyToEditBox then
                    pcall(self.Skins.ApplyToEditBox, self.Skins, chatFrame.editBox)
                end

                local tab = _G["ChatFrame" .. i .. "Tab"]
                -- Retail/Forever: tabs are drawn by TabOverlays, never skinned.
                if tab and self.Skins.ApplyToTab and not self:IsSecureChatClient() then
                    pcall(self.Skins.ApplyToTab, self.Skins, tab, (activeId ~= nil and i == activeId) or false)
                end
            end

            local lineSpacing = self:GetSetting("lineSpacing")
            if type(lineSpacing) == "number" then
                pcall(chatFrame.SetSpacing, chatFrame, lineSpacing)
            else
                pcall(chatFrame.SetSpacing, chatFrame, 0)
            end

            -- Indent wrapped lines (the display engine copies this setting
            -- onto its own layer, so both stay laid out the same).
            local indent = self:GetSetting("indentWrappedLines") == true
            if chatFrame.GetIndentedWordWrap and chatFrame.SetIndentedWordWrap then
                local okI, cur = pcall(chatFrame.GetIndentedWordWrap, chatFrame)
                if okI and (cur and true or false) ~= indent then
                    pcall(chatFrame.SetIndentedWordWrap, chatFrame, indent)
                end
            end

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
