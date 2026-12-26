-- Run from AAB/ with Lua 5.1. No client files or character data are read.
local ns, events, window, guide, manager, keybinds = {}
local book, bars, macros, cursor, combat, page, bonus, vehicle, failSlot, spec, talent, shield, locale
local messages, written = {}, 0
local log = print
local function equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function fails(fragment, fn, ...)
    local ok, message = pcall(fn, ...)
    assert(not ok and tostring(message):find(fragment, 1, true), tostring(message))
end

local fight, timer
local secret = {}
local function noop() end
local widget = {}
for method in ("SetPoint SetSize SetWidth SetJustifyH SetFrameStrata SetClampedToScreen EnableMouse SetMovable " ..
    "RegisterForDrag SetAllPoints ClearAllPoints SetColorTexture SetBackdrop SetWordWrap SetTexture SetTextColor " ..
    "SetBackdropBorderColor SetBackdropColor SetShown RegisterEvent UnregisterEvent SetAutoFocus SetMaxLetters SetFocus ClearFocus"):gmatch("%S+") do widget[method] = noop end
function widget:SetScript(event, fn) self[event] = fn end
function widget:Show() self.visible = true end
function widget:Hide() self.visible = false end
function widget:IsShown() return self.visible end
function widget:SetText(text) self.text = text end
function widget:GetText() return self.text or "" end
function widget:SetChecked(value) self.checked = value end
function widget:GetChecked() return self.checked end
function widget:SetEnabled(value) self.enabled = value end
function CreateFrame(_, name)
    local f = setmetatable({}, { __index = widget })
    if not events then events = f end
    if name == "AABSetupFrame" then window = f end
    if name == "AABPriorityFrame" then guide = f end
    if name == "AABLayoutFrame" then manager = f end
    if name == "AABKeybindFrame" then keybinds = f end
    return f
end
widget.CreateFontString, widget.CreateTexture = CreateFrame, CreateFrame
SlashCmdList, UISpecialFrames = {}, {}
Enum = {
    SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 }, TooltipDataType = { Spell = 1 },
    TurnStrafeStyle = { Modern = 0, Legacy = 1, Custom = 2 },
    BindingSet = { Default = 0, Account = 1, Character = 2, Current = 3 },
}
Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } }
INVSLOT_MAINHAND, INVSLOT_OFFHAND = 16, 17
function print(message) messages[#messages + 1] = message end
local timestamp = 1798300000
function GetServerTime() timestamp = timestamp + 1; return timestamp end
date = os.date
function UnitClass()
    if fight.hunter then return "Hunter", "HUNTER", 3 end
    return "Paladin", "PALADIN", 2
end
function UnitLevel() return fight.level or 44 end
function issecretvalue(value) return value == secret end
function UnitHealth(unit) return fight[unit] end
function UnitHealthMax() return 100 end
function UnitPower() return fight.mana end
function UnitPowerMax() return 100 end
function UnitExists(unit) return fight[unit] ~= nil end
function UnitCanAttack() return not fight.friendly end
function UnitCanAssist() return fight.friendly end
function UnitIsUnit() return fight.engaged end
function UnitIsDeadOrGhost(unit) return fight[unit] == 0 end
function UnitCreatureType() return fight.creature end
function UnitCastingInfo() return fight.casting end
function UnitChannelInfo() return fight.channel end
C_Timer = { After = function(_, fn) assert(not timer); timer = fn end }
C_Secrets = {
    ShouldAurasBeSecret = function() return fight.hideAuras end,
    ShouldSpellCooldownBeSecret = function() return fight.hideCooldowns end,
}
C_UnitAuras = { GetAuraDataBySpellName = function(unit, name, filter)
    assert(not fight.hideAuras)
    if name == "Serpent Sting" then equal(filter, "HARMFUL|PLAYER"); equal(unit, "target") end
    return fight.auras[name]
end }
C_Spell = {
    GetSpellName = function(id) return book[id] and book[id].name end,
    GetSpellCooldown = function(id)
        assert(not fight.hideCooldowns)
        local duration = fight.cooldowns[book[id].name] or 0
        return { isEnabled = true, duration = duration }
    end,
    IsSpellUsable = function(id) return not fight.disabled[book[id].name] end,
    IsCurrentSpell = function(id) return book[id].name == fight.queued end,
    IsSpellInRange = function(id) return book[id].name ~= fight.outOfRange end,
}
function GetLocale() return locale or "enUS" end
local binds, savedBinds, strafeStyle = {}, false, 1
local function seedBinds()
    binds = {
        Q = "ACTIONBUTTON1", ["2"] = "ACTIONBUTTON2", R = "ACTIONBUTTON7", E = "ACTIONBUTTON10",
        A = "TURNLEFT", D = "TURNRIGHT", W = "MOVEFORWARD", S = "MOVEBACKWARD",
        ["1"] = "BONUSACTIONBUTTON1", F = "BETTERFISHINGKEY", B = "BAGNON_TOGGLE",
        C = "TOGGLECHARACTER0", X = "SITORSTAND",
    }
    savedBinds, strafeStyle = false, 1
end
function GetBindingAction(key) return binds[key] or "" end
function GetBindingKey(command)
    local found
    for key, action in pairs(binds) do
        if action == command and (not found or key < found) then found = key end
    end
    return found
end
function SetBinding(key, action)
    if action and action ~= "" then binds[key] = action else binds[key] = nil end
    return true
end
function GetBindingText(key) return key end
function GetCurrentBindingSet() return 1 end
function SaveBindings() savedBinds = true end
C_KeyBindings = {
    GetBindingContextForAction = function() return nil end,
    SetTurnStrafeStyle = function(style)
        strafeStyle = style
        if style == 0 then binds.A, binds.D = "STRAFELEFT", "STRAFERIGHT" end
    end,
}
function InCombatLockdown() return combat end
function GetInventoryItemID(_, slot) return slot end
C_Item = { GetItemInfoInstant = function(slot)
    if shield then return slot, nil, nil, slot == 17 and "INVTYPE_SHIELD" or "INVTYPE_WEAPON" end
    return slot, nil, nil, slot == 16 and "INVTYPE_2HWEAPON" or nil
end }
function C_Item.GetItemCount(id) return fight.missingItem == id and 0 or 1 end
function C_Item.GetItemNameByID(id) return "Item " .. id end
function C_Item.PickupItem(id)
    assert(not cursor and not combat and C_Item.GetItemCount(id) > 0)
    cursor = { kind = "item", id = id }
end
C_SpecializationInfo = {
    GetSpecialization = function() return spec and 1 end,
    GetSpecializationInfo = function() return 1, spec end,
}
C_ClassTalents = { GetActiveConfigID = function() return talent and 1 end }
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() return { 1 } end,
    GetNodeInfo = function() return { activeEntry = { entryID = 1 }, activeRank = 1 } end,
    GetEntryInfo = function() return { definitionID = 1 } end,
    GetDefinitionInfo = function() return { overrideName = talent } end,
}
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #book } end,
    GetSpellBookItemInfo = function(i) return book[i] end,
    IsSpellBookItemLowRank = function(i) return book[i].low end,
    PickupSpellBookItem = function(i, bank)
        equal(bank, 0)
        assert(not combat and not cursor)
        cursor = { kind = "spell", id = book[i].spellID }
    end,
}
C_ActionBar = {
    GetActionBarPage = function() return page end,
    HasBonusActionBar = function() return bonus ~= nil end,
    GetBonusBarIndex = function() return bonus end,
    HasVehicleActionBar = function() return vehicle end,
    HasOverrideActionBar = noop, IsPossessBarVisible = noop, HasTempShapeshiftActionBar = noop,
    HasAction = function(slot) return bars[slot] ~= nil end,
    GetActionText = function(slot) return bars[slot] and bars[slot].name end,
    GetActionTexture = function(slot) return bars[slot] and bars[slot].icon or bars[slot] and bars[slot].id end,
    GetSpell = function(slot) return bars[slot] and bars[slot].kind == "spell" and bars[slot].id end,
}
C_TooltipInfo = { GetAction = function(slot) return { type = 1, id = bars[slot].id } end }
function GetActionInfo(slot)
    local a = bars[slot]
    if not a then return end
    if a.kind == "macro" then return "macro", a.spellID or 999, "spell" end
    -- Only the Paladin fixture uses IDs 6 and 7 for two ranks of one spell.
    return a.kind, not fight.hunter and a.kind == "spell" and a.id == 7 and 6 or a.id
