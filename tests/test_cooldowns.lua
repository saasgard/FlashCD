-- Telling real cooldowns from lockouts, odd spell names, learned and form cooldowns

SPELLBOOK[#SPELLBOOK + 1] = { spellID = 4, name = "Faerie Fire (Feral)" }
BASE_CD[4] = 6000
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 5, name = "Faerie Fire" }       -- cooldown not reported
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 7, name = "Demoralizing Roar" } -- replaced in a form
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 9, name = "Maul" }              -- no cooldown at first
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 11, name = "Wrath" }            -- no cooldown
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 12, name = "Thorns" }           -- no cooldown
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 13, name = "Rejuvenation" }     -- no cooldown
-- three versions sharing one 15 s cooldown, reported by the game
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 21, name = "Feral Charge" }
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 22, name = "Feral Charge - Bear" }
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 23, name = "Feral Charge - Cat" }
BASE_CD[21], BASE_CD[22], BASE_CD[23] = 15000, 15000, 15000
-- two versions sharing a cooldown the game doesn't report
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 31, name = "Pounce" }
SPELLBOOK[#SPELLBOOK + 1] = { spellID = 32, name = "Pounce - Prowl" }
local db = LoadAddon()
local fl = RecordFlashes()
FlashCD.TrackKey("Growl")

-- wand / ranged lockouts: short, look like cooldowns
for _ = 1, 4 do
    CooldownFor("Barkskin", 2.5)
    CooldownFor("Growl", 2.5)
end
check(#fl == 0, "wand lockouts (2.5 s) don't flash")
CooldownFor("Growl", 8)
check(fl[#fl] == "Growl", "an 8 s cooldown with no base cooldown flashes")
local n = #fl
CooldownFor("Barkskin", 20)
check(#fl == n, "less than half the base cooldown counts as a lockout")

-- a name with brackets: looked up by spellbook ID
check(db.spells["Faerie Fire (Feral)"] ~= nil, "Faerie Fire (Feral) is auto-tracked")
CooldownFor("Faerie Fire (Feral)", 6)
check(fl[#fl] == "Faerie Fire (Feral)", "Faerie Fire (Feral) flashes")

-- a cooldown the game doesn't report: learned by watching
check(db.spells["Faerie Fire"] == nil, "Faerie Fire (no reported cooldown) isn't tracked at first")
CooldownFor("Faerie Fire", 2.5)
check(db.learnedCD["Faerie Fire"] == nil, "a lockout isn't learned as a cooldown")
CooldownFor("Faerie Fire", 6)
check(db.learnedCD["Faerie Fire"] == 6, "a 6 s cooldown is learned")
check(db.spells["Faerie Fire"] ~= nil, "... and the spell is tracked")
FlashCD.UntrackKey("Faerie Fire")
db.learnedCD["Faerie Fire"] = nil
FlashCD.AutoTrack()
CooldownFor("Faerie Fire", 6)
check(db.spells["Faerie Fire"] == nil, "an unticked spell isn't tracked again")
check(db.learnedCD["Faerie Fire"] == 6, "... but its cooldown is still learned")

-- an interrupt locks the Nature school: all its spells "cool down" together
ACTIVE[SpellID("Wrath")], ACTIVE[SpellID("Thorns")], ACTIVE[SpellID("Rejuvenation")] = true, true, true
fire("SPELL_UPDATE_COOLDOWN")
Advance(6)
ACTIVE[SpellID("Wrath")], ACTIVE[SpellID("Thorns")], ACTIVE[SpellID("Rejuvenation")] = false, false, false
fire("SPELL_UPDATE_COOLDOWN")
Advance(0.3)
check(db.spells["Wrath"] == nil and db.spells["Thorns"] == nil and db.spells["Rejuvenation"] == nil,
    "a school lockout doesn't track the locked spells")
check(db.learnedCD["Wrath"] == nil, "... nor learn a cooldown for them")
CooldownFor("Wrath", 6)
check(db.spells["Wrath"] ~= nil, "a cooldown on one spell alone is still learned afterwards")

-- one cast, several spells on the same cooldown
local function Together(names, seconds, castID)
    if castID then fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", castID) end
    for _, n in ipairs(names) do ACTIVE[SpellID(n)] = true end
    fire("SPELL_UPDATE_COOLDOWN")
    Advance(seconds)
    for _, n in ipairs(names) do ACTIVE[SpellID(n)] = false end
    fire("SPELL_UPDATE_COOLDOWN")
    Advance(0.3)
end
local charges = { "Feral Charge", "Feral Charge - Bear", "Feral Charge - Cat" }
check(db.spells["Feral Charge - Bear"] ~= nil and db.spells["Feral Charge - Cat"] ~= nil, "all Feral Charge versions are tracked")
n = #fl
Together(charges, 15, 23)
check(#fl == n + 1, "a shared cooldown flashes once, not once per spell")
check(fl[#fl] == "Feral Charge - Cat", "... and it's the one you cast")
n = #fl
Together(charges, 15)
check(#fl == n + 1, "a shared cooldown flashes once also when the cast wasn't seen")

Together({ "Pounce", "Pounce - Prowl" }, 10, 32)
check(db.spells["Pounce - Prowl"] ~= nil, "a shared cooldown found after your cast is learned and tracked")
check(db.spells["Pounce"] == nil, "... only for the spell you cast")
check(db.learnedCD["Pounce"] == 10, "... the other one gets the learned cooldown too")

-- a form version of a spell with its own cooldown
check(db.spells["Demoralizing Roar"] == nil, "a spell without a cooldown isn't tracked out of form")
OVERRIDES[7] = 8
BASE_CD[8] = 10000
EXTRA_NAMES = { [8] = "Demoralizing Roar" }
FORM = 1
fire("UPDATE_SHAPESHIFT_FORM")
check(db.spells["Demoralizing Roar"] ~= nil, "shifting shows the form version's cooldown: tracked")
check(db.overrides["Demoralizing Roar"] == 8, "the form version is remembered")
OVERRIDES[7], FORM = nil, 0
fire("UPDATE_SHAPESHIFT_FORM")
check(FlashCD.SpellRef("Demoralizing Roar") == 8, "out of form it still checks the form version")

-- skipped for no cooldown, gets one later
check(db.skippedNoCD["Maul"] == true, "a spell skipped for having no cooldown is noted")
BASE_CD[9] = 12000
fire("SPELLS_CHANGED")
check(db.spells["Maul"] ~= nil, "it is tracked once the spellbook shows a cooldown")
