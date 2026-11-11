-- Key presses played out the way the game does it (client:press in tests/wow.lua): the override
-- binding or the plain one, the addon's macro, /click, and Blizzard's own rule for when a click on
-- an action button acts and when it counts as a key press for press-and-hold casting. Which unit
-- the game then casts on (self cast, mouseover cast) happens in the engine and is checked in game.

---A logged-in client, key 5 and 6 bound to the main bar's fifth and sixth button.
---@param opts TestClientOptions?
---@param cvars table<string, boolean>? the game's casting settings that differ from the default
---@return table
local function client56(opts, cvars)
    local client = NewClient(opts)
    for name, value in pairs(cvars or {}) do
        client.cvars[name] = value
    end
    return client:login():bind("ACTIONBUTTON5", "5"):bind("ACTIONBUTTON6", "6")
end

describe("pressing a key", function()
    it("on an instant attack starts the auto-attack and casts it once", function()
        local client = client56():place(5, "spell", SPELLS.judgement.id)
        client:press("5")
        assert.is_true(client.attacking)
        assert.are.same({ { slot = 5, keyPress = false } }, client.used)
    end)

    it("on an instant attack casts it once when the game casts on key up too", function()
        local client = client56(nil, { ActionButtonUseKeyDown = false }):place(5, "spell", SPELLS.judgement.id)
        client:press("5")
        assert.is_true(client.attacking)
        assert.are.equal(1, #client.used)
    end)

    it("on an instant attack starts no auto-attack on a friend", function()
        local client = client56():place(5, "spell", SPELLS.judgement.id)
        client.target = "friend"
        client:press("5")
        assert.is_false(client.attacking)
        assert.are.equal(1, #client.used, "the button still does what it does")
    end)

    it("on a spell with a cast time is a plain key press, so press-and-hold casting works", function()
        local client = client56(nil, { ActionButtonUseKeyHeldSpell = true })
        client:place(6, "spell", SPELLS.exorcism.id):press("6")
        assert.is_false(client.attacking)
        assert.are.same({ { slot = 6, keyPress = true } }, client.used)
    end)

    it("on a macro is a plain key press: the macro runs as without the addon", function()
        local client = client56():place(5, "macro", 1):press("5")
        assert.is_false(client.attacking)
        assert.are.same({ { slot = 5, keyPress = true } }, client.used)
    end)

    it("on a heal or a buff is a plain key press, for self cast and mouseover cast", function()
        local client = client56(nil, { autoSelfCast = true, enableMouseoverCast = true })
        client:place(5, "spell", SPELLS.holyLight.id):place(6, "spell", SPELLS.blessing.id)
        client:press("5"):press("6")
        assert.is_false(client.attacking)
        assert.are.same({ { slot = 5, keyPress = true }, { slot = 6, keyPress = true } }, client.used)
    end)

    it("on the Attack button switches nothing twice", function()
        local client = client56():place(5, "spell", SPELLS.autoAttack.id):press("5")
        assert.is_false(client.attacking, "only the button's own toggle, which the game does")
        assert.are.same({ { slot = 5, keyPress = true } }, client.used)
    end)

    it("with the addon switched off is a plain key press everywhere", function()
        local client = client56():place(5, "spell", SPELLS.judgement.id)
        client:slash("off"):advance(0)
        client:press("5")
        assert.is_false(client.attacking)
        assert.are.same({ { slot = 5, keyPress = true } }, client.used)
    end)

    it("on ElvUI's bars reaches ElvUI's button and its page's action", function()
        local client = client56({ elvui = true })
        client.buttons.ElvUI_Bar1Button5.slot = 77
        client:place(77, "spell", SPELLS.judgement.id):press("5")
        assert.is_true(client.attacking)
        assert.are.same({ { slot = 77, keyPress = false } }, client.used)
    end)

    for _, cvar in ipairs({ "autoSelfCast", "enableMouseoverCast", "autoRangedCombat" }) do
        it("on an instant attack works the same with " .. cvar .. " on", function()
            local client = client56(nil, { [cvar] = true }):place(5, "spell", SPELLS.judgement.id)
            client:press("5")
            assert.is_true(client.attacking)
            assert.are.same({ { slot = 5, keyPress = false } }, client.used)
        end)
    end
end)
