-- English strings, also the fallback for every other client language.
local L = LibStub("AceLocale-3.0"):NewLocale(..., "enUS", true)

-- stylua: ignore start

-- The options.
L.GENERAL = "General"
L.GENERAL_DESC = "An instant attack on your action bars starts your auto-attack too, as if a macro said /startattack first. It works on the key bound to the button; clicking the button is left as it is."
L.ENABLED = "Start the auto-attack with instant attacks"
L.RULES = "Taken over: keys on an instant spell that can be cast on an enemy (Judgement, Holy Strike, Sinister Strike, ...).\n\nLeft alone: macros (they run as they are; put /startattack in them yourself), heals, buffs, spells with a cast time (so press-and-hold casting works), items, and the Attack and Auto Shot buttons.\n\nChanges to your bars and key bindings in combat count from the end of the fight."

-- The target options.
L.TARGET = "Target"
L.CLEAR_DEAD = "Let go of a dead target"
L.CLEAR_HELP = "Let go of a friendly target"
L.TARGET_ENEMY = "Target the nearest enemy when nothing is targeted"
L.PREVIEW = "A key taken over runs:"
L.PREVIEW_BUTTON = "<button>"

-- The slash command.
L.HELP_OPTIONS = "open or close the options"
L.HELP_ON = "start the auto-attack with instant attacks"
L.HELP_OFF = "leave every key alone"
L.SWITCHED_ON = "Instant attacks start the auto-attack."
L.SWITCHED_OFF = "Every key is left alone."

-- stylua: ignore end
