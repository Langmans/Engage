-- A simulated WoW: Forever client: the API the addon and the Ace3 libraries touch, the action bars
-- (Blizzard's, or ElvUI's when asked), key bindings, spells and the override bindings the addon
-- sets. NewClient() resets the globals and loads the .toc's files (Ace3 included) into a fresh
-- namespace, so tests never share state. The load order and the .toc's metadata come from
-- tests/helper.lua (TOC_FILES, TOC_METADATA, TOC_SAVED). The frame and Ace3 plumbing follows
-- ChattynatorChannelNames' tests/wow.lua.

-- Spells by ID: whether they can be cast on an enemy, and their cast time in milliseconds.
SPELLS = {
    judgement = { id = 20271, name = "Judgement", harmful = true, castTime = 0 },
    holyStrike = { id = 679, name = "Holy Strike", harmful = true, castTime = 0 },
    exorcism = { id = 879, name = "Exorcism", harmful = true, castTime = 1500 },
    holyLight = { id = 635, name = "Holy Light", harmful = false, castTime = 2500 },
    blessing = { id = 19740, name = "Blessing of Might", harmful = false, castTime = 0 },
    -- Both can be cast on an enemy, and their buttons switch the attack on and off.
    autoAttack = { id = 6603, name = "Attack", harmful = true, castTime = 0 },
    autoShot = { id = 75, name = "Auto Shot", harmful = true, castTime = 0 },
}

-- Blizzard's own bars: the binding command per button and the button's name, ten slots apart
-- here, as the addon only reads the slot from the button.
BLIZZARD_BARS = {
    { command = "ACTIONBUTTON", button = "ActionButton", firstSlot = 1 },
    { command = "MULTIACTIONBAR1BUTTON", button = "MultiBarBottomLeftButton", firstSlot = 61 },
    { command = "MULTIACTIONBAR2BUTTON", button = "MultiBarBottomRightButton", firstSlot = 49 },
    { command = "MULTIACTIONBAR3BUTTON", button = "MultiBarRightButton", firstSlot = 25 },
    { command = "MULTIACTIONBAR4BUTTON", button = "MultiBarLeftButton", firstSlot = 37 },
}

---A file's source as the client gets it: from a release, where the packager comments out every line
---between `--@debug@` and `--@end-debug@`, unless `dev` (a copy straight from the repository).
---The line count stays, so coverage still points at the right lines.
---@param file string
---@param dev boolean
---@return string
local function AsPackaged(file, dev)
    local handle = assert(io.open(file, "rb"))
    local source = handle:read("*a")
    handle:close()
    if dev or not source:find("--@debug@", 1, true) then return source end
    local lines, inDebug = {}, false
    for line in (source .. "\n"):gmatch("(.-)\r?\n") do
        if line:match("^%s*%-%-@end%-debug@") then
            inDebug = false
        elseif inDebug then
            line = "--" .. line
        elseif line:match("^%s*%-%-@debug@") then
            inDebug = true
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

---Compiled once per run and kind of copy: a file's chunk runs again for every client, each time
---from the top.
---@type table<string, function>
local chunks = {}
---@param file string
---@param dev boolean
---@return function
local function Chunk(file, dev)
    local key = (dev and "dev:" or "release:") .. file
    chunks[key] = chunks[key] or assert(loadstring(AsPackaged(file, dev), "@" .. file))
    return chunks[key]
end

-- The global names of the frames the last client made, cleared by the next one, so no test sees a
-- frame of another.
---@type string[]
local namedFrames = {}

---Packs varargs with their count, nils included (Lua 5.1 has no table.pack).
local function pack(...)
    return { n = select("#", ...), ... }
end

-- WoW's Lua 5.1 passes xpcall's extra arguments on to the function, as Lua 5.2 does; plain 5.1
-- drops them. Ace3 relies on it (AceAddon calls OnInitialize as xpcall(func, handler, addon)).
local plainXpcall = xpcall
function xpcall(func, handler, ...)
    local args = pack(...)
    return plainXpcall(function()
        return func(unpack(args, 1, args.n))
    end, handler)
