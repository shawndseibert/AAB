local addonName, ns = ...
local public = ns.public

-- Keyboard and mouse layout used by current Forever guides:
-- A and D strafe, nearby keys fire the main bar, and Shift fires the bottom-left bar.
local mainKeys = { "1", "2", "3", "4", "5", "Q", "E", "R", "F", "C", "X", "Z" }
local movement = {
    W = "MOVEFORWARD",
    S = "MOVEBACKWARD",
    A = "STRAFELEFT",
    D = "STRAFERIGHT",
    G = "INTERACTTARGET",
}

local labels = {
    MOVEFORWARD = "Move Forward",
    MOVEBACKWARD = "Move Backward",
    STRAFELEFT = "Strafe Left",
    STRAFERIGHT = "Strafe Right",
    TURNLEFT = "Turn Left",
    TURNRIGHT = "Turn Right",
    INTERACTTARGET = "Interact With Target",
}

local function mouseKey(key)
    return key and (key:find("BUTTON", 1, true) or key:find("MOUSEWHEEL", 1, true)) ~= nil
end

local function contextFor(action)
    if action and action ~= "" and C_KeyBindings and C_KeyBindings.GetBindingContextForAction then
        return C_KeyBindings.GetBindingContextForAction(action)
    end
end

local function actionOn(key)
    local action = public(GetBindingAction(key))
    if not action or action == "" then return nil end
    return action
end

local function keysFor(action)
    local key1, key2 = GetBindingKey(action)
    return public(key1), public(key2)
end

function ns.bindingOn(key)
    return actionOn(key)
end

function ns.keyCaption(action)
    if not action or action == "" then return "" end
    if action == "MOVEFORWARD" then return "Fwd" end
    if action == "MOVEBACKWARD" then return "Back" end
    if action == "STRAFELEFT" then return "Left" end
    if action == "STRAFERIGHT" then return "Right" end
    if action == "TURNLEFT" then return "Turn" end
    if action == "TURNRIGHT" then return "Turn" end
    if action == "INTERACTTARGET" then return "Use" end
    local slot = action:match("^BONUSACTIONBUTTON(%d+)$")
    if slot then return "Pet" .. slot end
    slot = action:match("^ACTIONPAGE(%d+)$")
    if slot then return "Pg" .. slot end
    local label = ns.bindingLabel(action)
    if #label > 8 then return label:sub(1, 8) end
    return label
end

local extraPage = {
    MULTIACTIONBAR1BUTTON = 6,
    MULTIACTIONBAR2BUTTON = 5,
    MULTIACTIONBAR3BUTTON = 3,
    MULTIACTIONBAR4BUTTON = 4,
    MULTIACTIONBAR5BUTTON = 13,
    MULTIACTIONBAR6BUTTON = 14,
    MULTIACTIONBAR7BUTTON = 15,
}

local function visiblePage()
    if C_ActionBar and C_ActionBar.HasBonusActionBar and public(C_ActionBar.HasBonusActionBar()) then
        local bonus = public(C_ActionBar.GetBonusBarIndex())
        if type(bonus) == "number" and bonus >= 1 and bonus <= 10 then return bonus end
    end
    local page = C_ActionBar and public(C_ActionBar.GetActionBarPage())
    if type(page) == "number" and page >= 1 and page <= 10 then return page end
    return 1
end

function ns.bindSlot(action)
    if not action or action == "" then return end
    local index = action:match("^ACTIONBUTTON(%d+)$")
    if index then
        index = tonumber(index)
        if index >= 1 and index <= 12 then return (visiblePage() - 1) * 12 + index end
        return
    end
    local bar, button = action:match("^(MULTIACTIONBAR%dBUTTON)(%d+)$")
    local page = bar and extraPage[bar]
    button = tonumber(button)
    if page and button and button >= 1 and button <= 12 then
        return (page - 1) * 12 + button
    end
end

local function shortName(name)
    if not name or name == "" or name == "Empty" then return "" end
    if #name <= 8 then return name end
    local word = name:match("^(%S+)")
    if word and #word >= 3 and #word <= 8 then return word end
    return name:sub(1, 7)
end

local function slotCast(slot)
    local hidden = { name = "Hidden", caption = "", slot = slot }
    if issecretvalue and C_ActionBar and C_ActionBar.HasAction and issecretvalue(C_ActionBar.HasAction(slot)) then
        return hidden
    end
    if C_ActionBar and C_ActionBar.HasAction and public(C_ActionBar.HasAction(slot)) == false then
        return { name = "Empty", caption = "", slot = slot }
    end
    local kind, id = GetActionInfo(slot)
    if issecretvalue and (issecretvalue(kind) or issecretvalue(id)) then return hidden end
    kind, id = public(kind), public(id)
    if not kind then return { name = "Empty", caption = "", slot = slot } end
    local icon = C_ActionBar and C_ActionBar.GetActionTexture and public(C_ActionBar.GetActionTexture(slot))
    local name
    if kind == "spell" then
        local spellID = C_ActionBar and C_ActionBar.GetSpell and public(C_ActionBar.GetSpell(slot)) or id
        if spellID and C_Spell and C_Spell.GetSpellName then name = public(C_Spell.GetSpellName(spellID)) end
    elseif kind == "item" and type(id) == "number" and id > 0 then
        if C_Item and C_Item.GetItemNameByID then name = public(C_Item.GetItemNameByID(id)) end
    elseif kind == "macro" then
        name = C_ActionBar and C_ActionBar.GetActionText and public(C_ActionBar.GetActionText(slot))
        if (not name or name == "") and id and GetMacroInfo then name = public(GetMacroInfo(id)) end
    end
    if not name or name == "" then
        name = C_ActionBar and C_ActionBar.GetActionText and public(C_ActionBar.GetActionText(slot))
    end
    name = name or "Action"
    return { name = name, caption = shortName(name), icon = icon, slot = slot }
