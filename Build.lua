local addonName, ns = ...

function ns.public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local public = ns.public

local function readBook()
    local bank = Enum.SpellBookSpellBank.Player
    local book, byID = {}, {}
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local section = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if section and not section.isGuild then
            local offset = section.itemIndexOffset
            for i = offset + 1, offset + section.numSpellBookItems do
                local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive and not item.isOffSpec then
                    local id = public(item.spellID) or public(item.actionID)
                    local name = public(item.name)
                    if id and name and name ~= "" then
                        local sub = public(item.subName) or ""
                        local spell = {
                            kind = "spell", id = id, name = name, icon = public(item.iconID),
                            rank = tonumber(sub:match("%d+")) or 0, sub = sub, index = i,
                        }
                        -- Keep lower ranks for Undo even though they aren't recommended.
                        byID[id] = spell
                        local low = C_SpellBook.IsSpellBookItemLowRank and C_SpellBook.IsSpellBookItemLowRank(i, bank)
                        if not low and (not book[name] or spell.rank > book[name].rank) then
                            book[name] = spell
                        end
                    end
                end
            end
        end
    end
    return book, byID
end

local function readTalents(build)
    if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
        local index = public(C_SpecializationInfo.GetSpecialization())
        if index and index > 0 then
            local _, name = C_SpecializationInfo.GetSpecializationInfo(index, false, false)
            build.spec = public(name)
        end
    end
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return end
    local configID = public(C_ClassTalents.GetActiveConfigID())
    local config = configID and C_Traits.GetConfigInfo(configID)
    for _, tree in ipairs(config and config.treeIDs or {}) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            local active = node and node.activeEntry
            if active and (public(node.activeRank) or 0) > 0 and node.subTreeActive ~= false then
                local entry = C_Traits.GetEntryInfo(configID, active.entryID)
                local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                if def then
                    local name = public(def.overrideName) or (def.spellID and public(C_Spell.GetSpellName(def.spellID)))
                    if name then build.talents[name] = node.activeRank end
                end
            end
        end
    end
end

local function equippedType(slot)
    local id = public(GetInventoryItemID("player", slot))
    if id then
        local _, _, _, location = C_Item.GetItemInfoInstant(id)
        return public(location)
    end
end

function ns.readBuild()
    local locale = GetLocale()
    if locale ~= "enUS" and locale ~= "enGB" then
        error("AAB currently needs an English spellbook. No slots changed.", 0)
    end
    local className, class = UnitClass("player")
    local build = { class = class, className = className, level = public(UnitLevel("player")), talents = {} }
    build.book, build.byID = readBook()
    -- Forever can title Call Pet with the current pet's name, as on Shawnee's Call NightMare.
    if class == "HUNTER" and not build.book["Call Pet"] then
        for _, spell in pairs(build.book) do
            local petIndex, petName
            if GetCallPetSpellInfo then petIndex, petName = GetCallPetSpellInfo(spell.id) end
            petIndex, petName = public(petIndex), public(petName)
            if spell.id == 883 or (petIndex and petName and petName ~= "") then
                build.book["Call Pet"] = spell
                break
            end
        end
    end
    if class == "PALADIN" then
        build.shield = equippedType(INVSLOT_OFFHAND) == "INVTYPE_SHIELD"
        build.twoHand = equippedType(INVSLOT_MAINHAND) == "INVTYPE_2HWEAPON"
    end
    if build.level and build.level >= 10 then
        local ok, reason = pcall(readTalents, build)
        if not ok then
            build.talents = {}
            build.warning = "Talent scan unavailable; matching learned spells."
            print("AAB: " .. build.warning, reason)
        end
    end
    return build
end

local function eligible(profile, book)
    if not profile.need then return true end
    for _, name in ipairs(profile.need) do
        if book[name] then return true end
    end
    return false
end

-- These weights break ties between play styles. They are not estimates of DPS.
local function score(profile, build)
    if profile.manual then return -1 end
    local value = profile.spec == build.spec and 6 or 0
    local reason
    for _, name in ipairs(profile.signals or {}) do
        if build.talents[name] then
            value = value + 8
            reason = reason or name
        elseif build.book[name] then
            value = value + 2
            reason = reason or name
        end
    end
    if profile.shield then
        if build.shield then return value + 5, "Shield equipped" end
        if build.twoHand then return -1 end
    end
    return value, reason
end

local function collectSpells(profile, class, build)
    local spells, seen = {}, {}
    local function append(names)
        for _, name in ipairs(names) do
            local spell = build.book[name]
            if spell and not seen[spell.id] then
                seen[spell.id] = true
                spells[#spells + 1] = spell
            end
        end
    end
    if build.class == "HUNTER" and (build.level or 1) < 10 then
        append({ "Auto Shot", "Raptor Strike", "Arcane Shot", "Serpent Sting" })
    elseif build.class == "PALADIN" and profile.spec == "Retribution" and
        (build.shield or not build.book["Seal of Command"]) then
        append({ "Seal of Righteousness" })
    end
    append(profile.core)
    append(class.utility)
    return spells
end

local function guidance(profile, build, spells)
    if build.class == "HUNTER" and (build.level or 1) < 10 then
        return "Open at range and keep your distance. Switch to melee if the enemy closes in. Pet advice starts when you learn to call a pet."
    end
    if (build.level or 1) < 10 or #spells < 3 then
        local first = spells[1].name
        if build.class == "PALADIN" and build.book["Seal of Righteousness"] then
            local tip = "Keep Seal of Righteousness up while swinging."
            if build.book.Judgement then tip = tip .. " Judgement leaves the seal active." end
            if build.book["Holy Strike"] then tip = tip .. " Use Holy Strike when ready." end
            return tip
        end
        return "Start with " .. first .. ". These are the abilities you know now. Reopen AAB after training to update your layout."
    end
    if profile.guide == "beast" and not build.book["Summon Hawk"] then
        return "Let your pet take the first hit. Use damage over time on longer fights and conserve mana with automatic shots."
    elseif profile.guide == "ret" then
        if not build.book["Seal of Command"] or build.shield then
            return "Keep Righteousness up and use Judgement and Holy Strike as they become available. Save mana for healing."
        elseif build.talents["Unsealed Wrath"] and build.book["Seal of Righteousness"] then
            return "Judge and use Holy Strike when ready. At three Unsealed Wrath stacks, switch to Righteousness for one swing, then back to Command."
        end
    end
    return profile.tip
end

function ns.options(build)
    local class = ns.catalog[build.class]
    local options, best, highest = {}, 1, -2
    if not class then return options end
    local seen = {}
    local starter = (build.level or 1) < 10
    for i, profile in ipairs(class) do
        if starter and i > 1 then break end
        if eligible(profile, build.book) then
            local spells = collectSpells(profile, class, build)
            local ids = {}
            for i = 1, math.min(12, #spells) do ids[i] = spells[i].id end
            local key = table.concat(ids, ":")
            if #spells > 0 and not seen[key] then
                seen[key] = true
                local value, reason = score(profile, build)
                options[#options + 1] = {
                    title = starter and "Leveling · First abilities" or profile.title,
                    guide = profile.guide, spells = spells, reason = reason, tip = guidance(profile, build, spells),
                }
                if value > highest then best, highest = #options, value end
            end
        end
    end
    if #options > 0 then
        local recommended = table.remove(options, best)
        table.insert(options, 1, recommended)
    end
    return options
end
