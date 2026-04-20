local addonName, ChatterNatter = ...

-- Version Compatibility Module
-- Handles compatibility across Classic, Wrath, MOP, Retail, and future expansions

local VersionCompat = {}
ChatterNatter.VersionCompat = VersionCompat

-- Version detection
local wowVersion, wowBuild, wowDate, wowTocVersion = GetBuildInfo()
wowTocVersion = tonumber(wowTocVersion) or 0

-- Project ID is NOT returned by GetBuildInfo(). Use WOW_PROJECT_ID instead.
-- Fallback heuristics are used only if WOW_PROJECT_ID is unavailable.
local wowProject = _G.WOW_PROJECT_ID

-- Project IDs (from Chattynator)
local WOW_PROJECT_MAINLINE = _G.WOW_PROJECT_MAINLINE or 1
local WOW_PROJECT_CLASSIC = _G.WOW_PROJECT_CLASSIC or 2
local WOW_PROJECT_WRATH_CLASSIC = _G.WOW_PROJECT_WRATH_CLASSIC or 11
local WOW_PROJECT_CATACLYSM_CLASSIC = _G.WOW_PROJECT_CATACLYSM_CLASSIC or 14
local WOW_PROJECT_MISTS_CLASSIC = _G.WOW_PROJECT_MISTS_CLASSIC or 15

if not wowProject then
    -- Heuristic: Communities API exists only on Retail.
    wowProject = (C_Club ~= nil) and WOW_PROJECT_MAINLINE or WOW_PROJECT_CLASSIC
end

-- Detect game version
VersionCompat.IsRetail = (wowProject == WOW_PROJECT_MAINLINE)
VersionCompat.IsClassic = (wowProject == WOW_PROJECT_CLASSIC)
VersionCompat.IsWrath = (wowProject == WOW_PROJECT_WRATH_CLASSIC)
VersionCompat.IsCata = (wowProject == WOW_PROJECT_CATACLYSM_CLASSIC)
VersionCompat.IsMOP = (wowProject == WOW_PROJECT_MISTS_CLASSIC)
VersionCompat.TocVersion = wowTocVersion
-- Patch 12.0 (Midnight): secret values and taint restrict addon code in chat message path
VersionCompat.HasSecretValues = (type(issecretvalue) == "function") or (wowTocVersion >= 120000)

-- Feature detection
local features = {}

function VersionCompat:Initialize()
    self:DetectFeatures()
    self:CreateFallbacks()
end

function VersionCompat:DetectFeatures()
    -- Object pooling APIs (Retail 8.0+)
    features.hasFontStringPool = (CreateFontStringPool ~= nil)
    features.hasTexturePool = (CreateTexturePool ~= nil)
    features.hasFramePool = (CreateFramePool ~= nil)
    
    -- Encoding utilities (Retail 8.0+)
    features.hasEncodingUtil = (C_EncodingUtil ~= nil)
    
    -- Timer API (Retail 6.0+)
    features.hasCTimer = (C_Timer ~= nil)
    
    -- Combat lockdown (all versions)
    features.hasInCombatLockdown = (InCombatLockdown ~= nil)
    
    -- Secure call (all versions)
    features.hasSecureCall = (securecall ~= nil)
    
    -- String split (all versions)
    features.hasStrSplit = (strsplit ~= nil)
    
    -- Communities API (Retail only - Legion 7.0+)
    features.hasCClub = (C_Club ~= nil)
    features.hasClubStreamType = (Enum ~= nil and Enum.ClubStreamType ~= nil)
    
    -- Validate C_Club methods exist before using
    if features.hasCClub then
        features.hasGetGuildClubId = (C_Club.GetGuildClubId ~= nil)
        features.hasGetStreams = (C_Club.GetStreams ~= nil)
    end
    
    -- Chat frame message APIs (check availability)
    features.hasGetNumMessages = false
    features.hasGetMessageInfo = false
    if ChatFrame1 then
        features.hasGetNumMessages = (ChatFrame1.GetNumMessages ~= nil)
        features.hasGetMessageInfo = (ChatFrame1.GetMessageInfo ~= nil)
    end
    
    -- Chat window APIs (should be available in all versions)
    features.hasGetChatWindowMessages = (GetChatWindowMessages ~= nil)
    
    -- Frame control functions (should be available in all versions)
    features.hasFCFFunctions = (FCF_OpenNewWindow ~= nil)
    features.hasHookSecureFunc = (hooksecurefunc ~= nil)
    
    -- Store for reference
    self.features = features
end

