-- Which keys the addon takes over (Core\Keys.lua). A key on an instant attack goes to a button of
-- the addon's own that starts the auto-attack and then clicks the action button; every other key
-- is left alone, so macros run and press-and-hold casting works as without the addon.

---A logged-in client with key 5 bound to the main bar's fifth button.
---@param opts TestClientOptions?
---@return table
local function client5(opts)
    return NewClient(opts):login():bind("ACTIONBUTTON5", "5")
end

describe("a key on an instant attack", function()
    it("starts the auto-attack on an enemy, then presses the button on key down", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        local wrapper = client:pressed("5")
        assert.is_table(wrapper)
        assert.is_true(client.overrides["5"].priority, "ahead of the bar addon's own binding")
        assert.are.equal("macro", wrapper:GetAttribute("type"))
        assert.are.equal(
            "/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
            wrapper:GetAttribute("macrotext")
        )
        assert.are.same({ "AnyDown", "AnyUp" }, wrapper.clicks)
    end)

    it("presses the button on key up when the game casts on key up", function()
        local client = NewClient()
        client.cvars.ActionButtonUseKeyDown = false
        client:login():bind("ACTIONBUTTON5", "5"):place(5, "spell", SPELLS.holyStrike.id)
        assert.are.equal(
            "/startattack [harm,nodead]\n/click ActionButton5 LeftButton",
            client:pressed("5"):GetAttribute("macrotext")
        )
    end)

    it("follows the setting when it changes", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        client.cvars.ActionButtonUseKeyDown = false
        client:fire("CVAR_UPDATE", "ActionButtonUseKeyDown", "0"):advance(0)
        assert.are.equal(
            "/startattack [harm,nodead]\n/click ActionButton5 LeftButton",
            client:pressed("5"):GetAttribute("macrotext")
        )
    end)

    it("is taken over on every key bound to the button", function()
        local client = client5():bind("ACTIONBUTTON5", "5", "SHIFT-Q"):place(5, "spell", SPELLS.judgement.id)
        assert.are.equal(client:pressed("5"), client:pressed("SHIFT-Q"))
    end)

    it("works on every Blizzard bar", function()
        local client = NewClient():login()
        for _, bar in ipairs(BLIZZARD_BARS) do
            client
                :bind(bar.command .. "3", bar.command .. "-KEY")
                :place(bar.firstSlot + 2, "spell", SPELLS.judgement.id)
            local wrapper = client:pressed(bar.command .. "-KEY")
            assert.is_table(wrapper, bar.button)
            assert.is_truthy(wrapper:GetAttribute("macrotext"):find("/click " .. bar.button .. "3 ", 1, true))
        end
    end)
end)

