local addonName, ns = ...

-- Main/multi bars, class pages, then MultiBar5-7. Never write vehicle or
-- override pages 11 and 12, or take a destination slot from saved data.
ns.layoutPages = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15 }

function ns.initLayouts()
    local layouts = ns.db.layouts or {}
    layouts.history = layouts.history or {}
    layouts.named = layouts.named or {}
    ns.db.layouts = layouts
end

local function savedAction(action)
    -- Indices into the spellbook and macro list change. Store identity, not
    -- the old index. Macro bodies are for equality checks, never execution.
    return {
        kind = action.kind, name = action.name, id = action.id, sub = action.sub,
        scope = action.scope, body = action.body, icon = action.icon,
    }
end

function ns.captureLayout(context)
    ns.requireReady()
    local snapshot = { time = GetServerTime(), slots = {}, unsupported = 0 }
    for _, page in ipairs(ns.layoutPages) do
        for i = 1, 12 do
            local slot = (page - 1) * 12 + i
            local action = ns.readSlot(slot, context.build, context.macros)
            snapshot.slots[slot] = savedAction(action)
            if action.kind == "keep" then snapshot.unsupported = snapshot.unsupported + 1 end
        end
    end
    return snapshot
end

function ns.recordBackup(snapshot, reason)
    local layouts = ns.db.layouts
    -- One original is enough to get back to the bars from before AAB. Later
    -- experiments are recovered from Undo or a layout the player named.
    if not layouts.original then
        snapshot.name = "Original layout"
        snapshot.reason = reason
        layouts.original = snapshot
    end
end

function ns.namedLayout(input)
    local name = input:match("^%s*(.-)%s*$")
    for _, saved in ipairs(ns.db.layouts.named) do
        if saved.name:lower() == name:lower() then return saved end
    end
end

function ns.saveLayout(input, replace)
    ns.requireReady()
    local name = input:match("^%s*(.-)%s*$")
    if name == "" or #name > 96 or name:find("[|%c]") then
        error("Enter a short name without formatting codes.", 0)
    end
    local previous = ns.namedLayout(name)
    if previous ~= replace then error("That name is taken or changed. Confirm the update again.", 0) end
    local snapshot = ns.captureLayout(ns.layoutContext())
    snapshot.name, snapshot.named = name, true
    if previous then ns.deleteLayout(previous) end
    table.insert(ns.db.layouts.named, 1, snapshot)
    return snapshot
end

function ns.deleteLayout(snapshot)
    ns.requireReady()
    local named = ns.db.layouts.named
    for i, entry in ipairs(named) do
        if entry == snapshot then
            table.remove(named, i)
            return
        end
    end
    error("Only named saves can be deleted.", 0)
end

function ns.layoutList()
    local layouts, list = ns.db.layouts, {}
    for _, entry in ipairs(layouts.named) do list[#list + 1] = entry end
    if layouts.original then list[#list + 1] = layouts.original end
    for _, entry in ipairs(layouts.history) do list[#list + 1] = entry end
    return list
end

local function skipReason(before, after, slot, context)
    if not after or after.kind == "keep" then return "Not captured" end
    if before.kind == "keep" then return "Unsupported action" end
    if ns.sameAction(before, after) then return nil end
    if ns.db.pins[slot] then return "Pinned" end
    if not ns.available(after, context) then
        if after.kind == "macro" then return "Macro changed or missing" end
        if after.kind == "item" then return "Item unavailable" end
        return "Spell unavailable"
    end
    -- We need to be able to undo whatever we displace as well.
    if not ns.available(before, context) then return "Cannot back up current action" end
end

function ns.restorePreview(snapshot)
    local found = false
    for _, entry in ipairs(ns.layoutList()) do
        if snapshot == entry then found = true; break end
    end
    if not found then error("This save is no longer available. Choose another.", 0) end
    local plan = ns.layoutContext()
    plan.snapshot = snapshot
    plan.current = ns.captureLayout(plan)
    plan.pages, plan.changes, plan.skipped, plan.clears = {}, {}, 0, 0
    for _, page in ipairs(ns.layoutPages) do
        local group = { rows = {}, changes = {}, skipped = 0, clears = 0 }
        plan.pages[page] = group
        for i = 1, 12 do
            local slot = (page - 1) * 12 + i
            local before, after = plan.current.slots[slot], snapshot.slots[slot]
            local reason = skipReason(before, after, slot, plan)
            local row = { slot = slot, before = before, after = after, restore = true, reason = reason }
            group.rows[i] = row
            if reason then
                plan.skipped, group.skipped = plan.skipped + 1, group.skipped + 1
            elseif not ns.sameAction(before, after) then
                row.changed = true
                plan.changes[#plan.changes + 1] = row
                group.changes[#group.changes + 1] = row
                if after.kind == "empty" then
                    plan.clears, group.clears = plan.clears + 1, group.clears + 1
                end
            end
        end
    end
    return plan
end

function ns.restoreSaved(preview, page)
    ns.requireReady()
    local plan = ns.restorePreview(preview.snapshot)
    if page and not plan.pages[page] then error("Unsupported action page.", 0) end
    local old = page and preview.pages[page] or preview
    local scope = page and plan.pages[page] or plan
    if not ns.sameChanges(old, scope) then error("Your bar changed. Review the new preview.", 0) end
    plan.changes = scope.changes
    local reason = page and ("Before Restore · Page " .. page) or "Before Restore · All pages"
    return ns.commitLayout(plan, reason), scope.skipped
end
