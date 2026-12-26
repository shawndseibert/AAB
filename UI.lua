local addonName, ns = ...
local events = CreateFrame("Frame")
local panel, manager, keys, openKeybinds, pendingOpen, pendingRefresh
local guide, pendingTick
local refresh

local function label(parent, font, x, y, width, align)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    text:SetWidth(width)
    text:SetJustifyH(align or "LEFT")
    return text
end

local function button(parent, caption, x, y, width, click)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 26)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    b:SetText(caption)
    b:SetScript("OnClick", click)
    return b
end

local function checkbox(key, caption, x)
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetSize(26, 26)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -411)
    label(box, "GameFontHighlight", 28, 6, 111):SetText(caption)
    box:SetChecked(ns.db[key])
    box:SetScript("OnClick", function(self)
        ns.db[key] = not not self:GetChecked()
        panel.barIndex, panel.target = 1, nil
        refresh()
    end)
end

local function describe(action)
    if action.kind == "macro" then
        if action.recipe == "Mark" then return "Hunter's Mark + Pet Attack" end
        if action.recipe == "PetCare" then return "Call / Revive / Mend Pet" end
        if action.recipe == "Aimed" then return "Aimed Shot, Shift Arcane" end
        if action.spell then return action.spell end
        if action.name:find("%S") then return action.name end
        return "Unnamed macro"
    end
    if action.sub and action.sub ~= "" then return action.name .. " (" .. action.sub .. ")" end
    return action.name
end

local function showSlot(self)
    local row = self.row
    if not row then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Action slot " .. row.slot)
    GameTooltip:AddLine("Current: " .. describe(row.before), 1, 1, 1)
    if row.after then
        GameTooltip:AddLine("Proposed: " .. describe(row.after), 0.5, 1, 0.5)
        if row.after.body and not row.restore then
            local name = row.after.name:find("%S") and row.after.name or "Unnamed macro"
            GameTooltip:AddLine((row.after.newMacro and "Create: " or "Reuse: ") .. name, 1, 0.82, 0)
            GameTooltip:AddLine(row.after.body, 1, 1, 1)
        end
    end
    if row.restore then
        if row.reason then GameTooltip:AddLine("Skipped: " .. row.reason, 1, 0.82, 0) end
    elseif row.before.reason then
        GameTooltip:AddLine("Give this macro a unique name in /macro, then reopen AAB.", 1, 0.82, 0)
    elseif row.before.kind == "keep" then
        GameTooltip:AddLine("AAB leaves this action alone.", 1, 0.82, 0)
    else
        GameTooltip:AddLine(ns.db.pins[row.slot] and "Click to unpin." or "Click to keep this slot as it is.", 1, 0.82, 0)
    end
    GameTooltip:Show()
end

local function pinSlot(self)
    local row = self.row
    if not row or row.restore or row.before.kind == "keep" or ns.locked() then return end
    ns.db.pins[row.slot] = not ns.db.pins[row.slot] or nil
    refresh()
    showSlot(self)
end

local function makeSlot(i, parent)
    -- Two rows of six, left to right, matching the action bar.
    local col = (i - 1) % 6
    local row = math.floor((i - 1) / 6)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(94, 70)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 16 + col * 97, -(168 + row * 74))
    b:SetScript("OnEnter", showSlot)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", pinSlot)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0.2, 0.12)
    b.key = label(b, "GameFontNormal", 0, 0, 94, "CENTER")
    local border = CreateFrame("Frame", nil, b, "BackdropTemplate")
    border:SetSize(32, 32)
    border:SetPoint("TOP", b, "TOP", 0, -16)
    border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    b.icon = border:CreateTexture(nil, "BACKGROUND")
    b.icon:SetSize(26, 26)
    b.icon:SetPoint("CENTER")
    b.border = border
    b.name = label(b, "GameFontHighlightSmall", 2, 49, 90, "CENTER")
    b.detail = label(b, "GameFontHighlightSmall", 2, 60, 90, "CENTER")
    b.name:SetWordWrap(false)
    b.detail:SetWordWrap(false)
    return b
end

local function drawSlot(b, row)
    b.row = row
    b:Show()
    local action = not row.reason and row.after or row.before
    local page = math.floor((row.slot - 1) / 12) + 1
    local index = (row.slot - 1) % 12 + 1
    b.key:SetText(ns.slotKey(page, index, b.visiblePage or page))
    if action.icon then b.icon:SetTexture(action.icon) else b.icon:SetColorTexture(0.06, 0.06, 0.06, 1) end
    b.name:SetText(action.kind == "macro" and describe(action) or action.name)
    local detail
    if row.reason then
        detail = row.reason
    elseif ns.db.pins[row.slot] then
        detail = "Pinned"
    elseif row.locked then
        detail = row.before.reason or (row.before.kind == "keep" and "Unavailable" or "Keep existing")
    elseif row.changed then
        detail = row.before.kind == "empty" and "New" or "Was: " .. describe(row.before)
    else
        detail = "No change"
    end
    if action.kind == "macro" then
        local prefix = "Macro"
        if row.changed and not row.restore then prefix = action.newMacro and "Create macro" or "Reuse macro" end
        detail = prefix .. "  ·  " .. detail
    end
    b.detail:SetText(detail)
    if row.reason then
        b.detail:SetTextColor(1, 0.68, 0.36)
        b.border:SetBackdropBorderColor(0.75, 0.5, 0.25)
    elseif row.changed then
        b.detail:SetTextColor(0.55, 0.96, 0.55)
        b.border:SetBackdropBorderColor(1, 0.8, 0.3)
    else
        b.detail:SetTextColor(0.74, 0.74, 0.74)
        b.border:SetBackdropBorderColor(0.6, 0.6, 0.6)
    end
