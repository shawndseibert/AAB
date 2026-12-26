local addonName, ns = ...
local public = ns.public
local empty = { kind = "empty", name = "Empty" }

function ns.locked()
    -- Forever installations can expose the global without its namespaced equivalent.
    if InCombatLockdown then return InCombatLockdown() end
    return C_RestrictedActions.InCombatLockdown()
end

local function requireReady()
    if ns.locked() then error("Leave combat before changing your bar.", 0) end
    if GetCursorInfo() then error("Put down what you are carrying, then try again.", 0) end
end

local function activePage()
    if ns.locked() then error("Preview resumes after combat.", 0) end
    if C_ActionBar.HasVehicleActionBar() or C_ActionBar.HasOverrideActionBar()
        or C_ActionBar.IsPossessBarVisible() or C_ActionBar.HasTempShapeshiftActionBar() then
        error("Return to your normal action bar first.", 0)
    end
    local page = public(C_ActionBar.GetActionBarPage())
    if C_ActionBar.HasBonusActionBar() then
        page = public(C_ActionBar.GetBonusBarIndex())
    end
    if not page or page < 1 or page > 10 then error("Cannot identify a normal action page.", 0) end
    return page
end

-- Never persist macro indices: creating even one macro can renumber other macros.
local function scanMacros()
    local result = { free = 0, byName = {}, byIndex = {}, list = {} }
    local limits = Constants and Constants.MacroConsts
    if not (limits and GetNumMacros and GetMacroInfo and PickupMacro) then return result end
    local account, character = GetNumMacros()
    local function scan(first, count, personal)
        for index = first, first + count - 1 do
            local name, icon, body = GetMacroInfo(index)
            name, icon, body = public(name), public(icon), public(body)
            if name then
                local entry = { kind = "macro", name = name, icon = icon, body = body, index = index,
                    scope = personal and "character" or "account" }
                result.list[#result.list + 1] = entry
                result.byIndex[index] = entry
                local matches = result.byName[name] or {}
                matches[#matches + 1] = entry
                result.byName[name] = matches
            end
        end
    end
    scan(1, account, false)
    scan(limits.MAX_ACCOUNT_MACROS + 1, character, true)
    if CreateMacro then result.free = limits.MAX_CHARACTER_MACROS - character end
    return result
end

local function findMacro(macros, action)
    for _, entry in ipairs(macros.byName[action.name] or {}) do
        if entry.scope == (action.scope or "character") and entry.body and entry.body == action.body then
            return entry
        end
    end
end

local function macroBySpell(macros, name, spellID)
    if not GetMacroSpell or not spellID or spellID == 0 then return end
    local found
    for _, entry in ipairs(macros.list) do
        local sameName = name == entry.name or (not name:find("%S") and not entry.name:find("%S"))
        if sameName and public(GetMacroSpell(entry.index)) == spellID then
            if found then return end
            found = entry
        end
    end
    return found
end

local function slotMacro(slot, id, subtype, macros)
    local name = public(C_ActionBar.GetActionText(slot)) or ""
    -- A spell or item subtype identifies the displayed action, not a macro index.
    if not subtype or subtype == "" or subtype == "macro" then
        local entry = macros.byIndex[id]
        if entry and (name == "" or name == entry.name) then return entry end
    end
    local matches = macros.byName[name]
    if matches and #matches == 1 and name:find("%S") then return matches[1] end
    if subtype == "item" then return end
    local spellID = subtype == "spell" and id or (C_ActionBar.GetSpell and public(C_ActionBar.GetSpell(slot)))
    return macroBySpell(macros, name, spellID)
end

local function readSlot(slot, build, macros)
    local kind, id, subtype = GetActionInfo(slot)
    if issecretvalue and (issecretvalue(kind) or issecretvalue(subtype)) then
        return { kind = "keep", name = "Restricted action" }
    end
    if not kind and public(C_ActionBar.HasAction(slot)) == false then return empty end
    kind, id = public(kind), public(id)
    if kind == "spell" and id then
        -- Some Forever builds expose rank 1 in GetActionInfo even for a higher rank.
        local data = C_TooltipInfo and C_TooltipInfo.GetAction and C_TooltipInfo.GetAction(slot)
        local spellID = data and public(data.type) == Enum.TooltipDataType.Spell and public(data.id)
        local raw = build.byID[id]
        local spell = build.byID[spellID or id]
        -- A just-changed slot can still have the previous spell's tooltip. Never
        -- save that stale spell as the original or treat it as a successful Undo.
        if spell and (not raw or raw.name == spell.name) and (spellID or build.book[spell.name] == spell) then
            return spell
        end
    elseif kind == "macro" then
        local macro = slotMacro(slot, id, subtype, macros)
        if macro and macro.body then return macro end
        return { kind = "keep", name = "Unidentified macro", reason = "Rename in /macro",
            icon = public(C_ActionBar.GetActionTexture(slot)) }
    elseif kind == "item" and type(id) == "number" and id > 0 and (not subtype or subtype == "") then
        local name = C_Item.GetItemNameByID and public(C_Item.GetItemNameByID(id))
        return { kind = "item", id = id, name = name or ("Item " .. id),
            icon = public(C_ActionBar.GetActionTexture(slot)) }
    end
    return { kind = "keep", name = "Existing " .. (kind or "action"),
        icon = public(C_ActionBar.GetActionTexture(slot)) }
end

local function same(a, b)
    if not a or not b or a.kind ~= b.kind then return false end
    if a.kind == "macro" then
        return a.name == b.name and a.body == b.body and (a.scope or "character") == (b.scope or "character")
    end
    if a.kind == "spell" or a.kind == "item" then return a.id == b.id end
    return a.kind == "empty"
end

local prefix = {
    attack = "/startattack\n/cast ",
    friendly = "/cast [@mouseover,help,nodead][] ",
    hostile = "/cast [@mouseover,harm,nodead][] ",
}

local function petCareBody(book)
    local call = book and book["Call Pet"]
    local callName = call and call.name or "Call Pet"
    return "#showtooltip\n/cast [@pet,dead] Revive Pet; [nopet] " .. callName .. "; Mend Pet"
end

local function isPetCare(body)
    if not body then return false end
    body = body:gsub("\r\n", "\n"):gsub("%s+$", "")
    return body:find("#showtooltip", 1, true) == 1
        and body:find("/cast [@pet,dead] Revive Pet; [nopet] ", 1, true) ~= nil
        and body:find("; Mend Pet", 1, true) ~= nil
end

local function macroRecipe(spell, plan, used)
    local book = plan.build.book
    if plan.build.class == "HUNTER" then
        if spell.name == "Hunter's Mark" and book["Call Pet"] then
            return "Mark", "#showtooltip Hunter's Mark\n/petattack\n/cast Hunter's Mark"
        elseif spell.name == "Mend Pet" and book["Call Pet"] and book["Revive Pet"] then
            return "PetCare", petCareBody(book)
        elseif spell.name == "Auto Shot" then
            return "AutoShot", "#showtooltip Auto Shot\n/cast !Auto Shot"
        elseif spell.name == "Aimed Shot" and book["Arcane Shot"] then
            -- Forever stops a macro when a cast fails, so Arcane Shot cannot follow a cooling Aimed Shot.
            return "Aimed", "#showtooltip Aimed Shot\n/cast [mod:shift] Arcane Shot; Aimed Shot"
        end
    end
    for category, rules in pairs(ns.macroRules) do
        local label = rules[spell.name]
        if label and not used[category] then
            return label, "#showtooltip " .. spell.name .. "\n" .. prefix[category] .. spell.name, category
        end
    end
end

local function actionFor(spell, plan, used)
    if not ns.db.macros then return spell end
    local label, body, category = macroRecipe(spell, plan, used)
    if not label then return spell end
    local name = "AAB " .. label
    local existing
    for _, entry in ipairs(plan.macros.list) do
        if entry.body and entry.body:gsub("\r\n", "\n"):gsub("%s+$", "") == body then
            existing = entry
            if entry.name == name then break end
        end
    end
    if existing then
        if #plan.macros.byName[existing.name] > 1 or not existing.name:find("%S") then
            local id = GetMacroSpell and public(GetMacroSpell(existing.index))
            if macroBySpell(plan.macros, existing.name, id) ~= existing then
                -- A blank or shared name cannot be confirmed on the bar. Make a named copy instead.
                existing = nil
            end
        end
        if existing then name, body = existing.name, existing.body end
    end
    if not existing then
        if plan.create >= plan.macros.free then
            plan.warning = "Macro storage full. Using spells."
            return spell
        end
        local suffix = 1
        while plan.macros.byName[name] do
            suffix = suffix + 1
            name = ("AAB " .. label):sub(1, 16 - #tostring(suffix)) .. suffix
        end
        plan.create = plan.create + 1
    end
    if category then used[category] = true end
    return { kind = "macro", name = name, body = body, icon = spell.icon, spell = spell.name, recipe = label,
        scope = existing and existing.scope or "character", newMacro = not existing }
end

-- Visual bar order differs from action page order. Only the normal flip
-- page can be used as overflow when a secondary bar isn't shown.
local function destinations(first, multi)
    local pages = { first }
    if not multi then return pages end
    local function add(page, frame)
        if page ~= first and frame and frame:IsShown() then pages[#pages + 1] = page end
    end
    add(6, MultiBarBottomLeft)
    add(5, MultiBarBottomRight)
    add(4, MultiBarLeft)
    add(3, MultiBarRight)
    add(13, MultiBar5)
    add(14, MultiBar6)
    add(15, MultiBar7)
    if first ~= 2 then pages[#pages + 1] = 2 end
    return pages
end

local function planBar(plan, page, spells, n, present, used)
    local bar = { page = page, rows = {}, count = 0 }
    for i = 1, 12 do
        local slot = (page - 1) * 12 + i
        local before = readSlot(slot, plan.build, plan.macros)
        local locked = ns.db.pins[slot] or before.protected or before.kind == "keep" or (ns.db.fill and before.kind ~= "empty")
        bar.rows[i] = { slot = slot, before = before, locked = locked }
        if locked then
            if before.kind == "spell" then present[before.name] = true end
            if before.body then
                local spell = before.body:match("^#showtooltip ([^\r\n]+)")
                if spell then present[spell] = true end
                if isPetCare(before.body) then
                    present["Mend Pet"], present["Call Pet"], present["Revive Pet"] = true, true, true
                end
            end
        end
    end
    for _, row in ipairs(bar.rows) do
        while spells[n] and present[spells[n].name] do n = n + 1 end
        if not spells[n] then break end
        if not row.locked then
            row.after = actionFor(spells[n], plan, used)
            if row.after.kind == "macro" and row.after.spell == "Mend Pet" then
                present["Call Pet"], present["Revive Pet"] = true, true
            end
            n = n + 1
            if not same(row.before, row.after) then
                row.changed = true
                bar.count = bar.count + 1
                plan.changes[#plan.changes + 1] = row
            end
        end
    end
    plan.bars[#plan.bars + 1] = bar
    while spells[n] and present[spells[n].name] do n = n + 1 end
    return n
end

function ns.preview(target, selection)
    local active = activePage()
    if target and (target < 1 or target > 6 or target % 1 ~= 0) then error("Choose page 1 through 6.", 0) end
    local build = ns.readBuild()
    local options = ns.options(build)
    if not options[1] then error("No matching spells yet. Check your spellbook and reopen /aab.", 0) end
    local index = 1
    for i, option in ipairs(options) do
        if option.title == selection then index = i end
    end
    local plan = {
        build = build, options = options, index = index, selection = selection, target = target,
        active = active, page = target or active, bars = {}, changes = {}, create = 0, macros = scanMacros(),
    }
    local spells, n, present, used = options[index].spells, 1, {}, {}
    for _, page in ipairs(destinations(plan.page, ns.db.multi and not target)) do
        n = planBar(plan, page, spells, n, present, used)
        if not spells[n] then break end
    end
    plan.rows = plan.bars[1].rows
    if spells[n] then
        plan.warning = ns.db.multi and "Some spells did not fit. Enable another bar." or "More spells available. Enable extra bars."
    end
    return plan
end

function ns.sameChanges(old, new)
    if #old.changes ~= #new.changes then return false end
    for i, row in ipairs(old.changes) do
        local nextRow = new.changes[i]
        if row.slot ~= nextRow.slot or not same(row.before, nextRow.before)
            or not same(row.after, nextRow.after) then return false end
    end
    return true
end

local function prepareMacros(plan)
    if plan.create == 0 then return end
    for _, row in ipairs(plan.changes) do
        local action = row.after
        if action.newMacro then
            requireReady()
            local index = CreateMacro(action.name, action.icon, action.body, true)
            if not index or index <= Constants.MacroConsts.MAX_ACCOUNT_MACROS then
                error("Character macro creation failed. Disable macros and retry.", 0)
            end
            local name, _, body = GetMacroInfo(index)
            if name ~= action.name or body ~= action.body then error("Could not verify the new macro. Check /macro.", 0) end
            ns.db.owned[name] = body
        end
    end
    plan.macros = scanMacros()
end

local function place(slot, action, plan)
    if action.kind == "empty" then
        PickupAction(slot)
        return
    elseif action.kind == "spell" then
        local spell = plan.build.byID[action.id]
        if not spell then error("The original spell is no longer in your spellbook.", 0) end
        C_SpellBook.PickupSpellBookItem(spell.index, Enum.SpellBookSpellBank.Player)
    elseif action.kind == "macro" then
        local macro = findMacro(plan.macros, action)
        if not macro then error("Macro changed. Check /macro and retry.", 0) end
        PickupMacro(macro.index)
    elseif action.kind == "item" then
        C_Item.PickupItem(action.id)
    else
        error("Unsupported action; slot preserved.", 0)
    end
    if GetCursorInfo() ~= action.kind then error("Could not pick up " .. action.name .. ".", 0) end
    if ns.locked() then error("Combat started.", 0) end
    PlaceAction(slot)
end

local function write(slot, action, plan)
    requireReady()
    local ok, reason = pcall(place, slot, action, plan)
    -- The displaced action belongs to this swap. Never clear a cursor the player was using.
    if not ns.locked() and GetCursorInfo() then ClearCursor() end
    if not ok then error(reason, 0) end
    if ns.locked() then error("Combat started.", 0) end
    if action.kind == "spell" then
        local kind, id = GetActionInfo(slot)
        if public(kind) == "spell" and public(id) == action.id then return end
    end
    if not same(readSlot(slot, plan.build, plan.macros), action) then
        error("Could not confirm slot " .. slot .. ". Check the bar before retrying.", 0)
    end
end

local function available(action, plan)
    if action.kind == "spell" then return plan.build.byID[action.id] ~= nil end
    if action.kind == "macro" then return findMacro(plan.macros, action) ~= nil end
    if action.kind == "item" then
        return C_Item.PickupItem and C_Item.GetItemCount and (public(C_Item.GetItemCount(action.id)) or 0) > 0
    end
    return action.kind == "empty"
end

function ns.layoutContext()
    local active = activePage()
    return { active = active, build = ns.readBuild(), macros = scanMacros() }
end

-- Main-bar keys stay with the button, not the hidden page. Extra bars use
-- their own bindings unless that page is the one currently on the main bar.
local extraBinding = {
    [3] = "MULTIACTIONBAR3BUTTON",
    [4] = "MULTIACTIONBAR4BUTTON",
    [5] = "MULTIACTIONBAR2BUTTON",
    [6] = "MULTIACTIONBAR1BUTTON",
    [13] = "MULTIACTIONBAR5BUTTON",
    [14] = "MULTIACTIONBAR6BUTTON",
    [15] = "MULTIACTIONBAR7BUTTON",
}

local barName = {
    [3] = "Right bar",
    [4] = "Left bar",
    [5] = "Bottom right bar",
    [6] = "Bottom left bar",
    [13] = "Bar 5",
    [14] = "Bar 6",
    [15] = "Bar 7",
}

function ns.slotKey(page, index, visiblePage)
    local command = "ACTIONBUTTON" .. index
    if page ~= visiblePage and extraBinding[page] then
        command = extraBinding[page] .. index
    end
    local key = GetBindingKey and public(GetBindingKey(command))
    if not key or key == "" then return "" end
    if GetBindingText then
        local text = public(GetBindingText(key, 1))
        if text and text ~= "" then return text end
        return ""
    end
    return key
end

function ns.barTitle(page, visiblePage)
    if page == visiblePage then return "Main bar" end
    if barName[page] then return barName[page] end
    if page and page >= 1 and page <= 10 then
        return "Main bar page " .. page .. "  ·  hidden"
    end
    return "Page " .. tostring(page)
end

ns.readSlot = readSlot
ns.sameAction = same
ns.available = available
ns.requireReady = requireReady

local function restore(page, plan, rollback)
    local backup = ns.db.undo[page]
    local restored = 0
    for i = #backup, 1, -1 do
        requireReady()
        local row = backup[i]
        local current = readSlot(row.slot, plan.build, plan.macros)
        -- Skip edits and unavailable originals without blocking unrelated slots.
        if same(current, row.after) and available(row.before, plan) then
            if not rollback and not plan.backedUp then
                ns.recordBackup(ns.captureLayout(plan), "Before Undo")
                plan.backedUp = true
            end
            write(row.slot, row.before, plan)
            restored = restored + 1
            table.remove(backup, i)
        elseif same(current, row.before) then
            table.remove(backup, i)
        end
    end
    if #backup == 0 then ns.db.undo[page] = nil end
    return restored, #backup
end

function ns.canUndo(page)
    local group = ns.db.undoGroup
    return ns.db.undo[page] ~= nil or (group and group.primary == page) or false
end

function ns.undo(page, target)
    requireReady()
    local active = activePage()
    if (target or active) ~= page or not ns.canUndo(page) then error("Page changed. Review the preview.", 0) end
    local context = { build = ns.readBuild(), macros = scanMacros() }
    local group = ns.db.undoGroup
    if not group or group.primary ~= page then return restore(page, context) end
    local restored, skipped = 0, 0
    for _, other in ipairs(group.pages) do
        if ns.db.undo[other] then
            local count, left = restore(other, context)
            restored, skipped = restored + count, skipped + left
        end
    end
    if skipped == 0 then ns.db.undoGroup = nil end
    return restored, skipped
end

local function commit(plan, touched, previous)
    for _, row in ipairs(plan.changes) do
        requireReady()
        if not same(readSlot(row.slot, plan.build, plan.macros), row.before) then
            error("Bar changed during setup.", 0)
        end
        local page = math.floor((row.slot - 1) / 12) + 1
        if not touched[page] then
            touched[page] = true
            previous[page] = ns.db.undo[page]
            ns.db.undo[page] = {}
        end
        local backup = ns.db.undo[page]
        backup[#backup + 1] = { slot = row.slot, before = row.before, after = row.after }
        write(row.slot, row.after, plan)
    end
end

function ns.commitLayout(plan, reason)
    requireReady()
    if #plan.changes == 0 then return 0 end
    local snapshot = plan.current or ns.captureLayout(plan)
    if plan.create and plan.create > 0 then prepareMacros(plan) end
    ns.recordBackup(snapshot, reason)
    local touched, previous = {}, {}
    local ok, failure = pcall(commit, plan, touched, previous)
    if not ok then
        local complete = true
        for page in pairs(touched) do
            local rolledBack, result, left = pcall(restore, page, plan, true)
            if rolledBack and left == 0 then
                ns.db.undo[page] = previous[page]
            else
                complete = false
                if not rolledBack then print("AAB: Restore stopped:", result) end
            end
        end
        if complete then error("Bar unchanged. " .. tostring(failure), 0) end
        ns.db.undoGroup = nil
        error("Setup interrupted. Use Undo or Restore saved. " .. tostring(failure), 0)
    end
    ns.db.undoGroup = nil
    if plan.bars and #plan.bars > 1 then
        local group = { primary = plan.page, pages = {} }
        for _, bar in ipairs(plan.bars) do
            if touched[bar.page] then group.pages[#group.pages + 1] = bar.page end
        end
        ns.db.undoGroup = group
    end
    return #plan.changes
end

function ns.apply(preview)
    requireReady()
    local plan = ns.preview(preview.target, preview.selection)
    if preview.page ~= plan.page or preview.options[preview.index].title ~= plan.options[plan.index].title
        or preview.create ~= plan.create or not ns.sameChanges(preview, plan) then
        error("Your setup changed. Review the refreshed preview and apply again.", 0)
    end
    return ns.commitLayout(plan, #plan.bars > 1 and "Before Apply · Multiple bars" or ("Before Apply · Page " .. plan.page))
end
