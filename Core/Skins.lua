local addonName, ChatterNatter = ...

-- Skin registry.

local Skins = {}
ChatterNatter.Skins = Skins

local registered = {}

function Skins:Register(key, def)
    if not key or not def then return end
    registered[key] = def
end

function Skins:List()
    local items = {}
    for key, def in pairs(registered) do
        table.insert(items, { value = key, text = def.label or key })
    end
    table.sort(items, function(a, b) return (a.text or "") < (b.text or "") end)
    return items
end

function Skins:GetCurrentKey()
    return "default"
end

function Skins:GetCurrent()
    return registered.default
end

function Skins:Initialize()
    -- Intentionally empty (single built-in skin).
end

local function EnsureTexture(parent, key, layer, subLayer)
    parent._cnSkin = parent._cnSkin or {}
    if not parent._cnSkin[key] then
        parent._cnSkin[key] = parent:CreateTexture(nil, layer or "BACKGROUND", nil, subLayer)
    end
    return parent._cnSkin[key]
end

function Skins:ApplyToChatFrame(chatFrame)
    local skin = self:GetCurrent()
    if not skin or not chatFrame then return end
    if not skin.applyChatFrame then return end
    pcall(skin.applyChatFrame, skin, chatFrame)
end

function Skins:ApplyToEditBox(editBox)
    local skin = self:GetCurrent()
    if not skin or not editBox then return end
    if not skin.applyEditBox then return end
    pcall(skin.applyEditBox, skin, editBox)
end

function Skins:ApplyToTab(tab, isActive)
    local skin = self:GetCurrent()
    if not skin or not tab then return end
    if not skin.applyTab then return end
    pcall(skin.applyTab, skin, tab, isActive)
end

function Skins:ApplyToButton(button)
    local skin = self:GetCurrent()
    if not skin or not button then return end
    if not skin.applyButton then return end
    pcall(skin.applyButton, skin, button)
end

-- Built-in skins
Skins:Register("default", {
    label = "Default",
    accent = { r = 1.0, g = 0.82, b = 0.0 },

    -- Hide Blizzard tab art and use a minimal "text + underline" look so tabs
    -- don't look like grey UI plates.
    applyTab = function(self, tab, isActive)
        -- Hide any prior skin textures we might have created in older versions.
        if tab._cnSkin then
            if tab._cnSkin.bg then tab._cnSkin.bg:Hide() end
            if tab._cnSkin.border then tab._cnSkin.border:Hide() end
        end

        -- Hide Blizzard artwork/regions (but keep the fontstring visible).
        if tab.GetNormalTexture and tab:GetNormalTexture() then tab:GetNormalTexture():SetAlpha(0) end
        if tab.GetHighlightTexture and tab:GetHighlightTexture() then tab:GetHighlightTexture():SetAlpha(0) end
        if tab.GetPushedTexture and tab:GetPushedTexture() then tab:GetPushedTexture():SetAlpha(0) end
        if tab.GetDisabledTexture and tab:GetDisabledTexture() then tab:GetDisabledTexture():SetAlpha(0) end
        if tab.GetRegions then
            for _, region in ipairs({ tab:GetRegions() }) do
                if region and region.GetObjectType and region:GetObjectType() == "Texture" and region.SetAlpha then
                    region:SetAlpha(0)
                end
            end
        end

        local underline = EnsureTexture(tab, "underline", "BORDER", 1)
        underline:ClearAllPoints()
        underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 6, 1)
        underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -6, 1)
        underline:SetHeight(2)
        local hasUnread = (not isActive) and (tab.hasUnread == true)
        if isActive then
            underline:SetColorTexture(self.accent.r, self.accent.g, self.accent.b, 0.9)
        elseif hasUnread then
            underline:SetColorTexture(1.0, 1.0, 0.0, 0.55)
        else
            underline:SetColorTexture(self.accent.r, self.accent.g, self.accent.b, 0)
        end
        underline:Show()

        local tabText = tab.Text or (tab.GetFontString and tab:GetFontString())
        if tabText and tabText.SetTextColor then
            if isActive then
                tabText:SetTextColor(self.accent.r, self.accent.g, self.accent.b)
            elseif hasUnread then
                tabText:SetTextColor(1.0, 1.0, 0.0)
            else
                tabText:SetTextColor(0.78, 0.78, 0.78)
            end
        end
        if tabText and tabText.SetAlpha then
            tabText:SetAlpha((isActive or hasUnread) and 1 or 0.75)
        end
        if tab.SetAlpha then
            tab:SetAlpha((isActive or hasUnread) and 1 or 0.75)
        end
    end,
})

return Skins
