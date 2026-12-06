local addonName, ChatterNatter = ...

local Customizer = {}
ChatterNatter.LootCurrencyCustomizer = Customizer

-- Default categories with prefixes and colors
local DEFAULT_CATEGORIES = {
    {id = "LOOT", text = "LOOT", color = "ffff0000", enabled = true, description = "Item loot messages"},
    {id = "CURRENCY", text = "CURRENCY", color = "ffff9900", enabled = true, description = "Currency gains/losses"},
    {id = "MONEY", text = "Money", color = "ffffff00", enabled = true, description = "Gold/silver/copper"},
    {id = "REP", text = "Rep", color = "ff00ff00", enabled = true, description = "Faction reputation"},
    {id = "XP", text = "XP", color = "ff00ffff", enabled = true, description = "Experience points"},
    {id = "HONOR", text = "Honor", color = "ff4a86e8", enabled = true, description = "Honor points"},
    {id = "TRADESKILL", text = "Tradeskill", color = "ffff00ff", enabled = true, description = "Crafting messages"},
    {id = "MISC", text = "Misc", color = "ffffffff", enabled = true, description = "Miscellaneous rewards"},
}

-- Category order for display
local CATEGORY_ORDER = {"LOOT", "CURRENCY", "MONEY", "REP", "XP", "HONOR", "TRADESKILL", "MISC"}

-- Initialize database with default values
function Customizer:InitializeDatabase()
    if not ChatterNatterDB.lootCurrencyPrefixes then
        ChatterNatterDB.lootCurrencyPrefixes = {}
    end

    for _, category in ipairs(DEFAULT_CATEGORIES) do
        if not ChatterNatterDB.lootCurrencyPrefixes[category.id] then
            ChatterNatterDB.lootCurrencyPrefixes[category.id] = {
                text = category.text,
                color = category.color,
                enabled = category.enabled
            }
        end
    end
end

-- Create color picker for a category
local function CreateColorPicker(parent, categoryId, onColorChanged)
    local UI = ChatterNatter.UI
    return UI.CreateColorSwatch(parent,
        function()
            local settings = ChatterNatterDB.lootCurrencyPrefixes[categoryId]
            if settings then return UI.HexToRGB(settings.color) end
        end,
        function(r, g, b)
            ChatterNatterDB.lootCurrencyPrefixes[categoryId].color = UI.RGBToHex(r, g, b)
            if onColorChanged then onColorChanged() end
        end)
end

-- Create a row for a category
local function CreateCategoryRow(parent, category, yOffset, onUpdate)
    -- Row layout
    local CHECKBOX_X = 0
    local LABEL_X_OFFSET = 5
    local LABEL_WIDTH = 180
    local INPUT_X_OFFSET = 10
    local INPUT_WIDTH = 120
    local INPUT_HEIGHT = 20
    local COLOR_PICKER_X_OFFSET = 10
    local COLOR_PICKER_SIZE = 20
    local PREVIEW_X_OFFSET = 10
    local RESET_BUTTON_WIDTH = 60
    local RESET_BUTTON_HEIGHT = 22
    local RESET_BUTTON_RIGHT_OFFSET = 10

    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)
    row:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    row:SetHeight(30)

    -- Enable checkbox
    local checkbox = CreateFrame("CheckButton", nil, row, "ChatConfigCheckButtonTemplate")
    checkbox:SetPoint("LEFT", row, "LEFT", CHECKBOX_X, 0)
    checkbox:SetChecked(ChatterNatterDB.lootCurrencyPrefixes[category.id].enabled)
    checkbox:SetScript("OnClick", function(self)
        ChatterNatterDB.lootCurrencyPrefixes[category.id].enabled = self:GetChecked()
        if onUpdate then onUpdate() end
    end)

    -- Category description
    local desc = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    desc:SetPoint("LEFT", checkbox, "RIGHT", LABEL_X_OFFSET, 0)
    desc:SetText(category.description)
    desc:SetWidth(LABEL_WIDTH)
    desc:SetJustifyH("LEFT")

    -- Text input
    local input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    input:SetPoint("LEFT", desc, "RIGHT", INPUT_X_OFFSET, 0)
    input:SetSize(INPUT_WIDTH, INPUT_HEIGHT)
    input:SetAutoFocus(false)
    input:SetMaxLetters(12)
    input:SetText(ChatterNatterDB.lootCurrencyPrefixes[category.id].text)
    input:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        ChatterNatterDB.lootCurrencyPrefixes[category.id].text = text
        if onUpdate then onUpdate() end
    end)
    input:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    input:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)

    -- Color picker
    local colorPicker = CreateColorPicker(row, category.id, onUpdate)
    colorPicker:SetSize(COLOR_PICKER_SIZE, COLOR_PICKER_SIZE)
    colorPicker:SetPoint("LEFT", input, "RIGHT", COLOR_PICKER_X_OFFSET, 0)

    -- Preview - use dynamic width anchored to right edge
    local preview = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    preview:SetPoint("LEFT", colorPicker, "RIGHT", PREVIEW_X_OFFSET, 0)
    preview:SetPoint("RIGHT", row, "RIGHT", -(RESET_BUTTON_WIDTH + RESET_BUTTON_RIGHT_OFFSET + 5), 0)
    preview:SetJustifyH("LEFT")

    local function updatePreview()
        local settings = ChatterNatterDB.lootCurrencyPrefixes[category.id]
        if settings.enabled then
            preview:SetText("|c" .. settings.color .. settings.text .. "|r")
        else
            preview:SetText("|cff888888(disabled)|r")
        end
    end
    updatePreview()

    row.updatePreview = updatePreview

    -- Reset button - anchor to right edge
    local resetBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    resetBtn:SetPoint("RIGHT", row, "RIGHT", -RESET_BUTTON_RIGHT_OFFSET, 0)
    resetBtn:SetSize(RESET_BUTTON_WIDTH, RESET_BUTTON_HEIGHT)
    ChatterNatter.UI:StyleSidebarButton(resetBtn)
    local resetBtnText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetBtnText:SetPoint("CENTER")
    resetBtnText:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        -- Find default settings
        local defaultSettings
        for _, defCat in ipairs(DEFAULT_CATEGORIES) do
            if defCat.id == category.id then
                defaultSettings = defCat
                break
            end
        end

        if defaultSettings then
            ChatterNatterDB.lootCurrencyPrefixes[category.id].text = defaultSettings.text
            ChatterNatterDB.lootCurrencyPrefixes[category.id].color = defaultSettings.color
            ChatterNatterDB.lootCurrencyPrefixes[category.id].enabled = defaultSettings.enabled

            input:SetText(defaultSettings.text)
            checkbox:SetChecked(defaultSettings.enabled)

            colorPicker:SetBackdropColor(ChatterNatter.UI.HexToRGB(defaultSettings.color))

            updatePreview()
            if onUpdate then onUpdate() end
        end
    end)

    return row