end

---@class TestClientOptions
---@field saved table? the saved variables as the saved file left them
---@field locale string? the client's language (GetLocale), enUS by default
---@field addonName string? the addon's folder name, Engage by default: every name it shows the game comes from it
---@field dev boolean? a copy straight from the repository: `--@debug@` blocks run (Core\Dev.lua)
---@field elvui boolean? ElvUI's action bars instead of Blizzard's

---@param opts TestClientOptions?
function NewClient(opts)
    opts = opts or {}
    local addonName = opts.addonName or "Engage"
    local function noop() end
    for _, name in ipairs(namedFrames) do
        _G[name] = nil
    end
    namedFrames = {}
    local client = {
        time = 100,
        frames = {},
        printed = {},
        errors = {},
        loggedIn = false,
        inCombat = false,
        -- slot -> { kind, id } as GetActionInfo answers.
        actions = {},
        -- binding command -> its keys.
        bindings = {},
        -- key -> { owner, priority, button } of the override binding on it.
        overrides = {},
        -- The game's casting settings: cast on key down, press-and-hold casting, self cast and
        -- mouseover cast (the last two cast on yourself or on the unit under the mouse when no
        -- fitting target is there or a modifier is held), and the switch between auto-attack and
        -- Auto Shot by range ("Auto Attack/Auto Shot", which starts neither).
        cvars = {
            ActionButtonUseKeyDown = true,
            ActionButtonUseKeyHeldSpell = false,
            autoSelfCast = false,
            enableMouseoverCast = false,
            autoRangedCombat = true,
        },
    }

    function GetLocale()
        return opts.locale or "enUS"
    end
    function GetTime()
        return client.time
    end
    -- client.screenshots: how many screenshots were taken.
    client.screenshots = 0
    function Screenshot()
        client.screenshots = client.screenshots + 1
    end
    function IsLoggedIn()
        return client.loggedIn
    end
    -- An error the addon or a library reports without raising is kept for the test to check.
    function geterrorhandler()
        return function(err)
            client.errors[#client.errors + 1] = tostring(err)
        end
    end
    function securecallfunction(func, ...)
        return func(...)
    end
    function hooksecurefunc(target, name, hook)
        if type(target) ~= "table" then
            target, name, hook = _G, target, name
        end
        local original = target[name]
        target[name] = function(...)
            local results = pack(original(...))
            hook(...)
            return unpack(results, 1, results.n)
        end
    end
    function InCombatLockdown()
        return client.inCombat
    end
    C_EventUtils = {
        IsEventValid = function()
            return true
        end,
    }
    function GetCVarBool(name)
        return client.cvars[name] == true
    end

    -- The action bars' contents and the spells.
    function GetActionInfo(slot)
        local action = client.actions[slot]
        if action then return action.kind, action.id end
    end
    ---@param id number
    ---@return table?
    local function spellByID(id)
        for _, spell in pairs(SPELLS) do
            if spell.id == id then return spell end
        end
    end
    C_Spell = {
        IsSpellHarmful = function(id)
            local spell = spellByID(id)
            return spell ~= nil and spell.harmful
        end,
        GetSpellInfo = function(id)
            local spell = spellByID(id)
            if spell then return { spellID = spell.id, name = spell.name, castTime = spell.castTime } end
        end,
    }

    -- Key bindings: the keys bound to a command, and the override bindings a frame sets on keys,
    -- which win over the plain ones while they last. Neither may change in combat.
    function GetBindingKey(command)
        return unpack(client.bindings[command] or {})
    end
    function SetOverrideBindingClick(owner, priority, key, buttonName, mouseButton)
        assert(not client.inCombat, "SetOverrideBindingClick in combat")
        client.overrides[key] =
            { owner = owner, priority = priority, button = buttonName, mouseButton = mouseButton or "LeftButton" }
    end
    -- client.clears: how often a frame's override bindings were cleared.
    client.clears = 0
    function ClearOverrideBindings(owner)
        assert(not client.inCombat, "ClearOverrideBindings in combat")
        client.clears = client.clears + 1
        for key, override in pairs(client.overrides) do
            if override.owner == owner then client.overrides[key] = nil end
        end
    end

    -- The player, as AceDB names its profile.
    function UnitName()
        return "Trudy"
    end
    UnitNameUnmodified = UnitName
    function UnitClass()
        return "Paladin", "PALADIN"
    end
    function UnitRace()
        return "Human", "Human", 1
    end
    function UnitFactionGroup()
        return "Alliance", "Alliance"
    end
    function GetRealmName()
        return "Doomhowl"
    end
    function GetCurrentRegion()
        return 3
    end
    function GetCurrentRegionName()
        return "EU"
    end

    -- WoW's string and table shorthands.
    strmatch, strfind, strsub, strlower, strupper, strlen, format, gsub =
        string.match, string.find, string.sub, string.lower, string.upper, string.len, string.format, string.gsub
    tinsert, tremove, tconcat = table.insert, table.remove, table.concat
    min, max, floor = math.min, math.max, math.floor
    function strtrim(text, chars)
        chars = chars or " \t\r\n"
        local class = "[" .. chars:gsub("[%]%%%-%^]", "%%%0") .. "]"
        return (text:gsub("^" .. class .. "+", ""):gsub(class .. "+$", ""))
    end
    function strsplit(sep, text, limit)
        local parts, start = {}, 1
        while true do
            if limit and #parts == limit - 1 then break end
            local at = text:find(sep, start, true)
            if not at then break end
            parts[#parts + 1] = text:sub(start, at - 1)
            start = at + #sep
        end
        parts[#parts + 1] = text:sub(start)
        return unpack(parts)
    end
    string.split = strsplit
    -- Characters, not bytes. AceDB measures profile names with it.
    function strlenutf8(text)
        return select(2, text:gsub("[^\128-\191]", ""))
    end
    function strjoin(sep, ...)
        return table.concat({ ... }, sep)
    end
    function wipe(tbl)
        for key in pairs(tbl) do
            tbl[key] = nil
        end
        return tbl
    end
    table.wipe = wipe
    function tostringall(...)
        local out = pack(...)
        for i = 1, out.n do
            out[i] = tostring(out[i])
        end
        return unpack(out, 1, out.n)
    end

    -- Frames: a frame keeps its events, scripts, shown state, points, size, text and attributes;
    -- any other capitalised method is a no-op.
    local Region = {}
    Region.__index = function(_, key)
        if Region[key] then return Region[key] end
        if type(key) == "string" and key:match("^%u") then return noop end
    end
    function Region:Show()
        self.shown = true
    end
    -- Hiding a shown frame runs its OnHide script and hooks, as on the client.
    function Region:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
        for _, hook in ipairs(self.hooks.OnHide or {}) do
            hook(self)
        end
    end
    function Region:SetShown(shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end
    function Region:IsShown()
        return self.shown
    end
    function Region:SetResizeBounds(minWidth, minHeight)
        self.resizeBounds = { minWidth, minHeight }
    end
    function Region:RegisterEvent(event)
        self.events[event] = true
    end
    function Region:UnregisterEvent(event)
        self.events[event] = nil
    end
    function Region:UnregisterAllEvents()
        self.events = {}
    end
    function Region:IsEventRegistered(event)
        return self.events[event] ~= nil
    end
    function Region:SetScript(script, handler)
        self.scripts[script] = handler
    end
    function Region:GetScript(script)
        return self.scripts[script]
    end
    function Region:HookScript(script, handler)
        self.hooks[script] = self.hooks[script] or {}
        table.insert(self.hooks[script], handler)
    end
    function Region:GetName()
        return self.name
    end
    function Region:GetParent()
        return self.parent
    end
    function Region:SetAttribute(name, value)
        self.attributes[name] = value
    end
    function Region:GetAttribute(name)
        return self.attributes[name]
    end
    function Region:RegisterForClicks(...)
        self.clicks = { ... }
    end
    -- Sizes and positions: what was set, else a plausible number, so layout code that does
    -- arithmetic on them (AceGUI's) runs.
    function Region:SetWidth(width)
        self.width = width
    end
    function Region:SetHeight(height)
        self.height = height
    end
    function Region:SetSize(width, height)
        self.width, self.height = width, height
    end
    function Region:GetWidth()
        return self.width or 100
    end
    function Region:GetHeight()
        return self.height or 20
    end
    function Region:GetSize()
        return self:GetWidth(), self:GetHeight()
    end
    function Region:GetStringWidth()
        return #(self.text or "") * 6
    end
    for _, getter in ipairs({
        "GetTop",
        "GetBottom",
        "GetLeft",
        "GetRight",
        "GetStringHeight",
        "GetFrameLevel",
        "GetNumPoints",
    }) do
        Region[getter] = function()
            return 0
        end
    end
    function Region:GetEffectiveScale()
        return 1
    end
    function Region:GetScale()
        return 1
    end
    function Region:GetPoint() end
    function Region:GetText()
        return self.text
    end
    function Region:SetText(text)
        self.text = text
    end
    function Region:SetFormattedText(pattern, ...)
        self.text = pattern:format(...)
    end
    function Region:SetFont()
        return true
    end
    local function newRegion(fields)
        fields = fields or {}
        fields.shown = true
        fields.events, fields.scripts, fields.hooks, fields.attributes = {}, {}, {}, {}
        return setmetatable(fields, Region)
    end
    function Region:CreateTexture()
        return newRegion({ parent = self, kind = "Texture" })
    end
    function Region:CreateFontString()
        return newRegion({ parent = self, kind = "FontString" })
    end
    function Region:CreateAnimationGroup()
        return newRegion()
    end
    function Region:CreateAnimation()
        return newRegion()
    end
    -- A button's textures and label, made on first ask, as AceGUI's widgets style them.
    for _, getter in ipairs({
        "GetNormalTexture",
        "GetPushedTexture",
        "GetHighlightTexture",
        "GetDisabledTexture",
        "GetCheckedTexture",
        "GetFontString",
    }) do
        Region[getter] = function(self)
            local key = "_" .. getter
            if not rawget(self, key) then rawset(self, key, newRegion()) end
            return rawget(self, key)
        end
    end

    -- The named children a template makes ($parentLeft and so on), for templates whose children
    -- Ace3 looks up by global name.
    local TEMPLATE_CHILDREN = {
        UIDropDownMenuTemplate = { "Left", "Middle", "Right", "Button", "Text" },
    }

    function CreateFrame(kind, name, parent, template)
        assert(not (client.inCombat and template and template:find("Secure")), "secure frame made in combat")
        local frame = newRegion({ kind = kind, name = name, parent = parent, template = template })
        client.frames[#client.frames + 1] = frame
        if name then
            _G[name] = frame
            namedFrames[#namedFrames + 1] = name
        end
        for _, suffix in ipairs(name and TEMPLATE_CHILDREN[template] or {}) do
            _G[name .. suffix] = newRegion({ name = name .. suffix })
        end
        return frame
    end
    UIParent = newRegion({ name = "UIParent" })
    WorldFrame = newRegion()
    GameTooltip = newRegion({ name = "GameTooltip" })

    -- The action buttons: Blizzard's, or ElvUI's in its place. client.buttons: by name.
    client.buttons = {}
    ElvUI = nil
    for _, bar in ipairs(BLIZZARD_BARS) do
        for i = 1, 12 do
            _G[bar.button .. i] = nil
        end
    end
    if opts.elvui then
        -- ElvUI's ActionBars module: per bar its buttons, each with the binding command its keys
        -- come from and the action it shows now (LibActionButton's GetAction). Its db holds which
        -- bars are switched on.
        local function elvBar(index, command, firstSlot)
            local bar = { buttons = {} }
            for i = 1, 12 do
                local name = ("ElvUI_Bar%dButton%d"):format(index, i)
                local button = newRegion({ name = name, keyBoundTarget = command .. i, slot = firstSlot + i - 1 })
                function button:GetAction()
                    return "action", self.slot
                end
                bar.buttons[i] = button
                _G[name] = button
                client.buttons[name] = button
            end
            return bar
        end
        local actionBars = {
            handledBars = {
                bar1 = elvBar(1, "ACTIONBUTTON", 1),
                bar2 = elvBar(2, "ELVUIBAR2BUTTON", 13),
                bar5 = elvBar(5, "ELVUIBAR5BUTTON", 49),
            },
            db = { bar1 = { enabled = true }, bar2 = { enabled = true }, bar5 = { enabled = false } },
        }
        client.elvActionBars = actionBars
        local engine = {
            GetModule = function(_, name)
                if name == "ActionBars" then return actionBars end
            end,
        }
        ElvUI = { engine }
    else
        for _, bar in ipairs(BLIZZARD_BARS) do
            for i = 1, 12 do
                local name = bar.button .. i
                local button = newRegion({ name = name, action = bar.firstSlot + i - 1 })
                _G[name] = button
                client.buttons[name] = button
            end
        end
    end

    -- Global strings and constants the Ace3 GUI reads.
    FONT_COLOR_CODE_CLOSE, NORMAL_FONT_COLOR_CODE = "|r", "|cffffd200"
    NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
    ACCEPT, CANCEL, CLOSE, OKAY, NOT_BOUND, YES, NO = "Accept", "Cancel", "Close", "Okay", "Not Bound", "Yes", "No"
    WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC = 1, 2
    WOW_PROJECT_ID = WOW_PROJECT_CLASSIC

    -- The settings window. client.pageNames: the names of the pages added, in order.
    client.categories, client.pageNames = {}, {}
    local nextID = 1
    local function newCategory(frame, name, parent)
        local category = { frame = frame, name = name, parent = parent, ID = nextID }
        nextID = nextID + 1
        function category:GetID()
            return self.ID
        end
        return category
    end
    Settings = {
        RegisterCanvasLayoutCategory = newCategory,
        RegisterCanvasLayoutSubcategory = function(parent, frame, name)
            local category = newCategory(frame, name, parent)
            client.categories[category.ID] = category
            client.pageNames[#client.pageNames + 1] = name
            return category
        end,
        RegisterAddOnCategory = function(category)
            client.categories[category.ID] = category
            client.pageNames[#client.pageNames + 1] = category.name
        end,
        GetCategory = function(id)
            return client.categories[id]
        end,
        OpenToCategory = noop,
    }

    -- client.timers: pending C_Timer callbacks; client:advance runs the ones that come due.
    client.timers = {}
    C_Timer = {
        After = function(seconds, callback)
            client.timers[#client.timers + 1] = { at = client.time + seconds, callback = callback }
        end,
    }

    -- client.printed: every chat line, whether through print or the default chat frame.
    DEFAULT_CHAT_FRAME = newRegion()
    function DEFAULT_CHAT_FRAME:AddMessage(text)
        client.printed[#client.printed + 1] = text
    end
    function print(...)
        client.printed[#client.printed + 1] = table.concat({ tostringall(...) }, " ")
    end

    C_AddOns = {
        GetAddOnMetadata = function(name, key)
            if name == addonName then return TOC_METADATA[key] end
        end,
        IsAddOnLoaded = function()
            return false, false
        end,
    }

    SlashCmdList = {}
    hash_SlashCmdList = {}
    -- The saved data by the .toc's name and by the folder's (a renamed copy's), fresh per client.
    _G[TOC_SAVED] = opts.saved
    _G[addonName .. "DB"] = opts.saved

    -- LibStub keeps its libraries in a global; a fresh client starts without one.
    LibStub = nil
    local ns = {}
    for _, file in ipairs(TOC_FILES) do
        Chunk(file, opts.dev == true)(addonName, ns)
    end
    -- client.Addon: the addon object, which is also the namespace the client hands its files.
    client.Addon = ns

    ---Delivers an event to every frame registered for it.
    function client:fire(event, ...)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
        end
        return self
    end

    ---Moves the clock on and runs the C_Timer callbacks that came due.
    function client:advance(seconds)
        self.time = self.time + seconds
        local due = {}
        for i = #self.timers, 1, -1 do
            if self.timers[i].at <= self.time then table.insert(due, 1, table.remove(self.timers, i)) end
        end
        for _, timer in ipairs(due) do
            timer.callback()
        end
        return self
    end

    ---The next frame drawn: every shown frame's OnUpdate runs (AceConfigDialog closes its window
    ---there).
    function client:nextFrame()
        for _, frame in ipairs(self.frames) do
            local onUpdate = frame.scripts.OnUpdate
            if frame.shown and onUpdate then onUpdate(frame, 0.016) end
        end
        return self
    end

    ---What the client does at login: ADDON_LOADED, PLAYER_LOGIN, then the loading screen ends and
    ---the next frame runs the timers.
    function client:login()
        self:fire("ADDON_LOADED", "SomeOtherAddon")
        self:fire("ADDON_LOADED", addonName)
        self.loggedIn = true
        self:fire("PLAYER_LOGIN")
        self:fire("PLAYER_ENTERING_WORLD", true, false)
        self:advance(0)
        return self
    end

    ---Puts a spell (a SPELLS entry), a macro or nothing in an action slot, as dragging it there
    ---does: ACTIONBAR_SLOT_CHANGED, then the next frame.
    ---@param slot number
    ---@param kind string? "spell", "macro", "item", or nil for an empty slot
    ---@param id number?
    function client:place(slot, kind, id)
        self.actions[slot] = kind and { kind = kind, id = id } or nil
        self:fire("ACTIONBAR_SLOT_CHANGED", slot)
        self:advance(0)
        return self
    end

    ---Binds keys to a binding command, as the key bindings window does: UPDATE_BINDINGS, then the
    ---next frame.
    ---@param command string
    ---@param ... string the keys
    function client:bind(command, ...)
        self.bindings[command] = { ... }
        self:fire("UPDATE_BINDINGS")
        self:advance(0)
        return self
    end

    ---What pressing a key reaches: the button of the override binding on it, or nil when the key
    ---goes to its plain binding (the action button, through ElvUI's or the game's own binding).
    ---@param key string
    ---@return table?
    function client:pressed(key)
        local override = self.overrides[key]
        return override and _G[override.button]
    end

    -- A key press played out the way the game does it, as far as Lua sees it.
    -- client.target: "enemy", "deadEnemy", "friend" or nil; client.attacking: whether the
    -- auto-attack runs; client.used: every action an action button
    -- performed, { slot = n, keyPress = bool }, where keyPress is what lets press-and-hold casting
    -- repeat the spell while the key is held; client.castAt: the target each of them went to.
    -- /targetenemy finds a live enemy nearby.
    client.target, client.attacking, client.used, client.castAt = "enemy", false, {}, {}

    ---Whether a click acts, as SecureActionButton_OnClick decides (Blizzard_FrameXML
    ---SecureTemplates.lua): on the down-click when the button casts on key down (its useOnKeyDown,
    ---else ActionButtonUseKeyDown, or press-and-hold), else on the up-click.
    ---@param button table
    ---@param down boolean
    ---@return boolean
    local function acts(button, down)
        local useOnKeyDown = button:GetAttribute("useOnKeyDown")
        if useOnKeyDown == nil then useOnKeyDown = client.cvars.ActionButtonUseKeyDown end
        useOnKeyDown = useOnKeyDown or button:GetAttribute("pressAndHoldAction") == true
        return (down and useOnKeyDown) or (not down and not useOnKeyDown)
    end

    ---An action button clicked: it performs its action when the click acts. Only a key press on the
    ---down-click counts as one for press-and-hold casting (treatAsKeyPress).
    ---@param button table
    ---@param down boolean
    ---@param isKeyPress boolean? true when a key binding clicked it, nil for /click
    local function clickActionButton(button, down, isKeyPress)
        if not acts(button, down) then return end
        local slot = button.action
        if rawget(button, "GetAction") then
            local _, action = button:GetAction()
            slot = action
        end
        client.used[#client.used + 1] = { slot = slot, keyPress = (down and isKeyPress) == true }
        client.castAt[#client.castAt + 1] = client.target or "none"
    end

    -- The macro conditions the addon's buttons use, about the target.
    local CONDITIONS = {
        harm = function(target)
            return target == "enemy" or target == "deadEnemy"
        end,
        help = function(target)
            return target == "friend"
        end,
        dead = function(target)
            return target == "deadEnemy"
        end,
        nodead = function(target)
            return target ~= "deadEnemy"
        end,
        noexists = function(target)
            return target == nil
        end,
    }

    ---Whether a command's conditions hold: true when it has none, else when one [group] holds,
    ---where a group holds when every condition in it does.
    ---@param conditions string e.g. "[help][dead]", "" for none
    ---@return boolean
    local function holds(conditions)
        if conditions == "" then return true end
        for group in conditions:gmatch("%[(.-)%]") do
            local all = true
            for condition in group:gmatch("[^,]+") do
                local test = assert(CONDITIONS[condition], "unknown condition: " .. condition)
                if not test(client.target) then all = false end
            end
            if all then return true end
        end
        return false
    end

    ---A macro run line by line, the commands the addon's buttons use: /cleartarget,
    ---/targetenemy and /startattack with their conditions, and /click Name Button Down as
    ---SecureCmdList.CLICK parses it (Down "1" is a down-click, nothing an up-click).
    ---@param text string
    local function runMacro(text)
        for line in text:gmatch("[^\n]+") do
            local command, conditions = line:match("^/(%a+)%s*(.*)$")
            if command == "click" then
                local name, mouseButton, down = conditions:match("^(%S+)%s*(%S*)%s*(.*)$")
                assert(name and mouseButton == "LeftButton", "unknown macro line: " .. line)
                clickActionButton(_G[name], down == "1", nil)
            elseif command == "cleartarget" then
                if holds(conditions) then client.target = nil end
            elseif command == "targetenemy" then
                if holds(conditions) then client.target = "enemy" end
            else
                assert(command == "startattack", "unknown macro line: " .. line)
                if holds(conditions) and client.target == "enemy" then client.attacking = true end
            end
        end
    end

    ---The action button a plain binding command clicks.
    ---@param command string
    ---@return table?
    local function buttonFor(command)
        for _, button in pairs(client.buttons) do
            if button.keyBoundTarget == command then return button end
        end
        for _, bar in ipairs(BLIZZARD_BARS) do
            local number = command:match("^" .. bar.command .. "(%d+)$")
            if number then return client.buttons[bar.button .. number] end
        end
    end

    ---Presses a key and lets go: a down and an up click on what the key is bound to. An override
    ---binding wins; the addon's button runs its macro when its click acts. Otherwise the key's
    ---plain binding clicks the action button as a key press.
    ---@param key string
    function client:press(key)
        for _, down in ipairs({ true, false }) do
            local wrapper = self:pressed(key)
            if wrapper then
                if acts(wrapper, down) then runMacro(wrapper:GetAttribute("macrotext")) end
            else
                for command, keys in pairs(self.bindings) do
                    for _, bound in ipairs(keys) do
                        if bound == key then clickActionButton(assert(buttonFor(command)), down, true) end
                    end
                end
            end
        end
        return self
    end

    ---Combat starts or ends, with the events the client sends.
    function client:combat(on)
        self.inCombat = on
        self:fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
        self:advance(0)
        return self
    end

    ---Runs a line of the addon's slash command the way the chat box does.
    function client:slash(message, command)
        SlashCmdList["ACECONSOLE_" .. (command or addonName):upper()](message)
        return self
    end

    function client:printedContains(text)
        for _, line in ipairs(self.printed) do
            if line:find(text, 1, true) then return true end
        end
        return false
    end

    return client
end

function Saved()
    return _G[TOC_SAVED]
end
