local addonName, ChatterNatter = ...

-- Object pools
-- Provides efficient reuse of font strings and textures

local ObjectPool = {}
ChatterNatter.ObjectPool = ObjectPool

-- Pool storage
local fontStringPools = {}
local texturePools = {}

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

function ObjectPool:GetTexturePool(parent, layer)
    local key = tostring(parent) .. "_" .. (layer or "BACKGROUND")

    if not texturePools[key] then
        texturePools[key] = CreateTexturePool(parent, layer or "BACKGROUND")
    end

    return texturePools[key]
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

end
