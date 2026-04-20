local addonName, ChatterNatter = ...

-- Custom Dropdown System
-- Provides a cleaner, more modern dropdown API than Blizzard's UIDropDownMenu

local Dropdown = {}
ChatterNatter.Dropdown = Dropdown

-- Create a modern dropdown button
function Dropdown:Create(parent, name, width, options)
    options = options or {}
    width = width or 200
    
    local frame = CreateFrame("Frame", name, parent, "BackdropTemplate")
    frame:SetSize(width, 32)
    
    -- Create the button
    local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
    button:SetAllPoints(frame)
    button:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 4, top = 4, right = 4, bottom = 4 }
    })
    button:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
    button:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    
    -- Hover state
    button:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.15, 0.15, 0.15, 0.9)
        self:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end)
    button:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
        self:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    end)
    
    -- Text
    local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", button, "LEFT", 8, 0)
    text:SetPoint("RIGHT", button, "RIGHT", -24, 0)
    text:SetJustifyH("LEFT")
    text:SetText(options.defaultText or "Select...")
    button.text = text
    
    -- Arrow icon
    local arrow = button:CreateTexture(nil, "ARTWORK")
    arrow:SetPoint("RIGHT", button, "RIGHT", -8, 0)
    arrow:SetSize(16, 16)
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    button.arrow = arrow
    
    -- Dropdown menu frame
    local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(1000)
    menu:Hide()
    menu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 4, top = 4, right = 4, bottom = 4 }
    })
    menu:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
    menu:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    
    -- Scroll frame for menu items
    local scrollFrame = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -24, 4)
    
    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(width - 8)
    scrollFrame:SetScrollChild(scrollChild)
    
    frame.button = button
    frame.menu = menu
    frame.scrollChild = scrollChild
    frame.width = width
    frame.items = {}
    frame.selectedValue = nil
    frame.onChange = options.onChange
    
    -- Toggle menu
    button:SetScript("OnClick", function(self)
        if menu:IsShown() then
            menu:Hide()
            if frame.clickFrame then
                frame.clickFrame:Hide()
            end
        else
            Dropdown:ShowMenu(frame)
        end
    end)
    
    -- Close menu when clicking outside
    local function CloseMenu()
        if menu:IsShown() then
            menu:Hide()
            if frame.clickFrame then
                frame.clickFrame:Hide()
            end
        end
    end
    
    -- Close on escape
    frame:SetScript("OnHide", CloseMenu)
    
    -- Close when clicking outside
    local clickFrame = CreateFrame("Frame", nil, UIParent)
    clickFrame:SetAllPoints(UIParent)
    clickFrame:EnableMouse(true)
    clickFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    clickFrame:SetFrameLevel(999)
    clickFrame:Hide()
    clickFrame:SetScript("OnMouseDown", function(self)
        CloseMenu()
    end)
    frame.clickFrame = clickFrame
    
    return frame
end

-- Set dropdown items
function Dropdown:SetItems(dropdown, items)
    dropdown.items = items
    
    -- Clear existing buttons
    for _, btn in ipairs(dropdown.menuButtons or {}) do
        btn:Hide()
        btn:SetParent(nil)
    end
    dropdown.menuButtons = {}
    
    -- Create buttons for each item
    local yOffset = -4
    for i, item in ipairs(items) do
        local btn = CreateFrame("Button", nil, dropdown.scrollChild, "BackdropTemplate")
        btn:SetSize(dropdown.width - 8, 24)
        btn:SetPoint("TOPLEFT", dropdown.scrollChild, "TOPLEFT", 0, yOffset)
        
        -- Background
        btn:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        })
        btn:SetBackdropColor(0, 0, 0, 0)
        
        -- Hover state
        btn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(0.2, 0.2, 0.2, 0.5)
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(0, 0, 0, 0)
        end)
        
        -- Text
        local text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        text:SetPoint("LEFT", btn, "LEFT", 8, 0)
        text:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
        text:SetJustifyH("LEFT")
        text:SetText(item.text or item)
        btn.text = text
        
        -- Checkmark for selected item
        local check = btn:CreateTexture(nil, "ARTWORK")
        check:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
        check:SetSize(16, 16)
        check:SetTexture("Interface\\Common\\Indicator-Yellow")
        check:Hide()
        btn.check = check
        
        -- Click handler
        btn:SetScript("OnClick", function()
            local value = item.value or item
            Dropdown:SetValue(dropdown, value, item.text or item)
            dropdown.menu:Hide()
            dropdown.clickFrame:Hide()
        end)
        
        table.insert(dropdown.menuButtons, btn)
        yOffset = yOffset - 24
    end
    
    -- Update scroll child height
    dropdown.scrollChild:SetHeight(math.max(#items * 24 + 8, 50))
end

-- Set selected value
function Dropdown:SetValue(dropdown, value, displayText)
    dropdown.selectedValue = value
    
    -- Find display text if not provided
    if not displayText then
        for _, item in ipairs(dropdown.items) do
            if (item.value or item) == value then
                displayText = item.text or item
                break
            end
        end
    end
    
    if displayText then
        dropdown.button.text:SetText(displayText)
    end
    
    -- Update checkmarks
    if dropdown.menuButtons then
        for _, btn in ipairs(dropdown.menuButtons) do
            local item = dropdown.items[btn:GetID()]
            if item then
                local itemValue = item.value or item
                if itemValue == value then
                    btn.check:Show()
                else
                    btn.check:Hide()
                end
            end
        end
    end
    
    -- Call onChange callback
    if dropdown.onChange then
        dropdown.onChange(value, displayText)
    end
end

-- Get selected value
function Dropdown:GetValue(dropdown)
    return dropdown.selectedValue
end

-- Show menu
function Dropdown:ShowMenu(dropdown)
    if not dropdown.items or #dropdown.items == 0 then
        return
    end
    
    -- Position menu below button
    local button = dropdown.button
    local point, relativeTo, relativePoint, x, y = button:GetPoint()
    
    dropdown.menu:ClearAllPoints()
    dropdown.menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
    dropdown.menu:SetSize(dropdown.width, math.min(#dropdown.items * 24 + 8, 200))
    dropdown.menu:Show()
    
    -- Show click frame to close on outside click
    dropdown.clickFrame:Show()
    
    -- Update checkmarks
    if dropdown.menuButtons then
        for i, btn in ipairs(dropdown.menuButtons) do
            btn:SetID(i)
            local item = dropdown.items[i]
            if item then
                local itemValue = item.value or item
                if itemValue == dropdown.selectedValue then
                    btn.check:Show()
                else
                    btn.check:Hide()
                end
            end
        end
    end
end

-- Helper: Create items array from simple list
function Dropdown:CreateItemsFromList(list, getTextFunc, getValueFunc)
    local items = {}
    for i, item in ipairs(list) do
        table.insert(items, {
            text = getTextFunc and getTextFunc(item, i) or tostring(item),
            value = getValueFunc and getValueFunc(item, i) or item
        })
    end
    return items
end
