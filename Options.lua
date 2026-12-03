-- AutoResponder settings window: a flat, dark, sidebar-based design.
local ADDON_NAME, ns = ...
local AR = ns.AR

---------------------------------------------------------------------------
-- Style
---------------------------------------------------------------------------

local C = {
    bg          = { 0.069, 0.058, 0.047, 0.97 },
    sidebar     = { 0.048, 0.040, 0.032, 1 },
    line        = { 1, 1, 1, 0.06 },
    text        = { 1, 1, 1, 0.92 },
    dim         = { 1, 1, 1, 0.53 },
    faint       = { 1, 1, 1, 0.38 },
    accent      = { 12 / 255, 210 / 255, 157 / 255 },
    input       = { 0.030, 0.023, 0.018, 0.75 },
    inputLine   = { 1, 1, 1, 0.12 },
    button      = { 0.110, 0.099, 0.089, 0.95 },
    buttonHover = { 0.150, 0.136, 0.122, 1 },
    switchOff   = { 0.267, 0.267, 0.267 },
    danger      = { 1, 0.42, 0.42 },
}

local WHITE = "Interface\\Buttons\\WHITE8x8"
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local SIDEBAR_W = 190
local WIN_W, WIN_H = 820, 660
local PAD = 28
local CONTENT_W = WIN_W - SIDEBAR_W - PAD * 2

local MODE_SHORT = {
    contains = "Contains", word = "Whole word", exact = "Exact",
    startswith = "Starts with", pattern = "Lua pattern",
}

local FONT = "Fonts\\ARIALN.TTF"
local function ResolveFont()
    -- Use EllesmereUI's font when it is installed, through its public API.
    if EllesmereUI and EllesmereUI.GetFontPath then
        local ok, path = pcall(EllesmereUI.GetFontPath)
        if ok and type(path) == "string" and path ~= "" then FONT = path end
    end
end

---------------------------------------------------------------------------
-- Primitive helpers
---------------------------------------------------------------------------

local function Fill(frame, color, layer, sublevel)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    t:SetAllPoints()
    return t
end

local function Border(frame, color)
    local edges = {}
    local specs = {
        { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true },
    }
    for i, s in ipairs(specs) do
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(s[1])
        t:SetPoint(s[2])
        if s[3] then t:SetWidth(1) else t:SetHeight(1) end
        edges[i] = t
    end
    function edges:SetColor(r, g, b, a)
        for i = 1, 4 do self[i]:SetColorTexture(r, g, b, a) end
    end
    edges:SetColor(color[1], color[2], color[3], color[4] or 1)
    return edges
end

local function Text(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FONT, size, "")
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetShadowOffset(1, -1)
    fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Circle(parent, layer, size)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetSize(size, size)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    return t
end

local function AccentGlow(parent)
    local t = parent:CreateTexture(nil, "BACKGROUND", nil, 2)
    t:SetTexture(WHITE)
    t:SetGradient("HORIZONTAL",
        CreateColor(C.accent[1], C.accent[2], C.accent[3], 0.16),
        CreateColor(C.accent[1], C.accent[2], C.accent[3], 0))
    return t
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------

-- Pill switch with a sliding knob.
local function Switch(parent, onChange)
    local W, H, KNOB = 38, 20, 14
    local s = CreateFrame("Button", nil, parent)
    s:SetSize(W, H)

    local left = Circle(s, "ARTWORK", H); left:SetPoint("LEFT")
    local right = Circle(s, "ARTWORK", H); right:SetPoint("RIGHT")
    local mid = s:CreateTexture(nil, "ARTWORK")
    mid:SetTexture(WHITE)
    mid:SetPoint("TOPLEFT", H / 2, 0)
    mid:SetPoint("BOTTOMRIGHT", -H / 2, 0)
    local knob = Circle(s, "OVERLAY", KNOB)

    s.pos, s.target, s.value = 0, 0, false

    local function Apply()
        local p = s.pos
        local r = C.switchOff[1] + (C.accent[1] - C.switchOff[1]) * p
        local g = C.switchOff[2] + (C.accent[2] - C.switchOff[2]) * p
        local b = C.switchOff[3] + (C.accent[3] - C.switchOff[3]) * p
        local a = 0.65 + 0.15 * p
        left:SetVertexColor(r, g, b, a)
        right:SetVertexColor(r, g, b, a)
        mid:SetVertexColor(r, g, b, a)
        knob:SetVertexColor(1, 1, 1, 0.5 + 0.5 * p)
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", 3 + p * (W - KNOB - 6), 0)
    end

    local function Animate(self, elapsed)
        local step = elapsed * 8
        if self.pos < self.target then
            self.pos = math.min(self.target, self.pos + step)
        else
            self.pos = math.max(self.target, self.pos - step)
        end
        Apply()
        if self.pos == self.target then self:SetScript("OnUpdate", nil) end
    end

    function s:SetValue(v, instant)
        v = v and true or false
        if v == self.value then return end -- keep a running slide animation
        self.value = v
        self.target = self.value and 1 or 0
        if instant then
            self.pos = self.target
            self:SetScript("OnUpdate", nil)
            Apply()
        else
            self:SetScript("OnUpdate", Animate)
        end
    end

    s:SetScript("OnClick", function(self)
        self:SetValue(not self.value)
        onChange(self.value)
    end)
    Apply()
    return s
