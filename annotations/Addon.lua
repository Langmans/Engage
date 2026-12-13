---@meta
-- The addon's own types and the parts of ElvUI it reads. Not loaded by the client: the .toc does not
-- list this folder. The types carry no addon name (`Addon...`), so a rename leaves them alone.

---The addon object, which is also the namespace the client hands every file; other addons reach
---it through AceAddon. What one file defines and another uses is listed here, so every file
---knows it.
---@class Addon: AceAddon, AceConsole-3.0
---@field NAME string the folder's name; every name the game sees starts from it
---@field L table<string, string> the client language's strings
---@field db AddonDB
---@field DEFAULTS { profile: AddonProfile }
---@field Global fun(suffix: string): string a global name of the addon's own, NAME first
---@field Log fun(category: string, text: string, problem: string?)
---@field spells { autoAttack: number, autoShot: number }
---@field BLIZZARD_BARS AddonBlizzardBar[]
---@field Macro fun(profile: AddonProfile, down: boolean): string the buttons' macro, %s for the action button
---@field Wrapper fun(self: Addon, button: Button, macro: string): Button
---@field KeysChanged fun(self: Addon)
---@field SetupKeys fun(self: Addon)
---@field SetupCommands fun(self: Addon)
---@field SetupOptions fun(self: Addon)
---@field OpenOptions fun(self: Addon)
---@field GetOptionsTable fun(self: Addon): table
---@field DevOptions? fun(self: Addon): table only in a copy straight from the repository

---@class AddonDB: AceDBObject-3.0
---@field profile AddonProfile
---@field global AddonGlobal

---@class AddonGlobal
---@field dev? AddonDevData

---@class AddonProfile
---@field enabled boolean whether instant attacks start the auto-attack
---@field clearDead boolean let go of a dead target first
---@field clearHelp boolean let go of a friendly target first
---@field targetEnemy boolean target the nearest enemy when nothing is targeted

---@class AddonDevData
---@field on boolean
---@field shots table<string, true> the kinds already shot

---@class AddonCommand
---@field help string
---@field run fun()

---One of Blizzard's own action bars.
---@class AddonBlizzardBar
---@field command string the binding command of its buttons, without the number
---@field button string its buttons' name, without the number

---A button of Blizzard's own action bars.
---@class BlizzardActionButton: Button
---@field action number? the action slot it shows

---A button of ElvUI's action bars (LibActionButton-1.0).
---@class ElvUIActionButton: Button
---@field keyBoundTarget? string the binding command its keys are bound to
---@field GetAction fun(self: ElvUIActionButton): string, number? "action" and the slot, or another kind

---@class ElvUIBar
---@field buttons ElvUIActionButton[]

---ElvUI's ActionBars module, as far as the addon reads it.
---@class ElvUIActionBars
---@field handledBars table<string, ElvUIBar> by bar key ("bar1")
---@field db table<string, { enabled: boolean? }> the bars' settings, by bar key

---@class ElvUIEngine
---@field GetModule fun(self: ElvUIEngine, name: string, silent: boolean?): ElvUIActionBars?

---ElvUI's engine table; nil without ElvUI.
---@type ElvUIEngine[]?
ElvUI = nil

---_DebugLog's global (a window of log tabs); nil when it is not loaded.
---@class DebugLogApi
---@field DebugLog fun(tab: string, format: string, ...: string) adds a line to the tab, made on first use

---@type DebugLogApi?
DLAPI = nil
