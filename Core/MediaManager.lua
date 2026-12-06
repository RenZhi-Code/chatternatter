local addonName, ChatterNatter = ...

-- Media Manager
-- Simple media (fonts, textures, sounds) registration system
-- Alternative to LibSharedMedia for addons that don't use Ace3

local MediaManager = {}
ChatterNatter.MediaManager = MediaManager

-- Storage for registered media
local registeredFonts = {}

-- Register a font
function MediaManager:RegisterFont(name, path)
    if not name or not path then
        return false
    end

    registeredFonts[name] = path
    return true
end

-- Get font path by name
function MediaManager:GetFont(name)
    if name and not registeredFonts[name] then
        self:ImportSharedMedia()
    end
    return registeredFonts[name]
end

-- Get list of all registered font names
function MediaManager:GetFontList()
    self:ImportSharedMedia()
    local fonts = {}
    for name, _ in pairs(registeredFonts) do
        table.insert(fonts, name)
    end
    table.sort(fonts)
    return fonts
end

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

    for _, fontInfo in ipairs(fontFiles) do
        local filename = fontInfo[1]
        local displayName = fontInfo[2]
        local fullPath = fontsPath .. filename

        mediaManager:RegisterFont(displayName, fullPath)
    end
end

-- Initialize with Blizzard default fonts and import from LibSharedMedia if available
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
        print("|cff00ff00ChatterNatter:|r Registered " .. #self:GetFontList() .. " fonts.")
    end

    -- Fonts from LibSharedMedia-3.0 (if another addon loaded it)
    self:ImportSharedMedia()
end

--  LibSharedMedia-3.0
--
--  ChatterNatter does not ship LSM. Other addons (SharedMedia, ElvUI, ...)
--  often load AFTER us - "SharedMedia" sorts after "ChatterNatter" - so a
--  one-off import at ADDON_LOADED misses their media. Instead the lists are
--  read whenever they are asked for, and LSM's "registered" callback keeps
--  the font table current.
local lsmCallbackSet = false

local function GetLSM()
    if not LibStub then return nil end
    local ok, lsm = pcall(LibStub, "LibSharedMedia-3.0", true)
    if ok then return lsm end
    return nil
end

function MediaManager:ImportSharedMedia()
    local LSM = GetLSM()
    if not LSM then return end

    local ok, lsmFonts = pcall(LSM.HashTable, LSM, "font")
    if ok and type(lsmFonts) == "table" then
        for fontName, fontPath in pairs(lsmFonts) do
            if type(fontName) == "string" and type(fontPath) == "string"
                and not registeredFonts[fontName] then
                registeredFonts[fontName] = fontPath
            end
        end
    end

    if not lsmCallbackSet and LSM.RegisterCallback then
        lsmCallbackSet = true
        pcall(LSM.RegisterCallback, MediaManager, "LibSharedMedia_Registered", function(_, mediaType, key)
            if mediaType == "font" and key and not registeredFonts[key] then
                local okF, path = pcall(LSM.Fetch, LSM, "font", key, true)
                if okF and type(path) == "string" then
                    registeredFonts[key] = path
                end
            end
        end)
    end
end

--  Backgrounds and borders (edit box styling)
--
--  Built-in Blizzard textures, plus anything registered with LSM. Built-in
--  names match LSM's own names so the lists merge without duplicates.
--  "None" always maps to no texture.
local NONE = "None"

local BUILTIN_MEDIA = {
    background = {
        ["Solid"]                           = "Interface\\Buttons\\WHITE8X8",
        ["Blizzard Tooltip"]                = "Interface\\Tooltips\\UI-Tooltip-Background",
        ["Blizzard Chat Background"]        = "Interface\\ChatFrame\\ChatFrameBackground",
        ["Blizzard Dialog Background"]      = "Interface\\DialogFrame\\UI-DialogBox-Background",
        ["Blizzard Dialog Background Dark"] = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        ["Blizzard Dialog Background Gold"] = "Interface\\DialogFrame\\UI-DialogBox-Gold-Background",
        ["Blizzard Marble"]                 = "Interface\\FrameGeneral\\UI-Background-Marble",
        ["Blizzard Rock"]                   = "Interface\\FrameGeneral\\UI-Background-Rock",
        ["Blizzard Parchment"]              = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal",
    },
    border = {
        ["Solid"]                     = "Interface\\Buttons\\WHITE8X8",
        ["Blizzard Tooltip"]          = "Interface\\Tooltips\\UI-Tooltip-Border",
        ["Blizzard Dialog"]           = "Interface\\DialogFrame\\UI-DialogBox-Border",
        ["Blizzard Dialog Gold"]      = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
        ["Blizzard Party"]            = "Interface\\CHARACTERFRAME\\UI-Party-Border",
        ["Blizzard Chat Bubble"]      = "Interface\\Tooltips\\ChatBubble-Backdrop",
        ["Blizzard Achievement Wood"] = "Interface\\AchievementFrame\\UI-Achievement-WoodBorder",
    },
}

-- Names available for a media kind ("background" or "border"), sorted,
-- with "None" and "Solid" first.
function MediaManager:GetMediaList(kind)
    local seen, names = {}, {}
    local builtins = BUILTIN_MEDIA[kind] or {}
    for name in pairs(builtins) do
        seen[name] = true
        names[#names + 1] = name
    end
    local LSM = GetLSM()
    if LSM then
        local ok, list = pcall(LSM.HashTable, LSM, kind)
        if ok and type(list) == "table" then
            for name, path in pairs(list) do
                if type(name) == "string" and type(path) == "string"
                    and name ~= NONE and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
        end
    end
    table.sort(names, function(a, b)
        if a == "Solid" then return b ~= "Solid" end
        if b == "Solid" then return false end
        return a < b
    end)
    table.insert(names, 1, NONE)
    return names
end

-- Texture path for a media name, or nil for "None" / unknown names.
function MediaManager:FetchMedia(kind, name)
    if not name or name == NONE then return nil end
    local builtins = BUILTIN_MEDIA[kind]
    if builtins and builtins[name] then return builtins[name] end
    local LSM = GetLSM()
    if LSM then
        local ok, path = pcall(LSM.Fetch, LSM, kind, name, true)
        if ok and type(path) == "string" then return path end
    end
    return nil
end

--  Chat font with script fallbacks
--
--  A single font file only covers the scripts it was made for: pick a custom
--  Latin font and Chinese/Korean/Taiwanese chat turns into empty boxes.
--  Newer clients (12.x) can build a font FAMILY - one font object that uses a
--  different file per script. Ours uses the player's chosen font for Latin
--  and Cyrillic and the game's own CJK fonts for the rest.
--  Older clients have no CreateFontFamily; callers then fall back to SetFont.
local SCRIPT_FALLBACK_FILES = {
    korean             = "Fonts\\2002.ttf",
    simplifiedchinese  = "Fonts\\ARKai_T.ttf",
    traditionalchinese = "Fonts\\blei00d.TTF",
}

local chatFamily          -- the family object once built
local chatFamilyFailed    -- true if this client cannot build one

-- Returns a font family object for chat set to (path, size, flags), or nil
-- when the client does not support families.
function MediaManager:GetChatFontFamily(path, size, flags)
    if chatFamilyFailed or type(CreateFontFamily) ~= "function" then return nil end
    flags = flags or ""

    if not chatFamily then
        local members = {
            { alphabet = "roman",   file = path, height = size, flags = flags },
            { alphabet = "russian", file = path, height = size, flags = flags },
        }
        for script, file in pairs(SCRIPT_FALLBACK_FILES) do
            members[#members + 1] = { alphabet = script, file = file, height = size, flags = flags }
        end
        local ok, family = pcall(CreateFontFamily, "ChatterNatterChatFontFamily", members)
        if not ok or not family then
            chatFamilyFailed = true
            return nil
        end
        chatFamily = family
    end

    -- Re-point every member at the current settings.
    local ok = pcall(function()
        for _, script in ipairs({ "roman", "russian" }) do
            chatFamily:GetFontObjectForAlphabet(script):SetFont(path, size, flags)
        end
        for script, file in pairs(SCRIPT_FALLBACK_FILES) do
            chatFamily:GetFontObjectForAlphabet(script):SetFont(file, size, flags)
        end
    end)
    if not ok then return nil end
    return chatFamily
end

-- Give a chat frame the chat font. Uses the script-fallback family where the
-- client supports it, otherwise a plain SetFont. Returns true on success.
function MediaManager:ApplyChatFont(chatFrame, path, size, flags)
    local family = self:GetChatFontFamily(path, size, flags)
    if family then
        return pcall(chatFrame.SetFontObject, chatFrame, family)
    end
    return false
end

return MediaManager