end

-- Show the customizer window
function Customizer:Show(frame)
    self:InitializeDatabase()

    -- Clear all existing children to prevent overlapping
    local children = {frame:GetChildren()}
    for _, child in ipairs(children) do
        child:Hide()
        child:SetParent(nil)
    end
    local regions = {frame:GetRegions()}
    for _, region in ipairs(regions) do
        if region:IsObjectType("FontString") or region:IsObjectType("Texture") then
            region:Hide()
            region:SetParent(nil)
        end
    end

    -- Title
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -15)
    title:SetText("Loot/Currency Prefix Customization")

    -- Subtitle
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -5)
    subtitle:SetText("Customize the prefix labels and colors for system messages")
    local warning = ChatterNatter.UI and ChatterNatter.UI.ChatRestyleWarning and ChatterNatter.UI:ChatRestyleWarning()
    if warning then subtitle:SetText(warning) end

    -- Message style: ChatterNatter layout / Blizzard wording + prefix / Blizzard
    local styleLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    styleLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -66)
    styleLabel:SetText("Message style:")

    local styleNote = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    styleNote:SetTextColor(0.7, 0.7, 0.7)
    styleNote:SetJustifyH("LEFT")

    local STYLE_NOTES = {
        chatternatter = "ChatterNatter's compact layout, with the prefixes below.",
        prefix = "The game's own wording, with the prefix below in front.",
        blizzard = "Loot, currency, rep, XP and similar lines are left exactly as the game writes them.",
        custom = "Your own layout for each kind of message. Edit them under Custom layouts below.",
    }

    local refreshPreview -- set once the preview panel exists

    if ChatterNatter.Dropdown then
        local styleDropdown = ChatterNatter.Dropdown:Create(frame, nil, 220, {
            onChange = function(value)
                ChatterNatter:SetSetting("systemMessageStyle", value)
                styleNote:SetText(STYLE_NOTES[value] or "")
                Customizer:ApplyCustomPrefixes()
                if refreshPreview then refreshPreview() end
            end
        })
        styleDropdown:SetPoint("LEFT", styleLabel, "RIGHT", 10, 0)
        ChatterNatter.Dropdown:SetItems(styleDropdown, Customizer.STYLES)
        ChatterNatter.Dropdown:SetValue(styleDropdown, Customizer:GetStyle())
        styleNote:SetPoint("LEFT", styleDropdown, "RIGHT", 10, 0)
        styleNote:SetPoint("RIGHT", frame, "RIGHT", -20, 0)
    end
    styleNote:SetText(STYLE_NOTES[Customizer:GetStyle()] or "")

    -- Scroll frame for categories
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -96)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 116)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local scrollWidth = scrollFrame:GetWidth() - 20
    scrollChild:SetSize(scrollWidth, #CATEGORY_ORDER * 35)
    scrollFrame:SetScrollChild(scrollChild)

    local rows = {}
    local templateRows = {}

    -- Preview panel
    local previewPanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    previewPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 40)
    previewPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 40)
    previewPanel:SetHeight(68)
    previewPanel:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    previewPanel:SetBackdropColor(0, 0, 0, 0.5)
    previewPanel:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local previewLabel = previewPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    previewLabel:SetPoint("TOPLEFT", previewPanel, "TOPLEFT", 10, -9)
    previewLabel:SetText("Live Preview:")

    -- Example lines as they'd appear in chat with the current style
    local SAMPLE_LINK = "|cffffffff|Hitem:2589::::::::1:::::::|h[Linen Cloth]|h|r"
    local SAMPLES = {
        { "LOOT_ITEM_SELF_MULTIPLE", SAMPLE_LINK, 4 },
        { "FACTION_STANDING_INCREASED", "Stormwind", 250 },
        { "COMBATLOG_XPGAIN_FIRSTPERSON", "Kobold Miner", 1250 },
    }
    local previewLines = {}
    for i = 1, #SAMPLES do
        local line = previewPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line:SetPoint("TOPLEFT", previewPanel, "TOPLEFT", 110, -9 - (i - 1) * 17)
        line:SetPoint("RIGHT", previewPanel, "RIGHT", -10, 0)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        previewLines[i] = line
    end

    local function updateSampleLines()
        for i, sample in ipairs(SAMPLES) do
            local ok, text = pcall(Customizer.PreviewLine, Customizer, sample[1], sample[2], sample[3])
            previewLines[i]:SetText(ok and text or "")
        end
    end

    local function updateAllPreviews()
        for _, row in ipairs(rows) do
            if row.updatePreview then
                row.updatePreview()
            end
        end

        -- Prefix edits apply to chat straight away, then show in the preview
        Customizer:ApplyCustomPrefixes()
        updateSampleLines()

        -- Custom layout examples use the prefixes too
        for _, trow in ipairs(templateRows) do trow.updateSample() end
    end

    refreshPreview = updateAllPreviews

    local yOffset = -5
    for i, catId in ipairs(CATEGORY_ORDER) do
        -- Find category data
        local categoryData
        for _, cat in ipairs(DEFAULT_CATEGORIES) do
            if cat.id == catId then
                categoryData = cat
                break
            end
        end

        if categoryData then
            local row = CreateCategoryRow(scrollChild, categoryData, yOffset, updateAllPreviews)
            table.insert(rows, row)
            yOffset = yOffset - 35
        end
    end

    -- Custom layouts (used when Message style is "Custom")
    yOffset = yOffset - 15
    local customTitle = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    customTitle:SetPoint("TOPLEFT", 10, yOffset)
    customTitle:SetText("Custom layouts")
    yOffset = yOffset - 22

    local customNote = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    customNote:SetPoint("TOPLEFT", 10, yOffset)
    customNote:SetPoint("RIGHT", scrollChild, "RIGHT", -10, 0)
    customNote:SetJustifyH("LEFT")
    customNote:SetTextColor(0.7, 0.7, 0.7)
    customNote:SetText("Used when Message style is Custom. Type a layout with the words in braces below; "
        .. "press Enter to apply. Leave a box empty for the default.")
    yOffset = yOffset - 20

    local tokenLines = {}
    for _, t in ipairs(Customizer.TOKENS) do
        tokenLines[#tokenLines + 1] = "|cffffd100{" .. t[1] .. "}|r  " .. t[2]
    end
    tokenLines[#tokenLines + 1] = "|cffffd100{c:ff8800}|r...|cffffd100{/c}|r  colour the text between (hex RRGGBB)"
    local tokenHelp = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tokenHelp:SetPoint("TOPLEFT", 20, yOffset)
    tokenHelp:SetJustifyH("LEFT")
    tokenHelp:SetSpacing(2)
    tokenHelp:SetText(table.concat(tokenLines, "\n"))
    yOffset = yOffset - (#tokenLines * 14) - 12

    for _, kind in ipairs(Customizer.KINDS) do
        local row = CreateFrame("Frame", nil, scrollChild)
        row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 10, yOffset)
        row:SetPoint("RIGHT", scrollChild, "RIGHT", -10, 0)
        row:SetHeight(44)

        local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("TOPLEFT", 0, -4)
        label:SetWidth(115)
        label:SetJustifyH("LEFT")
        label:SetText(kind.label)

        local resetBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
        resetBtn:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        resetBtn:SetSize(60, 22)
        ChatterNatter.UI:StyleSidebarButton(resetBtn)
        local resetText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        resetText:SetPoint("CENTER")
        resetText:SetText("Reset")

        local input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
        input:SetPoint("TOPLEFT", row, "TOPLEFT", 125, -1)
        input:SetPoint("RIGHT", resetBtn, "LEFT", -10, 0)
        input:SetHeight(20)
        input:SetAutoFocus(false)
        input:SetMaxLetters(200)
        input:SetText(Customizer:GetTemplate(kind.id))
        input:SetCursorPosition(0)

        local sample = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sample:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -4, -4)
        sample:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        sample:SetJustifyH("LEFT")
        sample:SetWordWrap(false)

        local trow = {}
        function trow.updateSample(text)
            local template = text
            if template == nil or template == "" then template = Customizer:GetTemplate(kind.id) end
            sample:SetText("|cff888888e.g.|r  " .. Customizer:RenderSample(kind.id, template))
        end

        local function commit(self)
            Customizer:SetTemplate(kind.id, self:GetText())
            if self:GetText() == "" then self:SetText(Customizer:GetTemplate(kind.id)) end
            trow.updateSample()
            Customizer:ApplyCustomPrefixes()
            updateSampleLines()
        end
        input:SetScript("OnTextChanged", function(self, userInput)
            if userInput then trow.updateSample(self:GetText()) end
        end)
        input:SetScript("OnEnterPressed", function(self) commit(self); self:ClearFocus() end)
        input:SetScript("OnEditFocusLost", commit)
        input:SetScript("OnEscapePressed", function(self)
            self:SetText(Customizer:GetTemplate(kind.id))
            trow.updateSample()
            self:ClearFocus()
        end)

        resetBtn:SetScript("OnClick", function()
            Customizer:SetTemplate(kind.id, nil)
            input:SetText(Customizer:GetTemplate(kind.id))
            input:SetCursorPosition(0)
            trow.updateSample()
            Customizer:ApplyCustomPrefixes()
            updateSampleLines()
        end)

        trow.updateSample()
        templateRows[#templateRows + 1] = trow
        yOffset = yOffset - 48
    end

    scrollChild:SetHeight(math.abs(yOffset) + 10)

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    resetAllBtn:SetSize(120, 25)
    ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    local resetAllBtnText = resetAllBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetAllBtnText:SetPoint("CENTER")
    resetAllBtnText:SetText("Reset All")
    resetAllBtn:SetScript("OnClick", function()
        for _, category in ipairs(DEFAULT_CATEGORIES) do
            ChatterNatterDB.lootCurrencyPrefixes[category.id].text = category.text
            ChatterNatterDB.lootCurrencyPrefixes[category.id].color = category.color
            ChatterNatterDB.lootCurrencyPrefixes[category.id].enabled = category.enabled
        end

        -- Reload the UI
        frame:Hide()
        Customizer:Show(frame)
        frame:Show()
    end)

    -- Initial preview update
    updateAllPreviews()
end

-- Get prefix for a category (checks custom settings first, then defaults)
function Customizer:GetPrefix(categoryId)
    if ChatterNatterDB and ChatterNatterDB.lootCurrencyPrefixes and ChatterNatterDB.lootCurrencyPrefixes[categoryId] then
        local settings = ChatterNatterDB.lootCurrencyPrefixes[categoryId]

        if not settings.enabled then
            return nil  -- Category is disabled
        end

        return "|c" .. settings.color .. settings.text .. "|r"
    end

    -- Fallback to defaults
    for _, cat in ipairs(DEFAULT_CATEGORIES) do
        if cat.id == categoryId then
            return "|c" .. cat.color .. cat.text .. "|r"
        end
    end

    return nil
end

--  Applying the formats
--
--  Classic-engine clients: the formats are written straight into Blizzard's
--  global strings, so the game builds the lines in our style.
--
--  Midnight-engine clients (Retail 12.x / Forever): Blizzard's secure chat code
--  reads those globals, and an addon-written global taints it. So the globals
--  are never touched there. Instead every original string is turned into a
--  "reader" (a Lua pattern that recognises a finished line built from it and
--  pulls out its values); the display engine's processor below re-renders a
--  matching line with our format. Same look, nothing of Blizzard's changed.

-- Blizzard's untouched strings, remembered the first time we see each one
-- (before classic clients overwrite them).
local blizzardText = {}

-- Readers built from blizzardText, most specific first.
local readers = {}

local LUA_MAGIC = "[%^%$%(%)%%%.%[%]%*%+%-%?]"

-- Turn one printf-style string ("You receive loot: %s x%d.") into a reader.
-- Handles %s %d %i %f %g, precision (%.1f), positional (%2$s) and literal %%.
local function BuildReader(source)
    if type(source) ~= "string" or source == "" then return nil end

    local parts, slots = { "^" }, {}
    local literalChars = 0
    local nextSlot = 1
    local pos, len = 1, #source

    while pos <= len do
        local pct = source:find("%", pos, true)
        local chunk = source:sub(pos, (pct or (len + 1)) - 1)
        if chunk ~= "" then
            parts[#parts + 1] = (chunk:gsub(LUA_MAGIC, "%%%0"))
            literalChars = literalChars + #chunk
        end
        if not pct then break end

        if source:sub(pct + 1, pct + 1) == "%" then
            parts[#parts + 1] = "%%"
            literalChars = literalChars + 1
            pos = pct + 2
        else
            -- Optional "N$" argument position, then flags/width/precision.
            local position, afterPosition = source:match("^%%(%d+)%$()", pct)
            local conv, stop = source:match("^[-+ #0]*%d*%.?%d*([sdifg])()", afterPosition or (pct + 1))
            if not conv then
                return nil -- something we do not understand: never guess
            end
            local slot = tonumber(position)
            if not slot then
                slot = nextSlot
                nextSlot = nextSlot + 1
            end
            slots[#slots + 1] = { index = slot, numeric = conv ~= "s" }
            parts[#parts + 1] = (conv == "s") and "(.-)" or "(%-?[%d%.,]+)"
            pos = stop
        end
    end
    parts[#parts + 1] = "$"

    return { pattern = table.concat(parts), slots = slots, weight = literalChars }
end

-- The loot window reads loot messages with patterns built from these same
-- strings; after we change or restore them it must rebuild its patterns.
local function StringsChanged()
    local lt = ChatterNatter.LootTracker
    if lt and lt.ResetPatterns then lt:ResetPatterns() end
end

local function RememberBlizzardText(name)
    if blizzardText[name] == nil and type(_G[name]) == "string" then
        blizzardText[name] = _G[name]
    end
end

-- Re-render `text` if it was built from one of Blizzard's strings we have a
-- format for. Returns nil when nothing matched.
local NO_MATCH = {} -- shared, never written: found[1] is nil

local function Rewrite(text)
    for i = 1, #readers do
        local r = readers[i]
        -- Test first without collecting the values: this runs for every
        -- reader on every chat line, and almost all of them don't match.
        -- Only a hit builds the table.
        local found
        if text:find(r.pattern) then
            found = { text:match(r.pattern) }
        else
            found = NO_MATCH
        end
        if found[1] ~= nil and r.prepend then
            return r.prepend .. text
        end
        if found[1] ~= nil and r.custom then
            local values = {}
            for n, slot in ipairs(r.slots) do
                local v = found[n]
                if slot.numeric then
                    v = tonumber((tostring(v):gsub(",", ""))) or v
                end
                values[slot.index] = v
            end
            local ok, out = pcall(Customizer.RenderCustom, Customizer, r.custom, values)
            if ok and type(out) == "string" and out ~= "" then return out end
            return nil
        end
        if found[1] ~= nil then
            local values, highest = {}, 0
            for n, slot in ipairs(r.slots) do
                local v = found[n]
                if slot.numeric then
                    v = tonumber((tostring(v):gsub(",", ""))) or v
                end
                values[slot.index] = v
                if slot.index > highest then highest = slot.index end
            end
            local ok, out = pcall(string.format, r.format, unpack(values, 1, highest))
            if ok and type(out) == "string" and out ~= "" then
                return out
            end
            return nil
        end
    end
    return nil
end

function Customizer:RewriteLine(text)
    if #readers == 0 or type(text) ~= "string" or text == "" then return nil end
    return Rewrite(text)
end

-- `prepends` (optional): name -> prefix to put in front of Blizzard's own
-- line, used by the "Blizzard wording + prefix" style instead of `formats`.
function Customizer:CommitFormats(formats, prepends)
    local secure = ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()

    for name in pairs(formats) do RememberBlizzardText(name) end
    if prepends then
        for name in pairs(prepends) do RememberBlizzardText(name) end
    end

    if not secure then
        if prepends then
            for name, prefix in pairs(prepends) do
                if _G[name] ~= nil and blizzardText[name] then
                    _G[name] = prefix:gsub("%%", "%%%%") .. blizzardText[name]
                end
            end
            StringsChanged()
            return
        end
        for name, fmt in pairs(formats) do
            if _G[name] ~= nil then _G[name] = fmt end
        end
        StringsChanged()
        return
    end

    -- Midnight engine: build readers; never write a global.
    local list = {}
    for name, value in pairs(prepends or formats) do
        local reader = BuildReader(blizzardText[name])
        if reader then
            if prepends then reader.prepend = value else reader.format = value end
            reader.name = name
            list[#list + 1] = reader
        end
    end
    -- More fixed text = more specific ("...loot: %sx%d." before "...loot: %s.")
    table.sort(list, function(a, b) return a.weight > b.weight end)
    readers = list
end

-- How loot/currency/rep/XP/... lines look (Settings > Loot / Currency):
--   "chatternatter" - ChatterNatter's own layout (default)
--   "prefix"        - Blizzard's wording, with the category prefix in front
--   "blizzard"      - Blizzard's lines, untouched
Customizer.STYLES = {
    { value = "chatternatter", text = "ChatterNatter style" },
    { value = "prefix",        text = "Blizzard wording + prefix" },
    { value = "blizzard",      text = "Blizzard (unchanged)" },
    { value = "custom",        text = "Custom (your own layout)" },
}

--  Custom layouts
--
--  Each kind of message has one template the player writes, using tokens:
--    {prefix} {who} {item} {count} {amount} {faction} {standing} {source} {money}
--  plus {c:RRGGBB}...{/c} for colour. A Blizzard line is matched by a reader
--  built from Blizzard's own (possibly translated) string; `map` says which
--  of its values is which token, by argument number, so word order in other
--  languages doesn't matter. Strings not listed here are left as Blizzard's.
Customizer.TOKENS = {
    { "prefix",   "the category prefix (set above)" },
    { "who",      "who got it (\"You\" for your own)" },
    { "item",     "item or currency link" },
    { "count",    "\"x5\" for stacks, nothing for one" },
    { "amount",   "rep, XP or honor amount, with + or -" },
    { "faction",  "faction name" },
    { "standing", "new standing (Friendly, Honored...)" },
    { "source",   "what gave XP/honor (mob, zone)" },
    { "money",    "gold/silver/copper" },
    { "bonus",    "bonus/penalty details, e.g. (+625 Rested)" },
}

Customizer.KINDS = {
    { id = "LOOT", label = "Loot", category = "LOOT",
      default = "{prefix} {who} + {item} {count}",
      sample = { who = "You", item = "|cffffffff[Linen Cloth]|r", count = "x4" },
      strings = {
        { "LOOT_ITEM_SELF", { item = 1 } },
        { "LOOT_ITEM_SELF_MULTIPLE", { item = 1, count = 2 } },
        { "LOOT_ITEM_PUSHED_SELF", { item = 1 } },
        { "LOOT_ITEM_PUSHED_SELF_MULTIPLE", { item = 1, count = 2 } },
        { "LOOT_ITEM_CREATED_SELF", { item = 1 } },
        { "LOOT_ITEM_CREATED_SELF_MULTIPLE", { item = 1, count = 2 } },
        { "LOOT_ITEM_BONUS_ROLL_SELF", { item = 1 } },
        { "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", { item = 1, count = 2 } },
        { "LOOT_ITEM_REFUND", { item = 1 } },
        { "LOOT_ITEM_REFUND_MULTIPLE", { item = 1, count = 2 } },
        { "LOOT_ITEM", { who = 1, item = 2 } },
        { "LOOT_ITEM_MULTIPLE", { who = 1, item = 2, count = 3 } },
        { "LOOT_ITEM_PUSHED", { who = 1, item = 2 } },
        { "LOOT_ITEM_PUSHED_MULTIPLE", { who = 1, item = 2, count = 3 } },
        { "LOOT_ITEM_BONUS_ROLL", { who = 1, item = 2 } },
        { "LOOT_ITEM_BONUS_ROLL_MULTIPLE", { who = 1, item = 2, count = 3 } },
      } },
    { id = "CURRENCY", label = "Currency", category = "CURRENCY",
      default = "{prefix} + {item} {count}",
      sample = { item = "|cffffffff[Valorstones]|r", count = "x10" },
      strings = {
        { "CURRENCY_GAINED", { item = 1 } },
        { "CURRENCY_GAINED_MULTIPLE", { item = 1, count = 2 } },
        { "CURRENCY_GAINED_MULTIPLE_BONUS", { item = 1, count = 2 } },
      } },
    { id = "MONEY", label = "Money", category = "MONEY",
      default = "{prefix} {who} + {money}",
      sample = { who = "You", money = "1 Gold, 20 Silver" },
      strings = {
        { "YOU_LOOT_MONEY", { money = 1 } },
        { "LOOT_MONEY_SPLIT", { money = 1 } },
        { "GENERIC_MONEY_GAINED_RECEIPT", { money = 1 } },
        { "LOOT_MONEY", { who = 1, money = 2 } },
      } },
    { id = "REP", label = "Reputation", category = "REP",
      default = "{prefix} {faction} {amount} {bonus}",
      sample = { faction = "Stormwind", amount = "+250", bonus = "(+25 bonus)" },
      strings = {
        { "FACTION_STANDING_INCREASED", { faction = 1, amount = 2 } },
        { "FACTION_STANDING_INCREASED_ACH_BONUS", { faction = 1, amount = 2 }, nil, { { "+%s bonus", 3 } } },
        { "FACTION_STANDING_INCREASED_BONUS", { faction = 1, amount = 2 }, nil, { { "+%s RAF", 3 } } },
        { "FACTION_STANDING_INCREASED_DOUBLE_BONUS", { faction = 1, amount = 2 }, nil, { { "+%s RAF", 3 }, { "+%s bonus", 4 } } },
        { "FACTION_STANDING_INCREASED_GENERIC", { faction = 1 } },
        { "FACTION_STANDING_DECREASED", { faction = 1, amount = 2 }, "-" },
        { "FACTION_STANDING_DECREASED_GENERIC", { faction = 1 }, "-" },
      } },
    { id = "STANDING", label = "Standing change", category = "REP",
      default = "{prefix} {faction}: now {standing}",
      sample = { faction = "Stormwind", standing = "Honored" },
      strings = {
        { "FACTION_STANDING_CHANGED", { standing = 1, faction = 2 } },
        { "FACTION_STANDING_CHANGED_GUILDNAME", { standing = 1, faction = 2 } },
      } },
    { id = "XP", label = "Experience", category = "XP",
      default = "{prefix} {amount} {source} {bonus}",
      sample = { amount = "+1,250", source = "Kobold Miner", bonus = "(+625 Rested)" },
      strings = {
        { "COMBATLOG_XPGAIN_FIRSTPERSON", { source = 1, amount = 2 } },
        { "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP", { source = 1, amount = 2 }, nil, { { "+%s group", 3 } } },
        { "COMBATLOG_XPGAIN_FIRSTPERSON_RAID", { source = 1, amount = 2 }, nil, { { "-%s raid", 3 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION1", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION1_GROUP", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 }, { "+%s group", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION1_RAID", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 }, { "-%s raid", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION2", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION2_GROUP", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 }, { "+%s group", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION2_RAID", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 }, { "-%s raid", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION4", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION4_GROUP", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 }, { "+%s group", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION4_RAID", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 }, { "-%s raid", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION5", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION5_GROUP", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 }, { "+%s group", 5 } } },
        { "COMBATLOG_XPGAIN_EXHAUSTION5_RAID", { source = 1, amount = 2 }, nil, { { "%s %s penalty", 3, 4 }, { "-%s raid", 5 } } },
        { "COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED", { amount = 1 } },
        { "COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_GROUP", { amount = 1 }, nil, { { "+%s group", 2 } } },
        { "COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_RAID", { amount = 1 }, nil, { { "-%s raid", 2 } } },
        { "COMBATLOG_XPGAIN_QUEST", { amount = 1 }, nil, { { "%s %s", 2, 3 } } },
        { "ERR_QUEST_REWARD_EXP_I", { amount = 1 } },
        { "ERR_ZONE_EXPLORED_XP", { source = 1, amount = 2 } },
      } },
    { id = "HONOR", label = "Honor", category = "HONOR",
      default = "{prefix} {amount} {source} {bonus}",
      sample = { amount = "+45", source = "Thrall" },
      strings = {
        { "COMBATLOG_HONORAWARD", { amount = 1 } },
        { "COMBATLOG_HONORGAIN", { source = 1, amount = 3 } },
        { "COMBATLOG_HONORGAIN_EXHAUSTION1", { source = 1, amount = 3 }, nil, { { "%s %s", 4, 5 } } },
        { "COMBATLOG_HONORGAIN_NO_RANK", { source = 1, amount = 2 } },
        { "COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1", { source = 1, amount = 2 }, nil, { { "%s %s", 3, 4 } } },
      } },
    { id = "CRAFT", label = "Crafting", category = "TRADESKILL",
      default = "{prefix} {who} + {item} {count}",
      sample = { who = "You", item = "|cffffffff[Bolt of Linen Cloth]|r", count = "" },
      strings = {
        { "TRADESKILL_LOG_FIRSTPERSON", { item = 1 } },
        { "TRADESKILL_LOG_THIRDPERSON", { who = 1, item = 2 } },
        { "CREATED_ITEM", { who = 1, item = 2 } },
        { "CREATED_ITEM_MULTIPLE", { who = 1, item = 2, count = 3 } },
      } },
}

local KIND_BY_ID = {}
for _, kind in ipairs(Customizer.KINDS) do KIND_BY_ID[kind.id] = kind end

function Customizer:GetTemplate(kindId)
    local t = ChatterNatterDB and ChatterNatterDB.systemMessageTemplates
    local v = t and t[kindId]
    if type(v) == "string" and v ~= "" then return v end
    return KIND_BY_ID[kindId] and KIND_BY_ID[kindId].default or ""
end

function Customizer:SetTemplate(kindId, text)
    if not ChatterNatterDB then return end
    ChatterNatterDB.systemMessageTemplates = ChatterNatterDB.systemMessageTemplates or {}
    if text == nil or text == "" or (KIND_BY_ID[kindId] and text == KIND_BY_ID[kindId].default) then
        ChatterNatterDB.systemMessageTemplates[kindId] = nil
    else
        ChatterNatterDB.systemMessageTemplates[kindId] = text
    end
end

local function FormatNumber(n)
    if type(n) ~= "number" then return tostring(n) end
    if n ~= math.floor(n) then return tostring(n) end
    local digits = tostring(math.floor(math.abs(n)))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return formatted
end

-- Fill a template with token values. `fields` are already-final strings.
function Customizer:FillTemplate(template, fields)
    local out = template
        :gsub("{c:(%x%x%x%x%x%x)}", "|cff%1")
        :gsub("{/c}", "|r")
        :gsub("{(%a+)}", function(token)
            local v = fields[token]
            if v == nil then return nil end -- unknown token: leave it visible
            return v
        end)
    out = out:gsub("  +", " "):gsub("^ ", ""):gsub(" $", "")
    return out
end

local function PrefixFor(categoryId)
    return Customizer:GetPrefix(categoryId) or ""
end

-- custom = { kind = kindId, map = {token = argIndex}, sign = "-"|nil }
function Customizer:RenderCustom(custom, values)
    local kind = KIND_BY_ID[custom.kind]
    if not kind then return nil end
    local map = custom.map
    local function V(token)
        local i = map[token]
        if i then return values[i] end
        return nil
    end

    local count = V("count")
    local amount = V("amount")
    local amountText = ""
    if amount ~= nil then
        amountText = (custom.sign or "+") .. FormatNumber(amount)
    end

    -- {bonus}: "(+625 Rested, +50 group)" from the parts this string has
    local bonusText = ""
    if custom.bonus then
        local parts = {}
        for _, part in ipairs(custom.bonus) do
            local args, complete = {}, true
            for k = 2, #part do
                local v = values[part[k]]
                if v == nil or v == "" then complete = false break end
                args[#args + 1] = tostring(v)
            end
            if complete then
                local ok, piece = pcall(string.format, part[1], unpack(args))
                if ok and piece then parts[#parts + 1] = piece end
            end
        end
        if #parts > 0 then bonusText = "(" .. table.concat(parts, ", ") .. ")" end
    end

    local fields = {
        bonus    = bonusText,
        prefix   = PrefixFor(kind.category),
        who      = V("who") or (YOU or "You"),
        item     = V("item") or "",
        count    = (count ~= nil and tonumber(count) ~= 1) and ("x" .. tostring(count)) or "",
        amount   = amountText,
        faction  = V("faction") or "",
        standing = V("standing") or "",
        source   = V("source") or "",
        money    = V("money") or "",
    }
    return self:FillTemplate(self:GetTemplate(kind.id), fields)
end

-- Example line for the settings page.
function Customizer:RenderSample(kindId, template)
    local kind = KIND_BY_ID[kindId]
    if not kind then return "" end
    local fields = { prefix = PrefixFor(kind.category) }
    for _, t in ipairs(self.TOKENS) do
        if fields[t[1]] == nil then fields[t[1]] = kind.sample[t[1]] or "" end
    end
    return self:FillTemplate(template or self:GetTemplate(kindId), fields)
end

--  Live preview: an example line in the currently chosen style
-- Used when the client has no such string (and for the settings page offline).
local PREVIEW_FALLBACK = {
    LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d.",
    FACTION_STANDING_INCREASED = "Your %s reputation has increased by %d.",
    COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience.",
}

local CUSTOM_ENTRY -- name -> { kind, map, sign }
local function CustomEntryFor(name)
    if not CUSTOM_ENTRY then
        CUSTOM_ENTRY = {}
        for _, kind in ipairs(Customizer.KINDS) do
            for _, entry in ipairs(kind.strings) do
                CUSTOM_ENTRY[entry[1]] = { kind = kind.id, map = entry[2], sign = entry[3], bonus = entry[4] }
            end
        end
    end
    return CUSTOM_ENTRY[name]
end

-- How a message built from Blizzard string `name` with these values would
-- look in chat right now, in the chosen style.
function Customizer:PreviewLine(name, ...)
    RememberBlizzardText(name)
    local original = blizzardText[name] or PREVIEW_FALLBACK[name]
    if not original then return "" end
    local ok, plain = pcall(string.format, original, ...)
    if not ok and PREVIEW_FALLBACK[name] then
        ok, plain = pcall(string.format, PREVIEW_FALLBACK[name], ...)
    end
    if not ok then return "" end

    local style = self:GetStyle()
    if style == "blizzard" then
        return plain
    elseif style == "prefix" then
        local prefix = self._prefixes and self._prefixes[name]
        if prefix and prefix ~= "" then return prefix .. " " .. plain end
        return plain
    elseif style == "custom" then
        local entry = CustomEntryFor(name)
        if not entry then return plain end
        local okC, out = pcall(self.RenderCustom, self, entry, { ... })
        return (okC and out) or plain
    end
    local fmt = self._formats and self._formats[name]
    if fmt then
        local okF, out = pcall(string.format, fmt, ...)
        if okF then return out end
    end
    return plain
end

-- Custom style: readers for every listed string, rendering via templates.
-- Blizzard's strings stay untouched on every client.
function Customizer:CommitCustom()
    self:RestoreBlizzardFormats()
    local list = {}
    for _, kind in ipairs(self.KINDS) do
        for _, entry in ipairs(kind.strings) do
            local name, map, sign, bonus = entry[1], entry[2], entry[3], entry[4]
            RememberBlizzardText(name)
            local reader = BuildReader(blizzardText[name])
            if reader then
                reader.custom = { kind = kind.id, map = map, sign = sign, bonus = bonus }
                reader.name = name
                list[#list + 1] = reader
            end
        end
    end
    table.sort(list, function(a, b) return a.weight > b.weight end)
    readers = list
end

function Customizer:GetStyle()
    local style = ChatterNatter:GetSetting("systemMessageStyle")
    if style == "prefix" or style == "blizzard" or style == "custom" then return style end
    return "chatternatter"
end

-- Put every Blizzard string we changed back the way it was.
function Customizer:RestoreBlizzardFormats()
    readers = {}
    local secure = ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()
    if secure then return end -- globals are never written there
    for name, original in pairs(blizzardText) do
        if _G[name] ~= nil then _G[name] = original end
    end
    StringsChanged()
end

-- Apply custom prefixes to global strings
function Customizer:ApplyCustomPrefixes()
    self:InitializeDatabase()

    local style = self:GetStyle()
    if style == "blizzard" then
        self:RestoreBlizzardFormats()
        return
    end
    if style == "custom" then
        self:CommitCustom()
        return
    end

    -- Get custom prefixes (nil means category is disabled - use empty string to suppress)
    local lootPrefix = self:GetPrefix("LOOT") or ""
    local currencyPrefix = self:GetPrefix("CURRENCY") or ""
    local moneyPrefix = self:GetPrefix("MONEY") or ""
    local repPrefix = self:GetPrefix("REP") or ""
    local xpPrefix = self:GetPrefix("XP") or ""
    local honorPrefix = self:GetPrefix("HONOR") or ""
    local tradeskillPrefix = self:GetPrefix("TRADESKILL") or ""
    local miscPrefix = self:GetPrefix("MISC") or ""

    -- Custom display format for each Blizzard message string (same
    -- placeholders, in the same order, as the original).
    local F = {}
    local C = {} -- name -> category prefix (for the "prefix" style)

    -- Build the display formats (applied by CommitFormats below)
    -- Loot messages
    F.BATTLE_PET_LOOT_RECEIVED = lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff "; C.BATTLE_PET_LOOT_RECEIVED = lootPrefix
    F.LOOT_CURRENCY_REFUND = lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_CURRENCY_REFUND = lootPrefix
    F.LOOT_DISENCHANT_CREDIT = lootPrefix .. "|cffffffff |cff8e7cc3Disenchant|cffffffff |cfff6b26b%s|cffffffff "; C.LOOT_DISENCHANT_CREDIT = lootPrefix
    F.LOOT_ITEM = lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM = lootPrefix
    F.LOOT_ITEM_BONUS_ROLL = lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_BONUS_ROLL = lootPrefix
    F.LOOT_ITEM_BONUS_ROLL_MULTIPLE = lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_BONUS_ROLL_MULTIPLE = lootPrefix
    F.LOOT_ITEM_BONUS_ROLL_SELF = lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_BONUS_ROLL_SELF = lootPrefix
    F.LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE = lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE = lootPrefix
    F.LOOT_ITEM_CREATED_SELF = lootPrefix .. "|cffffffff |cff93c47dCreate|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_CREATED_SELF = lootPrefix
    F.LOOT_ITEM_CREATED_SELF_MULTIPLE = lootPrefix .. "|cffffffff |cff93c47dCreate|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_CREATED_SELF_MULTIPLE = lootPrefix
    F.LOOT_ITEM_MULTIPLE = lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_MULTIPLE = lootPrefix
    F.LOOT_ITEM_PUSHED = lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_PUSHED = lootPrefix
    F.LOOT_ITEM_PUSHED_MULTIPLE = lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_PUSHED_MULTIPLE = lootPrefix
    F.LOOT_ITEM_PUSHED_SELF = lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_PUSHED_SELF = lootPrefix
    F.LOOT_ITEM_PUSHED_SELF_MULTIPLE = lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_PUSHED_SELF_MULTIPLE = lootPrefix
    F.LOOT_ITEM_REFUND = lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_REFUND = lootPrefix
    F.LOOT_ITEM_REFUND_MULTIPLE = lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_REFUND_MULTIPLE = lootPrefix
    F.LOOT_ITEM_SELF = lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"; C.LOOT_ITEM_SELF = lootPrefix
    F.LOOT_ITEM_SELF_MULTIPLE = lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"; C.LOOT_ITEM_SELF_MULTIPLE = lootPrefix

    -- Currency
    F.CURRENCY_GAINED = currencyPrefix .. "|cffffffff |cffffffff+ %s|cffffffff"; C.CURRENCY_GAINED = currencyPrefix
    F.CURRENCY_GAINED_MULTIPLE = currencyPrefix .. "|cffffffff |cffffffff+ %s x%d|cffffffff"; C.CURRENCY_GAINED_MULTIPLE = currencyPrefix
    F.CURRENCY_GAINED_MULTIPLE_BONUS = currencyPrefix .. "|cffffffff |cff76a5afBonus Objective|cffffffff |cffffffff+ %s x%d|cffffffff"; C.CURRENCY_GAINED_MULTIPLE_BONUS = currencyPrefix
    F.CURRENCY_LOST_FROM_DEATH = currencyPrefix .. "|cffffffff |cffe06666Lost|cffffffff |cffffffff- %s x%d|cffffffff"; C.CURRENCY_LOST_FROM_DEATH = currencyPrefix

    -- Money
    F.LOOT_MONEY = moneyPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"; C.LOOT_MONEY = moneyPrefix
    F.LOOT_MONEY_REFUND = moneyPrefix .. "|cffffffff | |cffe06666Refund|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"; C.LOOT_MONEY_REFUND = moneyPrefix
    F.LOOT_MONEY_SPLIT = moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"; C.LOOT_MONEY_SPLIT = moneyPrefix
    F.YOU_LOOT_MONEY = moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"; C.YOU_LOOT_MONEY = moneyPrefix
    F.YOU_LOOT_MONEY_GUILD = moneyPrefix .. "|cffffffff | |cff93c47dGuild Bank|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s (+ %s guild bank)|cffffffff"; C.YOU_LOOT_MONEY_GUILD = moneyPrefix
    F.YOU_LOOT_MONEY_MOD = moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff%s (+ %s)|cffffffff"; C.YOU_LOOT_MONEY_MOD = moneyPrefix
    F.GENERIC_MONEY_GAINED_RECEIPT = moneyPrefix .. "|cffffffff | |cffccccccGeneric|cffffffff | |cffffffff+ %s|cffffffff"; C.GENERIC_MONEY_GAINED_RECEIPT = moneyPrefix

    -- Reputation
    F.FACTION_STANDING_CHANGED = repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - %s|cffffffff"; C.FACTION_STANDING_CHANGED = repPrefix
    F.FACTION_STANDING_CHANGED_GUILD = repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - Guild|cffffffff"; C.FACTION_STANDING_CHANGED_GUILD = repPrefix
    F.FACTION_STANDING_CHANGED_GUILDNAME = repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - %s|cffffffff"; C.FACTION_STANDING_CHANGED_GUILDNAME = repPrefix
    F.FACTION_STANDING_DECREASED = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff- %d|cffffffff"; C.FACTION_STANDING_DECREASED = repPrefix
    F.FACTION_STANDING_DECREASED_GENERIC = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff- %d|cffffffff"; C.FACTION_STANDING_DECREASED_GENERIC = repPrefix
    F.FACTION_STANDING_INCREASED = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d|cffffffff"; C.FACTION_STANDING_INCREASED = repPrefix
    F.FACTION_STANDING_INCREASED_ACH_BONUS = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_ACH_BONUS = repPrefix
    F.FACTION_STANDING_INCREASED_ACH_PART = repPrefix .. "|cffffffff | |cffcccccc:|cffffffff | |cffffffff(+ %.1f bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_ACH_PART = repPrefix
    F.FACTION_STANDING_INCREASED_BONUS = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f Recruit A Friend bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_BONUS = repPrefix
    F.FACTION_STANDING_INCREASED_DOUBLE_BONUS = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f Recruit A Friend bonus) (+ %.1f bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_DOUBLE_BONUS = repPrefix
    F.FACTION_STANDING_INCREASED_GENERIC = repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff "; C.FACTION_STANDING_INCREASED_GENERIC = repPrefix
    F.FACTION_STANDING_INCREASED_GUARDIAN = repPrefix .. "|cffffffff | |cffccccccGuardian|cffffffff | |cffffffff+ %d|cffffffff"; C.FACTION_STANDING_INCREASED_GUARDIAN = repPrefix
    F.FACTION_STANDING_INCREASED_REFER_PART = repPrefix .. "|cffffffff | |cffccccccRAF|cffffffff | |cffffffff(+ %.1f Recruit A Friend bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_REFER_PART = repPrefix
    F.FACTION_STANDING_INCREASED_REST_PART = repPrefix .. "|cffffffff | |cffccccccRested|cffffffff | |cffffffff(+ %.1f Rested bonus)|cffffffff"; C.FACTION_STANDING_INCREASED_REST_PART = repPrefix

    -- Experience
    F.COMBATLOG_XPGAIN_EXHAUSTION1 = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION1 = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION1_GROUP = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, + %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION1_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION1_RAID = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, - %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION1_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION2 = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION2 = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION2_GROUP = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, + %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION2_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION2_RAID = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, - %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION2_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION4 = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION4 = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION4_GROUP = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, + %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION4_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION4_RAID = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, - %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION4_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION5 = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION5 = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION5_GROUP = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, + %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION5_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_EXHAUSTION5_RAID = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, - %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_EXHAUSTION5_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (+ %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON_RAID = xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (- %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_GROUP = xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (+ %d group bonus)|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_GROUP = xpPrefix
    F.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_RAID = xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (- %d raid penalty)|cffffffff"; C.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_RAID = xpPrefix
    F.COMBATLOG_XPGAIN_QUEST = xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"; C.COMBATLOG_XPGAIN_QUEST = xpPrefix
    F.COMBATLOG_XPLOSS_FIRSTPERSON_UNNAMED = xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff- %d|cffffffff"; C.COMBATLOG_XPLOSS_FIRSTPERSON_UNNAMED = xpPrefix

    -- Honor
    F.COMBATLOG_DISHONORGAIN = honorPrefix .. "|cffffffff | |cffe06666:|cffffffff | |cffffffffDishonorable Kill|cffffffff"; C.COMBATLOG_DISHONORGAIN = honorPrefix
    F.COMBATLOG_HONORAWARD = honorPrefix .. "|cffffffff | |cffffffff+ %d|cffffffff"; C.COMBATLOG_HONORAWARD = honorPrefix
    F.COMBATLOG_HONORGAIN = honorPrefix .. "|cffffffff | |cfff6b26b%s (%s)|cffffffff | |cffffffff+ %d|cffffffff"; C.COMBATLOG_HONORGAIN = honorPrefix
    F.COMBATLOG_HONORGAIN_EXHAUSTION1 = honorPrefix .. "|cffffffff | |cfff6b26b%s (%s)|cffffffff | |cffffffff+ %d (%s %s bonus)|cffffffff"; C.COMBATLOG_HONORGAIN_EXHAUSTION1 = honorPrefix
    F.COMBATLOG_HONORGAIN_NO_RANK = honorPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d|cffffffff"; C.COMBATLOG_HONORGAIN_NO_RANK = honorPrefix
    F.COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1 = honorPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s %s bonus)|cffffffff"; C.COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1 = honorPrefix

    -- Tradeskill
    F.CREATED_ITEM = tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"; C.CREATED_ITEM = tradeskillPrefix
    F.CREATED_ITEM_MULTIPLE = tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s x%d|cffffffff"; C.CREATED_ITEM_MULTIPLE = tradeskillPrefix
    F.TRADESKILL_LOG_FIRSTPERSON = tradeskillPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"; C.TRADESKILL_LOG_FIRSTPERSON = tradeskillPrefix
    F.TRADESKILL_LOG_THIRDPERSON = tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"; C.TRADESKILL_LOG_THIRDPERSON = tradeskillPrefix
    F.OPEN_LOCK_OTHER = tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff "; C.OPEN_LOCK_OTHER = tradeskillPrefix
    F.OPEN_LOCK_SELF = tradeskillPrefix .. "|cffffffff | |cff93c47dYou|cffffffff "; C.OPEN_LOCK_SELF = tradeskillPrefix

    -- Misc
    F.ERR_QUEST_REWARD_EXP_I = miscPrefix .. "|cffffffff | |cffccccccExp|cffffffff | |cffffffff+ %d|cffffffff"; C.ERR_QUEST_REWARD_EXP_I = miscPrefix
    F.ERR_QUEST_REWARD_MONEY_S = miscPrefix .. "|cffffffff | |cffccccccMoney Received|cffffffff | |cffffffff+ %s|cffffffff"; C.ERR_QUEST_REWARD_MONEY_S = miscPrefix
    F.ERR_ZONE_EXPLORED_XP = "|cffffffffDiscovery XP|cffffffff | |cffcccccc%s|cffffffff | |cffffffff+ %d|cffffffff"

    -- Kept for the settings page's live preview
    self._formats, self._prefixes = F, C

    if style == "prefix" then
        local P = {}
        for name, prefix in pairs(C) do
            if prefix ~= "" then P[name] = prefix .. " " end
        end
        -- Restore first so strings whose category is now off go back too.
        self:RestoreBlizzardFormats()
        self:CommitFormats(F, P)
        return
    end

    self:CommitFormats(F)
end

-- Display-engine processor (Midnight-engine clients). Re-renders loot,
-- currency, money, reputation, XP, honor and tradeskill lines in our format.
-- Priority 4: before timestamps (5), so it sees the plain Blizzard line.
-- On classic clients `readers` stays empty and this is a no-op.
if ChatterNatter.RegisterAddMessageProcessor then
    ChatterNatter:RegisterAddMessageProcessor("LootCurrencyFormats", function(text)
        if ChatterNatter.IsSecret(text) then return text end
        return Customizer:RewriteLine(text) or text
    end, 4)
end
