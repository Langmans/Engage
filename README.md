# Engage

Instant attacks on your action bars start your auto-attack too, for WoW: Forever. Press the key of
Judgement, Holy Strike or Sinister Strike on an enemy and your character swings as well, as if the
spell were a macro with `/startattack` in front.

> [!NOTE]
> **Inspiration:** AutoStartAttack, which broke my mouseover macros. Engage does the same job but
> leaves everything else on your bars alone.

Only those keys are touched. Everything else goes to your buttons exactly as without the addon:

- **Macros** run as they are, with every condition (`[mod:shift]`, `[@mouseover]`, `[known:]`, ...).
  Want them to start the attack? Put `/startattack` in the macro.
- **Heals and buffs**, so self cast and mouseover cast work as the game's settings say.
- **Spells with a cast time**, so press-and-hold casting works on them.
- **Items**, and the **Attack** and **Auto Shot** buttons, which switch the attack on and off
  themselves.

Works with Blizzard's action bars and with ElvUI's.

![Which keys are taken over: for a key bound to an action button, a macro, an item, Attack or Auto Shot, a spell that is not for an enemy, and a spell with a cast time are left alone; an instant spell for an enemy gets the addon's macro, which starts the attack and then clicks the button.](media/which-keys.svg)

## Using it

It works as soon as it is installed. `/engage off` and `/engage on` switch it, `/engage options`
opens the options (also in Settings → AddOns), with profiles.

Under Target, off at first, a key taken over can also:

- **let go of a dead target** (`/cleartarget [dead]`),
- **let go of a friendly target** (`/cleartarget [help]`),
- **target the nearest enemy when nothing is targeted** (`/targetenemy [noexists]`),

so with all three a dead mob or a friend on your target is swapped for the next enemy, which the
attack and the spell then go to. The options show the macro a key taken over runs with the ticks
as they are.

- It works on the **keys** bound to a button. Clicking a button with the mouse is left as it is.
- Changes to your bars or key bindings during a fight count once the fight ends: until then a key
  keeps doing what it did when the fight started.
- On a key it takes over, press-and-hold casting does not repeat the spell: the key then reaches
  the button through the addon, and the game only repeats a spell for a key on the button itself.
  That is why spells with a cast time are left alone.

## Options

![The options of Engage: Start the auto-attack with instant attacks; Let go of a dead target; Let go of a friendly target; Target the nearest enemy when nothing is targeted](media/options.svg)

## How it works

For every action button with a key bound to it, the addon looks at what the button shows. When
that is a spell that can be cast on an enemy (`C_Spell.IsSpellHarmful`) with no cast time, the
key gets an override binding (priority, so it wins over ElvUI's own) to a hidden button of the
addon's own: a secure macro button that runs

```
/cleartarget [help][dead]      (the Target options, each condition only when ticked)
/targetenemy [noexists]
/startattack [harm,nodead]
/click <action button> LeftButton 1
```

The `1` makes it a down-click when the game casts on key down (`ActionButtonUseKeyDown`, locked on
in Forever): an action button that casts on key down ignores the up-click a bare `/click` sends.
The macro clicks the action button rather than casting the spell, so its rank, paging and target
rules stay the action button's. A macro on the button is never wrapped this way, as a macro cannot
run another macro through `/click`.

The keys are worked out again, once per frame, after any change to the bars, pages, spells, key
bindings or the cast-on-key-down setting, and at the end of combat (override bindings cannot
change during it).

With _DebugLog installed, `Core\Debug.lua` logs the buttons made, how many keys go to them and when
they wait for the end of a fight, in a tab of its own under `/dl`.

### Files

- `Core\Addon.lua`: the addon object, the spells and bars it knows, the saved settings (AceDB).
- `Core\Keys.lua`: which keys are taken over, the addon's buttons and override bindings.
- `Core\Commands.lua`, `Core\Options.lua`: the slash command and the options (AceConfig).
- `Core\Dev.lua`: development screenshots, repository copies only.
- `annotations\Addon.lua`: types for the editor; not loaded by the game.

### Tests

`.lua\bin\lua.exe tests\check.lua` runs StyLua, WoW Lua LS (100% types) and the busted specs with a
100% line coverage check (`tests\setup-lua.ps1` sets up `.lua\`). `tests\wow.lua` simulates the
client: Ace3 from the pinned `.pkgmeta` commits, Blizzard's or ElvUI's action bars, key and
override bindings, spells, and the casting settings (`ActionButtonUseKeyDown`,
`ActionButtonUseKeyHeldSpell`, `autoSelfCast`, `enableMouseoverCast`, `autoRangedCombat`).
`client:press(key)` plays a key press out the way the game does: the override or plain binding,
the addon's macro with its conditions (`[help]`, `[dead]`, `[harm,nodead]`, `[noexists]`, groups
as or), `/click`, and Blizzard's own rule (`SecureActionButton_OnClick`) for when a click
acts and when it counts as a key press for press-and-hold casting. Which unit the game then casts
on happens in the engine and is checked in game.

### Screenshots while testing in game

In a copy straight from the repository (not a release: `Core\Dev.lua` is one `--@debug@` block)
the options have a Development box. With "Dev screenshots" ticked, the first time a key starts the
auto-attack and the first time the options window opens, a grey `[Engage dev] <kind>` line goes to
chat, then one screenshot. At most one every 2 seconds; "Forget the screenshots taken" starts over.

### Renaming

Every name the game sees comes from the folder's name (`Addon.NAME`): the saved variables
(`<NAME>DB`), the slash command (`/<name>`), the options page and the addon's buttons
(`<NAME><action button>`). `tests\names_spec.lua` loads the addon as "Tester" to prove it. By hand:
the folder, the `.toc`'s file name, `## Title` and `## SavedVariables`, `.pkgmeta`'s `package-as`,
the rockspec, and this README.

## License

MIT. The libraries it brings keep [their own](https://github.com/Langmans/Engage/blob/main/Licenses/README.md).