end
function GetNumMacros() return 0, #macros end
function GetMacroSpell(i)
    local m = macros[i - 120]
    return m and m.spellID
end
function GetMacroInfo(i)
    local m = macros[i - 120]
    if m then return m.name, m.icon, m.body end
end
function CreateMacro(name, icon, body, character)
    assert(character and not combat)
    -- Simulate index churn as character macros are inserted.
    table.insert(macros, 1, { kind = "macro", name = name, icon = icon, body = body })
    return 121
end
function PickupMacro(i) cursor = assert(macros[i - 120]) end
function GetCursorInfo() return cursor and cursor.kind end
function ClearCursor() cursor = nil end
function PickupAction(slot)
    assert(not combat and not cursor)
    cursor, bars[slot] = bars[slot], nil
end
function PlaceAction(slot)
    assert(cursor and not combat)
    if slot == failSlot then error("placement refused") end
    written = written + 1
    cursor, bars[slot] = bars[slot], cursor
end

local function learn(name)
    local id = #book + 1
    book[id] = { name = name, spellID = id, itemType = 1, iconID = id }
    return book[id]
end

local function reset()
    book, macros, bars, page, written = {}, {}, {}, 1, 0
    seedBinds()
    MultiBarBottomLeft = nil
    fight = { target = 85, mana = 95, auras = {}, cooldowns = {}, disabled = {} }
    cursor, bonus, combat, vehicle, failSlot, spec, talent, shield, locale = nil, nil, false, false
    for _, name in ipairs({ "Seal of Righteousness", "Judgement", "Holy Strike", "Hammer of Justice",
        "Holy Light", "Flash of Light", "Flash of Light", "Seal of Command", "Unlisted spell" }) do learn(name) end
    book[6].subName, book[6].low, book[7].subName = "Rank 1", true, "Rank 2"
    learn("Holy Shield").isPassive = true
    learn("Consecration").itemType = 2
    learn("Oath of Light").isOffSpec = true
    AABCharacterDB = {}
    events:OnEvent("ADDON_LOADED", "AAB")
end

for line in io.lines("AAB_Forever.toc") do
    if line:match("%.lua$") then assert(loadfile(line))("AAB", ns) end
end
local tests = 0
local function test(name, run)
    reset()
    run()
    tests = tests + 1
    log("PASS", name)
end