end

-- A full-width settings row: label, optional description, switch on the right.
local function ToggleRow(parent, y, index, label, desc, getter, setter)
    local h = desc and 52 or 40
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("TOPLEFT", 0, y)
    row:SetSize(CONTENT_W, h)
    Fill(row, { 0, 0, 0, (index % 2 == 1) and 0.12 or 0.22 })
    local hover = Fill(row, { 1, 1, 1, 0.03 }, "BACKGROUND", 1)
    hover:Hide()

    local lbl = Text(row, 14, C.text)
    lbl:SetText(label)
    if desc then
        lbl:SetPoint("TOPLEFT", 16, -10)
        local d = Text(row, 12, C.dim)
        d:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -5)
        d:SetPoint("RIGHT", -80, 0)
        d:SetText(desc)
    else
        lbl:SetPoint("LEFT", 16, 0)
    end

    local sw = Switch(row, setter)
    sw:SetPoint("RIGHT", -16, 0)

    row:SetScript("OnClick", function() sw:Click() end)
    row:SetScript("OnEnter", function() hover:Show() end)
    row:SetScript("OnLeave", function() hover:Hide() end)
    row.Refresh = function() sw:SetValue(getter(), true) end
    return row, h
end

local function SectionHeader(parent, text, y)
    local fs = Text(parent, 11, C.faint)
    fs:SetPoint("TOPLEFT", 0, y)
    fs:SetText(text:upper())
    local line = parent:CreateTexture(nil, "BACKGROUND")
    line:SetColorTexture(C.line[1], C.line[2], C.line[3], C.line[4])
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    return fs, 26
end

local function FieldLabel(parent, x, y, label, hint)
    local lbl = Text(parent, 13, C.text)
    lbl:SetPoint("TOPLEFT", x, y)
    lbl:SetText(label)
    if hint then
        local h = Text(parent, 12, C.faint)
        h:SetPoint("LEFT", lbl, "RIGHT", 8, 0)
        h:SetText(hint)
    end
    return lbl
end

-- Single-line text input with a label above it.
local function Input(parent, x, y, width, label, hint, getter, setter, placeholder)
    local lbl = FieldLabel(parent, x, y, label, hint)

    local box = CreateFrame("Frame", nil, parent)
    box:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -6)
    box:SetSize(width, 28)
    Fill(box, C.input)
    local border = Border(box, C.inputLine)

    local eb = CreateFrame("EditBox", nil, box)
    eb:SetPoint("TOPLEFT", 10, 0)
    eb:SetPoint("BOTTOMRIGHT", -10, 0)
    eb:SetFont(FONT, 13, "")
    eb:SetTextColor(C.text[1], C.text[2], C.text[3], C.text[4])
    eb:SetAutoFocus(false)

    local ph = Text(box, 13, C.faint)
    ph:SetPoint("LEFT", 10, 0)
    ph:SetText(placeholder or "")

    local function UpdatePlaceholder()
        ph:SetShown(eb:GetText() == "" and not eb:HasFocus())
    end

    eb:SetScript("OnEscapePressed", eb.ClearFocus)
    eb:SetScript("OnEnterPressed", eb.ClearFocus)
    eb:SetScript("OnEditFocusGained", function()
        border:SetColor(C.accent[1], C.accent[2], C.accent[3], 0.8)
        UpdatePlaceholder()
    end)
    eb:SetScript("OnEditFocusLost", function()
        border:SetColor(C.inputLine[1], C.inputLine[2], C.inputLine[3], C.inputLine[4])
        UpdatePlaceholder()
    end)
    eb:SetScript("OnTextChanged", function(self, userInput)
        UpdatePlaceholder()
        if userInput and setter then setter(self:GetText()) end
    end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() eb:SetFocus() end)

    eb.Refresh = function()
        if getter then
            eb:SetText(getter() or "")
            eb:SetCursorPosition(0)
        end
        UpdatePlaceholder()
    end
    eb.label = lbl
    eb.box = box
    return eb