describe("a key left alone", function()
    ---@param kind string?
    ---@param id number?
    ---@param why string
    local function leftAlone(kind, id, why)
        local client = client5():place(5, kind, id)
        assert.is_nil(client:pressed("5"), why)
    end

    it("on a macro, which a macro could not run", function()
        leftAlone("macro", 3, "a macro")
    end)

    -- The addon never reads a macro's text: any macro on a button leaves its key alone. These are
    -- real ones (a paladin's), with modifiers, @mouseover, known: and an attack among them.
    for index, text in ipairs({
        "#showtooltip\n/use [@mouseover,help,nodead][help,nodead][@player]Holy Light",
        "#showtooltip\n/use [@mouseover,help,nodead][help,nodead][@player]blessing of protection",
        "#showtooltip hammer of justice\n/dismount\n/stopcasting\n/use [@mouseover,harm,nodead][harm,nodead]Hammer of Justice",
        "#showtooltip\n/cast [mod:shift] Seal of the Crusader; [mod:ctrl] Seal of Justice; [mod:alt] Seal of Light; Seal of Righteousness",
        "#showtooltip\n/startattack\n/use [known:Hammer of the Righteous]Hammer of the Righteous;holy strike",
        "#showtooltip Judgement\n/startattack\n/cast Judgement",
    }) do
        it("on any macro: " .. text:gsub("\n", " | "), function()
            leftAlone("macro", index, text)
        end)
    end

    it("on a heal or a buff", function()
        leftAlone("spell", SPELLS.holyLight.id, "a heal")
        leftAlone("spell", SPELLS.blessing.id, "an instant buff")
    end)

    it("on an attack with a cast time, so press-and-hold casting works", function()
        leftAlone("spell", SPELLS.exorcism.id, "a cast time")
    end)

    it("on the auto-attack and Auto Shot, whose buttons switch it off again", function()
        leftAlone("spell", SPELLS.autoAttack.id, "auto-attack")
        leftAlone("spell", SPELLS.autoShot.id, "Auto Shot")
    end)

    it("on an item, an empty slot or a spell the game does not know", function()
        leftAlone("item", 6948, "an item")
        leftAlone(nil, nil, "an empty slot")
        leftAlone("spell", 999999, "an unknown spell")
    end)

    it("with no key bound", function()
        local client = NewClient():login():place(5, "spell", SPELLS.judgement.id)
        assert.are.same({}, client.overrides)
    end)
end)

describe("the keys taken over", function()
    it("follow the bar: a macro dropped on an attack's slot gives the key back", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        assert.is_table(client:pressed("5"))
        client:place(5, "macro", 3)
        assert.is_nil(client:pressed("5"))
        client:place(5, "spell", SPELLS.holyStrike.id)
        assert.is_table(client:pressed("5"))
    end)

    it("follow the key bindings", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        client:bind("ACTIONBUTTON5", "F")
        assert.is_nil(client:pressed("5"))
        assert.is_table(client:pressed("F"))
    end)

    it("follow a bar's page, the spells learned and the bonus bar", function()
        for _, event in ipairs({ "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED" }) do
            local client = client5()
            client.actions[5] = { kind = "spell", id = SPELLS.judgement.id }
            client:fire(event):advance(0)
            assert.is_table(client:pressed("5"), event)
        end
    end)

    it("change only out of combat, right after it ends", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        client:combat(true)
        client:place(5, "macro", 3)
        assert.is_table(client:pressed("5"), "unchanged in combat")
        client:combat(false)
        assert.is_nil(client:pressed("5"))
    end)

    it("are worked out once for many changes at once", function()
        local client = client5()
        local clears = client.clears
        for slot = 1, 12 do
            client.actions[slot] = { kind = "spell", id = SPELLS.judgement.id }
            client:fire("ACTIONBAR_SLOT_CHANGED", slot)
        end
        client:advance(0)
        assert.are.equal(clears + 1, client.clears)
        assert.is_table(client:pressed("5"))
    end)

    it("reuse the addon's own button for the same action button", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        local first = client:pressed("5")
        local frames = #client.frames
        client:place(5, "spell", SPELLS.holyStrike.id)
        assert.are.equal(first, client:pressed("5"))
        assert.are.equal(frames, #client.frames)
    end)

    it("are none while the addon is switched off", function()
        local client = client5():place(5, "spell", SPELLS.judgement.id)
        client:slash("off"):advance(0)
        assert.are.same({}, client.overrides)
        assert.is_false(client.Addon.db.profile.enabled)
        client:slash("on"):advance(0)
        assert.is_table(client:pressed("5"))
    end)

    it("change nobody else's override bindings", function()
        local client = client5()
        local other = CreateFrame("Frame")
        SetOverrideBindingClick(other, false, "7", "SomeButton")
        client:place(5, "spell", SPELLS.judgement.id)
        assert.are.equal("SomeButton", client.overrides["7"].button)
    end)
end)

describe("the game's own casting settings", function()
    -- Press-and-hold casting, self cast and mouseover cast work in the action button itself, which
    -- every key still reaches: the keys taken over click it. So the addon takes over the same keys
    -- with the same click whatever they are set to; which unit the game then casts on is checked
    -- in game (tasks\01-todo\01-ingame.md).
    for _, cvar in ipairs({ "ActionButtonUseKeyHeldSpell", "autoSelfCast", "enableMouseoverCast", "autoRangedCombat" }) do
        it("change nothing about the keys: " .. cvar, function()
            local client = NewClient()
            client.cvars[cvar] = true
            client:login():bind("ACTIONBUTTON5", "5"):bind("ACTIONBUTTON6", "6")
            client:place(5, "spell", SPELLS.judgement.id):place(6, "spell", SPELLS.exorcism.id)
            assert.are.equal(
                "/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
                client:pressed("5"):GetAttribute("macrotext")
            )
            assert.is_nil(client:pressed("6"), "a cast time keeps its key, for press-and-hold casting")
            client:place(6, "macro", 1):place(5, "spell", SPELLS.blessing.id)
            assert.is_nil(client:pressed("5"), "a buff, for self cast")
            assert.is_nil(client:pressed("6"), "a mouseover macro")
        end)
    end
end)

describe("with ElvUI's bars", function()
    it("presses ElvUI's button for the key, by the binding command ElvUI gives it", function()
        local client = NewClient({ elvui = true }):login()
        client:bind("ACTIONBUTTON5", "5"):bind("ELVUIBAR2BUTTON1", "X")
        client:place(5, "spell", SPELLS.judgement.id):place(13, "spell", SPELLS.holyStrike.id)
        assert.is_truthy(client:pressed("5"):GetAttribute("macrotext"):find("/click ElvUI_Bar1Button5 ", 1, true))
        assert.is_truthy(client:pressed("X"):GetAttribute("macrotext"):find("/click ElvUI_Bar2Button1 ", 1, true))
    end)

    it("reads the action from ElvUI's button, so its paging counts", function()
        local client = NewClient({ elvui = true }):login():bind("ACTIONBUTTON5", "5")
        client.buttons.ElvUI_Bar1Button5.slot = 77
        client:place(77, "spell", SPELLS.judgement.id)
        assert.is_table(client:pressed("5"))
    end)

    it("leaves the keys of a bar switched off in ElvUI alone", function()
        local client = NewClient({ elvui = true }):login():bind("ELVUIBAR5BUTTON1", "Y")
        client:place(49, "spell", SPELLS.judgement.id)
        assert.is_nil(client:pressed("Y"))
    end)

    it("leaves a button that shows no action slot alone", function()
        local client = NewClient({ elvui = true }):login():bind("ACTIONBUTTON5", "5")
        client:place(5, "spell", SPELLS.judgement.id)
        function client.buttons.ElvUI_Bar1Button5.GetAction()
            return "custom", nil
        end
        client:fire("ACTIONBAR_PAGE_CHANGED"):advance(0)
        assert.is_nil(client:pressed("5"))
    end)
end)