test("every class and layout has a usable, deduplicated spell list", function()
    local classes, layouts = 0, 0
    for token, data in pairs(ns.catalog) do
        classes = classes + 1
        local b = { book = {}, talents = {}, class = token, level = 60 }
        local id = 0
        local function add(list)
            for _, name in ipairs(list) do
                id = id + 1
                b.book[name] = { name = name, id = id }
            end
        end
        add(data.utility)
        for _, profile in ipairs(data) do add(profile.core) end
        local choices = ns.options(b)
        equal(#choices, #data)
        for _, option in ipairs(choices) do
            layouts = layouts + 1
            local seen = {}
            for _, spell in ipairs(option.spells) do
                assert(not seen[spell.id])
                seen[spell.id] = true
            end
            assert(#option.spells >= 12 and option.tip ~= "")
        end
    end
    equal(classes, 9)
    log("Layouts checked:", layouts)
end)

test("low-level spellbook and learned ranks", function()
    local b = ns.readBuild()
    equal(b.book["Flash of Light"].id, 7)
    assert(not b.book["Consecration"] and not b.book["Holy Shield"] and not b.book["Oath of Light"])
    b.level, b.book = 3, { ["Seal of Righteousness"] = b.book["Seal of Righteousness"], ["Holy Light"] = b.book["Holy Light"] }
    local options = ns.options(b)
    equal(#options, 1)
    equal(#options[1].spells, 2)
    assert(options[1].tip:find("Righteousness"))
end)

test("specialization, equipment, active talents and optional pack layout", function()
    equal(ns.preview().rows[1].after.name, "Seal of Command")
    shield = true
    equal(ns.preview().rows[1].after.name, "Seal of Righteousness")
    shield, talent = false, "Unsealed Wrath"
    assert(ns.preview().options[1].tip:find("three"))
    spec, talent = "Holy", "Illumination"
    equal(ns.preview().rows[1].after.spell, "Flash of Light")
    book[11].itemType = 1
    equal(ns.preview(nil, "Retribution · Packs").rows[4].after.name, "Consecration")
end)

test("preview, create macros, verify indices, repeat Apply and restore actual rank", function()
    bars[1] = { kind = "spell", id = 7 }
    bars[3] = { kind = "item", id = 101 }
    CreateMacro("Personal", 1, "/cast Holy Light", true)
    bars[6] = macros[1]
    local p = ns.preview()
    equal(written, 0)
    equal(#macros, 1)
    equal(p.rows[1].before.id, 7)
    assert(not p.rows[3].locked and not p.rows[6].locked)
    equal(ns.apply(p), #p.changes)
    equal(#macros, 4)
    local placed
    for slot = 1, 12 do
        if bars[slot] and bars[slot].name == "AAB HolyStrike" then placed = true end
    end
    assert(placed)
    assert(bars[3].id ~= 101)
    assert(bars[6].name ~= "Personal")
    equal(ns.apply(ns.preview()), 0)
    equal(#macros, 4)
    equal(ns.undo(1), #p.changes)
    equal(bars[1].id, 7)
    equal(bars[3].id, 101)
    equal(bars[6].name, "Personal")
    assert(not bars[2] and not ns.db.undo[1] and not cursor)
end)

test("pinned slots, empty-only mode, unrelated pages and manual edits", function()
    ns.db.fill, ns.db.macros, ns.db.pins[14] = true, false, true
    bars[13] = { kind = "spell", id = 8 }
    ns.apply(ns.preview(2))
    equal(bars[13].id, 8)
    assert(not bars[14] and not bars[1] and not bars[25])
    equal(bars[15].id, 2)
    bars[15] = { kind = "spell", id = 9 }
    local _, skipped = ns.undo(2, 2)
    equal(skipped, 1)
    equal(bars[15].id, 9)
    assert(not bars[16])
end)

test("stale preview, vehicle, combat, foreign cursor and unsupported language never write", function()
    local p = ns.preview()
    combat = true
    fails("combat", ns.apply, p)
    combat, vehicle = false, true
    fails("normal action bar", ns.apply, p)
    vehicle, cursor = false, { kind = "item" }
    fails("carrying", ns.apply, p)
    equal(cursor.kind, "item")
    cursor, bonus = nil, 7
    fails("changed", ns.apply, p)
    equal(ns.preview().rows[1].slot, 73)
    bonus, shield = nil, true
    fails("changed", ns.apply, p)
    shield, locale = false, "deDE"
    fails("English", ns.apply, p)
    equal(written, 0)
    equal(#macros, 0)
end)

test("macro name conflicts use a new name; full storage falls back to spells", function()
    CreateMacro("AAB HolyStrike", 1, "my own macro", true)
    local p = ns.preview()
    equal(p.rows[3].after.name, "AAB HolyStrike2")
    ns.apply(p)
    equal(macros[#macros].body, "my own macro")
    macros[1].body = "changed"
    local _, skipped = ns.undo(1)
    equal(skipped, 1)
    while #macros < 30 do CreateMacro("Other" .. #macros, 1, "other", true) end
    equal(ns.preview(2).create, 0)
end)

test("mid-apply refusal rolls back prior swaps and retains previous undo", function()
    ns.db.macros = false
    bars[1] = { kind = "spell", id = 9 }
    ns.apply(ns.preview())
    local previous = ns.db.undo[1]
    failSlot = 3
    fails("Bar unchanged", ns.apply, ns.preview(nil, "Holy · Group healing"))
    equal(ns.db.undo[1], previous)
    equal(bars[1].id, 8)
    assert(not cursor)
    failSlot = nil
    ns.undo(1)
    equal(bars[1].id, 9)
end)

test("stale tooltip and temporarily unavailable originals stay recoverable", function()
    ns.db.macros = false
    bars[3] = { kind = "spell", id = 9 }
    local getTooltip = C_TooltipInfo.GetAction
    C_TooltipInfo.GetAction = function() return { type = 1, id = 2 } end
    equal(ns.preview().rows[3].before.kind, "keep")
    C_TooltipInfo.GetAction = getTooltip
    ns.apply(ns.preview())
    book[9].isOffSpec = true
    local restored, skipped = ns.undo(1)
    equal(skipped, 1)
    assert(restored > 0 and not bars[1] and bars[3].id == 3)
    book[9].isOffSpec = false
    equal(ns.undo(1), 1)
    equal(bars[3].id, 9)
end)

test("combat interruption keeps a journal, never resumes writes on its own", function()
    ns.db.macros = false
    local place = PlaceAction
    PlaceAction = function(slot)
        place(slot)
        combat = true
    end
    fails("interrupted", ns.apply, ns.preview())
    equal(written, 1)
    assert(ns.db.undo[1])
    fails("combat", ns.undo, 1)
    combat, PlaceAction = false, place
    events:OnEvent("PLAYER_REGEN_ENABLED")
    equal(written, 1)
    equal(ns.undo(1), 1)
    assert(not bars[1])
end)

test("an empty spellbook does not clear a bar", function()
    book = {}
    bars[1] = { kind = "item", id = 123 }
    fails("No matching spells", ns.preview)
    equal(bars[1].id, 123)
    equal(written, 0)
end)

test("native panel wiring: slash command, navigation, combat, apply and undo", function()
    combat = true
    SlashCmdList.AAB()
    assert(not window)
    combat = false
    events:OnEvent("PLAYER_REGEN_ENABLED")
    assert(window.visible and window.apply.enabled and not window.undo.enabled)
    window.next:OnClick()
    equal(window.plan.index, 2)
    window.prev:OnClick()
    equal(window.plan.index, 1)
    combat = true
    events:OnEvent("PLAYER_REGEN_DISABLED")
    assert(not window.apply.enabled)
    combat = false
    events:OnEvent("PLAYER_REGEN_ENABLED")
    equal(written, 0)
    window.apply:OnClick()
    assert(written > 0 and window.undo.enabled)
    window.undo:OnClick()
    assert(not bars[1] and not window.undo.enabled)
    AAB_OnAddonCompartmentClick()
    assert(not window.visible)
end)

local function hunterBook()
    book, fight.hunter, fight.level, fight.pet, fight.engaged = {}, true, 33, 80, true
    for _, name in ipairs({ "Hunter's Mark", "Serpent Sting", "Summon Hawk", "Aimed Shot", "Arcane Shot",
        "Auto Shot", "Multi-Shot", "Mend Pet", "Call Pet", "Revive Pet", "Raptor Strike", "Mongoose Bite" }) do
        learn(name)
    end
end

local function advice(mode)
    local build = ns.readBuild()
    for _, option in ipairs(ns.options(build)) do
        if option.guide == mode then
            local spell, why, heading, failure = ns.priority(build, option)
            assert(not failure, tostring(failure))
            assert(why and why ~= "")
            if spell then equal(build.book[spell.name], spell) end
            return spell and spell.name or heading
        end
    end
    error("No guide for " .. mode)
end

test("level 33 Hunter, primary talent vs shared shots, pet and sting upkeep", function()
    hunterBook()
    book[3].itemType = 2
    equal(ns.preview().options[1].guide, "beast")
    book[3].itemType = 1
    equal(ns.preview().options[1].guide, "beast")
    equal(advice("beast"), "Hunter's Mark")
    fight.auras["Hunter's Mark"], fight.engaged = {}, false
    equal(advice("beast"), "Send your pet")
    fight.engaged = true
    equal(advice("beast"), "Serpent Sting")
    fight.auras["Serpent Sting"] = {}
    equal(advice("beast"), "Summon Hawk")
    fight.cooldowns["Summon Hawk"] = 3
    equal(advice("beast"), "Aimed Shot")
    fight.pet = 26
    equal(advice("beast"), "Mend Pet")
    fight.pet = 0
    equal(advice("beast"), "Revive Pet")
    fight.pet = nil
    equal(advice("beast"), "Call Pet")
    equal(written, 0)
end)

test("Hunter variants, mana, range, proc and cast guards", function()
    hunterBook()
    talent = "Lethal Shots"
    equal(ns.preview().options[1].guide, "marks")
    fight.auras = { ["Hunter's Mark"] = {}, ["Serpent Sting"] = {} }
    equal(advice("marks"), "Arcane Shot")
    fight.outOfRange = "Arcane Shot"
    equal(advice("marks"), "Aimed Shot")
    equal(advice("volley"), "Multi-Shot")
    fight.mana = 14
    equal(advice("volley"), "Conserve mana")
    equal(advice("survival"), "Mongoose Bite")
    fight.disabled["Mongoose Bite"] = true
    equal(advice("survival"), "Raptor Strike")
    fight.queued = "Raptor Strike"
    equal(advice("survival"), "Keep swinging")
    fight.channel = "Volley"
    equal(advice("volley"), "Casting")
end)

test("before pet training, start at range and switch at melee distance", function()
    fight.hunter, fight.level = true, 5
    book = {}
    learn("Raptor Strike")
    learn("Auto Shot")
    local opener = ns.preview().rows[1].after
    equal(opener.spell, "Auto Shot")
    assert(opener.body:find("/cast !Auto Shot", 1, true))
    fight.outOfRange = "Raptor Strike"
    equal(advice("beast"), "Maintain range")
    fight.outOfRange = nil
    equal(advice("beast"), "Raptor Strike")
end)

test("Paladin priorities respond to seal echoes, execute health and enemy type", function()
    learn("Hammer of Wrath")
    learn("Exorcism")
    talent = "Unsealed Wrath"
    equal(advice("ret"), "Seal of Command")
    fight.auras = { ["Seal of Command"] = {}, ["Echo of Command"] = { applications = 3 } }
    equal(advice("ret"), "Seal of Righteousness")
    fight.auras["Seal of Command"], fight.auras["Seal of Righteousness"] = nil, {}
    equal(advice("ret"), "Judgement")
    fight.auras["Echo of Command"] = nil
    equal(advice("ret"), "Seal of Command")
    shield, fight.target, fight.cooldowns.Judgement = true, 20, 4
    equal(advice("ret"), "Hammer of Wrath")
    fight.target = 21
    equal(advice("ret"), "Holy Strike")
    fight.creature, fight.cooldowns["Holy Strike"] = "Undead", 5
    equal(advice("ret"), "Exorcism")
    fight.creature = "Humanoid"
    equal(advice("ret"), "Keep swinging")
end)

test("Paladin healing, shield, packs and mana reserve", function()
    learn("Holy Shock")
    learn("Righteous Fury")
    book[11].itemType = 1
    equal(advice("holy"), "Choose an ally")
    fight.friendly, fight.target = true, 28
    equal(advice("holy"), "Holy Shock")
    fight.target = 55
    equal(advice("holy"), "Holy Light")
    fight.target = 80
    equal(advice("holy"), "Flash of Light")
    fight.friendly = false
    equal(advice("tank"), "Shield needed")
    shield = true
    equal(advice("tank"), "Righteous Fury")
    fight.auras["Seal of Righteousness"], fight.cooldowns.Judgement = {}, 2
    equal(advice("packs"), "Consecration")
    fight.mana = 18
    equal(advice("packs"), "Holy Strike")
end)

test("restricted combat values are never used to infer ready actions", function()
    combat, fight.hideAuras = true, true
    local build = ns.readBuild()
    local option = ns.options(build)[1]
    local spell, hint, heading = ns.priority(build, option)
    equal(spell, nil)
    equal(hint, option.tip)
    equal(heading, "Priorities · Live data hidden")
    fight.hideAuras, fight.hideCooldowns = false, true
    equal(advice("ret"), "Priorities · Live data hidden")
    fight.hideCooldowns, fight.cooldowns["Seal of Command"] = false, secret
    equal(advice("ret"), "Priorities · Live data hidden")
    fight.friendly, fight.target = true, secret
    equal(advice("holy"), "Priorities · Live data hidden")
    equal(written, 0)
end)

test("the compact guide survives combat, stops when closed and never applies a page", function()
    hunterBook()
    SlashCmdList.AAB()
    window.guide:OnClick()
    assert(guide.visible and not window.visible)
    equal(guide.heading.text, "Hunter's Mark")
    combat, fight.hideAuras = true, true
    events:OnEvent("PLAYER_REGEN_DISABLED")
    local tick = timer
    timer = nil
    tick()
    equal(guide.heading.text, "Priorities · Live data hidden")
    combat = false
    events:OnEvent("PLAYER_REGEN_ENABLED")
    SlashCmdList.AAB()
    assert(not guide.visible and window.visible)
    tick = timer
    timer = nil
    tick()
    assert(not timer)
    equal(#macros, 0)
    equal(written, 0)
end)
test("protected original survives repeated experiments and reload", function()
    ns.db.macros = false
    bars[1] = { kind = "spell", id = 9 }
    local first = ns.preview()
    equal(#ns.layoutList(), 0)
    ns.apply(first)
    local original = ns.db.layouts.original
    equal(original.slots[1].id, 9)
    equal(original.slots[12].kind, "empty")
    equal(ns.apply(ns.preview()), 0)
    equal(#ns.db.layouts.history, 0)
    for i = 1, 6 do
        bars[25] = { kind = "item", id = 100 + i }
        local selection = i % 2 == 1 and "Holy · Group healing" or nil
        assert(ns.apply(ns.preview(nil, selection)) > 0)
    end
    events:OnEvent("ADDON_LOADED", "AAB")
    equal(ns.db.layouts.original, original)
    equal(#ns.db.layouts.history, 0)
    ns.restoreSaved(ns.restorePreview(original))
    equal(bars[1].id, 9)
    equal(#ns.db.layouts.history, 0)
    equal(ns.db.layouts.original, original)
    fails("Only named", ns.deleteLayout, original)
end)

test("manual saves are per character and cannot overwrite an existing name", function()
    local named = ns.saveLayout("   Questing  ")
    equal(named.name, "Questing")
    equal(written, 0)
    assert(not ns.db.layouts.original)
    fails("taken", ns.saveLayout, "QUESTING")
    fails("short name", ns.saveLayout, "  ")
    fails("short name", ns.saveLayout, "|cffff0000Raid")
    local character = AABCharacterDB
    AABCharacterDB = {}
    events:OnEvent("ADDON_LOADED", "AAB")
    equal(#ns.layoutList(), 0)
    fails("no longer available", ns.restorePreview, named)
    AABCharacterDB = character
    events:OnEvent("ADDON_LOADED", "AAB")
    ns.deleteLayout(named)
    equal(#ns.layoutList(), 0)
end)

test("restore exact ranks, item shortcuts, character macros, empty and class pages", function()
    CreateMacro("Personal", 1, "my text", true)
    bars[1], bars[2], bars[3] = { kind = "spell", id = 6 }, { kind = "item", id = 88 }, macros[1]
    bars[73], bars[180] = { kind = "spell", id = 7 }, { kind = "spell", id = 9 }
    local saved = ns.saveLayout("Dungeons")
    equal(saved.slots[3].index, nil)
    equal(saved.slots[1].index, nil)
    assert(not saved.slots[121] and not saved.slots[144])
    CreateMacro("Other", 2, "index moved", true)
    bars = { [4] = { kind = "spell", id = 2 }, [121] = { kind = "spell", id = 3 } }
    local plan = ns.restorePreview(saved)
    equal(#plan.changes, 6)
    equal(plan.clears, 1)
    equal(ns.restoreSaved(plan, 1), 4)
    equal(bars[1].id, 6)
    equal(bars[2].id, 88)
    equal(bars[3].name, "Personal")
    assert(not bars[4] and not bars[73] and not bars[180])
    equal(ns.restoreSaved(ns.restorePreview(saved)), 2)
    equal(bars[73].id, 7)
    equal(bars[180].id, 9)
    equal(bars[121].id, 3)
    equal(#macros, 2)
    equal(ns.undo(1), 4)
    assert(not bars[1] and not bars[2] and not bars[3])
    equal(bars[4].id, 2)
    equal(#ns.db.layouts.history, 0)
end)

test("missing or changed actions and pins are skipped without erasing current slots", function()
    CreateMacro("Mine", 1, "saved body", true)
    bars[1], bars[2], bars[3] = macros[1], { kind = "item", id = 77 }, { kind = "spell", id = 9 }
    bars[4], bars[5] = { kind = "spell", id = 3 }, { kind = "flyout", id = 1 }
    local saved = ns.saveLayout("Raid")
    macros[1].body = "edited body"
    fight.missingItem, book[9].isOffSpec, ns.db.pins[4] = 77, true, true
    for i = 1, 6 do bars[i] = { kind = "spell", id = 2 } end
    bars[7] = { kind = "mount", id = 100 }
    local plan = ns.restorePreview(saved)
    equal(plan.skipped, 6)
    equal(#plan.changes, 1)
    local count, skipped = ns.restoreSaved(plan)
    equal(count, 1)
    equal(skipped, 6)
    for i = 1, 5 do equal(bars[i].id, 2) end
    assert(not bars[6])
    equal(bars[7].id, 100)
    equal(macros[1].body, "edited body")
end)

test("restore rejects stale previews, combat, foreign cursors and override destinations", function()
    local saved = ns.saveLayout("Clean")
    bars[1] = { kind = "spell", id = 3 }
    local plan = ns.restorePreview(saved)
    bars[1].id = 4
    fails("bar changed", ns.restoreSaved, plan)
    fails("Unsupported", ns.restoreSaved, plan, 11)
    combat = true
    fails("combat", ns.restoreSaved, plan)
    combat, cursor = false, { kind = "item" }
    fails("carrying", ns.restoreSaved, plan)
    equal(cursor.kind, "item")
    equal(#ns.db.layouts.history, 0)
    equal(bars[1].id, 4)
end)

test("failed multi-page restore rolls back earlier pages and keeps existing undo", function()
    bars[1], bars[13] = { kind = "spell", id = 8 }, { kind = "spell", id = 3 }
    local saved = ns.saveLayout("Test")
    bars[1], bars[13] = { kind = "spell", id = 9 }, { kind = "spell", id = 4 }
    local old = {}
    ns.db.undo[1], failSlot = old, 13
    fails("Bar unchanged", ns.restoreSaved, ns.restorePreview(saved))
    equal(bars[1].id, 9)
    equal(bars[13].id, 4)
    equal(ns.db.undo[1], old)
    assert(not cursor)
end)

test("ambiguous macro names and restricted slots never become empty restore targets", function()
    CreateMacro("Shared", 1, "first", true)
    CreateMacro("Shared", 2, "second", true)
    bars[1], bars[2] = macros[1], { kind = secret }
    local saved = ns.saveLayout("Mixed")
    equal(saved.unsupported, 2)
    bars[1], bars[2] = { kind = "spell", id = 8 }, { kind = "item", id = 91 }
    local plan = ns.restorePreview(saved)
    equal(plan.skipped, 2)
    equal(ns.restoreSaved(plan), 0)
    equal(#ns.db.layouts.history, 0)
    equal(bars[1].id, 8)
    equal(bars[2].id, 91)
end)

test("seven Hunter macro shortcuts including two blank names, two bars and grouped Undo", function()
    hunterBook()
    for _, name in ipairs({ "Concussive Shot", "Intimidation", "Feign Death", "Disengage",
        "Freezing Trap", "Wing Clip", "Aspect of the Hawk", "Rapid Fire" }) do learn(name) end
    MultiBarBottomLeft = CreateFrame()
    MultiBarBottomLeft:Show()
    local originals = {}
    local function personal(slot, name, body, spellID)
        CreateMacro(name, 1, body, true)
        macros[1].spellID = spellID
        bars[slot], originals[slot] = macros[1], body
    end
    personal(1, "Attack", "/cast Scorpid Sting")
    personal(2, "Mele", "/cast Raptor Strike")
    personal(3, " ", "/castsequence Hunter's Mark, Serpent Sting", 1)
    personal(4, "Shot", "/cast Arcane Shot")
    personal(5, "Trap", "/cast Freezing Trap")
    personal(9, " ", "#showtooltip\n/cast [@pet,dead] Revive Pet; [nopet] Call Pet; Mend Pet", 8)
    personal(10, "buff", "/cast Aspect of the Hawk")
    bars[61] = { kind = "spell", id = 3 }
    local saved = ns.saveLayout("Before")
    equal(saved.unsupported, 0)
    local plan = ns.preview()
    equal(#plan.bars, 2)
    equal(plan.bars[2].page, 6)
    equal(plan.rows[1].after.name, "AAB Mark")
    equal(plan.rows[2].after.name, "Serpent Sting")
    equal(plan.rows[3].after.name, "Summon Hawk")
    equal(plan.rows[4].after.name, "AAB Aimed")
    equal(plan.rows[4].after.body, "#showtooltip Aimed Shot\n/cast [mod:shift] Arcane Shot; Aimed Shot")
    equal(plan.create, 5)
    for slot in pairs(originals) do assert(not plan.rows[slot].locked) end
    equal(ns.apply(plan), #plan.changes)
    equal(#macros, 12)
    equal(bars[1].name, "AAB Mark")
    assert(bars[61].id ~= 3)
    equal(ns.apply(ns.preview()), 0)
    ns.db.fill = true
    equal(#ns.preview().changes, 0)
    ns.db.fill = false
    equal(ns.undo(1), #plan.changes)
    for slot, body in pairs(originals) do equal(bars[slot].body, body) end
    equal(bars[61].id, 3)
    equal(ns.preview().create, 0)
    ns.apply(ns.preview())
    ns.restoreSaved(ns.restorePreview(saved))
    for slot, body in pairs(originals) do equal(bars[slot].body, body) end
end)

test("unresolvable blank pet macros do not get duplicated or break the rest of Apply", function()
    hunterBook()
    CreateMacro(" ", 1, "/cast Another", true)
    CreateMacro(" ", 1, "#showtooltip\n/cast [@pet,dead] Revive Pet; [nopet] Call Pet; Mend Pet", true)
    bars[3] = macros[1]
    local plan = ns.preview()
    equal(plan.rows[3].before.reason, "Rename in /macro")
    local original = bars[3]
    ns.apply(plan)
    equal(bars[3], original)
    equal(#macros, 2 + plan.create)
    local named
    for _, macro in ipairs(macros) do
        if macro.name == "AAB PetCare" then named = macro end
    end
    equal(named.body, "#showtooltip\n/cast [@pet,dead] Revive Pet; [nopet] Call Pet; Mend Pet")
end)

test("a renamed Call Pet still gets the Hunter's Mark pet attack macro", function()
    hunterBook()
    for _, spell in pairs(book) do
        if spell.name == "Call Pet" then
            spell.name = "Call NightMare"
            spell.spellID = 883
        end
    end
    local plan = ns.preview()
    equal(plan.rows[1].after.name, "AAB Mark")
    equal(plan.rows[1].after.body, "#showtooltip Hunter's Mark\n/petattack\n/cast Hunter's Mark")
    equal(ns.readBuild().book["Call Pet"].name, "Call NightMare")
    local placed
    for _, bar in ipairs(plan.bars) do
        for _, row in ipairs(bar.rows) do
            if row.after and row.after.id == 883 then placed = row.after.name end
        end
    end
    equal(placed, "Call NightMare")
end)

test("multi-bar previews stop at needed pages, respect pins and reject stale destinations", function()
    hunterBook()
    learn("Wing Clip")
    learn("Freezing Trap")
    learn("Feign Death")
    ns.db.pins[1] = true
    local plan = ns.preview()
    equal(plan.rows[2].after.name, "AAB Mark")
    equal(plan.bars[2].page, 2)
    MultiBarBottomLeft = CreateFrame()
    MultiBarBottomLeft:Show()
    fails("changed", ns.apply, plan)
    equal(#macros, 0)
    ns.db.multi = false
    equal(#ns.preview().bars, 1)
    ns.db.fill = true
    CreateMacro("Keep", 1, "/cast Mend Pet", true)
    bars[2] = macros[1]
    ns.apply(ns.preview())
    equal(bars[2].name, "Keep")
end)

test("later backups do not pile up beside the original", function()
    local function capture()
        ns.recordBackup(ns.captureLayout(ns.layoutContext()), "Test")
    end
    capture()
    local original = ns.db.layouts.original
    capture()
    equal(#ns.db.layouts.history, 0)
    bars[3] = { kind = "spell", id = 2 }
    capture()
    capture()
    equal(#ns.db.layouts.history, 0)
    equal(ns.db.layouts.original, original)
    equal(original.slots[3].kind, "empty")
end)

test("main bar labels follow the visible bar and the player's keys", function()
    equal(ns.barTitle(1, 1), "Main bar")
    equal(ns.barTitle(2, 1), "Main bar page 2  ·  hidden")
    equal(ns.barTitle(6, 1), "Bottom left bar")
    equal(ns.slotKey(1, 1, 1), "Q")
    equal(ns.slotKey(1, 7, 1), "R")
    equal(ns.slotKey(1, 10, 1), "E")
    equal(ns.slotKey(2, 1, 1), "Q")
    equal(ns.slotKey(1, 2, 1), "2")
    equal(ns.slotKey(1, 3, 1), "")
    equal(ns.slotKey(6, 1, 1), "")
    equal(ns.slotKey(6, 2, 1), "")
    equal(ns.slotKey(6, 1, 6), "Q")
    if not window.visible then SlashCmdList.AAB() end
    equal(window.page.text, "Main bar")
    equal(window.slots[1].key.text, "Q")
    equal(window.slots[2].key.text, "2")
    equal(window.slots[3].key.text, "")
    window.saveCurrent:OnClick()
    manager.input:SetText("Keys")
    manager.save:OnClick()
    equal(manager.page.text, "Main bar")
    equal(manager.slots[1].key.text, "Q")
    manager.pageNext:OnClick()
    equal(manager.page.text, "Main bar page 2  ·  hidden")
    manager:Hide()
end)

test("save, confirm update and choose the named setup from Restore saved", function()
    if not window.visible then SlashCmdList.AAB() end
    window.saveCurrent:OnClick()
    manager.input:SetText("Questing")
    manager.save:OnClick()
    bars[1] = { kind = "spell", id = 5 }
    manager.input:SetText("Questing")
    manager.save:OnClick()
    equal(manager.save.text, "Confirm update")
    equal(ns.db.layouts.named[1].slots[1].kind, "empty")
    manager.save:OnClick()
    equal(#ns.db.layouts.named, 1)
    equal(ns.db.layouts.named[1].slots[1].id, 5)
    bars[1] = nil
    manager:Hide()
    SlashCmdList.AAB()
    window.layouts:OnClick()
    equal(manager.choices[1].entry.name, "Questing")
    manager.choices[1]:OnClick()
    manager.restoreAll:OnClick()
    assert(not bars[1])
    manager.restoreAll:OnClick()
    equal(bars[1].id, 5)
    manager:Hide()
end)

test("layout manager requires confirmation before restore or named deletion", function()
    if not window.visible then SlashCmdList.AAB() end
    window.layouts:OnClick()
    assert(manager.visible and not manager.restorePage.enabled)
    manager.input:SetText("Testing")
    manager.save:OnClick()
    equal(manager.selected.name, "Testing")
    bars[1] = { kind = "spell", id = 2 }
    manager.pageNext:OnClick()
    manager.pagePrev:OnClick()
    assert(manager.restorePage.enabled)
    manager.restorePage:OnClick()
    equal(bars[1].id, 2)
    manager.restorePage:OnClick()
    assert(not bars[1])
    manager.delete:OnClick()
    equal(#ns.db.layouts.named, 1)
    manager.delete:OnClick()
    equal(#ns.db.layouts.named, 0)
    assert(not manager.delete.enabled)
end)
test("recommended keybinds stay optional, confirm first, and restore", function()
    equal(binds.A, "TURNLEFT")
    equal(binds.Q, "ACTIONBUTTON1")
    if not window or not window.visible then SlashCmdList.AAB() end
    window.keybinds:OnClick()
    assert(keybinds.visible and not window.visible)
    equal(ns.db.mouseExtra, 2)
    bars[1] = { kind = "spell", id = 1 }
    bars[6] = { kind = "spell", id = 2 }
    bars[61] = { kind = "spell", id = 3 }
    binds.BUTTON1 = "ACTIONBUTTON1"
    keybinds.shift:SetChecked(false)
    keybinds:Hide()
    window.keybinds:OnClick()
    equal(keybinds.faces[2].spell, "Seal of Righteousness")
    equal(keybinds.faces[14].spell, "Judgement")
    equal(keybinds.faces[2].action.text, "")
    equal(keybinds.faces[15].spell, "Move Forward")
    equal(keybinds.mouse[1].spell, "Seal of Righteousness")
    equal(keybinds.faces[20].spell, "")
    keybinds.shift:SetChecked(true)
    keybinds.shift:OnClick()
    equal(keybinds.faces[2].spell, "")
    MultiBarBottomLeft = CreateFrame()
    MultiBarBottomLeft:Show()
    keybinds.shift:OnClick()
    equal(keybinds.faces[2].spell, "Holy Strike")
    keybinds.shift:SetChecked(false)
    keybinds.shift:OnClick()
    equal(keybinds.faces[2].spell, "Seal of Righteousness")
    keybinds.more:OnClick()
    equal(ns.db.mouseExtra, 3)
    equal(binds.A, "TURNLEFT")
    keybinds.apply:OnClick()
    equal(keybinds.apply.text, "Confirm")
    equal(binds.A, "TURNLEFT")
    equal(binds.F, "BETTERFISHINGKEY")
    combat = true
    fails("combat", ns.applyKeybinds)
    combat = false
    keybinds.apply:OnClick()
    equal(strafeStyle, 0)
    equal(binds.A, "STRAFELEFT")
    equal(binds.D, "STRAFERIGHT")
    equal(binds["1"], "ACTIONBUTTON1")
    equal(binds.Q, "ACTIONBUTTON6")
    equal(binds.F, "ACTIONBUTTON9")
    equal(binds.G, "INTERACTTARGET")
    equal(binds.B, "BAGNON_TOGGLE")
    equal(binds.E, "ACTIONBUTTON7")
    assert(savedBinds and ns.db.keybindBackup)
    keybinds.restore:OnClick()
    equal(binds.A, "TURNLEFT")
    equal(binds.Q, "ACTIONBUTTON1")
    equal(binds.F, "BETTERFISHINGKEY")
    equal(binds["1"], "BONUSACTIONBUTTON1")
    equal(binds.B, "BAGNON_TOGGLE")
    assert(not ns.db.keybindBackup)
    keybinds:Hide()
end)

log(tests .. " scenarios passed on " .. _VERSION)