end

local function setStatus(message, failed)
    panel.status:SetText(message)
    if failed then panel.status:SetTextColor(1, 0.46, 0.36) else panel.status:SetTextColor(1, 0.82, 0) end
end

local function positionGuide(x, y)
    if math.abs(x) < 12 then x = 0 end
    if math.abs(y) < 12 then y = 0 end
    guide:ClearAllPoints()
    guide:SetPoint("CENTER", UIParent, "CENTER", x, y)
    ns.db.guideX, ns.db.guideY = x, y
end

local function createGuide()
    guide = CreateFrame("Frame", "AABPriorityFrame", UIParent, "BasicFrameTemplateWithInset")
    guide:Hide()
    guide:SetSize(386, 126)
    guide:SetClampedToScreen(true)
    guide:EnableMouse(true)
    guide:SetMovable(true)
    guide:RegisterForDrag("LeftButton")
    guide:SetScript("OnDragStart", function(self) if not ns.locked() then self:StartMoving() end end)
    guide:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.locked() then return end
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        positionGuide(x - cx, y - cy)
    end)
    positionGuide(ns.db.guideX or 0, ns.db.guideY or -160)
    table.insert(UISpecialFrames, "AABPriorityFrame")
    guide.title = label(guide, "GameFontNormal", 12, 5, 345, "CENTER")
    guide.icon = guide:CreateTexture(nil, "ARTWORK")
    guide.icon:SetPoint("TOPLEFT", guide, "TOPLEFT", 17, -34)
    guide.icon:SetSize(28, 28)
    guide.heading = label(guide, "GameFontNormalLarge", 52, 40, 316)
    guide.body = label(guide, "GameFontHighlight", 18, 67, 350)
end

-- Only this display-only frame updates in combat. It has no action attributes.
local function tickGuide()
    pendingTick = nil
    if not guide or not guide:IsShown() then return end
    local option = guide.option
    local spell, why, heading, failure = ns.priority(guide.build, option)
    if failure then print("AAB: Live guide paused. Reopen /aab to retry.", failure) end
    local icon = spell and spell.icon or 133741
    local title = spell and spell.name or heading
    if guide.lastIcon ~= icon then guide.icon:SetTexture(icon); guide.lastIcon = icon end
    if guide.lastTitle ~= title then guide.heading:SetText(title); guide.lastTitle = title end
    if guide.lastReason ~= why then guide.body:SetText(why); guide.lastReason = why end
    if option.guide and not failure then
        pendingTick = true
        C_Timer.After(0.25, tickGuide)
    end
end

local function setGuide(build, option)
    guide.build, guide.option = build, option
    guide.title:SetText("AAB  ·  " .. option.title)
    if not pendingTick then tickGuide() end
end

local function openGuide()
    if ns.locked() or not panel.plan then return end
    local plan = panel.plan
    if not guide then createGuide() end
    panel:Hide()
    guide:Show()
    setGuide(plan.build, plan.options[plan.index])
end

local function refreshGuide()
    if ns.locked() or not guide or not guide:IsShown() then return end
    local ok, build = pcall(ns.readBuild)
    local options = ok and ns.options(build)
    if not options or not options[1] then
        guide:Hide()
        print("AAB:", ok and "No matching spells. Reopen /aab after training." or build)
        return
    end
    local option = options[1]
    for _, candidate in ipairs(options) do
        if candidate.title == panel.selection then option = candidate end
    end
    setGuide(build, option)
end

