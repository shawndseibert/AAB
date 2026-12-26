local addonName, ns = ...

-- English Forever 1.60.1, reviewed 2026-12-26. References and editorial choices in README.
-- Order is button placement, not a cast sequence. "need" requires at least one learned spell.
-- The first layout is the leveling fallback. Situational layouts never win automatically.
ns.catalog = {
    PALADIN = {
        utility = { "Hammer of Justice", "Flash of Light", "Holy Light", "Cleanse", "Purify",
            "Divine Shield", "Divine Protection", "Lay on Hands", "Blessing of Might", "Devotion Aura", "Attack" },
        {
            title = "Retribution · Single target", spec = "Retribution", guide = "ret",
            signals = { "Seal of Command", "Sacred Arbiter", "Unsealed Wrath", "Improved Judgement" },
            core = { "Seal of Command", "Judgement", "Holy Strike", "Hammer of Wrath", "Seal of Righteousness",
                "Seal of the Crusader", "Exorcism" },
            tip = "With a slow two-hander, keep Command up. Judge and use Holy Strike when ready. Save Hammer of Wrath for enemies below 20%.",
        },
        {
            title = "Righteousness · Fast weapon", spec = "Retribution", shield = true, guide = "fast",
            need = { "Seal of Righteousness" },
            core = { "Seal of Righteousness", "Judgement", "Holy Strike", "Hammer of Justice",
                "Holy Light", "Hammer of Wrath", "Exorcism", "Seal of the Crusader" },
            tip = "Keep Righteousness active. Pair Judgement with Holy Strike when possible, then let your weapon swings conserve mana.",
        },
        {
            title = "Retribution · Packs", spec = "Retribution", manual = true, guide = "packs", need = { "Consecration" },
            core = { "Seal of Command", "Seal of Righteousness", "Judgement", "Consecration", "Holy Strike",
                "Hammer of Wrath", "Hammer of Justice", "Retribution Aura" },
            tip = "Gather enemies before spending mana on Consecration. Keep swinging and judging your primary target.",
        },
        {
            title = "Protection · Tank", spec = "Protection", guide = "tank",
            signals = { "Holy Shield", "Seal of Fury", "Improved Righteous Fury", "Blessing of Sanctuary" },
            need = { "Righteous Fury", "Seal of Fury", "Holy Shield" },
            core = { "Seal of Fury", "Judgement", "Holy Shield", "Consecration", "Holy Strike", "Hammer of Justice",
                "Templar's Bulwark", "Righteous Fury", "Devotion Aura", "Seal of Righteousness", "Exorcism" },
            tip = "Equip a shield. Prepare Righteous Fury, Devotion Aura and your seal before pulling. Hold packs in Consecration.",
        },
        {
            title = "Holy · Group healing", spec = "Holy", guide = "holy",
            signals = { "Holy Shock", "Illumination", "Divine Favor", "Oath of Light" }, need = { "Holy Light", "Flash of Light" },
            core = { "Flash of Light", "Holy Light", "Holy Shock", "Oath of Light", "Cleanse", "Purify",
                "Divine Favor", "Light's Vigil", "Blessing of Protection", "Blessing of Freedom", "Lay on Hands" },
            tip = "Keep Oath of Light on the tank if trained. Use Flash for small hits, Holy Light for bigger ones and save an instant for movement.",
        },
    },
    MAGE = {
        utility = { "Counterspell", "Frost Nova", "Blink", "Polymorph", "Ice Block", "Ice Barrier",
            "Mana Shield", "Evocation", "Shoot", "Fireball", "Frost Armor", "Arcane Intellect" },
        {
            title = "Frost · Single target", spec = "Frost",
            signals = { "Frostbite", "Fingers of Frost", "Winter's Chill", "Ice Barrier" },
            core = { "Frostbolt", "Ice Lance", "Fire Blast", "Cone of Cold", "Frost Nova", "Blink", "Fireball" },
            tip = "Open at range with Frostbolt. Use Ice Lance on freezes and Fire Blast to finish. Root and step away when enemies close in.",
        },
        {
            title = "Fire · Single target", spec = "Fire", signals = { "Combustion", "Ignite", "Improved Scorch", "Heating Up" },
            need = { "Fire Blast", "Pyroblast", "Scorch" },
            core = { "Fireball", "Fire Blast", "Pyroblast", "Scorch", "Combustion", "Blast Wave", "Frostbolt" },
            tip = "Use Fire Blast to build Heating Up. Spend three stacks on Pyroblast. Maintain Improved Scorch on long fights if talented.",
        },
        {
            title = "Fire · Frostfire", spec = "Fire", need = { "Frostfire Bolt" }, signals = { "Frostfire Bolt", "Shatter" },
            core = { "Frostfire Bolt", "Fire Blast", "Pyroblast", "Scorch", "Cone of Cold", "Blast Wave" },
            tip = "Maintain Improved Scorch on durable targets. Fill with Frostfire Bolt and spend Heating Up at three stacks.",
        },
        {
            title = "Arcane · Single target", spec = "Arcane", signals = { "Missile Barrage", "Arcane Power", "Arcane Concentration" },
            need = { "Arcane Missiles", "Arcane Blast" },
            core = { "Arcane Blast", "Arcane Missiles", "Arcane Wrath", "Frostbolt", "Fire Blast", "Arcane Power", "Evocation" },
            tip = "Use short Blast streaks and channel Missiles on Missile Barrage. Let costly Blast stacks fall before they drain your mana.",
        },
        {
            title = "Packs · Control", manual = true, need = { "Blizzard", "Arcane Explosion", "Flamestrike" },
            core = { "Frost Nova", "Blizzard", "Cone of Cold", "Flamestrike", "Arcane Explosion", "Blast Wave", "Blink", "Frostbolt" },
            tip = "Group and slow enemies, then channel from safety. Use instant area spells when moving and leave an escape route.",
        },
    },
    WARRIOR = {
        utility = { "Charge", "Pummel", "Shield Bash", "Hamstring", "Battle Shout", "Bloodrage",
            "Intimidating Shout", "Battle Stance", "Defensive Stance", "Berserker Stance", "Attack" },
        {
            title = "Arms · Single target", spec = "Arms", signals = { "Mortal Strike", "Improved Overpower", "Deep Wounds" },
            core = { "Charge", "Rend", "Overpower", "Mortal Strike", "Execute", "Heroic Strike", "Slam" },
            tip = "Keep Rend on durable targets and take Overpower opportunities. Spend excess rage on Heroic Strike; save rage for Execute near the end.",
        },
        {
            title = "Fury · Single target", spec = "Fury", signals = { "Bloodthirst", "Flurry", "Death Wish" },
            need = { "Bloodthirst", "Whirlwind", "Cleave" },
            core = { "Bloodthirst", "Whirlwind", "Heroic Strike", "Execute", "Cleave", "Death Wish", "Intercept" },
            tip = "Prioritize Bloodthirst, then Whirlwind. Only queue Heroic Strike with spare rage. Switch to Execute below 20%.",
        },
        {
            title = "Protection · Tank", spec = "Protection", signals = { "Shield Slam", "Defiance", "Last Stand" },
            need = { "Sunder Armor", "Revenge", "Shield Slam" },
            core = { "Shield Slam", "Revenge", "Sunder Armor", "Taunt", "Shield Block", "Thunder Clap", "Shield Bash",
                "Demoralizing Shout", "Shield Wall", "Last Stand" },
            tip = "Use Defensive Stance with a shield. Prioritize Shield Slam and Revenge, build Sunder stacks and keep Taunt for lost enemies.",
        },
        {
            title = "Cleave · Packs", manual = true, need = { "Cleave", "Sweeping Strikes" },
            core = { "Charge", "Sweeping Strikes", "Whirlwind", "Cleave", "Thunder Clap", "Mortal Strike", "Bloodthirst" },
            tip = "Group enemies before Sweeping Strikes and Whirlwind. Spend spare rage on Cleave when you have a second target.",
        },
    },
    ROGUE = {
        utility = { "Kick", "Gouge", "Kidney Shot", "Evasion", "Sprint", "Vanish", "Blind", "Stealth", "Sap", "Pick Pocket" },
        {
            title = "Combat · Sustained", spec = "Combat", signals = { "Blade Flurry", "Adrenaline Rush", "Riposte" },
            core = { "Sinister Strike", "Slice and Dice", "Eviscerate", "Rupture", "Riposte", "Blade Flurry", "Adrenaline Rush" },
            tip = "Build with Sinister Strike. Maintain Slice and Dice on long fights and spend spare points on a finisher.",
        },
        {
            title = "Assassination · Poisons", spec = "Assassination", signals = { "Mutilate", "Shank", "Vile Poisons" },
            need = { "Shank", "Mutilate" },
            core = { "Shank", "Mutilate", "Slice and Dice", "Eviscerate", "Rupture", "Envenom", "Sinister Strike" },
            tip = "Keep Slice and Dice running. Use Shank to maintain poison pressure, build to five points and finish.",
        },
        {
            title = "Subtlety · Opener", spec = "Subtlety", signals = { "Premeditation", "Preparation", "Hemorrhage" },
            need = { "Ambush", "Backstab", "Garrote" },
            core = { "Stealth", "Premeditation", "Ambush", "Garrote", "Cheap Shot", "Rupture", "Hemorrhage",
                "Backstab", "Sinister Strike", "Eviscerate" },
            tip = "Start from Stealth. Use Premeditation if trained, then Ambush from behind or Cheap Shot for control. Bleed targets that will survive.",
        },
    },
    PRIEST = {
        utility = { "Power Word: Shield", "Renew", "Flash Heal", "Lesser Heal", "Dispel Magic", "Psychic Scream",
            "Fade", "Power Word: Fortitude", "Inner Fire", "Smite", "Shoot" },
        {
            title = "Shadow · Questing", spec = "Shadow", signals = { "Shadowform", "Mind Flay", "Shadow Weaving" },
            core = { "Shadow Word: Pain", "Mind Blast", "Devouring Plague", "Mind Flay", "Shadow Word: Death",
                "Vampiric Embrace", "Shadowform", "Smite", "Shoot" },
            tip = "Use damage over time on durable targets and fill with direct damage. Finish with a wand to conserve mana.",
        },
        {
            title = "Discipline · Prevention", spec = "Discipline", signals = { "Power Infusion", "Improved Power Word: Shield", "Penance" },
            need = { "Power Word: Shield" },
            core = { "Power Word: Shield", "Penance", "Renew", "Flash Heal", "Heal", "Greater Heal", "Lesser Heal",
                "Dispel Magic", "Power Infusion", "Prayer of Healing" },
            tip = "Shield before damage arrives. Reapply when Weakened Soul ends and use direct healing to cover the gap.",
        },
        {
            title = "Holy · Group healing", spec = "Holy", signals = { "Spirit of Redemption", "Holy Nova", "Spiritual Healing" },
            need = { "Renew", "Heal", "Flash Heal" },
            core = { "Prayer of Mending", "Renew", "Heal", "Flash Heal", "Greater Heal", "Lesser Heal",
                "Prayer of Healing", "Circle of Healing", "Dispel Magic" },
            tip = "Keep Renew on the tank. Use Prayer of Mending before repeated hits, direct heals for spikes and group heals for widespread damage.",
        },
    },
    DRUID = {
        utility = { "Barkskin", "Rejuvenation", "Healing Touch", "Regrowth", "Entangling Roots", "Remove Curse",
            "Innervate", "Mark of the Wild", "Thorns", "Travel Form", "Bear Form", "Cat Form" },
        {
            title = "Balance · Ranged", spec = "Balance", signals = { "Moonkin Form", "Eclipse", "Nature's Grace" },
            core = { "Moonfire", "Insect Swarm", "Wrath", "Starfire", "Hurricane", "Moonkin Form", "Faerie Fire" },
            tip = "Maintain Moonfire and Insect Swarm on long fights. Fill with Wrath and use Starfire during Eclipse.",
        },
        {
            title = "Feral · Cat", spec = "Feral Combat", signals = { "Shifting Power", "Furor", "Predatory Strikes" },
            need = { "Claw", "Shred", "Rake" },
            core = { "Rake", "Shred", "Claw", "Rip", "Ferocious Bite", "Shifting Power", "Prowl", "Ravage", "Dash", "Cat Form" },
            tip = "Use the Cat Form page. Build with Shred from behind or Claw from the front. At five points, Rip long fights or Bite to finish.",
        },
        {
            title = "Feral · Bear tank", spec = "Feral Combat", signals = { "Primal Bite", "Thick Hide", "Feral Instinct" },
            need = { "Maul", "Lacerate" },
            core = { "Lacerate", "Primal Bite", "Maul", "Swipe", "Growl", "Bash", "Demoralizing Roar",
                "Frenzied Regeneration", "Dire Bear Form", "Bear Form" },
            tip = "Use the Bear Form page. Stack Lacerate on your main target, use Primal Bite when ready and Swipe for packs.",
        },
        {
            title = "Restoration · Group healing", spec = "Restoration", signals = { "Swiftmend", "Improved Rejuvenation", "Nature's Swiftness" },
            need = { "Rejuvenation", "Regrowth" },
            core = { "Rejuvenation", "Regrowth", "Healing Touch", "Swiftmend", "Lifebloom", "Nature's Swiftness",
                "Tranquility", "Remove Curse", "Abolish Poison", "Rebirth" },
            tip = "Keep Rejuvenation on players taking steady damage. Add Regrowth or Healing Touch for spikes and save Swiftmend for emergencies.",
        },
    },
    HUNTER = {
        utility = { "Mend Pet", "Disengage", "Concussive Shot", "Feign Death", "Call Pet", "Revive Pet",
            "Multi-Shot", "Freezing Trap", "Wing Clip", "Aspect of the Hawk", "Raptor Strike", "Auto Shot",
            "Explosive Trap", "Immolation Trap", "Rapid Fire", "Volley", "Aspect of the Cheetah", "Feed Pet" },
        {
            title = "Beast Mastery · Questing", spec = "Beast Mastery", guide = "beast",
            signals = { "Summon Hawk", "Bestial Wrath", "Intimidation", "Improved Revive Pet" },
            core = { "Hunter's Mark", "Serpent Sting", "Summon Hawk", "Aimed Shot", "Arcane Shot", "Auto Shot",
                "Intimidation", "Bestial Wrath" },
            tip = "Send your pet first. Keep Serpent Sting up. Aimed Shot uses Arcane Shot while Shift is held. Summon Hawk shares a cooldown with Arcane Shot; favor hawks until both are active.",
        },
        {
            title = "Marksmanship · Ranged", spec = "Marksmanship", guide = "marks",
            signals = { "Trueshot Aura", "Rapid Killing", "Lethal Shots", "Mortal Shots" },
            need = { "Aimed Shot", "Multi-Shot" },
            core = { "Hunter's Mark", "Serpent Sting", "Arcane Shot", "Aimed Shot", "Auto Shot", "Multi-Shot",
                "Rapid Fire", "Trueshot Aura", "Aspect of the Hawk" },
            tip = "Keep your mark and sting up. Use Arcane Shot and Aimed Shot when ready. Leave room for Auto Shot.",
        },
        {
            title = "Survival · Close range", spec = "Survival", guide = "survival",
            signals = { "Strider Kick", "Expose Prey", "Lacerating Strikes", "Savage Strikes" },
            need = { "Raptor Strike", "Mongoose Bite", "Strider Kick" },
            core = { "Hunter's Mark", "Mongoose Bite", "Raptor Strike", "Strider Kick", "Lacerate", "Wing Clip",
                "Aspect of the Beast", "Serpent Sting", "Deterrence", "Immolation Trap" },
            tip = "Keep your mark active. Take Mongoose Bite procs, queue Raptor Strike and bleed targets that will last.",
        },
        {
            title = "Ranged · Packs", manual = true, guide = "volley", need = { "Multi-Shot", "Volley" },
            core = { "Hunter's Mark", "Multi-Shot", "Volley", "Explosive Trap", "Arcane Shot", "Serpent Sting",
                "Auto Shot", "Rapid Fire", "Feign Death" },
            tip = "Use area damage only when the pack is safe to hit. Prioritize Multi-Shot over Aimed Shot and finish a full Volley from range.",
        },
    },
    SHAMAN = {
        utility = { "Earth Shock", "Purge", "Lesser Healing Wave", "Healing Wave", "Lightning Shield", "Grounding Totem",
            "Tremor Totem", "Ghost Wolf", "Searing Totem", "Rockbiter Weapon" },
        {
            title = "Elemental · Ranged", spec = "Elemental", signals = { "Elemental Mastery", "Lightning Mastery", "Elemental Focus" },
            core = { "Flame Shock", "Lightning Bolt", "Lava Burst", "Chain Lightning", "Earth Shock", "Elemental Mastery" },
            tip = "Keep Flame Shock ticking while mana permits. Fill with Lightning Bolt and switch to Chain Lightning for nearby enemies.",
        },
        {
            title = "Enhancement · Melee", spec = "Enhancement", signals = { "Stormstrike", "Maelstrom Weapon", "Flurry" },
            need = { "Stormstrike", "Windfury Weapon", "Flametongue Weapon" },
            core = { "Stormstrike", "Lava Lash", "Flame Shock", "Earth Shock", "Lightning Bolt", "Chain Lightning",
                "Windfury Weapon", "Flametongue Weapon", "Strength of Earth Totem" },
            tip = "Keep your weapon imbued. Use Stormstrike when ready and spend five Maelstrom stacks on Lightning Bolt if talented.",
        },
        {
            title = "Restoration · Group healing", spec = "Restoration", signals = { "Mana Tide Totem", "Riptide", "Purification" },
            need = { "Lesser Healing Wave", "Riptide", "Chain Heal" },
            core = { "Riptide", "Lesser Healing Wave", "Healing Wave", "Chain Heal", "Water Shield", "Earth Shield",
                "Nature's Swiftness", "Mana Tide Totem", "Healing Stream Totem" },
            tip = "Maintain Water Shield. Use Riptide on the tank and Chain Heal when injured allies are close together.",
        },
    },
    WARLOCK = {
        utility = { "Fear", "Life Tap", "Drain Life", "Drain Soul", "Death Coil", "Health Funnel",
            "Summon Imp", "Summon Voidwalker", "Demon Skin", "Shoot" },
        {
            title = "Affliction · Sustained", spec = "Affliction", signals = { "Siphon Life", "Improved Corruption", "Nightfall" },
            core = { "Corruption", "Bane of Agony", "Curse of Agony", "Siphon Life", "Curse of the Elements",
                "Shadow Bolt", "Immolate", "Drain Life" },
            tip = "On long fights, apply your curse and damage over time, then fill with Shadow Bolt or drain to recover health.",
        },
        {
            title = "Demonology · Pet", spec = "Demonology", signals = { "Soul Link", "Demonic Sacrifice", "Fel Domination" },
            need = { "Summon Voidwalker", "Soul Link", "Summon Succubus" },
            core = { "Shadow Bolt", "Corruption", "Immolate", "Bane of Agony", "Soul Link", "Health Funnel",
                "Summon Voidwalker", "Summon Succubus", "Fel Domination" },
            tip = "Start with your demon ready and Soul Link active if trained. Let your pet establish threat, then apply DoTs and cast Shadow Bolt.",
        },
        {
            title = "Destruction · Direct damage", spec = "Destruction", signals = { "Conflagrate", "Ruin", "Improved Immolate" },
            need = { "Immolate" },
            core = { "Immolate", "Conflagrate", "Incinerate", "Shadow Bolt", "Shadowburn", "Curse of the Elements", "Rain of Fire" },
            tip = "On durable targets, apply Curse of the Elements and maintain Immolate. Use direct damage between refreshes.",
        },
    },
}

-- Only these spells may become macros. One per category per page; all are optional.
ns.macroRules = {
    attack = {
        ["Holy Strike"] = "HolyStrike", ["Sinister Strike"] = "Sinister", Mutilate = "Mutilate",
        ["Mortal Strike"] = "Mortal", Bloodthirst = "Bloodthirst", ["Heroic Strike"] = "Heroic",
        ["Shield Slam"] = "ShieldSlam", Stormstrike = "Stormstrike", ["Raptor Strike"] = "Raptor",
    },
    friendly = {
        ["Flash of Light"] = "FlashLight", ["Holy Light"] = "HolyLight", ["Flash Heal"] = "FlashHeal",
        ["Power Word: Shield"] = "Shield", ["Lesser Heal"] = "LesserHeal", Renew = "Renew",
        Rejuvenation = "Rejuv", ["Healing Touch"] = "Touch", Riptide = "Riptide",
        ["Lesser Healing Wave"] = "LesserWave", ["Healing Wave"] = "Wave",
    },
    hostile = {
        Counterspell = "Counter", Kick = "Kick", Pummel = "Pummel", Taunt = "Taunt",
        Fear = "Fear", ["Concussive Shot"] = "Concussive", ["Hammer of Justice"] = "Stun",
    },
}
