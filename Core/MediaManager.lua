local addonName, ChatterNatter = ...

--- Media Manager
-- Simple media (fonts, textures, sounds) registration system
-- Alternative to LibSharedMedia for addons that don't use Ace3

local MediaManager = {}
ChatterNatter.MediaManager = MediaManager

-- Storage for registered media
local registeredFonts = {}

--- Register a font
-- @param name Display name of the font
-- @param path Path to the font file
function MediaManager:RegisterFont(name, path)
    if not name or not path then
        return false
    end

    registeredFonts[name] = path
    return true
end

--- Get font path by name
-- @param name Font name
-- @return Font path or nil
function MediaManager:GetFont(name)
    return registeredFonts[name]
end

--- Get list of all registered font names
-- @return Table of font names
function MediaManager:GetFontList()
    local fonts = {}
    for name, _ in pairs(registeredFonts) do
        table.insert(fonts, name)
    end
    table.sort(fonts)
    return fonts
end

-- Register fonts from the fonts folder
-- Note: WoW doesn't have file system access, so we manually list fonts here
-- To add a new font, add it to the fontFiles table below
local function RegisterCustomFonts(mediaManager)
    local fontsPath = "Interface\\AddOns\\ChatterNatter\\fonts\\"
    
    -- List of all font files in the fonts folder
    -- Format: {filename, displayName}
    local fontFiles = {
        {"BarlowCondensed-Bold.otf", "Barlow Condensed Bold"},
        {"Montserrat-Regular.ttf", "Montserrat"},
        {"OpenSans-Regular.ttf", "Open Sans"},
        {"Roboto-Regular.ttf", "Roboto"},
    }
    
    -- Register each font
    for _, fontInfo in ipairs(fontFiles) do
        local filename = fontInfo[1]
        local displayName = fontInfo[2]
        local fullPath = fontsPath .. filename
        
        -- Register the font
        mediaManager:RegisterFont(displayName, fullPath)
    end
end

--- Initialize with Blizzard default fonts and import from LibSharedMedia if available
function MediaManager:Initialize()
    -- Register Blizzard's built-in fonts
    self:RegisterFont("Friz Quadrata", "Fonts\\FRIZQT__.TTF")
    self:RegisterFont("Friz Quadrata TT", "Fonts\\FRIZQT__.TTF")
    self:RegisterFont("Arial Narrow", "Fonts\\ARIALN.TTF")
    self:RegisterFont("Skurri", "Fonts\\skurri.ttf")
    self:RegisterFont("Morpheus", "Fonts\\MORPHEUS.TTF")

    -- Register custom fonts from addon fonts folder
    RegisterCustomFonts(self)
    
    -- Debug: Log registered fonts
    if ChatterNatter:GetSetting("debug") then
        local fontList = self:GetFontList()
        print("|cff00ff00ChatterNatter:|r Registered " .. #fontList .. " fonts:")
        for _, fontName in ipairs(fontList) do
            print("  - " .. fontName)
        end
    end

    -- Try to import fonts from LibSharedMedia-3.0 if it's loaded by another addon
    if LibStub then
        local LSM = LibStub("LibSharedMedia-3.0", true)
        if LSM then
            local lsmFonts = LSM:HashTable("font")
            if lsmFonts then
                for fontName, fontPath in pairs(lsmFonts) do
                    if not registeredFonts[fontName] then
                        self:RegisterFont(fontName, fontPath)
                    end
                end
            end
        end
    end
end

return MediaManager
