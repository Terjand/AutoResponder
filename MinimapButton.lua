-- AutoResponder minimap button: drag it around the minimap edge.
local ADDON_NAME, ns = ...
local AR = ns.AR

local ICON = "Interface\\Icons\\INV_Letter_15"
local button

local function Settings()
    return AR.db.minimap
end

local function UpdatePosition()
    if not button then return end
    local angle = math.rad(Settings().angle or 220)
    local x, y = math.cos(angle), math.sin(angle)

    -- Square minimaps (from some UI addons): push the button out to the corners.
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        x = math.max(-1, math.min(1, x * 1.414))
        y = math.max(-1, math.min(1, y * 1.414))
    end

    local radius = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    Settings().angle = math.deg(math.atan2(py - my, px - mx)) % 360
    UpdatePosition()
end

local function ShowTooltip(self)
    local db = AR.db
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("AutoResponder")
    if db.enabled then
        GameTooltip:AddLine("Auto replies: |cff00ff00ON|r" .. (db.onlyWhenAway and " (only while AFK/DND)" or ""), 1, 1, 1)
    else
        GameTooltip:AddLine("Auto replies: |cffff0000OFF|r", 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cffffd200Left-click|r to open settings", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("|cffffd200Right-click|r to turn replies on/off", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("|cffffd200Drag|r to move this button", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function CreateButton()
    local b = CreateFrame("Button", "AutoResponderMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = b:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            AR.db.enabled = not AR.db.enabled
            AR.Print("auto replies are now " .. (AR.db.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r") .. ".")
            AR:RefreshUI()
            if GameTooltip:IsOwned(self) then ShowTooltip(self) end
        else
            AR:ToggleUI()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", OnDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)

    return b
end

-- Called from AR:RefreshUI whenever settings change.
function AR:UpdateMinimapButton()
    if not self.db then return end
    if Settings().hide then
        if button then button:Hide() end
        return
    end
    if not button then button = CreateButton() end
    button.icon:SetDesaturated(not self.db.enabled)
    UpdatePosition()
    button:Show()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    AR:UpdateMinimapButton()
end)