end

local function Btn(parent, text, width, onClick, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 28)
    local base = primary and { C.accent[1], C.accent[2], C.accent[3], 0.85 } or C.button
    local hoverC = primary and { C.accent[1], C.accent[2], C.accent[3], 1 } or C.buttonHover
    local bg = Fill(b, base)
    Border(b, primary and { C.accent[1], C.accent[2], C.accent[3], 1 } or { 1, 1, 1, 0.08 })
    local fs = Text(b, 13, primary and { 0.04, 0.04, 0.04, 1 } or C.text)
    if primary then fs:SetShadowOffset(0, 0) end
    fs:SetPoint("CENTER")
    fs:SetJustifyH("CENTER")
    fs:SetText(text)
    b.label = fs
    b:SetScript("OnEnter", function(self)
        if self:IsEnabled() then bg:SetColorTexture(hoverC[1], hoverC[2], hoverC[3], hoverC[4] or 1) end
        if self.dangerHover and self:IsEnabled() then fs:SetTextColor(C.danger[1], C.danger[2], C.danger[3]) end
    end)
    b:SetScript("OnLeave", function()
        bg:SetColorTexture(base[1], base[2], base[3], base[4] or 1)
        if b.dangerHover then fs:SetTextColor(C.text[1], C.text[2], C.text[3], C.text[4]) end
    end)
    b:SetScript("OnClick", onClick)
    function b:SetActive(on)
        self:SetEnabled(on)
        self:SetAlpha(on and 1 or 0.4)
    end
    return b
end

-- Segmented control: a row of options where exactly one is selected.
local function Segmented(parent, x, y, width, options, onSelect)
    local box = CreateFrame("Frame", nil, parent)
    box:SetPoint("TOPLEFT", x, y)
    box:SetSize(width, 30)
    Fill(box, C.input)
    Border(box, C.inputLine)

    local segW = width / #options
    local segs = {}
    for i, opt in ipairs(options) do
        local s = CreateFrame("Button", nil, box)
        s:SetPoint("TOPLEFT", (i - 1) * segW + 2, -2)
        s:SetSize(segW - 4, 26)
        s.bg = Fill(s, { C.accent[1], C.accent[2], C.accent[3], 0.85 })
        s.text = Text(s, 13, C.dim)
        s.text:SetPoint("CENTER")
        s.text:SetJustifyH("CENTER")
        s.text:SetText(opt.label)
        s.value = opt.value
        s:SetScript("OnClick", function() onSelect(opt.value) end)
        s:SetScript("OnEnter", function(self) if not self.selected then self.text:SetTextColor(1, 1, 1, 0.92) end end)
        s:SetScript("OnLeave", function(self) if not self.selected then self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], C.dim[4]) end end)
        segs[i] = s
    end

    function box:SetValue(value)
        for _, s in ipairs(segs) do
            s.selected = (s.value == value)
            s.bg:SetShown(s.selected)
            if s.selected then
                s.text:SetTextColor(0.04, 0.04, 0.04, 1)
                s.text:SetShadowOffset(0, 0)
            else
                s.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], C.dim[4])
                s.text:SetShadowOffset(1, -1)
            end
        end
    end
    return box
end

---------------------------------------------------------------------------
-- Window state
---------------------------------------------------------------------------

local frame
local selected = 1
local pages = {}
local navButtons = {}
local refreshers = {}   -- functions run by AR:RefreshUI
local currentPage = "rules"

