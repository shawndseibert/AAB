local addonName, ns = ...

-- Read-only. Never use a restricted value as a boolean, table key or number.
-- A hidden aura is unknown, not an invitation to refresh it every tick.
local restricted = {}
local function visible(value)
    if issecretvalue and issecretvalue(value) then error(restricted, 0) end
    return value
end

local function health(unit)
    local current = ns.public(UnitHealth(unit))
    local maximum = ns.public(UnitHealthMax(unit))
    if current and maximum and maximum > 0 then return current / maximum end
end

local function lowMana()
    if C_Secrets and C_Secrets.ShouldUnitPowerBeSecret and C_Secrets.ShouldUnitPowerBeSecret("player") then
        return nil
    end
    local current = ns.public(UnitPower("player"))
    local maximum = ns.public(UnitPowerMax("player"))
    if current and maximum and maximum > 0 then return current / maximum < 0.25 end
end

local function aura(unit, name, filter)
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataBySpellName
        or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then
        error(restricted, 0)
    end
    return visible(C_UnitAuras.GetAuraDataBySpellName(unit, name, filter or "HELPFUL"))
end

local function ready(book, name, unit)
    local spell = book[name]
    if not spell then return false end
    local id = spell.id
    if C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret and C_Secrets.ShouldSpellCooldownBeSecret(id) then
        error(restricted, 0)
    end
    local cooldown = visible(C_Spell.GetSpellCooldown(id))
    if not cooldown or not visible(cooldown.isEnabled) or visible(cooldown.isActive)
        or (visible(cooldown.duration) or 0) > 0 then return false end
    if not visible(C_Spell.IsSpellUsable(id)) or visible(C_Spell.IsCurrentSpell(id)) then return false end
    return not unit or visible(C_Spell.IsSpellInRange(id, unit)) ~= false
end

local function missing(book, name, unit, filter)
    local spell = book[name]
    if not spell then return false end
    if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret and C_Secrets.ShouldSpellAuraBeSecret(spell.id) then
        error(restricted, 0)
    end
    return not aura(unit, name, filter) and ready(book, name, unit)
end

local function petCare(book, hasPet)
    if not hasPet then
        if ready(book, "Call Pet") then return book["Call Pet"], "Bring your pet out before pulling." end
    elseif visible(UnitIsDeadOrGhost("pet")) then
        if ready(book, "Revive Pet") then return book["Revive Pet"], "Your pet is down. Find a safe moment to revive it." end
    else
        local hp = health("pet")
        if hp and hp < 0.40 and missing(book, "Mend Pet", "pet") then
            return book["Mend Pet"], "Your pet is below 40% health."
        end
    end
end

local function hunter(build, mode, hostile)
    local book = build.book
    local hasPet = visible(UnitExists("pet"))
    local care, why = petCare(book, hasPet)
    if care then return care, why end
    if not hostile then return nil, "Select a living enemy to see shot priorities.", "Ready to pull" end

    local hp = health("target")
    local short = hp and hp <= 0.20
    local low = lowMana()
    if not short and not low and missing(book, "Hunter's Mark", "target", "HARMFUL") then
        return book["Hunter's Mark"], "Mark the primary target before committing damage."
    end
    if hasPet and not ns.locked() and not visible(UnitIsDeadOrGhost("pet"))
        and not visible(UnitIsUnit("pettarget", "target")) then
        return nil, "Let your pet establish threat before you open up.", "Send your pet"
    end
    if mode == "survival" then
        if missing(book, "Aspect of the Beast", "player") then
            return book["Aspect of the Beast"], "Switch to the melee aspect for this layout."
        elseif ready(book, "Mongoose Bite", "target") then
            return book["Mongoose Bite"], "Use the reactive strike while it is available."
        elseif ready(book, "Raptor Strike", "target") then
            return book["Raptor Strike"], "Queue a strike for your next melee swing."
        elseif ready(book, "Strider Kick", "target") then
            return book["Strider Kick"], "Use the gap between melee strikes."
        elseif not short and low == false and missing(book, "Lacerate", "target", "HARMFUL|PLAYER") then
            return book.Lacerate, "Only bleed a target that will survive most of the effect."
        end
        return nil, "Stay in melee range and watch for a reactive strike.", "Keep swinging"
    end
    if (build.level or 1) < 10 and book["Raptor Strike"]
        and visible(C_Spell.IsSpellInRange(book["Raptor Strike"].id, "target")) == true
        and ready(book, "Raptor Strike", "target") then
        return book["Raptor Strike"], "The enemy is in melee range. Make space for your next shot."
    end
    if low then return nil, "Let automatic shots deal damage while mana recovers.", "Conserve mana" end
    if mode == "volley" then
        if ready(book, "Multi-Shot", "target") then
            return book["Multi-Shot"], "Only fire if the nearby enemies are safe to hit."
        elseif ready(book, "Volley") and low == false then
            return book.Volley, "Channel only if the pack will stay together."
        end
    end
    if not short and missing(book, "Serpent Sting", "target", "HARMFUL|PLAYER") then
        return book["Serpent Sting"], "Your sting is missing. Skip it on short fights."
    end
    if mode == "beast" and not short and ready(book, "Summon Hawk", "target") then
        local hint = "Keep up to two hawks active."
        if book["Arcane Shot"] then hint = "If two hawks have over 6 seconds left, use Arcane Shot instead." end
        return book["Summon Hawk"], hint
    end
    if mode == "marks" and ready(book, "Arcane Shot", "target") then
        return book["Arcane Shot"], "Use the instant shot between longer casts."
    elseif mode ~= "volley" and ready(book, "Aimed Shot", "target") then
        return book["Aimed Shot"], "Take the shot if you can stand still."
    elseif ready(book, "Arcane Shot", "target") then
        return book["Arcane Shot"], "Spend spare mana on an instant shot."
    end
    return nil, "Keep your distance and let automatic shots fire between abilities.", "Maintain range"
