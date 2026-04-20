local addonName, ChatterNatter = ...

-- Object pools
-- Provides efficient reuse of font strings and textures

local ObjectPool = {}
ChatterNatter.ObjectPool = ObjectPool

-- Pool storage
local fontStringPools = {}
local texturePools = {}
local framePools = {}

-- Create or get a font string pool
function ObjectPool:GetFontStringPool(parent, layer, font)
    local key = tostring(parent) .. "_" .. (layer or "BACKGROUND") .. "_" .. (font or "default")
    
    if not fontStringPools[key] then
        -- Use version-compatible pool creation
        if CreateFontStringPool then
            fontStringPools[key] = CreateFontStringPool(parent, layer or "BACKGROUND", 0, font)
        else
            -- Fallback for Classic/Wrath (should be handled by VersionCompat, but safety check)
            error("CreateFontStringPool not available and fallback not initialized")
        end
    end
    
    return fontStringPools[key]
end

-- Create or get a texture pool
function ObjectPool:GetTexturePool(parent, layer)
    local key = tostring(parent) .. "_" .. (layer or "BACKGROUND")
    
    if not texturePools[key] then
        texturePools[key] = CreateTexturePool(parent, layer or "BACKGROUND")
    end
    
    return texturePools[key]
end

-- Create or get a frame pool
function ObjectPool:GetFramePool(frameType, parent, template, resetterFunc, frameLevel)
    local key = frameType .. "_" .. tostring(parent) .. "_" .. (template or "none")
    
    if not framePools[key] then
        framePools[key] = CreateFramePool(frameType, parent, template, resetterFunc, frameLevel)
    end
    
    return framePools[key]
end

-- Release all pools (cleanup)
function ObjectPool:ReleaseAll()
    for _, pool in pairs(fontStringPools) do
        if pool and pool.ReleaseAll then
            pool:ReleaseAll()
        end
    end
    
    for _, pool in pairs(texturePools) do
        if pool and pool.ReleaseAll then
            pool:ReleaseAll()
        end
    end
    
    for _, pool in pairs(framePools) do
        if pool and pool.ReleaseAll then
            pool:ReleaseAll()
        end
    end
end

-- Helper: Acquire font string with automatic setup
function ObjectPool:AcquireFontString(parent, layer, font, text, point, relativeTo, relativePoint, x, y)
    local pool = self:GetFontStringPool(parent, layer, font)
    local fs = pool:Acquire()
    
    if fs then
        if text then fs:SetText(text) end
        if point then
            fs:ClearAllPoints()
            fs:SetPoint(point, relativeTo, relativePoint or point, x or 0, y or 0)
        end
        fs:Show()
    end
    
    return fs
end

-- Helper: Acquire texture with automatic setup
function ObjectPool:AcquireTexture(parent, layer, texture, point, relativeTo, relativePoint, x, y, width, height)
    local pool = self:GetTexturePool(parent, layer)
    local tex = pool:Acquire()
    
    if tex then
        if texture then tex:SetTexture(texture) end
        if point then
            tex:ClearAllPoints()
            tex:SetPoint(point, relativeTo, relativePoint or point, x or 0, y or 0)
        end
        if width and height then
            tex:SetSize(width, height)
        end
        tex:Show()
    end
    
    return tex
end