local function AddRefresher(fn) refreshers[#refreshers + 1] = fn end

local function CurrentRule()
    return AR.db.rules[selected]
end

local function ShowPage(key)
    currentPage = key
    for k, page in pairs(pages) do page:SetShown(k == key) end
    for _, b in ipairs(navButtons) do b:SetActive(b.key == key) end
end

local function NewPage(key, title, subtitle)
    local page = CreateFrame("Frame", nil, frame.content)
    page:SetAllPoints()
    page:Hide()
    local t = Text(page, 20, C.text)
    t:SetPoint("TOPLEFT", PAD, -24)
    t:SetText(title)
    if subtitle then
        local s = Text(page, 13, C.dim)
        s:SetPoint("TOPLEFT", PAD, -52)
        s:SetText(subtitle)
    end
    local body = CreateFrame("Frame", nil, page)
    body:SetPoint("TOPLEFT", PAD, -86)
    body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    pages[key] = page
    return body
end

local function AddToggleRows(body, y, rows)
    for i, r in ipairs(rows) do
        local row, h = ToggleRow(body, y, i, r.label, r.desc, r.get, r.set)
        AddRefresher(row.Refresh)
        y = y - h
    end
    return y
end

local function DBToggle(label, key, desc)
    return {
        label = label, desc = desc,
        get = function() return AR.db[key] end,
        set = function(v) AR.db[key] = v; AR:RefreshUI() end,
    }
end

---------------------------------------------------------------------------
-- Rules page
---------------------------------------------------------------------------

local ROW_H, LIST_ROWS = 28, 6

local function RuleDetail(rule)
    local parts = {}
    parts[#parts + 1] = (rule.keywords and rule.keywords ~= "") and rule.keywords or "any message"
    if rule.keywords and rule.keywords ~= "" then parts[#parts + 1] = MODE_SHORT[rule.matchMode or "contains"] end
    if rule.senders and rule.senders ~= "" then parts[#parts + 1] = "only " .. rule.senders end
    return table.concat(parts, "  ·  ")
end

local function BuildRulesPage()
    local body = NewPage("rules", "Rules", "Checked from top to bottom. The first rule that matches sends its reply.")

    -- Rule list
    local listBox = CreateFrame("Frame", nil, body)
    listBox:SetPoint("TOPLEFT")
    listBox:SetSize(CONTENT_W, ROW_H * LIST_ROWS + 2)
    Fill(listBox, { 0, 0, 0, 0.25 })
    Border(listBox, C.line)

    local scroll = CreateFrame("ScrollFrame", nil, listBox)
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -1, 1)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(CONTENT_W - 2, 1)
    scroll:SetScrollChild(child)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, child:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxScroll, self:GetVerticalScroll() - delta * ROW_H)))
    end)

    local empty = Text(listBox, 13, C.faint)
    empty:SetPoint("CENTER")
    empty:SetText("No rules yet. Click \"New rule\" to add one.")

    local rows = {}
    local function GetRow(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Button", nil, child)
        r:SetSize(CONTENT_W - 2, ROW_H)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        r.stripe = Fill(r, { 0, 0, 0, (i % 2 == 1) and 0.1 or 0.2 })
        r.hover = Fill(r, { 1, 1, 1, 0.03 }, "BACKGROUND", 1)
        r.hover:Hide()
        r.glow = AccentGlow(r)
        r.glow:SetAllPoints()
        r.bar = r:CreateTexture(nil, "ARTWORK")
        r.bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
        r.bar:SetPoint("TOPLEFT")
        r.bar:SetPoint("BOTTOMLEFT")
        r.bar:SetWidth(3)
        r.dot = Circle(r, "ARTWORK", 8)
        r.dot:SetPoint("LEFT", 14, 0)
        r.name = Text(r, 14, C.text)
        r.name:SetPoint("LEFT", 30, 0)
        r.name:SetWidth(170)
        r.detail = Text(r, 12, C.dim)
        r.detail:SetPoint("LEFT", 210, 0)
        r.detail:SetPoint("RIGHT", -12, 0)
        r:SetScript("OnClick", function(self)
            selected = self.index
            AR:RefreshUI()
        end)
        r:SetScript("OnEnter", function(self) self.hover:Show() end)
        r:SetScript("OnLeave", function(self) self.hover:Hide() end)
        rows[i] = r
        return r
    end

    AddRefresher(function()
        local rules = AR.db.rules
        for i, rule in ipairs(rules) do
            local r = GetRow(i)
            r.index = i
            r.name:SetText(rule.name ~= "" and rule.name or "(unnamed)")
            r.name:SetAlpha(rule.enabled and 1 or 0.5)
            r.detail:SetText(RuleDetail(rule))
            if rule.enabled then
                r.dot:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
            else
                r.dot:SetVertexColor(1, 1, 1, 0.25)
            end
            r.bar:SetShown(i == selected)
            r.glow:SetShown(i == selected)
            r:Show()
        end
        for i = #rules + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(#rules * ROW_H, 1))
        empty:SetShown(#rules == 0)
    end)

    -- Toolbar
    local toolbarY = -(ROW_H * LIST_ROWS + 2) - 12
    local newBtn = Btn(body, "+  New rule", 120, function()
        table.insert(AR.db.rules, AR:NewRule())
        selected = #AR.db.rules
        AR:RefreshUI()
        local maxScroll = math.max(0, child:GetHeight() - scroll:GetHeight())
        scroll:SetVerticalScroll(maxScroll)
    end, true)
    newBtn:SetPoint("TOPLEFT", 0, toolbarY)

    local function Move(delta)
        local rules = AR.db.rules
        local target = selected + delta
        if not rules[selected] or not rules[target] then return end
        rules[selected], rules[target] = rules[target], rules[selected]
        selected = target
        AR:RefreshUI()
    end

    local delBtn = Btn(body, "Delete", 90, function()
        if CurrentRule() then
            table.remove(AR.db.rules, selected)
            AR:RefreshUI()
        end
    end)
    delBtn.dangerHover = true
    delBtn:SetPoint("TOPRIGHT", 0, toolbarY)
    local downBtn = Btn(body, "Move down", 100, function() Move(1) end)
    downBtn:SetPoint("RIGHT", delBtn, "LEFT", -6, 0)
    local upBtn = Btn(body, "Move up", 90, function() Move(-1) end)
    upBtn:SetPoint("RIGHT", downBtn, "LEFT", -6, 0)

    AddRefresher(function()
        local n = #AR.db.rules
        delBtn:SetActive(n > 0)
        upBtn:SetActive(selected > 1)
        downBtn:SetActive(selected < n)
    end)

    -- Editor
    local editor = CreateFrame("Frame", nil, body)
    editor:SetPoint("TOPLEFT", 0, toolbarY - 44)
    editor:SetPoint("BOTTOMRIGHT")
    SectionHeader(editor, "Selected rule", 0)

    local function field(key) return function() local r = CurrentRule() return r and r[key] end end
    local function setField(key)
        return function(v)
            local r = CurrentRule()
            if r then r[key] = v end
            AR:RefreshUI()
        end
    end

    local inputs = {}
    inputs[#inputs + 1] = Input(editor, 0, -26, 300, "Name", nil, field("name"), setField("name"))

    local enabledLbl = FieldLabel(editor, 330, -26, "Enabled")
    local enabledSwitch = Switch(editor, function(v)
        local r = CurrentRule()
        if r then r.enabled = v end
        AR:RefreshUI()
    end)
    enabledSwitch:SetPoint("TOPLEFT", enabledLbl, "BOTTOMLEFT", 0, -10)

    inputs[#inputs + 1] = Input(editor, 0, -82, CONTENT_W, "Keywords", "comma separated  ·  empty = any message",
        field("keywords"), setField("keywords"), "e.g.  inv, invite")

    FieldLabel(editor, 0, -138, "Match keywords as")
    local modeOptions = {}
    for _, m in ipairs(AR.MATCH_MODES) do modeOptions[#modeOptions + 1] = { value = m, label = MODE_SHORT[m] } end
    local mode = Segmented(editor, 0, -156, CONTENT_W, modeOptions, function(value)
        local r = CurrentRule()
        if r then r.matchMode = value end
        AR:RefreshUI()
    end)

    inputs[#inputs + 1] = Input(editor, 0, -198, CONTENT_W, "Only reply to",
        "Name, Name-Realm or BattleTag  ·  empty = everyone  ·  overrides ignore filters",
        field("senders"), setField("senders"), "everyone")

    local reply = Input(editor, 0, -254, CONTENT_W, "Reply", "%n their name  ·  %p you  ·  %z zone  ·  %t time",
        field("reply"), setField("reply"))
    reply:SetMaxLetters(255)
    inputs[#inputs + 1] = reply

    local counter = Text(editor, 12, C.faint)
    counter:SetPoint("BOTTOMRIGHT", reply.box, "TOPRIGHT", 0, 6)
    counter:SetJustifyH("RIGHT")

    local noRule = Text(body, 13, C.faint)
    noRule:SetPoint("TOPLEFT", editor, "TOPLEFT", 0, -30)
    noRule:SetText("Select a rule to edit it.")

    AddRefresher(function()
        local r = CurrentRule()
        editor:SetShown(r ~= nil)
        noRule:SetShown(r == nil)
        if not r then return end
        for _, eb in ipairs(inputs) do
            if not eb:HasFocus() then eb.Refresh() end
        end
        enabledSwitch:SetValue(r.enabled, true)
        mode:SetValue(r.matchMode or "contains")
        local len = #(AR.db.prefix or "") + #(r.reply or "")
        counter:SetText(("%d / 255"):format(len))
        counter:SetTextColor(1, 1, 1, len > 255 and 0.9 or 0.38)
    end)

    -- Re-fill the inputs when another rule is shown, even if one had focus.
    AddRefresher(function()
        local r = CurrentRule()
        if editor.lastRule ~= r then
            editor.lastRule = r
            for _, eb in ipairs(inputs) do eb:ClearFocus(); eb.Refresh() end
        end
    end)
end

---------------------------------------------------------------------------
-- Other pages
---------------------------------------------------------------------------

local function BuildFiltersPage()
    local body = NewPage("filters", "Filters", "Decide when to stay quiet, and who never gets an automatic reply.")
    local y = 0
    local _, h = SectionHeader(body, "When to reply", y); y = y - h
    y = AddToggleRows(body, y, {
        DBToggle("Only reply while I'm AFK or DND", "onlyWhenAway", "Stay silent unless you're flagged /afk or /dnd."),
        DBToggle("Don't reply while I'm in combat", "skipInCombat"),
    })
    y = y - 18
    _, h = SectionHeader(body, "Who to ignore", y); y = y - h
    y = AddToggleRows(body, y, {
        DBToggle("Friends", "ignoreFriends"),
        DBToggle("Battle.net friends", "ignoreBNetFriends", "Also blocks Battle.net whispers, which only come from Battle.net friends."),
        DBToggle("Guild members", "ignoreGuild"),
        DBToggle("Party and raid members", "ignoreGroup"),
    })
    y = y - 18
    _, h = SectionHeader(body, "Never reply to", y); y = y - h
    local eb = Input(body, 0, y, CONTENT_W, "Names", "comma separated  ·  always wins over every rule",
        function() return AR.db.blocklist end,
        function(v) AR.db.blocklist = v end,
        "e.g.  Spammer, Annoying-Realm, Someone#1234")
    AddRefresher(function() if not eb:HasFocus() then eb.Refresh() end end)
end

local function BuildChannelsPage()
    local body = NewPage("channels", "Channels", "Where AutoResponder listens. Replies are always sent as a private whisper.")
    local rows = {}
    for _, ch in ipairs(AR.CHANNELS) do
        local key = ch.key
        rows[#rows + 1] = {
            label = ch.label,
            get = function() return AR.db.channels[key] end,
            set = function(v) AR.db.channels[key] = v end,
        }
    end
    AddToggleRows(body, 0, rows)
end

local function BuildSettingsPage()
    local body = NewPage("settings", "Settings")
    local y = 0
    local _, h = SectionHeader(body, "Interface", y); y = y - h
    y = AddToggleRows(body, y, {
        DBToggle("Tell me in chat when a reply is sent", "notify"),
        {
            label = "Show minimap button", desc = "Also: /ar minimap",
            get = function() return not AR.db.minimap.hide end,
            set = function(v) AR.db.minimap.hide = not v; AR:UpdateMinimapButton() end,
        },
    })
    y = y - 18
    _, h = SectionHeader(body, "Replies", y); y = y - h - 4
    local cd = Input(body, 0, y, 120, "Cooldown per person", "seconds  ·  minimum 10, prevents reply loops",
        function() return tostring(AR.db.cooldown or 300) end,
        function(v) AR.db.cooldown = tonumber(v) or 0 end)
    cd:SetNumeric(true)
    y = y - 62
    local prefix = Input(body, 0, y, 240, "Reply prefix", "added to every reply  ·  messages starting with it are never answered",
        function() return AR.db.prefix end,
        function(v) AR.db.prefix = v; AR:RefreshUI() end)
    AddRefresher(function()
        if not cd:HasFocus() then cd.Refresh() end
        if not prefix:HasFocus() then prefix.Refresh() end
    end)
end

local function BuildTestPage()
    local body = NewPage("test", "Test a message", "See which rule would answer, and what it would say. Nothing is sent.")
    local name = Input(body, 0, 0, 220, "From", nil, nil, nil, "e.g.  Bob or Bob-Realm")
    local msg = Input(body, 240, 0, CONTENT_W - 240, "Message", nil, nil, nil, "e.g.  can I get an inv?")

    local resultBox = CreateFrame("Frame", nil, body)
    resultBox:SetPoint("TOPLEFT", 0, -112)
    resultBox:SetSize(CONTENT_W, 110)
    Fill(resultBox, { 0, 0, 0, 0.25 })
    Border(resultBox, C.line)
    local resultBar = resultBox:CreateTexture(nil, "ARTWORK")
    resultBar:SetPoint("TOPLEFT")
    resultBar:SetPoint("BOTTOMLEFT")
    resultBar:SetWidth(3)
    resultBar:Hide()
    local title = Text(resultBox, 14, C.text)
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Type a name and a message, then click Test.")
    local detail = Text(resultBox, 13, C.dim)
    detail:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    detail:SetPoint("RIGHT", -16, 0)
    detail:SetWordWrap(true)
    detail:SetJustifyV("TOP")

    local function RunTest()
        local n = strtrim(name:GetText() or "")
        local m = msg:GetText() or ""
        if n == "" or m == "" then
            title:SetText("Fill in both a name and a message.")
            detail:SetText("")
            resultBar:Hide()
            return
        end
        local rule, result = AR:Test(n, m)
        resultBar:Show()
        if rule then
            resultBar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
            title:SetText(("Rule \"%s\" would reply:"):format(rule.name))
            detail:SetText(result)
        else
            resultBar:SetColorTexture(C.danger[1], C.danger[2], C.danger[3], 1)
            title:SetText("No reply.")
            detail:SetText("Because " .. result .. ".")
        end
    end

    local btn = Btn(body, "Test", 100, RunTest, true)
    btn:SetPoint("TOPLEFT", 0, -66)
    msg:SetScript("OnEnterPressed", function(self) self:ClearFocus(); RunTest() end)
    name:SetScript("OnTabPressed", function() msg:SetFocus() end)
end

---------------------------------------------------------------------------
-- Window, sidebar
---------------------------------------------------------------------------

local function NavButton(sidebar, index, key, label)
    local b = CreateFrame("Button", nil, sidebar)
    b:SetSize(SIDEBAR_W, 36)
    b:SetPoint("TOPLEFT", 0, -84 - (index - 1) * 36)
    b.key = key
    local hover = Fill(b, { 1, 1, 1, 0.03 }, "BACKGROUND", 1)
    hover:Hide()
    local glow = AccentGlow(b)
    glow:SetAllPoints()
    local bar = b:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    bar:SetWidth(3)
    local text = Text(b, 14, C.dim)
    text:SetPoint("LEFT", 22, 0)
    text:SetText(label)

    function b:SetActive(on)
        self.active = on
        glow:SetShown(on)
        bar:SetShown(on)
        if on then text:SetTextColor(1, 1, 1, 0.95) else text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], C.dim[4]) end
    end
    b:SetScript("OnClick", function() ShowPage(key) end)
    b:SetScript("OnEnter", function(self)
        hover:Show()
        if not self.active then text:SetTextColor(1, 1, 1, 0.8) end
    end)
    b:SetScript("OnLeave", function(self)
        hover:Hide()
        self:SetActive(self.active)
    end)
    navButtons[#navButtons + 1] = b
    return b
end

local function CloseButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(28, 28)
    b:SetPoint("TOPRIGHT", -10, -10)
    local lines = {}
    for i, angle in ipairs({ 45, -45 }) do
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(1, 1, 1, 1)
        t:SetSize(14, 1.5)
        t:SetPoint("CENTER")
        t:SetRotation(math.rad(angle))
        t:SetAlpha(0.5)
        lines[i] = t
    end
    b:SetScript("OnEnter", function() for _, t in ipairs(lines) do t:SetAlpha(0.95) end end)
    b:SetScript("OnLeave", function() for _, t in ipairs(lines) do t:SetAlpha(0.5) end end)
    b:SetScript("OnClick", function() parent:Hide() end)
    return b
end

local function CreateMainFrame()
    ResolveFont()

    local f = CreateFrame("Frame", "AutoResponderFrame", UIParent)
    frame = f
    f:SetSize(WIN_W, WIN_H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function() AR:RefreshUI() end)
    Fill(f, C.bg)
    Border(f, { 1, 1, 1, 0.08 })

    -- Sidebar
    local sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT")
    sidebar:SetPoint("BOTTOMLEFT")
    sidebar:SetWidth(SIDEBAR_W)
    Fill(sidebar, C.sidebar)
    local edge = sidebar:CreateTexture(nil, "BORDER")
    edge:SetColorTexture(C.line[1], C.line[2], C.line[3], C.line[4])
    edge:SetPoint("TOPRIGHT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetWidth(1)

    local icon = sidebar:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Letter_15")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 20, -24)
    local title = Text(sidebar, 17, C.text)
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
    title:SetText("AutoResponder")
    local version = Text(sidebar, 11, C.faint)
    version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
    version:SetText((v and not v:find("@", 1, true)) and v or "development")

    NavButton(sidebar, 1, "rules", "Rules")
    NavButton(sidebar, 2, "filters", "Filters")
    NavButton(sidebar, 3, "channels", "Channels")
    NavButton(sidebar, 4, "settings", "Settings")
    NavButton(sidebar, 5, "test", "Test a message")

    -- Master switch at the bottom of the sidebar
    local master = CreateFrame("Frame", nil, sidebar)
    master:SetPoint("BOTTOMLEFT", 0, 0)
    master:SetSize(SIDEBAR_W - 1, 78)
    local masterLine = master:CreateTexture(nil, "BORDER")
    masterLine:SetColorTexture(C.line[1], C.line[2], C.line[3], C.line[4])
    masterLine:SetPoint("TOPLEFT")
    masterLine:SetPoint("TOPRIGHT")
    masterLine:SetHeight(1)
    local masterLbl = Text(master, 14, C.text)
    masterLbl:SetPoint("TOPLEFT", 20, -20)
    masterLbl:SetText("Auto replies")
    local masterSwitch = Switch(master, function(on)
        AR.db.enabled = on
        AR:RefreshUI()
    end)
    masterSwitch:SetPoint("TOPRIGHT", -18, -18)
    local status = Text(master, 12, C.dim)
    status:SetPoint("TOPLEFT", masterLbl, "BOTTOMLEFT", 0, -8)
    AddRefresher(function()
        masterSwitch:SetValue(AR.db.enabled, true)
        if not AR.db.enabled then
            status:SetText("Off")
        elseif AR.db.onlyWhenAway then
            status:SetText("On  ·  only while AFK/DND")
        else
            status:SetText("On")
        end
    end)

    -- Content area
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", SIDEBAR_W, 0)
    content:SetPoint("BOTTOMRIGHT")
    f.content = content
    CloseButton(f)

    BuildRulesPage()
    BuildFiltersPage()
    BuildChannelsPage()
    BuildSettingsPage()
    BuildTestPage()
    ShowPage(currentPage)

    tinsert(UISpecialFrames, "AutoResponderFrame") -- close with Escape
    f:Hide()
end

---------------------------------------------------------------------------
-- Public functions used by Core.lua and MinimapButton.lua
---------------------------------------------------------------------------

function AR:RefreshUI()
    if not self.db then return end
    self:UpdateMinimapButton()
    if not frame then return end
    if selected > #self.db.rules then selected = #self.db.rules end
    if selected < 1 then selected = 1 end
    for _, fn in ipairs(refreshers) do fn() end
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
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(220, 24)
    open:SetText("Open AutoResponder settings")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        if not frame or not frame:IsShown() then AR:ToggleUI() end
    end)
    open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -12)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "AutoResponder")
        Settings.RegisterAddOnCategory(category)
    end
end