local function drawPlan(plan)
    local build, option = plan.build, plan.options[plan.index]
    if panel.plan and (panel.plan.page ~= plan.page or panel.plan.options[panel.plan.index].title ~= option.title) then
        panel.notice, panel.failed = nil, nil
    end
    panel.plan = plan
    local identity = ("Level %s %s"):format(build.level or "?", build.className)
    if build.spec and build.spec ~= "" and build.spec ~= build.className then identity = identity .. "  ·  " .. build.spec end
    if build.shield then identity = identity .. "  ·  Shield" elseif build.twoHand then identity = identity .. "  ·  Two-handed" end
    panel.identity:SetText(identity)
    panel.barIndex = math.min(panel.barIndex or 1, #plan.bars)
    local bar = plan.bars[panel.barIndex]
    local multi = ns.db.multi
    local suffix = multi and #plan.bars > 1 and (" · %d/%d"):format(panel.barIndex, #plan.bars) or ""
    panel.page:SetText(ns.barTitle(bar.page, plan.active) .. suffix)
    for _, slot in ipairs(panel.slots) do slot.visiblePage = plan.active end
    panel.pagePrev:SetEnabled(not multi or #plan.bars > 1)
    panel.pageNext:SetEnabled(not multi or #plan.bars > 1)
    panel.layout:SetText(option.title)
    local hint = plan.index == 1 and "Recommended" or "Alternative"
    hint = hint .. "  ·  " .. (option.reason or build.spec or "Learned spells")
    panel.match:SetText(("%s  (%d/%d)"):format(hint, plan.index, #plan.options))
    panel.tip:SetText(option.tip)
    panel.prev:SetEnabled(#plan.options > 1)
    panel.next:SetEnabled(#plan.options > 1)
    for i, row in ipairs(bar.rows) do
        panel.slots[i].visiblePage = plan.active
        drawSlot(panel.slots[i], row)
    end
    local pages = {}
    for i, entry in ipairs(plan.bars) do pages[i] = entry.page end
    local scope = (#pages > 1 and "Pages " or "Page ") .. table.concat(pages, ", ")
    panel.scope:SetText(("%s   ·   %d changes   ·   %d new macros"):format(scope, #plan.changes, plan.create))
    local original = ns.db.layouts.original
    if original then
        local suffix = original.unsupported > 0 and ("  ·  %d unsupported slots"):format(original.unsupported) or ""
        panel.backup:SetText("Original saved " .. date("%b %d, %H:%M", original.time) .. "  ·  Recall it or a named setup with Restore saved" .. suffix)
    else
        panel.backup:SetText("Save current with a name to recall it later. Apply also keeps one original.")
    end
    panel.apply:SetText(#plan.bars > 1 and ("Apply %d bars"):format(#plan.bars) or "Apply layout")
    panel.apply:SetEnabled(#plan.changes > 0)
    panel.undo:SetEnabled(ns.canUndo(plan.page))
    panel.guide:SetEnabled(true)
    local tip = #plan.changes == 0 and "No changes needed." or "Click a slot to keep it. Apply places the shown spells and creates missing macros."
    setStatus(panel.notice or plan.warning or build.warning or tip, panel.failed)
end

refresh = function(preserveNotice)
    if not panel or not panel:IsShown() then return end
    panel.layouts:SetEnabled(not ns.locked())
    panel.saveCurrent:SetEnabled(not ns.locked())
    if not preserveNotice then panel.notice, panel.failed = nil, nil end
    local ok, plan = pcall(ns.preview, panel.target, panel.selection)
    if ok then
        drawPlan(plan)
        return
    end
    panel.plan = nil
    panel.apply:SetEnabled(false)
    panel.undo:SetEnabled(false)
    panel.guide:SetEnabled(false)
    panel.pagePrev:SetEnabled(false)
    panel.pageNext:SetEnabled(false)
    panel.prev:SetEnabled(false)
    panel.next:SetEnabled(false)
    panel.identity:SetText("Auto Action Bar")
    panel.page:SetText("Unavailable")
    panel.layout:SetText("Preview unavailable")
    panel.match:SetText("")
    panel.tip:SetText(tostring(plan))
    panel.scope:SetText("")
    panel.backup:SetText("")
    for _, b in ipairs(panel.slots) do b.row = nil; b:Hide() end
    setStatus(panel.notice or "No changes will run automatically.", true)
end

local function changeLayout(delta)
    local plan = panel.plan
    if not plan then return end
    local index = (plan.index + delta - 1) % #plan.options + 1
    panel.selection = index ~= 1 and plan.options[index].title or nil
    panel.barIndex = 1
    refresh()
end

local function changePage(delta)
    if ns.db.multi then
        if panel.plan then
            panel.barIndex = (panel.barIndex - 1 + delta) % #panel.plan.bars + 1
            drawPlan(panel.plan)
        end
        return
    end
    local target = ((panel.target or 0) + delta) % 7
    panel.target = target ~= 0 and target or nil
    refresh()
end

local function run(undo)
    local plan = panel.plan
    if not plan or panel.busy then return end
    panel.busy = true
    local ok, count, skipped
    if undo then
        ok, count, skipped = pcall(ns.undo, plan.page, plan.target)
    else
        ok, count = pcall(ns.apply, plan)
    end
    panel.busy = false
    panel.failed = not ok
    if not ok then
        panel.notice = tostring(count)
        print("AAB:", panel.notice)
    elseif undo then
        panel.notice = ("Restored %d slots."):format(count)
        if skipped > 0 then
            panel.notice = panel.notice .. (" Skipped %d edited or unavailable actions."):format(skipped)
        end
    else
        panel.notice = ("Updated %d slots. Undo restores the last setup."):format(count)
    end
    refresh(true)
end

local function setupWindow(name, title)
    local frame = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(602, 558)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not ns.locked() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    table.insert(UISpecialFrames, name)
    label(frame, "GameFontNormal", 24, 5, 550, "CENTER"):SetText(title)
    frame.slots = {}
    for i = 1, 12 do frame.slots[i] = makeSlot(i, frame) end
    return frame
end

local function backToSetup()
    manager:Hide()
    panel:Show()
    refresh()
end

local function managerMessage(text, failed)
    manager.status:SetText(text)
    if failed then manager.status:SetTextColor(1, 0.46, 0.36) else manager.status:SetTextColor(1, 0.82, 0) end
end

local function summary(scope)
    return ("%d changes  ·  %d clears  ·  %d skipped"):format(#scope.changes, scope.clears, scope.skipped)
end

local function drawManager(message, failed)
    local m = manager
    m.armed, m.replace = nil, nil
    m.save:SetText("Save current")
    m.restorePage:SetText("Restore page")
    m.restoreAll:SetText("Restore all")
    m.delete:SetText("Delete")
    m.save:SetEnabled(not ns.locked())
    m.list = ns.layoutList()
    m.index = 1
    for i, entry in ipairs(m.list) do
        if entry == m.selected then m.index = i end
    end
    m.selected = m.list[m.index]
    for _, b in ipairs(m.choices) do b:Hide() end
    m.browse:SetEnabled(not m.browsing)
    if m.browsing then
        m.plan = nil
        local pages = math.max(1, math.ceil(#m.list / #m.choices))
        m.listPage = math.min(m.listPage or 1, pages)
        m.title:SetText(m.saving and "Save your current bars" or "Choose a saved layout")
        m.meta:SetText(m.saving and "Type a new name or choose a save to update." or "Select a layout to preview before restoring.")
        m.prev:SetEnabled(pages > 1)
        m.next:SetEnabled(pages > 1)
        m.pagePrev:Hide()
        m.pageNext:Hide()
        m.page:SetText(#m.list > 0 and ("Saved layouts  ·  %d/%d"):format(m.listPage, pages) or "No saved layouts yet")
        m.scope:SetText("")
        m.restorePage:SetEnabled(false)
        m.restoreAll:SetEnabled(false)
        m.delete:SetEnabled(false)
        for _, b in ipairs(m.slots) do b:Hide() end
        for i, b in ipairs(m.choices) do
            local entry = m.list[(m.listPage - 1) * #m.choices + i]
            b.entry = entry
            if entry then
                local kind = entry.named and "Named" or (entry == ns.db.layouts.original and "Original" or "Auto")
                b:SetText(("%s    ·    %s    ·    %s"):format(kind, entry.name, date("%b %d, %H:%M", entry.time)))
                b:Show()
            end
        end
        m.totals:SetText("Named layouts stay until you delete them. AAB keeps one original, not a new backup each time.")
        managerMessage(message or "Name the bars you have now. Restore saved recalls that name later.", failed)
        return
    end
    m.pagePrev:Show()
    m.pageNext:Show()
    m.prev:SetEnabled(#m.list > 1)
    m.next:SetEnabled(#m.list > 1)
    local saved = m.selected
    m.delete:SetEnabled(not ns.locked() and saved ~= nil and saved.named == true)
    if saved then
        m.title:SetText(saved.name)
        local kind = saved.named and "Named" or (saved == ns.db.layouts.original and "Protected" or "Automatic")
        m.meta:SetText(("%s  ·  %s  (%d/%d)"):format(kind, date("%Y-%m-%d %H:%M:%S", saved.time), m.index, #m.list))
    else
        m.title:SetText("No saved layouts yet")
        m.meta:SetText("Type a name and click Save current. Restore saved uses that name later.")
    end
    local ok, plan
    if saved then ok, plan = pcall(ns.restorePreview, saved) end
    m.plan = ok and plan or nil
    m.pagePrev:SetEnabled(not not ok)
    m.pageNext:SetEnabled(not not ok)
    if not ok then
        for _, b in ipairs(m.slots) do b.row = nil; b:Hide() end
        m.page:SetText("")
        m.scope:SetText("")
        m.totals:SetText("")
        m.restorePage:SetEnabled(false)
        m.restoreAll:SetEnabled(false)
        managerMessage(message or plan or "Save current records all supported pages for this character.", failed or saved ~= nil)
        return
    end
    local page = ns.layoutPages[m.pageIndex]
    local group = plan.pages[page]
    m.page:SetText(ns.barTitle(page, plan.active))
    m.scope:SetText(summary(group))
    for i, row in ipairs(group.rows) do
        m.slots[i].visiblePage = plan.active
        drawSlot(m.slots[i], row)
    end
    m.totals:SetText("All pages:  " .. summary(plan))
    m.restorePage:SetEnabled(#group.changes > 0)
    m.restoreAll:SetEnabled(#plan.changes > 0)
    managerMessage(message or "Hover to compare. Restore skips pinned and unavailable actions.", failed)
end

local function saveNamed()
    local m, input = manager, manager.input
    if ns.locked() then return end
    input:ClearFocus()
    local previous = ns.namedLayout(input:GetText())
    if previous and previous ~= m.replace then
        drawManager("Update “" .. previous.name .. "” with your current bars? Click Confirm update.")
        m.replace = previous
        m.save:SetText("Confirm update")
        return
    end
    local ok, result = pcall(ns.saveLayout, input:GetText(), previous)
    if ok then
        manager.selected = result
        manager.browsing, manager.saving = false, false
        input:SetText("")
        drawManager((previous and "Updated “" or "Saved “") .. result.name .. "”. No slots were changed.")
    else
        drawManager(tostring(result), true)
    end
end

local function managerAction(action)
    local m = manager
    if m.busy or ns.locked() or not m.selected then return end
    m.replace = nil
    m.save:SetText("Save current")
    if action ~= "delete" and not m.plan then return end
    local page = action == "restorePage" and ns.layoutPages[m.pageIndex] or nil
    if m.armed ~= action then
        m.armed = action
        m.restoreAll:SetText("Restore all")
        m.restorePage:SetText("Restore page")
        m.delete:SetText("Delete")
        m[action]:SetText("Confirm")
        if action == "delete" then
            managerMessage("Delete this named save? Your action bars will not change.")
        else
            local scope = page and m.plan.pages[page] or m.plan
            local target = page and ("page " .. page) or "ALL pages"
            managerMessage(("Restore %s? %d changes including %d clears. Undo can reverse this restore."):format(
                target, #scope.changes, scope.clears))
        end
        return
    end
    m.busy = true
    local ok, count, skipped
    if action == "delete" then
        ok, count = pcall(ns.deleteLayout, m.selected)
    else
        ok, count, skipped = pcall(ns.restoreSaved, m.plan, page)
    end
    m.busy = false
    if not ok then
        drawManager(tostring(count), true)
    elseif action == "delete" then
        m.browsing = true
        drawManager("Named save deleted.")
    else
        drawManager(("Restored %d slots. Skipped %d. Undo can put the previous bars back."):format(count, skipped))
    end
end

local function cycleSave(delta)
    local m = manager
    if #m.list < 2 then return end
    if m.browsing then
        local pages = math.ceil(#m.list / #m.choices)
        m.listPage = (m.listPage - 1 + delta) % pages + 1
        drawManager()
        return
    end
    m.selected = m.list[(m.index - 1 + delta) % #m.list + 1]
    drawManager()
end

local function cyclePage(delta)
    manager.pageIndex = (manager.pageIndex - 1 + delta) % #ns.layoutPages + 1
    drawManager()
end

local function chooseSave(self)
    local m = manager
    if not self.entry then return end
    m.selected, m.browsing = self.entry, false
    m.input:SetText(self.entry.named and self.entry.name or "")
    m.input:ClearFocus()
    drawManager()
end

local function createManager()
    local m = setupWindow("AABLayoutFrame", "Auto Action Bar  ·  Save & Restore")
    label(m, "GameFontNormal", 24, 42, 58):SetText("Name")
    m.input = CreateFrame("EditBox", nil, m, "InputBoxTemplate")
    m.input:SetPoint("TOPLEFT", m, "TOPLEFT", 84, -35)
    m.input:SetSize(228, 26)
    m.input:SetAutoFocus(false)
    m.input:SetMaxLetters(32)
    m.input:SetScript("OnEnterPressed", saveNamed)
    m.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    m.save = button(m, "Save current", 329, 35, 134, saveNamed)
    m.delete = button(m, "Delete", 471, 35, 105, function() managerAction("delete") end)
    m.prev = button(m, "<", 24, 77, 34, function() cycleSave(-1) end)
    m.next = button(m, ">", 542, 77, 34, function() cycleSave(1) end)
    m.title = label(m, "GameFontHighlightLarge", 64, 73, 474, "CENTER")
    m.title:SetWordWrap(false)
    m.meta = label(m, "GameFontNormalSmall", 64, 96, 474, "CENTER")
    m.pagePrev = button(m, "<", 24, 129, 34, function() cyclePage(-1) end)
    m.pageNext = button(m, ">", 542, 129, 34, function() cyclePage(1) end)
    m.page = label(m, "GameFontNormal", 65, 124, 472, "CENTER")
    m.scope = label(m, "GameFontHighlight", 65, 145, 472, "CENTER")
    m.totals = label(m, "GameFontHighlight", 24, 422, 552, "CENTER")
    m.status = label(m, "GameFontNormal", 26, 452, 548, "CENTER")
    m.choices = {}
    for i = 1, 7 do m.choices[i] = button(m, "", 35, 151 + (i - 1) * 37, 530, chooseSave) end
    button(m, "Back to setup", 24, 507, 142, backToSetup)
    m.browse = button(m, "All saves", 172, 507, 101, function()
        m.browsing, m.saving = true, false
        m.input:SetText("")
        drawManager()
    end)
    m.restorePage = button(m, "Restore page", 279, 507, 144, function() managerAction("restorePage") end)
    m.restoreAll = button(m, "Restore all", 431, 507, 145, function() managerAction("restoreAll") end)
    return m
end

local function openManager(saving)
    if ns.locked() then return end
    if not manager then manager = createManager() end
    manager.browsing, manager.saving, manager.listPage = true, saving, 1
    manager.input:SetText("")
    manager.pageIndex = 1
    local visible = panel.plan and panel.plan.active
    for i, page in ipairs(ns.layoutPages) do
        if page == visible then manager.pageIndex = i end
    end
    panel:Hide()
    manager:Show()
    drawManager()
    if saving then manager.input:SetFocus() else manager.input:ClearFocus() end
end

local function createPanel()
    panel = setupWindow("AABSetupFrame", "Auto Action Bar")
    panel:SetSize(602, 590)
    panel.identity = label(panel, "GameFontNormalLarge", 24, 40, 370)
    panel.pagePrev = button(panel, "<", 402, 34, 30, function() changePage(-1) end)
    panel.page = label(panel, "GameFontHighlight", 434, 41, 108, "CENTER")
    panel.pageNext = button(panel, ">", 546, 34, 30, function() changePage(1) end)
    panel.prev = button(panel, "<", 24, 72, 34, function() changeLayout(-1) end)
    panel.next = button(panel, ">", 542, 72, 34, function() changeLayout(1) end)
    panel.layout = label(panel, "GameFontHighlightLarge", 64, 68, 474, "CENTER")
    panel.match = label(panel, "GameFontNormalSmall", 64, 90, 474, "CENTER")
    panel.tip = label(panel, "GameFontHighlight", 30, 113, 542, "CENTER")
    checkbox("macros", "Use macros", 24)
    checkbox("fill", "Empty only", 155)
    checkbox("multi", "Use extra bars", 282)
    panel.guide = button(panel, "Priority guide", 431, 411, 145, openGuide)
    panel.scope = label(panel, "GameFontNormal", 26, 447, 550, "CENTER")
    panel.backup = label(panel, "GameFontHighlight", 24, 470, 552, "CENTER")
    panel.status = label(panel, "GameFontHighlightSmall", 24, 490, 552, "CENTER")
    panel.keybinds = button(panel, "Keybinds", 24, 518, 110, openKeybinds)
    panel.keyHint = label(panel, "GameFontHighlightSmall", 142, 523, 430)
    panel.keyHint:SetText("Optional keyboard and mouse binds. Apply layout leaves your keys alone.")
    panel.saveCurrent = button(panel, "Save current", 24, 552, 129, function() openManager(true) end)
    panel.layouts = button(panel, "Restore saved", 161, 552, 143, function() openManager(false) end)
    panel.undo = button(panel, "Undo", 312, 552, 103, function() run(true) end)
    panel.apply = button(panel, "Apply layout", 423, 552, 153, function() run(false) end)
end

local keyRows = {
    { "`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" },
    { "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P" },
    { "A", "S", "D", "F", "G", "H", "J", "K", "L" },
    { "Z", "X", "C", "V", "B", "N", "M" },
}

local function paintKey(face, key, shift, keepCurrent)
    local bind = shift and ("SHIFT-" .. key) or key
    local current = ns.bindingOn(bind)
    local want = ns.keybindPlan()[bind]
    local shown = want or (keepCurrent and current) or nil
    local preview = shown and ns.bindPreview(shown)
    local caption = preview and preview.caption or ""
    if face.fullName and preview and preview.name and preview.name ~= "Empty" then caption = preview.name end
    if preview and preview.icon and not face.keepCaption then caption = "" end
    face.action:SetText(caption)
    face.spell = preview and preview.name or ""
    if face.icon then
        if preview and preview.icon then
            face.icon:SetTexture(preview.icon)
            face.icon:SetShown(true)
        else
            face.icon:SetShown(false)
        end
    end
    if want and current ~= want then
        face:SetBackdropColor(0.28, 0.2, 0.06, 0.95)
        face:SetBackdropBorderColor(1, 0.82, 0.3, 1)
    elseif shown then
        face:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
        face:SetBackdropBorderColor(0.55, 0.48, 0.28, 1)
    else
        face:SetBackdropColor(0.06, 0.06, 0.06, 0.9)
        face:SetBackdropBorderColor(0.28, 0.28, 0.28, 1)
    end
    face.current, face.want, face.bind, face.shown, face.preview = current, want, bind, shown, preview
end

local function showKeyTip(face)
    if not GameTooltip then return end
    GameTooltip:SetOwner(face, "ANCHOR_RIGHT")
    GameTooltip:SetText(face.bind)
    local preview = face.preview
    if preview and preview.slot then
        GameTooltip:AddLine("Will cast: " .. preview.name, 1, 1, 1)
        GameTooltip:AddLine(ns.bindingLabel(face.shown), 0.75, 0.75, 0.75)
    elseif preview then
        GameTooltip:AddLine("Will do: " .. preview.name, 1, 1, 1)
    elseif face.want then
        GameTooltip:AddLine("This key will be cleared.", 1, 1, 1)
    else
        GameTooltip:AddLine("This layout leaves this key alone.", 0.8, 0.8, 0.8)
    end
    if face.want and face.current ~= face.want then
        GameTooltip:AddLine("Now: " .. ns.bindingLabel(face.current), 1, 0.82, 0)
    end
    GameTooltip:Show()
end

local function makeKey(parent, key, x, y)
    local face = CreateFrame("Button", nil, parent, "BackdropTemplate")
    face:SetSize(36, 40)
    face:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    face:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    face.icon = face:CreateTexture(nil, "ARTWORK")
    face.icon:SetSize(20, 20)
    face.icon:SetPoint("CENTER", face, "CENTER", 0, -1)
    face.letter = face:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    face.letter:SetPoint("TOPLEFT", face, "TOPLEFT", 3, -2)
    face.letter:SetText(key)
    face.action = face:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    face.action:SetPoint("BOTTOM", face, "BOTTOM", 0, 3)
    face.action:SetWidth(34)
    face.action:SetJustifyH("CENTER")
    face:SetScript("OnEnter", showKeyTip)
    face:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return face
end

local function drawKeybinds(message, failed)
    local changes = ns.keybindChanges()
    local shift = keys.shift and keys.shift:GetChecked()
    keys.scope:SetText(ns.keybindScope() .. "  Gold keys change. Each key shows the spell it will cast.")
    for _, face in ipairs(keys.faces) do paintKey(face, face.keyName, shift) end
    local extra = ns.db.mouseExtra or 2
    keys.extraText:SetText(extra .. " extra")
    keys.fewer:SetEnabled(extra > 0)
    keys.more:SetEnabled(extra < 12)
    for index, face in ipairs(keys.mouse) do
        local shown = index <= 3 or index <= 3 + extra
        face:SetShown(shown)
        if shown then paintKey(face, face.keyName, false, true) end
    end
    keys.apply:SetEnabled(not ns.locked() and #changes > 0)
    keys.restore:SetEnabled(not ns.locked() and ns.db.keybindBackup ~= nil)
    keys.apply:SetText(keys.armed and "Confirm" or "Apply keybinds")
    if message then
        keys.status:SetText(message)
        if failed then keys.status:SetTextColor(1, 0.46, 0.36) else keys.status:SetTextColor(1, 0.82, 0) end
    else
        keys.status:SetText("Nothing changes until you confirm.")
        keys.status:SetTextColor(1, 0.82, 0)
    end
end

local function createKeybinds()
    local frame = CreateFrame("Frame", "AABKeybindFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(820, 640)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not ns.locked() then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    table.insert(UISpecialFrames, "AABKeybindFrame")
    label(frame, "GameFontNormal", 24, 5, 770, "CENTER"):SetText("Auto Action Bar  ·  Keybinds")
    frame.scope = label(frame, "GameFontHighlightSmall", 24, 36, 770)
    frame.faces = {}
    for row, keysInRow in ipairs(keyRows) do
        local indent = 24 + (row - 1) * 16
        for col, key in ipairs(keysInRow) do
            local face = makeKey(frame, key, indent + (col - 1) * 40, 62 + (row - 1) * 46)
            face:SetSize(38, 42)
            face.action:SetWidth(36)
            face.keyName = key
            frame.faces[#frame.faces + 1] = face
        end
    end
    frame.shift = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.shift:SetSize(26, 26)
    frame.shift:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -250)
    label(frame.shift, "GameFontHighlight", 28, 6, 160):SetText("Show Shift keys")
    frame.shift:SetScript("OnClick", function() drawKeybinds() end)
    label(frame, "GameFontNormal", 560, 62, 230):SetText("Mouse")
    frame.mouse = {}
    local mouseNames = { "Left", "Right", "Middle" }
    for index = 1, 3 do
        local face = makeKey(frame, mouseNames[index], 560 + (index - 1) * 78, 88)
        face:SetSize(74, 46)
        face.icon:SetSize(22, 22)
        face.action:SetWidth(70)
        face.keyName = "BUTTON" .. index
        face.letter:SetText(mouseNames[index])
        face.keepCaption = true
        frame.mouse[index] = face
    end
    for extra = 1, 12 do
        local face = makeKey(frame, "M" .. extra, 560, 144 + (extra - 1) * 26)
        face:SetSize(230, 24)
        face.icon:SetSize(16, 16)
        face.icon:ClearAllPoints()
        face.icon:SetPoint("RIGHT", face, "RIGHT", -4, 0)
        face.keyName = "BUTTON" .. (extra + 3)
        face.letter:ClearAllPoints()
        face.letter:SetPoint("LEFT", face, "LEFT", 6, 0)
        face.letter:SetText("Button " .. (extra + 3))
        face.action:ClearAllPoints()
        face.action:SetPoint("RIGHT", face.icon, "LEFT", -4, 0)
        face.action:SetWidth(120)
        face.action:SetJustifyH("RIGHT")
        face.keepCaption = true
        face.fullName = true
        frame.mouse[extra + 3] = face
    end
    frame.fewer = button(frame, "-", 560, 468, 28, function()
        ns.db.mouseExtra = math.max(0, (ns.db.mouseExtra or 2) - 1)
        drawKeybinds()
    end)
    frame.extraText = label(frame, "GameFontHighlight", 594, 472, 120, "CENTER")
    frame.more = button(frame, "+", 720, 468, 28, function()
        ns.db.mouseExtra = math.min(12, (ns.db.mouseExtra or 2) + 1)
        drawKeybinds()
    end)
    frame.status = label(frame, "GameFontNormal", 24, 560, 770, "CENTER")
    button(frame, "Back to setup", 24, 596, 142, function()
        frame:Hide()
        panel:Show()
        refresh()
    end)
    frame.restore = button(frame, "Restore previous", 176, 596, 150, function()
        if keys.busy or ns.locked() then return end
        keys.busy = true
        local ok, err = pcall(ns.restoreKeybinds)
        keys.busy = false
        keys.armed = nil
        if ok then drawKeybinds("Previous keybinds restored.") else drawKeybinds(tostring(err), true) end
    end)
    frame.apply = button(frame, "Apply keybinds", 654, 596, 142, function()
        if keys.busy or ns.locked() then return end
        if not keys.armed then
            keys.armed = true
            drawKeybinds("Apply these keybinds? Click Confirm.")
            return
        end
        keys.busy = true
        local ok, count = pcall(ns.applyKeybinds)
        keys.busy = false
        keys.armed = nil
        if ok then
            drawKeybinds(("Updated %d keys. Restore previous puts the old binds back."):format(count))
        else
            drawKeybinds(tostring(count), true)
        end
    end)
    return frame
end

openKeybinds = function()
    if ns.locked() then return end
    if not keys then keys = createKeybinds() end
    keys.armed = nil
    panel:Hide()
    keys:Show()
    drawKeybinds()
end

local function toggle()
    if keys and keys:IsShown() then keys:Hide(); return end
    if manager and manager:IsShown() then manager:Hide(); return end
    if panel and panel:IsShown() then panel:Hide(); return end
    local fromGuide = guide and guide:IsShown()
    if fromGuide then guide:Hide() end
    if ns.locked() then
        pendingOpen = true
        print("AAB: Preview will open after combat. No actions will be changed.")
        return
    end
    if not panel then createPanel() end
    if not fromGuide then panel.target, panel.selection, panel.barIndex = nil, nil, 1 end
    panel:Show()
    refresh()
end

local function deferredRefresh()
    pendingRefresh = nil
    if keys and keys:IsShown() then drawKeybinds()
    elseif manager and manager:IsShown() then drawManager()
    elseif guide and guide:IsShown() then refreshGuide()
    else refresh(true) end
end

local function onEvent(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent(event)
        AABCharacterDB = AABCharacterDB or {}
        ns.db = AABCharacterDB
        ns.db.undo = ns.db.undo or {}
        ns.db.owned = ns.db.owned or {}
        ns.db.pins = ns.db.pins or {}
        ns.initLayouts()
        if ns.db.macros == nil then ns.db.macros = true end
        if ns.db.multi == nil then ns.db.multi = true end
        if ns.db.mouseExtra == nil then ns.db.mouseExtra = 2 end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and pendingOpen then
        pendingOpen = nil
        toggle()
        return
    end
    local guiding = guide and guide:IsShown()
    local managing = manager and manager:IsShown()
    local binding = keys and keys:IsShown()
    if not panel or (not panel:IsShown() and not guiding and not managing and not binding) or panel.busy or (managing and manager.busy) or (binding and keys.busy) then return end
    if guiding and (event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED"
        or event == "UPDATE_BONUS_ACTIONBAR") then return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        if binding then drawKeybinds() elseif managing then drawManager() elseif guiding then refreshGuide() else refresh() end
    elseif binding and event == "UPDATE_BINDINGS" then
        drawKeybinds()
    elseif not pendingRefresh and not ns.locked() then
        pendingRefresh = true
        C_Timer.After(0.15, deferredRefresh)
    end
end

events:SetScript("OnEvent", onEvent)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("TRAIT_CONFIG_UPDATED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
events:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
events:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
events:RegisterEvent("UPDATE_BINDINGS")

SLASH_AAB1 = "/aab"
SLASH_AAB2 = "/autoactionbar"
SlashCmdList.AAB = toggle
AAB_OnAddonCompartmentClick = toggle
