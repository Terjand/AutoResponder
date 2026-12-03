-- AutoResponder: configurable automatic replies to chat messages.
local ADDON_NAME, ns = ...

local AR = {}
ns.AR = AR
AutoResponder = AR

local MIN_COOLDOWN = 10      -- hard floor (seconds) so two auto-responders can't loop forever
local MAX_MESSAGE_BYTES = 255

---------------------------------------------------------------------------
-- Static data
---------------------------------------------------------------------------

AR.MATCH_MODES = { "contains", "word", "exact", "startswith", "pattern" }
AR.MATCH_MODE_LABELS = {
    contains   = "Message contains a keyword",
    word       = "Message contains a keyword as a whole word",
    exact      = "Message is exactly a keyword",
    startswith = "Message starts with a keyword",
    pattern    = "Message matches a Lua pattern",
}

AR.CHANNELS = {
    { key = "WHISPER",    label = "Whispers",            events = { "CHAT_MSG_WHISPER" } },
    { key = "BN_WHISPER", label = "Battle.net whispers", events = { "CHAT_MSG_BN_WHISPER" } },
    { key = "SAY",        label = "Say",                 events = { "CHAT_MSG_SAY" } },
    { key = "YELL",       label = "Yell",                events = { "CHAT_MSG_YELL" } },
    { key = "PARTY",      label = "Party",               events = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" } },
    { key = "RAID",       label = "Raid",                events = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" } },
    { key = "GUILD",      label = "Guild",               events = { "CHAT_MSG_GUILD" } },
    { key = "INSTANCE",   label = "Instance",            events = { "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" } },
}

local EVENT_TO_CHANNEL = {}
for _, ch in ipairs(AR.CHANNELS) do
    for _, ev in ipairs(ch.events) do EVENT_TO_CHANNEL[ev] = ch.key end
end

local DEFAULTS = {
    enabled           = true,
    onlyWhenAway      = false,   -- only reply while AFK or DND
    skipInCombat      = false,
    ignoreFriends     = false,
    ignoreBNetFriends = false,
    ignoreGuild       = false,
    ignoreGroup       = false,
    notify            = true,    -- print a line in chat when a reply is sent
    cooldown          = 300,     -- seconds before the same rule answers the same person again
    prefix            = "[Auto] ",
    blocklist         = "",      -- comma separated names that never get a reply
    minimap = { hide = false, angle = 220 },
    channels = {
        WHISPER = true, BN_WHISPER = false, SAY = false, YELL = false,
        PARTY = false, RAID = false, GUILD = false, INSTANCE = false,
    },
}

local function DefaultRules()
    return {
        {
            name = "Invite requests", enabled = false,
            keywords = "inv, invite", matchMode = "word", senders = "",
            reply = "Sorry %n, the group is full right now.",
        },
        {
            name = "Busy", enabled = true,
            keywords = "", matchMode = "contains", senders = "",
            reply = "Hi %n! I'm busy at the moment, I'll answer as soon as I can.",
        },
    }
end

function AR:NewRule()
    return { name = "New rule", enabled = true, keywords = "", matchMode = "contains", senders = "", reply = "Hi %n!" }
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function Print(msg)
    print("|cff33ff99AutoResponder|r: " .. msg)
end
AR.Print = Print

local function Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

local function SplitList(s)
    local t = {}
    if type(s) ~= "string" then return t end
    for item in s:gmatch("[^,\n]+") do
        item = Trim(item)
        if item ~= "" then t[#t + 1] = item end
    end
    return t
end
AR.SplitList = SplitList

-- Midnight-era clients can hand addons "secret" values (e.g. chat during encounters).
local function IsSecret(v)
    return issecretvalue ~= nil and v ~= nil and issecretvalue(v)
end

local function Safe(fn, ...)
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-- Cut to at most maxBytes without splitting a UTF-8 character.
local function Utf8Truncate(s, maxBytes)
    if #s <= maxBytes then return s end
    local cut = maxBytes
    local nextByte = s:byte(cut + 1)
    while cut > 0 and nextByte and nextByte >= 128 and nextByte < 192 do
        cut = cut - 1
        nextByte = s:byte(cut + 1)
    end
    return s:sub(1, cut)
end

local function EscapePattern(s)
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

---------------------------------------------------------------------------
-- Matching
---------------------------------------------------------------------------

local function MessageMatches(rule, msg)
    local keywords = SplitList(rule.keywords)
    if #keywords == 0 then return true end

    local mode = rule.matchMode or "contains"
    local lmsg = msg:lower()
    local tmsg = Trim(lmsg)

    for _, kw in ipairs(keywords) do
        if mode == "pattern" then
            local ok, found = pcall(string.find, msg, kw)
            if ok and found then return true end
        else
            local lkw = kw:lower()
            if mode == "exact" then
                if tmsg == lkw then return true end
            elseif mode == "startswith" then
                if tmsg:sub(1, #lkw) == lkw then return true end
            elseif mode == "word" then
                if lmsg:find("%f[%w_]" .. EscapePattern(lkw) .. "%f[^%w_]") then return true end
            else
                if lmsg:find(lkw, 1, true) then return true end
            end
        end
    end
    return false
end

-- entry: a name typed by the user ("Bob", "Bob-Stormrage", "Bob#1234")
-- ids:   identifiers for the sender (character name with realm, BattleTag, ...)
local function NameInList(list, ids)
    for _, entry in ipairs(list) do
        local le = entry:lower()
        local hasRealm = le:find("-", 1, true) or le:find("#", 1, true)
        for _, id in ipairs(ids) do
            local lid = id:lower()
            if le == lid then return true end
            if not hasRealm and lid:match("^([^%-#]+)") == le then return true end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Relationship checks
---------------------------------------------------------------------------

function AR:IsFriend(info)
    if not C_FriendList then return false end
    if info.guid and Safe(C_FriendList.IsFriend, info.guid) then return true end
    if info.name and Safe(C_FriendList.GetFriendInfo, info.name) then return true end
    return false
end

function AR:IsBNetFriend(info)
    if info.bnID then return true end -- Battle.net whispers only come from Battle.net friends
    if info.guid and C_BattleNet and Safe(C_BattleNet.GetGameAccountInfoByGUID, info.guid) then return true end
    return false
end

function AR:IsGuildMate(info)
    if not IsInGuild() then return false end
    if info.guid and Safe(IsGuildMember, info.guid) then return true end
    if info.name and C_GuildInfo and Safe(C_GuildInfo.MemberExistsByName, info.name) then return true end
    return false
end

function AR:IsGroupMember(info)
    if info.guid and Safe(IsGUIDInGroup, info.guid) then return true end
    if info.name then
        local unitName = Ambiguate(info.name, "none")
        if Safe(UnitInParty, unitName) or Safe(UnitInRaid, unitName) then return true end
    end
    return false
end

-- Returns the reason the sender is excluded by the global ignore settings, or nil.
function AR:ExclusionReason(info)
    local db = self.db
    if db.ignoreFriends and self:IsFriend(info) then return "they are on your friends list" end
    if db.ignoreBNetFriends and self:IsBNetFriend(info) then return "they are a Battle.net friend" end
    if db.ignoreGuild and self:IsGuildMate(info) then return "they are in your guild" end
    if db.ignoreGroup and self:IsGroupMember(info) then return "they are in your group" end
    return nil
end

---------------------------------------------------------------------------
-- Core logic
---------------------------------------------------------------------------

function AR:FormatReply(text, info)
    local subs = {
        n = info.shortName or info.name or "",
        N = info.name or "",
        p = UnitName("player") or "",
        z = GetRealZoneText() or "",
        t = date("%H:%M"),
    }
    return (text:gsub("%%(%a)", function(c) return subs[c] end))
end

-- Decide whether (and how) to answer. Returns rule, replyText; or nil, reason.
-- With dryRun the cooldown is neither checked nor updated.
function AR:Evaluate(info, dryRun)
    local db = self.db

    if not db.enabled then return nil, "the addon is disabled" end
    if db.onlyWhenAway and not (UnitIsAFK("player") or UnitIsDND("player")) then
        return nil, "you are not AFK/DND"
    end
    if db.skipInCombat and InCombatLockdown() then return nil, "you are in combat" end
    if db.prefix ~= "" and info.msg:sub(1, #db.prefix) == db.prefix then
        return nil, "the message looks like another auto-reply"
    end
    if NameInList(SplitList(db.blocklist), info.ids) then return nil, "they are on your block list" end

    local exclusion, exclusionChecked
    local lastReason = "no rule matched the message"

    for index, rule in ipairs(db.rules) do
        if rule.enabled and rule.reply and rule.reply ~= "" and MessageMatches(rule, info.msg) then
            local senders = SplitList(rule.senders)
            local allowed = true

            if #senders > 0 then
                -- Explicitly listed people bypass the friend/guild/group ignore settings.
                if not NameInList(senders, info.ids) then
                    allowed = false
                    lastReason = "they are not in the sender list of the matching rule(s)"
                end
            else
                if not exclusionChecked then
                    exclusion = self:ExclusionReason(info)
                    exclusionChecked = true
                end
                if exclusion then
                    allowed = false
                    lastReason = exclusion
                end
            end

            if allowed then
                local key = index .. ":" .. info.ids[1]:lower()
                local cooldown = math.max(tonumber(db.cooldown) or 0, MIN_COOLDOWN)
                local last = self.lastReply[key]
                if not dryRun and last and GetTime() - last < cooldown then
                    return nil, "rule is on cooldown for this person"
                end
                if not dryRun then self.lastReply[key] = GetTime() end
                return rule, self:FormatReply(rule.reply, info)
            end
        end
    end
    return nil, lastReason
end

-- Dry run for the test page and /ar test: returns rule, fullReply or nil, reason.
function AR:Test(name, msg)
    local info = { msg = msg, name = name, shortName = name:match("^([^%-]+)") or name, ids = { name } }
    local rule, result = self:Evaluate(info, true)
    if rule then return rule, (self.db.prefix or "") .. result end
    return nil, result
end

function AR:Send(info, text)
    text = Utf8Truncate((self.db.prefix or "") .. text, MAX_MESSAGE_BYTES)

    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return false
    end

    local ok
    if info.bnID then
        ok = pcall(BNSendWhisper, info.bnID, text)
    else
        local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        ok = pcall(send, text, "WHISPER", nil, info.name)
    end
    return ok
end

local function BuildBNetInfo(info, bnID)
    local account = C_BattleNet and Safe(C_BattleNet.GetAccountInfoByID, bnID)
    if not account then return false end
    if account.battleTag then
        info.ids[#info.ids + 1] = account.battleTag
        info.shortName = account.battleTag:match("^([^#]+)")
    end
    local game = account.gameAccountInfo
    if game and game.characterName and game.characterName ~= "" then
        local full = game.characterName
        if game.realmName and game.realmName ~= "" then full = full .. "-" .. game.realmName end
        info.ids[#info.ids + 1] = full
        info.shortName = info.shortName or game.characterName
    end
    info.name = info.shortName
    return #info.ids > 0
end

function AR:OnChatEvent(event, msg, sender, _, _, _, flags, _, _, _, _, _, guid, bnID)
    local channel = EVENT_TO_CHANNEL[event]
    if not channel or not self.db.enabled or not self.db.channels[channel] then return end
    if IsSecret(msg) or IsSecret(sender) or IsSecret(guid) or IsSecret(bnID) then return end
    if type(msg) ~= "string" or msg == "" then return end
    if flags == "GM" or flags == "DEV" then return end -- never auto-reply to Blizzard staff

    local info = { msg = msg, channel = channel, ids = {} }

    if event == "CHAT_MSG_BN_WHISPER" then
        info.bnID = bnID
        if not bnID or not BuildBNetInfo(info, bnID) then return end
    else
        if type(sender) ~= "string" or sender == "" then return end
        if guid and guid == UnitGUID("player") then return end
        if Ambiguate(sender, "none") == UnitName("player") then return end
        info.name = sender
        info.guid = guid
        info.shortName = sender:match("^([^%-]+)") or sender
        info.ids[1] = sender
    end

    local rule, reply = self:Evaluate(info)
    if not rule then return end

    -- A short delay looks less robotic and keeps us out of the chat event dispatch.
    C_Timer.After(0.6, function()
        if self:Send(info, reply) then
            if self.db.notify then
                Print(("replied to %s (rule \"%s\")."):format(info.shortName or "?", rule.name or "?"))
            end
        elseif self.db.notify then
            Print(("could not reply to %s right now (chat is restricted)."):format(info.shortName or "?"))
        end
    end)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function ShowHelp()
    Print("commands:")
    print("  /ar - open the settings window")
    print("  /ar on | off | toggle - enable or disable auto replies")
    print("  /ar away - toggle 'only reply while AFK/DND'")
    print("  /ar minimap - show or hide the minimap button")
    print("  /ar block <name> | unblock <name> - edit the block list")
    print("  /ar test <name> <message> - show what would be replied (sends nothing)")
    print("  /ar status - show current state")
end

local function HandleSlash(input)
    input = Trim(input or "")
    local cmd, rest = input:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    local db = AR.db

    if cmd == "" or cmd == "config" or cmd == "options" then
        AR:ToggleUI()
    elseif cmd == "on" or cmd == "off" or cmd == "toggle" then
        if cmd == "toggle" then db.enabled = not db.enabled else db.enabled = (cmd == "on") end
        Print("auto replies are now " .. (db.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r") .. ".")
        AR:RefreshUI()
    elseif cmd == "away" then
        db.onlyWhenAway = not db.onlyWhenAway
        Print("only reply while AFK/DND: " .. (db.onlyWhenAway and "yes" or "no") .. ".")
        AR:RefreshUI()
    elseif cmd == "minimap" then
        db.minimap.hide = not db.minimap.hide
        Print("minimap button " .. (db.minimap.hide and "hidden" or "shown") .. ".")
        AR:RefreshUI()
    elseif cmd == "block" or cmd == "unblock" then
        if rest == "" then Print("usage: /ar " .. cmd .. " <name>") return end
        local list = SplitList(db.blocklist)
        local out, found = {}, false
        for _, n in ipairs(list) do
            if n:lower() == rest:lower() then found = true
                if cmd == "block" then out[#out + 1] = n end
            else
                out[#out + 1] = n
            end
        end
        if cmd == "block" and not found then out[#out + 1] = rest end
        db.blocklist = table.concat(out, ", ")
        Print(cmd == "block" and (rest .. " is blocked.") or (found and (rest .. " is unblocked.") or (rest .. " was not on the block list.")))
        AR:RefreshUI()
    elseif cmd == "test" then
        local name, msg = rest:match("^(%S+)%s+(.+)$")
        if not name then Print("usage: /ar test <name> <message>") return end
        local rule, result = AR:Test(name, msg)
        if rule then
            Print(("rule \"%s\" would reply: %s"):format(rule.name, result))
        else
            Print("no reply, because " .. result .. ".")
        end
    elseif cmd == "status" then
        local active = 0
        for _, r in ipairs(db.rules) do if r.enabled then active = active + 1 end end
        Print(("%s, %d of %d rules active, cooldown %ds%s."):format(
            db.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r", active, #db.rules,
            math.max(tonumber(db.cooldown) or 0, MIN_COOLDOWN),
            db.onlyWhenAway and ", only while AFK/DND" or ""))
    else
        ShowHelp()
    end
end

SLASH_AUTORESPONDER1 = "/ar"
SLASH_AUTORESPONDER2 = "/autoresponder"
SlashCmdList.AUTORESPONDER = HandleSlash

function AutoResponder_OnAddonCompartmentClick()
    AR:ToggleUI()
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

AR.lastReply = {}

-- Overridden by Options.lua
function AR:ToggleUI() end
function AR:RefreshUI() end
function AR:UpdateMinimapButton() end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON_NAME then return end
        AutoResponderDB = AutoResponderDB or {}
        CopyDefaults(DEFAULTS, AutoResponderDB)
        if type(AutoResponderDB.rules) ~= "table" then AutoResponderDB.rules = DefaultRules() end
        AR.db = AutoResponderDB

        for ev in pairs(EVENT_TO_CHANNEL) do eventFrame:RegisterEvent(ev) end
        eventFrame:UnregisterEvent("ADDON_LOADED")
    else
        AR:OnChatEvent(event, ...)
    end
end)