end

function ns.bindPreview(action)
    if not action or action == "" then return end
    local slot = ns.bindSlot(action)
    if slot then return slotCast(slot) end
    local label = ns.bindingLabel(action)
    return { name = label, caption = ns.keyCaption(action) }
end

function ns.bindingLabel(action)
    if not action or action == "" then return "nothing" end
    if labels[action] then return labels[action] end
    local slot = action:match("^ACTIONBUTTON(%d+)$")
    if slot then return "Main bar " .. slot end
    slot = action:match("^MULTIACTIONBAR1BUTTON(%d+)$")
    if slot then return "Bottom left " .. slot end
    slot = action:match("^BONUSACTIONBUTTON(%d+)$")
    if slot then return "Pet " .. slot end
    local named = _G["BINDING_NAME_" .. action]
    if type(named) == "string" and named ~= "" then return named end
    return action
end

local function bottomLeftShown()
    return MultiBarBottomLeft and MultiBarBottomLeft:IsShown()
end

function ns.keybindPlan()
    local want = {}
    for key, action in pairs(movement) do want[key] = action end
    for index, key in ipairs(mainKeys) do
        want[key] = "ACTIONBUTTON" .. index
        if bottomLeftShown() then want["SHIFT-" .. key] = "MULTIACTIONBAR1BUTTON" .. index end
    end
    return want
end

local function remember(saved, key)
    if key and saved[key] == nil then saved[key] = actionOn(key) or "" end
end

function ns.keybindChanges()
    local want = ns.keybindPlan()
    local changes = {}
    for key, action in pairs(want) do
        local current = actionOn(key)
        if current ~= action then
            changes[#changes + 1] = { key = key, before = current, after = action }
        end
    end
    table.sort(changes, function(a, b) return a.key < b.key end)
    return changes
end

local function writeKey(key, action)
    local context = contextFor(action ~= "" and action or actionOn(key))
    if action and action ~= "" then
        if not SetBinding(key, action, context) then error("Could not bind " .. key .. ".", 0) end
    elseif not SetBinding(key, nil, context) then
        error("Could not clear " .. key .. ".", 0)
    end
end

local function snapshot()
    local saved = { keys = {}, set = GetCurrentBindingSet and GetCurrentBindingSet() }
    local want = ns.keybindPlan()
    for key in pairs(want) do remember(saved.keys, key) end
    for _, action in pairs(want) do
        local key1, key2 = keysFor(action)
        if key1 and not mouseKey(key1) then remember(saved.keys, key1) end
        if key2 and not mouseKey(key2) then remember(saved.keys, key2) end
    end
    for _, key in ipairs({ "A", "D", "Q", "E", "W", "S", "G" }) do remember(saved.keys, key) end
    return saved
end

local function applyWanted(want)
    local seen = {}
    for _, action in pairs(want) do
        if not seen[action] then
            seen[action] = true
            local key1, key2 = keysFor(action)
            if key1 and not mouseKey(key1) and want[key1] ~= action then writeKey(key1, "") end
            if key2 and not mouseKey(key2) and want[key2] ~= action then writeKey(key2, "") end
        end
    end
    for key, action in pairs(want) do writeKey(key, action) end
end

function ns.applyKeybinds()
    if ns.locked() then error("Leave combat before changing keybinds.", 0) end
    if not SetBinding or not GetBindingAction or not GetBindingKey or not SaveBindings then
        error("This client cannot change keybinds from AAB.", 0)
    end
    local changes = #ns.keybindChanges()
    local saved = snapshot()
    local ok, err = pcall(function()
        if C_KeyBindings and C_KeyBindings.SetTurnStrafeStyle and Enum and Enum.TurnStrafeStyle then
            C_KeyBindings.SetTurnStrafeStyle(Enum.TurnStrafeStyle.Modern)
        end
        applyWanted(ns.keybindPlan())
        SaveBindings(GetCurrentBindingSet())
    end)
    if not ok then
        pcall(ns.restoreKeybinds, saved)
        error(err, 0)
    end
    ns.db.keybindBackup = saved
    return changes
end

function ns.restoreKeybinds(saved)
    saved = saved or (ns.db and ns.db.keybindBackup)
    if ns.locked() then error("Leave combat before restoring keybinds.", 0) end
    if not saved or not saved.keys then error("No previous keybinds are saved.", 0) end
    for key, action in pairs(saved.keys) do writeKey(key, action or "") end
    SaveBindings(saved.set or GetCurrentBindingSet())
    if saved == ns.db.keybindBackup then ns.db.keybindBackup = nil end
    return true
end

function ns.keybindScope()
    local set = GetCurrentBindingSet and GetCurrentBindingSet()
    if Enum and Enum.BindingSet and set == Enum.BindingSet.Character then
        return "These keybinds are saved for this character."
    end
    return "These keybinds are saved for the account."
end
