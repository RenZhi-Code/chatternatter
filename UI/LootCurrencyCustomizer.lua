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

--- Initialize database with default values
function Customizer:InitializeDatabase()
    if not ChatterNatterDB.lootCurrencyPrefixes then
        ChatterNatterDB.lootCurrencyPrefixes = {}
    end

    -- Ensure all categories have entries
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

--- Create color picker for a category
local function CreateColorPicker(parent, categoryId, onColorChanged)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(20, 20)

    -- Create backdrop for color display
    button:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })

    -- Set initial color
    local settings = ChatterNatterDB.lootCurrencyPrefixes[categoryId]
    if settings then
        local colorHex = settings.color
        local r = tonumber(colorHex:sub(3,4), 16) / 255
        local g = tonumber(colorHex:sub(5,6), 16) / 255
        local b = tonumber(colorHex:sub(7,8), 16) / 255
        button:SetBackdropColor(r, g, b, 1)
    end

    -- Color picker callback
    button:SetScript("OnClick", function()
        local settings = ChatterNatterDB.lootCurrencyPrefixes[categoryId]
        if not settings then return end

        local colorHex = settings.color
        local r = tonumber(colorHex:sub(3,4), 16) / 255
        local g = tonumber(colorHex:sub(5,6), 16) / 255
        local b = tonumber(colorHex:sub(7,8), 16) / 255

        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b,
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                button:SetBackdropColor(r, g, b, 1)

                -- Convert to hex
                local colorHex = string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
                ChatterNatterDB.lootCurrencyPrefixes[categoryId].color = colorHex

                if onColorChanged then
                    onColorChanged()
                end
            end,
            cancelFunc = function()
                button:SetBackdropColor(r, g, b, 1)
                ChatterNatterDB.lootCurrencyPrefixes[categoryId].color = colorHex
                if onColorChanged then
                    onColorChanged()
                end
            end,
        })
    end)

    return button
end

--- Create a row for a category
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
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(resetBtn)
    end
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

            -- Update UI
            input:SetText(defaultSettings.text)
            checkbox:SetChecked(defaultSettings.enabled)

            -- Update color picker
            local r = tonumber(defaultSettings.color:sub(3,4), 16) / 255
            local g = tonumber(defaultSettings.color:sub(5,6), 16) / 255
            local b = tonumber(defaultSettings.color:sub(7,8), 16) / 255
            colorPicker:SetBackdropColor(r, g, b, 1)

            updatePreview()
            if onUpdate then onUpdate() end
        end
    end)

    return row
end

