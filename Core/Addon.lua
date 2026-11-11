local addonName, ns = ...

-- The addon object, its fixed value sets and its saved data. The addon object is the namespace
-- the client hands every file (`Addon`), and other addons reach it through AceAddon. Every name the
-- game and other addons see is made from the folder's name, NAME (README > Renaming).

---@type Addon
local Addon = LibStub("AceAddon-3.0"):NewAddon(ns, addonName, "AceConsole-3.0")
Addon.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- The folder's name; the slash command is NAME in lower case.
Addon.NAME = addonName

---A global name of the addon's own (the saved variables, its buttons), NAME first.
---@param suffix string
---@return string
function Addon.Global(suffix)
    return addonName .. suffix
end

-- Spells whose button switches the auto-attack itself on and off: a /startattack before the click
-- would only have the click switch it off again.
Addon.spells = { autoAttack = 6603, autoShot = 75 }

-- Blizzard's own action bars, without ElvUI: per bar the binding command of its buttons (number
-- appended) and the buttons' name (the same number appended).
---@type AddonBlizzardBar[]
Addon.BLIZZARD_BARS = {
    { command = "ACTIONBUTTON", button = "ActionButton" },
    { command = "MULTIACTIONBAR1BUTTON", button = "MultiBarBottomLeftButton" },
    { command = "MULTIACTIONBAR2BUTTON", button = "MultiBarBottomRightButton" },
    { command = "MULTIACTIONBAR3BUTTON", button = "MultiBarRightButton" },
    { command = "MULTIACTIONBAR4BUTTON", button = "MultiBarLeftButton" },
}

-- The saved data: the settings per profile.
local DEFAULTS = {
    profile = {
        enabled = true,
        -- Before the auto-attack starts: let go of a dead or a friendly target, and target the
        -- nearest enemy when there is none.
        clearDead = false,
        clearHelp = false,
        targetEnemy = false,
    },
}
Addon.DEFAULTS = DEFAULTS

function Addon:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New(Addon.Global("DB"), DEFAULTS, true) --[[@as AddonDB]]
    self.db.RegisterCallback(self, "OnProfileChanged", "KeysChanged")
    self.db.RegisterCallback(self, "OnProfileCopied", "KeysChanged")
    self.db.RegisterCallback(self, "OnProfileReset", "KeysChanged")
    self:SetupCommands()
    self:SetupOptions()
    self:SetupKeys()
end
