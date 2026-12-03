-- AutoResponder settings window.
local ADDON_NAME, ns = ...
local AR = ns.AR

local frame
local selected = 1
local generalWidgets = {}
local editor = {}
local ruleButtons = {}

---------------------------------------------------------------------------
-- Widget helpers
---------------------------------------------------------------------------

local function AddTooltip(widget, text)
    if not text then return end
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", GameTooltip_Hide)
end

local function Header(parent, text, x, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function Check(parent, label, x, y, getter, setter, tooltip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(label)
    cb:SetScript("OnClick", function(self) setter(self:GetChecked() and true or false) end)
    cb.Refresh = function() cb:SetChecked(getter() and true or false) end
    AddTooltip(cb, tooltip)
    return cb
end

local function Edit(parent, label, x, y, width, getter, setter, tooltip)
    local lbl = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    lbl:SetPoint("TOPLEFT", x, y)
    lbl:SetText(label)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(width, 20)
    eb:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 6, -2)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", eb.ClearFocus)
    eb:SetScript("OnEnterPressed", eb.ClearFocus)
    eb:SetScript("OnTextChanged", function(self, userInput)
        if userInput then setter(self:GetText()) end
    end)
    eb.Refresh = function() eb:SetText(getter() or "") eb:SetCursorPosition(0) end
    AddTooltip(eb, tooltip)
    eb.label = lbl
    return eb
end

local function Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

---------------------------------------------------------------------------
-- Refreshing
---------------------------------------------------------------------------

local function CurrentRule()
    return AR.db.rules[selected]
end

local function RuleLabel(index, rule)
    local state = rule.enabled and "|cff00ff00on|r " or "|cff888888off|r"
    local kw = (rule.keywords and rule.keywords ~= "") and rule.keywords or "any message"
    local who = (rule.senders and rule.senders ~= "") and (" | " .. rule.senders) or ""
    return ("%d. %s  %s  |cffaaaaaa(%s%s)|r"):format(index, state, rule.name or "?", kw, who)
end

local function RefreshList()
    if not frame then return end
    local rules = AR.db.rules
    local child = frame.listChild
    for i, rule in ipairs(rules) do
        local b = ruleButtons[i]
        if not b then
            b = CreateFrame("Button", nil, child)
            b:SetSize(child:GetWidth(), 20)
            b:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.bg:SetColorTexture(0.2, 0.5, 1, 0.35)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", 4, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b.text:SetJustifyH("LEFT")
            b.text:SetWordWrap(false)
            b:SetScript("OnClick", function(self)
                selected = self.index
                AR:RefreshUI()
            end)
            ruleButtons[i] = b
        end
        b.index = i
        b.text:SetText(RuleLabel(i, rule))
        b.bg:SetShown(i == selected)
        b:Show()
    end
    for i = #rules + 1, #ruleButtons do ruleButtons[i]:Hide() end
    child:SetHeight(math.max(#rules * 20, 1))
end

local function RefreshEditor()
    if not frame then return end
    local rule = CurrentRule()
    frame.editor:SetShown(rule ~= nil)
    frame.noRules:SetShown(rule == nil)
    if not rule then return end
    for _, w in pairs(editor) do
        if w.Refresh then w.Refresh() end
    end
end

local function RefreshGeneral()
    for _, w in ipairs(generalWidgets) do w.Refresh() end
end

function AR:RefreshUI()
    if not self.db then return end
    self:UpdateMinimapButton()
    if not frame then return end
    if selected > #self.db.rules then selected = #self.db.rules end
    if selected < 1 then selected = 1 end
    RefreshGeneral()
    RefreshList()
    RefreshEditor()
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------

local function BuildGeneral(f)
    local db = function() return AR.db end
    local x = 16
    Header(f, "General", x, -32)

    local checks = {
        { "Enabled", "enabled", "Turn all automatic replies on or off. Also: /ar on, /ar off" },
        { "Only reply while I'm AFK or DND", "onlyWhenAway", "Stay silent unless you are flagged AFK or DND (/afk, /dnd)." },
        { "Don't reply while I'm in combat", "skipInCombat" },
        { "Ignore people on my friends list", "ignoreFriends" },
        { "Ignore Battle.net friends", "ignoreBNetFriends", "Also blocks all Battle.net whispers, since those always come from Battle.net friends." },
        { "Ignore guild members", "ignoreGuild" },
        { "Ignore people in my party/raid", "ignoreGroup" },
        { "Tell me in chat when a reply is sent", "notify" },
    }
    local minimapCheck = Check(f, "Show minimap button", x, -50 - #checks * 24,
        function() return not db().minimap.hide end,
        function(v) db().minimap.hide = not v; AR:UpdateMinimapButton() end,
        "Also: /ar minimap")
    generalWidgets[#generalWidgets + 1] = minimapCheck
    local y = -50
    for _, c in ipairs(checks) do
        local key = c[2]
        generalWidgets[#generalWidgets + 1] = Check(f, c[1], x, y,
            function() return db()[key] end,
            function(v) db()[key] = v; RefreshList(); AR:UpdateMinimapButton() end,
            c[3])
        y = y - 24
    end

    y = y - 24 - 8
    generalWidgets[#generalWidgets + 1] = Edit(f, "Cooldown per person (seconds)", x, y, 60,
        function() return tostring(db().cooldown or 300) end,
        function(v) db().cooldown = tonumber(v) or 0 end,
        "How long before the same rule will answer the same person again. Minimum 10 seconds, to avoid reply loops with other auto-responders.")
    generalWidgets[#generalWidgets + 1] = Edit(f, "Reply prefix", x + 150, y, 110,
        function() return db().prefix end,
        function(v) db().prefix = v end,
        "Added in front of every reply so people know it is automatic. Incoming messages starting with this prefix are never answered.")

    y = y - 54
    Header(f, "Listen to", x, y)
    y = y - 18
    for i, ch in ipairs(AR.CHANNELS) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local key = ch.key
        generalWidgets[#generalWidgets + 1] = Check(f, ch.label, x + col * 140, y - row * 22,
            function() return db().channels[key] end,
            function(v) db().channels[key] = v end,
            key ~= "WHISPER" and key ~= "BN_WHISPER" and "Replies are always sent as a private whisper, never to the channel itself." or nil)
    end

    y = y - 4 * 22 - 12
    generalWidgets[#generalWidgets + 1] = Edit(f, "Never reply to (comma separated)", x, y, 270,
        function() return db().blocklist end,
        function(v) db().blocklist = v end,
        "Names here never get an auto-reply, whatever the rules say. Use Name or Name-Realm (or a BattleTag like Name#1234).\nAlso: /ar block <name>")
end

local function BuildRules(f)
    local x = 320
    Header(f, "Rules  |cffaaaaaa(checked top to bottom, first match replies)|r", x, -32)

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", x, -52)
    scroll:SetSize(390, 140)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(390, 1)
    scroll:SetScrollChild(child)
    f.listChild = child

    local listBg = f:CreateTexture(nil, "BACKGROUND")
    listBg:SetPoint("TOPLEFT", scroll, -4, 4)
    listBg:SetPoint("BOTTOMRIGHT", scroll, 4, -4)
    listBg:SetColorTexture(0, 0, 0, 0.35)

    local function move(delta)
        local rules = AR.db.rules
        local target = selected + delta
        if not rules[selected] or not rules[target] then return end
        rules[selected], rules[target] = rules[target], rules[selected]
        selected = target
        AR:RefreshUI()
    end

    local newBtn = Button(f, "New", 70, function()
        table.insert(AR.db.rules, AR:NewRule())
        selected = #AR.db.rules
        AR:RefreshUI()
    end)
    newBtn:SetPoint("TOPLEFT", x - 4, -202)
    local delBtn = Button(f, "Delete", 70, function()
        if CurrentRule() then
            table.remove(AR.db.rules, selected)
            AR:RefreshUI()
        end
    end)
    delBtn:SetPoint("LEFT", newBtn, "RIGHT", 4, 0)
    local upBtn = Button(f, "Move up", 80, function() move(-1) end)
    upBtn:SetPoint("LEFT", delBtn, "RIGHT", 4, 0)
    local downBtn = Button(f, "Move down", 90, function() move(1) end)
    downBtn:SetPoint("LEFT", upBtn, "RIGHT", 4, 0)

    -- Editor for the selected rule
    local ed = CreateFrame("Frame", nil, f)
    ed:SetPoint("TOPLEFT", 0, 0)
    ed:SetPoint("BOTTOMRIGHT", 0, 0)
    f.editor = ed

    f.noRules = f:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    f.noRules:SetPoint("TOPLEFT", x, -250)
    f.noRules:SetText("No rules yet. Click \"New\" to add one.")

    local function field(key) return function() local r = CurrentRule() return r and r[key] end end
    local function setField(key, refreshList)
        return function(v)
            local r = CurrentRule()
            if r then r[key] = v end
            if refreshList then RefreshList() end
        end
    end

    Header(ed, "Selected rule", x, -236)

    editor.name = Edit(ed, "Name", x, -256, 230, field("name"), setField("name", true))
    editor.enabled = Check(ed, "Rule enabled", x + 260, -272, field("enabled"), setField("enabled", true))

    editor.keywords = Edit(ed, "Keywords  |cffaaaaaa(comma separated, empty = any message)|r", x, -300, 380,
        field("keywords"), setField("keywords", true),
        "Examples:\n  inv, invite\n  wts, selling\nNot case sensitive (except in Lua pattern mode).")

    local modeLbl = ed:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    modeLbl:SetPoint("TOPLEFT", x, -344)
    modeLbl:SetText("How keywords are matched")
    local modeBtn = Button(ed, "", 300, function()
        local r = CurrentRule()
        if not r then return end
        local modes = AR.MATCH_MODES
        local nextIndex = 1
        for i, m in ipairs(modes) do
            if m == (r.matchMode or "contains") then nextIndex = (i % #modes) + 1 end
        end
        r.matchMode = modes[nextIndex]
        RefreshEditor()
    end)
    modeBtn:SetPoint("TOPLEFT", modeLbl, "BOTTOMLEFT", 0, -2)
    modeBtn.Refresh = function()
        local r = CurrentRule()
        modeBtn:SetText(r and AR.MATCH_MODE_LABELS[r.matchMode or "contains"] or "")
    end
    AddTooltip(modeBtn, "Click to switch between match modes.\n\n\"Whole word\" stops \"inv\" from matching \"inventory\".")
    editor.mode = modeBtn

    editor.senders = Edit(ed, "Only reply to  |cffaaaaaa(comma separated, empty = everyone)|r", x, -388, 380,
        field("senders"), setField("senders", true),
        "Restrict this rule to specific people: Name, Name-Realm or BattleTag (Name#1234).\n\nPeople listed here are answered even if you ignore friends, guild or group members. The block list still wins.")

    editor.reply = Edit(ed, "Reply", x, -432, 380, field("reply"), function(v)
        setField("reply")(v)
        editor.counter.Refresh()
    end, "Placeholders:\n  %n  their name\n  %N  their full name (with realm)\n  %p  your name\n  %z  your current zone\n  %t  current time (HH:MM)")
    editor.reply:SetMaxLetters(255)

    local counter = ed:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    counter:SetPoint("TOPLEFT", editor.reply, "BOTTOMLEFT", -6, -4)
    counter.Refresh = function()
        local r = CurrentRule()
        local len = #(AR.db.prefix or "") + #((r and r.reply) or "")
        counter:SetText(("%d / 255 characters (incl. prefix, before placeholders). %%n = their name, %%p = you, %%z = zone, %%t = time"):format(len))
    end
    editor.counter = counter
end

local function CreateMainFrame()
    local ok, f = pcall(CreateFrame, "Frame", "AutoResponderFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok then
        f = CreateFrame("Frame", "AutoResponderFrame", UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
    end
    f:SetSize(740, 524)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function() AR:RefreshUI() end)

    if f.TitleText then
        f.TitleText:SetText("AutoResponder")
    else
        local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOP", 0, -8)
        t:SetText("AutoResponder")
    end

    local hint = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 12)
    hint:SetText("Test a rule without sending anything: /ar test <name> <message>")

    frame = f
    BuildGeneral(f)
    BuildRules(f)

    tinsert(UISpecialFrames, "AutoResponderFrame") -- close with Escape
    f:Hide()
    return f
end

function AR:ToggleUI()
    if not self.db then return end
    if not frame then CreateMainFrame() end
    frame:SetShown(not frame:IsShown())
end

---------------------------------------------------------------------------
-- Entry in the game's Options > AddOns list
---------------------------------------------------------------------------

do
    local panel = CreateFrame("Frame")
    panel.name = "AutoResponder"
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("AutoResponder")
    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetText("Automatic replies to whispers and chat messages. Type /ar in chat, or click below.")
    local open = Button(panel, "Open AutoResponder settings", 220, function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        if not frame or not frame:IsShown() then AR:ToggleUI() end
    end)
    open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -12)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "AutoResponder")
        Settings.RegisterAddOnCategory(category)
    end
end