--- Show the customizer window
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

    -- Scroll frame for categories
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -60)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 80)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local scrollWidth = scrollFrame:GetWidth() - 20
    scrollChild:SetSize(scrollWidth, #CATEGORY_ORDER * 35)
    scrollFrame:SetScrollChild(scrollChild)

    -- Store row references for updates
    local rows = {}

    -- Preview panel
    local previewPanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    previewPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 40)
    previewPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 40)
    previewPanel:SetHeight(30)
    previewPanel:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    previewPanel:SetBackdropColor(0, 0, 0, 0.5)
    previewPanel:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local previewLabel = previewPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    previewLabel:SetPoint("LEFT", previewPanel, "LEFT", 10, 0)
    previewLabel:SetText("Live Preview:")

    local previewText = previewPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    previewText:SetPoint("LEFT", previewLabel, "RIGHT", 10, 0)
    previewText:SetPoint("RIGHT", previewPanel, "RIGHT", -10, 0)
    previewText:SetJustifyH("LEFT")

    -- Update preview function
    local function updateAllPreviews()
        -- Update all row previews
        for _, row in ipairs(rows) do
            if row.updatePreview then
                row.updatePreview()
            end
        end

        -- Build combined preview
        local preview = ""
        for _, catId in ipairs(CATEGORY_ORDER) do
            local settings = ChatterNatterDB.lootCurrencyPrefixes[catId]
            if settings and settings.enabled then
                if preview ~= "" then
                    preview = preview .. "  "
                end
                preview = preview .. "|c" .. settings.color .. settings.text .. "|r"
            end
        end
        previewText:SetText(preview)
    end

    -- Create category rows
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

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    resetAllBtn:SetSize(120, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    end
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

--- Get prefix for a category (checks custom settings first, then defaults)
function Customizer:GetPrefix(categoryId)
    if ChatterNatterDB and ChatterNatterDB.lootCurrencyPrefixes and ChatterNatterDB.lootCurrencyPrefixes[categoryId] then
        local settings = ChatterNatterDB.lootCurrencyPrefixes[categoryId]

        -- Check if this category is enabled
        if not settings.enabled then
            return nil  -- Category is disabled
        end

        -- Return formatted prefix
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

--- Apply custom prefixes to global strings
function Customizer:ApplyCustomPrefixes()
    self:InitializeDatabase()

    -- Get custom prefixes (nil means category is disabled - use empty string to suppress)
    local lootPrefix = self:GetPrefix("LOOT") or ""
    local currencyPrefix = self:GetPrefix("CURRENCY") or ""
    local moneyPrefix = self:GetPrefix("MONEY") or ""
    local repPrefix = self:GetPrefix("REP") or ""
    local xpPrefix = self:GetPrefix("XP") or ""
    local honorPrefix = self:GetPrefix("HONOR") or ""
    local tradeskillPrefix = self:GetPrefix("TRADESKILL") or ""
    local miscPrefix = self:GetPrefix("MISC") or ""

    -- Apply to global strings (this will be called on PLAYER_ENTERING_WORLD)
    -- Loot messages
    BATTLE_PET_LOOT_RECEIVED=lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff "
    LOOT_CURRENCY_REFUND=lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_DISENCHANT_CREDIT=lootPrefix .. "|cffffffff |cff8e7cc3Disenchant|cffffffff |cfff6b26b%s|cffffffff "
    LOOT_ITEM=lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_BONUS_ROLL=lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_BONUS_ROLL_MULTIPLE=lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_BONUS_ROLL_SELF=lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE=lootPrefix .. "|cffffffff |cff76a5afBonus|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_CREATED_SELF=lootPrefix .. "|cffffffff |cff93c47dCreate|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_CREATED_SELF_MULTIPLE=lootPrefix .. "|cffffffff |cff93c47dCreate|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_MULTIPLE=lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_PUSHED=lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_PUSHED_MULTIPLE=lootPrefix .. "|cffffffff |cfff6b26b%s|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_PUSHED_SELF=lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_PUSHED_SELF_MULTIPLE=lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_REFUND=lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_REFUND_MULTIPLE=lootPrefix .. "|cffffffff |cffe06666Refund|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"
    LOOT_ITEM_SELF=lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s|cffffffff"
    LOOT_ITEM_SELF_MULTIPLE=lootPrefix .. "|cffffffff |cff93c47dYou|cffffffff |cffffffff+ %s x%d|cffffffff"

    -- Currency
    CURRENCY_GAINED=currencyPrefix .. "|cffffffff |cffffffff+ %s|cffffffff"
    CURRENCY_GAINED_MULTIPLE=currencyPrefix .. "|cffffffff |cffffffff+ %s x%d|cffffffff"
    CURRENCY_GAINED_MULTIPLE_BONUS=currencyPrefix .. "|cffffffff |cff76a5afBonus Objective|cffffffff |cffffffff+ %s x%d|cffffffff"
    CURRENCY_LOST_FROM_DEATH=currencyPrefix .. "|cffffffff |cffe06666Lost|cffffffff |cffffffff- %s x%d|cffffffff"

    -- Money
    LOOT_MONEY=moneyPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"
    LOOT_MONEY_REFUND=moneyPrefix .. "|cffffffff | |cffe06666Refund|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"
    LOOT_MONEY_SPLIT=moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"
    YOU_LOOT_MONEY=moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"
    YOU_LOOT_MONEY_GUILD=moneyPrefix .. "|cffffffff | |cff93c47dGuild Bank|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s (+ %s guild bank)|cffffffff"
    YOU_LOOT_MONEY_MOD=moneyPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff%s (+ %s)|cffffffff"
    GENERIC_MONEY_GAINED_RECEIPT=moneyPrefix .. "|cffffffff | |cffccccccGeneric|cffffffff | |cffffffff+ %s|cffffffff"

    -- Reputation
    FACTION_STANDING_CHANGED=repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - %s|cffffffff"
    FACTION_STANDING_CHANGED_GUILD=repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - Guild|cffffffff"
    FACTION_STANDING_CHANGED_GUILDNAME=repPrefix .. "|cffffffff | |cff76a5afStanding|cffffffff | |cffffffff%s - %s|cffffffff"
    FACTION_STANDING_DECREASED=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff- %d|cffffffff"
    FACTION_STANDING_DECREASED_GENERIC=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff- %d|cffffffff"
    FACTION_STANDING_INCREASED=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d|cffffffff"
    FACTION_STANDING_INCREASED_ACH_BONUS=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f bonus)|cffffffff"
    FACTION_STANDING_INCREASED_ACH_PART=repPrefix .. "|cffffffff | |cffcccccc:|cffffffff | |cffffffff(+ %.1f bonus)|cffffffff"
    FACTION_STANDING_INCREASED_BONUS=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f Recruit A Friend bonus)|cffffffff"
    FACTION_STANDING_INCREASED_DOUBLE_BONUS=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff | |cffffffff+ %d (+ %.1f Recruit A Friend bonus) (+ %.1f bonus)|cffffffff"
    FACTION_STANDING_INCREASED_GENERIC=repPrefix .. "|cffffffff | |cff76a5af%s|cffffffff "
    FACTION_STANDING_INCREASED_GUARDIAN=repPrefix .. "|cffffffff | |cffccccccGuardian|cffffffff | |cffffffff+ %d|cffffffff"
    FACTION_STANDING_INCREASED_REFER_PART=repPrefix .. "|cffffffff | |cffccccccRAF|cffffffff | |cffffffff(+ %.1f Recruit A Friend bonus)|cffffffff"
    FACTION_STANDING_INCREASED_REST_PART=repPrefix .. "|cffffffff | |cffccccccRested|cffffffff | |cffffffff(+ %.1f Rested bonus)|cffffffff"

    -- Experience
    COMBATLOG_XPGAIN_EXHAUSTION1=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION1_GROUP=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, + %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION1_RAID=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, - %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION2=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION2_GROUP=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, + %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION2_RAID=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s bonus, - %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION4=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION4_GROUP=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, + %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION4_RAID=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, - %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION5=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION5_GROUP=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, + %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_EXHAUSTION5_RAID=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s exp %s penalty, - %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON_GROUP=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (+ %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON_RAID=xpPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (- %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED=xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_GROUP=xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (+ %d group bonus)|cffffffff"
    COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED_RAID=xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (- %d raid penalty)|cffffffff"
    COMBATLOG_XPGAIN_QUEST=xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff+ %d (%s exp %s bonus)|cffffffff"
    COMBATLOG_XPLOSS_FIRSTPERSON_UNNAMED=xpPrefix .. "|cffffffff | |cfff6b26bUnknown|cffffffff | |cffffffff- %d|cffffffff"

    -- Honor
    COMBATLOG_DISHONORGAIN=honorPrefix .. "|cffffffff | |cffe06666:|cffffffff | |cffffffffDishonorable Kill|cffffffff"
    COMBATLOG_HONORAWARD=honorPrefix .. "|cffffffff | |cffffffff+ %d|cffffffff"
    COMBATLOG_HONORGAIN=honorPrefix .. "|cffffffff | |cfff6b26b%s (%s)|cffffffff | |cffffffff+ %d|cffffffff"
    COMBATLOG_HONORGAIN_EXHAUSTION1=honorPrefix .. "|cffffffff | |cfff6b26b%s (%s)|cffffffff | |cffffffff+ %d (%s %s bonus)|cffffffff"
    COMBATLOG_HONORGAIN_NO_RANK=honorPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d|cffffffff"
    COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1=honorPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %d (%s %s bonus)|cffffffff"

    -- Tradeskill
    CREATED_ITEM=tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"
    CREATED_ITEM_MULTIPLE=tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s x%d|cffffffff"
    TRADESKILL_LOG_FIRSTPERSON=tradeskillPrefix .. "|cffffffff | |cff93c47dYou|cffffffff | |cffffffff+ %s|cffffffff"
    TRADESKILL_LOG_THIRDPERSON=tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff | |cffffffff+ %s|cffffffff"
    OPEN_LOCK_OTHER=tradeskillPrefix .. "|cffffffff | |cfff6b26b%s|cffffffff "
    OPEN_LOCK_SELF=tradeskillPrefix .. "|cffffffff | |cff93c47dYou|cffffffff "

    -- Misc
    ERR_QUEST_REWARD_EXP_I=miscPrefix .. "|cffffffff | |cffccccccExp|cffffffff | |cffffffff+ %d|cffffffff"
    ERR_QUEST_REWARD_MONEY_S=miscPrefix .. "|cffffffff | |cffccccccMoney Received|cffffffff | |cffffffff+ %s|cffffffff"
    ERR_ZONE_EXPLORED_XP="|cffffffffDiscovery XP|cffffffff | |cffcccccc%s|cffffffff | |cffffffff+ %d|cffffffff"
end
