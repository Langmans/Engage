local _, ns = ...

-- Which keys go to a button of the addon's own: a key bound to an action button that shows an
-- instant attack. That button runs "/startattack [harm,nodead]" and then clicks the action button,
-- so the attack goes out as before. Every other key keeps its own binding, so macros run (a macro
-- cannot run another one) and press-and-hold casting, which needs the key on the action button
-- itself, keeps working for spells with a cast time. The override bindings change only out of
-- combat; a change in combat counts from the end of the fight.

---@type Addon
local Addon = ns

-- The frame that owns the addon's override bindings, so clearing them clears nobody else's; it
-- also hears the events after which the keys are worked out again.
local owner = CreateFrame("Frame")
local queued = false

-- What the addon's button runs; the action button's name and, when the game casts on key down, a
-- down-click (a /click is an up-click otherwise, which such a button ignores).
local MACRO = "/startattack [harm,nodead]\n/click %s LeftButton%s"

-- Spell ID -> true for the spells whose button switches the auto-attack itself.
---@type table<number, true>
local toggles = {}
for _, id in pairs(Addon.spells) do
    toggles[id] = true
end

---Whether an action slot holds a spell that can be cast on an enemy and has no cast time.
---@param slot number
---@return boolean
local function IsInstantAttack(slot)
    local kind, id = GetActionInfo(slot)
    if kind ~= "spell" or toggles[id] or not C_Spell.IsSpellHarmful(id) then return false end
    local info = C_Spell.GetSpellInfo(id)
    return info ~= nil and info.castTime == 0
end

---The addon's own button for an action button, made the first time: it starts the auto-attack,
---then clicks the action button.
---@param button Button the action button
---@param down boolean whether the game casts on key down
---@return Button
function Addon:Wrapper(button, down)
    local name = self.Global(button:GetName())
    local wrapper = _G[name] --[[@as Button?]]
    if not wrapper then
        wrapper = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
        wrapper:SetAttribute("type", "macro")
        wrapper:RegisterForClicks("AnyDown", "AnyUp")
    end
    wrapper:SetAttribute("macrotext", MACRO:format(button:GetName(), down and " 1" or ""))
    return wrapper
end

---Sends every key given to the addon's button.
---@param wrapperName string
---@param ... string the keys
local function BindKeys(wrapperName, ...)
    for i = 1, select("#", ...) do
        SetOverrideBindingClick(owner, true, (select(i, ...)), wrapperName)
    end
end

---Takes over the keys of an action button that shows an instant attack.
---@param button Button
---@param slot number? the action slot the button shows, nil when it shows none
---@param command string? the binding command its keys are bound to
---@param down boolean
local function Consider(button, slot, command, down)
    if not slot or not command or not IsInstantAttack(slot) or not GetBindingKey(command) then return end
    BindKeys(Addon:Wrapper(button, down):GetName(), GetBindingKey(command))
end

---ElvUI's ActionBars module, when ElvUI runs.
---@return ElvUIActionBars?
local function ElvUIActionBars()
    ---@type ElvUIEngine?
    local engine = ElvUI and ElvUI[1]
    if not engine then return nil end
    return engine:GetModule("ActionBars", true)
end

---Works the keys out again from the bars, the key bindings and the setting.
local function Update()
    queued = false
    if InCombatLockdown() then return end
    ClearOverrideBindings(owner)
    if not Addon.db.profile.enabled then return end
    local down = GetCVarBool("ActionButtonUseKeyDown") == true
    local actionBars = ElvUIActionBars()
    if actionBars then
        for key, bar in pairs(actionBars.handledBars) do
            local db = actionBars.db[key]
            if db and db.enabled then
                for _, button in ipairs(bar.buttons) do
                    local kind, slot = button:GetAction()
                    Consider(button, kind == "action" and slot or nil, button.keyBoundTarget, down)
                end
            end
        end
        return
    end
    for _, bar in ipairs(Addon.BLIZZARD_BARS) do
        for i = 1, 12 do
            local button = _G[bar.button .. i] --[[@as BlizzardActionButton?]]
            if button then Consider(button, button.action, bar.command .. i, down) end
        end
    end
end

---Works the keys out again on the next frame, once for every change until then.
function Addon:KeysChanged()
    if queued then return end
    queued = true
    C_Timer.After(0, Update)
end

-- Bars, pages, spells, bindings, the cast-on-key-down setting, and the end of combat (for what
-- changed during it).
local EVENTS = {
    "PLAYER_ENTERING_WORLD",
    "ACTIONBAR_SLOT_CHANGED",
    "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_BINDINGS",
    "SPELLS_CHANGED",
    "CVAR_UPDATE",
    "PLAYER_REGEN_ENABLED",
}

function Addon:SetupKeys()
    for _, event in ipairs(EVENTS) do
        owner:RegisterEvent(event)
    end
    owner:SetScript("OnEvent", function()
        self:KeysChanged()
    end)
end