end

local function healing(book)
    if not visible(UnitExists("target")) or not visible(UnitCanAssist("player", "target"))
        or visible(UnitIsDeadOrGhost("target")) then
        return nil, "Select a living ally. The guide checks your target, not your mouseover.", "Choose an ally"
    end
    local hp = health("target")
    if not hp then error(restricted, 0) end
    if hp >= 0.95 then return nil, "Your target looks healthy. Save mana for the next hit.", "Hold your heal" end
    if hp < 0.35 and ready(book, "Holy Shock", "target") then
        return book["Holy Shock"], "An instant heal can cover this low-health target."
    elseif hp < 0.60 and ready(book, "Holy Light", "target") then
        return book["Holy Light"], "Use a larger heal if there is time for the cast."
    elseif ready(book, "Flash of Light", "target") then
        return book["Flash of Light"], "Cover smaller hits with an efficient heal."
    elseif ready(book, "Holy Light", "target") then
        return book["Holy Light"], "A direct heal is available for your target."
    end
    return nil, "Check mana, range and cooldowns before healing.", "No heal ready"
end

local function sealPriority(build, mode)
    local book = build.book
    local seal = "Seal of Righteousness"
    if mode == "tank" and book["Seal of Fury"] then
        seal = "Seal of Fury"
    elseif mode ~= "tank" and mode ~= "fast" and not build.shield and book["Seal of Command"] then
        seal = "Seal of Command"
    end
    if seal == "Seal of Command" and build.talents["Unsealed Wrath"] and book["Seal of Righteousness"] then
        local echo = aura("player", "Echo of Command")
        local stacks = echo and visible(echo.applications) or 0
        if stacks > 0 and aura("player", "Seal of Righteousness") then
            -- Wait for the next swing to spend the stored echoes.
            return
        elseif stacks >= 3 and aura("player", seal) and ready(book, "Seal of Righteousness") then
            return book["Seal of Righteousness"], "Three echoes stored. Switch for one swing, then return to Command."
        end
    end
    if missing(book, seal, "player") then return book[seal], "Keep your seal active. Judgement does not consume it." end
end

local function paladin(build, mode, hostile)
    local book = build.book
    if mode == "holy" then return healing(book) end
    if mode == "tank" then
        if not build.shield then return nil, "Equip a shield before using this tank layout.", "Shield needed" end
        if missing(book, "Righteous Fury", "player") then
            return book["Righteous Fury"], "Prepare your threat buff before the pull."
        end
    end
    local seal, why = sealPriority(build, mode)
    if seal then return seal, why end
    if not hostile then return nil, "Select a living enemy when you are ready to pull.", "Ready to pull" end
    if mode == "tank" and missing(book, "Holy Shield", "player") then
        return book["Holy Shield"], "Cover incoming attacks with your shield."
    end
    if ready(book, "Judgement", "target") then
        return book.Judgement, mode == "tank" and "Judging Fury can taunt. Check your target." or "Judge without consuming your seal."
    end
    local hp = health("target")
    if hp and hp <= 0.20 and ready(book, "Hammer of Wrath", "target") then
        return book["Hammer of Wrath"], "Your target is in execute range."
    end
    if (mode == "packs" or mode == "tank") and lowMana() == false and ready(book, "Consecration") then
        return book.Consecration, "Use only on a grouped pack that will stay in the area."
    elseif ready(book, "Holy Strike", "target") then
        return book["Holy Strike"], "Use your melee strike between judgements."
    end
    local creature = ns.public(UnitCreatureType("target"))
    if (creature == "Undead" or creature == "Demon") and ready(book, "Exorcism", "target") then
        return book.Exorcism, "This creature is vulnerable to Exorcism."
    end
    return nil, "Stay in melee range and conserve mana while abilities recover.", "Keep swinging"
end

local function evaluate(build, mode)
    if visible(UnitIsDeadOrGhost("player")) then return nil, "Resume after resurrection.", "Guide paused" end
    if visible(UnitCastingInfo("player")) or visible(UnitChannelInfo("player")) then
        return nil, "Let the current cast finish.", "Casting"
    end
    local hostile = visible(UnitExists("target")) and visible(UnitCanAttack("player", "target"))
        and not visible(UnitIsDeadOrGhost("target"))
    if build.class == "HUNTER" then return hunter(build, mode, hostile) end
    if build.class == "PALADIN" then return paladin(build, mode, hostile) end
end

function ns.priority(build, option)
    if not option.guide then return nil, option.tip, "Play priorities" end
    local ok, spell, why, heading = pcall(evaluate, build, option.guide)
    if ok then return spell, why, heading end
    if spell == restricted then return nil, option.tip, "Priorities · Live data hidden" end
    return nil, option.tip, "Priorities · Live data unavailable", spell
end