function VersionCompat:CreateFallbacks()
    -- Fallback for C_Timer (Classic/Wrath)
    if not features.hasCTimer then
        if not C_Timer then
            C_Timer = {}
        end
        
        -- Simple timer implementation using OnUpdate
        local timers = {}
        local timerFrame = CreateFrame("Frame")
        timerFrame:Hide()
        local timerCounter = 0
        
        timerFrame:SetScript("OnUpdate", function(self, elapsed)
            local currentTime = GetTime()
            for id, timer in pairs(timers) do
                if timer and timer.active and currentTime >= timer.endTime then
                    timer.active = false
                    if timer.callback then
                        pcall(timer.callback)
                    end
                    timers[id] = nil
                end
            end
            
            -- Hide frame if no active timers
            if not next(timers) then
                self:Hide()
            end
        end)
        
        if not C_Timer.After then
            function C_Timer.After(delay, callback)
                timerCounter = timerCounter + 1
                local timer = {
                    id = timerCounter,
                    active = true,
                    endTime = GetTime() + (delay or 0),
                    callback = callback
                }
                timers[timerCounter] = timer
                timerFrame:Show()
                return timer
            end
        end
        
        if not C_Timer.NewTimer then
            function C_Timer.NewTimer(delay, callback)
                local timer = C_Timer.After(delay, callback)
                -- Add Cancel method for compatibility
                if timer then
                    timer.Cancel = function(self)
                        if timers[self.id] then
                            timers[self.id] = nil
                        end
                    end
                end
                return timer
            end
        end
    end
    
    -- Fallback for CreateFontStringPool (Classic/Wrath)
    if not features.hasFontStringPool then
        function CreateFontStringPool(parent, layer, minSize, font)
            local pool = {
                pool = {},
                parent = parent,
                layer = layer or "BACKGROUND",
                minSize = minSize or 0,
                font = font
            }
            
            function pool:Acquire()
                local fs = table.remove(self.pool)
                if not fs then
                    fs = self.parent:CreateFontString(nil, self.layer)
                    if self.font then
                        fs:SetFont(self.font, self.minSize)
                    end
                end
                return fs
            end
            
            function pool:Release(fs)
                if fs then
                    fs:Hide()
                    fs:SetText("")
                    table.insert(self.pool, fs)
                end
            end
            
            function pool:ReleaseAll()
                for _, fs in ipairs(self.pool) do
                    fs:Hide()
                    fs:SetText("")
                end
            end
            
            return pool
        end
    end
    
    -- Fallback for CreateTexturePool (Classic/Wrath)
    if not features.hasTexturePool then
        function CreateTexturePool(parent, layer)
            local pool = {
                pool = {},
                parent = parent,
                layer = layer or "BACKGROUND"
            }
            
            function pool:Acquire()
                local tex = table.remove(self.pool)
                if not tex then
                    tex = self.parent:CreateTexture(nil, self.layer)
                end
                return tex
            end
            
            function pool:Release(tex)
                if tex then
                    tex:Hide()
                    tex:SetTexture(nil)
                    table.insert(self.pool, tex)
                end
            end
            
            function pool:ReleaseAll()
                for _, tex in ipairs(self.pool) do
                    tex:Hide()
                    tex:SetTexture(nil)
                end
            end
            
            return pool
        end
    end
    
    -- Fallback for CreateFramePool (Classic/Wrath)
    if not features.hasFramePool then
        function CreateFramePool(frameType, parent, template, resetterFunc, frameLevel)
            local pool = {
                pool = {},
                frameType = frameType,
                parent = parent,
                template = template,
                resetterFunc = resetterFunc,
                frameLevel = frameLevel
            }
            
            function pool:Acquire()
                local frame = table.remove(self.pool)
                if not frame then
                    frame = CreateFrame(self.frameType, nil, self.parent, self.template)
                    if self.frameLevel then
                        frame:SetFrameLevel(self.frameLevel)
                    end
                else
                    if self.resetterFunc then
                        self.resetterFunc(frame)
                    end
                end
                return frame
            end
            
            function pool:Release(frame)
                if frame then
                    frame:Hide()
                    if self.resetterFunc then
                        self.resetterFunc(frame)
                    end
                    table.insert(self.pool, frame)
                end
            end
            
            function pool:ReleaseAll()
                for _, frame in ipairs(self.pool) do
                    frame:Hide()
                    if self.resetterFunc then
                        self.resetterFunc(frame)
                    end
                end
            end
            
            return pool
        end
    end
    
    -- Fallback for C_EncodingUtil (Classic/Wrath)
    if not features.hasEncodingUtil then
        C_EncodingUtil = {}
        
        function C_EncodingUtil.SerializeJSON(data)
            return data
        end
        
        function C_EncodingUtil.DeserializeJSON(data)
            if type(data) == "table" then
                return data
            end
            return {}
        end
    end
end

-- Check if a feature is available
function VersionCompat:HasFeature(featureName)
    return features[featureName] == true
end

-- Get version string
function VersionCompat:GetVersionString()
    local version = "Unknown"
    
    if self.IsRetail then
        version = "Retail"
    elseif self.IsMOP then
        version = "Mists of Pandaria Classic"
    elseif self.IsCata then
        version = "Cataclysm Classic"
    elseif self.IsWrath then
        version = "Wrath of the Lich King Classic"
    elseif self.IsClassic then
        version = "Classic"
    end
    
    return version .. " (TOC: " .. self.TocVersion .. ")"
end

-- Initialize on load
VersionCompat:Initialize()
