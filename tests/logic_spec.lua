-- Standalone Lua unit tests for Shadow Real.
-- Run: lua tests/logic_spec.lua

local root = (arg and arg[0] or ""):match("^(.*)tests[/\\]") or ""
local ns = {}

local function loadMod(relPath)
  local chunk, err = loadfile(root .. relPath)
  assert(chunk, "failed to load " .. relPath .. ": " .. tostring(err))
  chunk("ShadowReal", ns)
end

-- Syntax-check ALL Lua files in the addon (including UI & tracker files).
local allFiles = {
  "data/constants.lua",
  "data/rewards.lua",
  "data/dungeons.lua",
  "core/logic.lua",
  "core/tracker.lua",
  "ui/chrome.lua",
  "ui/alert.lua",
  "ui/window.lua",
  "ui/minimap.lua",
  "core/init.lua",
}
for i = 1, #allFiles do
  local chunk, err = loadfile(root .. allFiles[i])
  assert(chunk, "syntax error in " .. allFiles[i] .. ": " .. tostring(err))
end

-- Load pure data & logic modules into ns.
loadMod("data/constants.lua")
loadMod("data/rewards.lua")
loadMod("data/dungeons.lua")
loadMod("core/logic.lua")

local L = ns.Logic

-- 1. Reward catalog integrity (all 38 items from Wowhead Forever guide + crate).
assert(#ns.REWARDS == 38, "expected 38 reward items, got " .. tostring(#ns.REWARDS))
local seenItemIds = {}
local validCats = {}
for i = 1, #ns.REWARD_CATEGORIES do
  validCats[ns.REWARD_CATEGORIES[i].id] = true
end
for i = 1, #ns.REWARDS do
  local it = ns.REWARDS[i]
  assert(type(it.id) == "number" and not seenItemIds[it.id], "duplicate or invalid item id: " .. tostring(it.id))
  seenItemIds[it.id] = true
  assert(type(it.cost) == "number" and it.cost > 0, "invalid cost on " .. tostring(it.name))
  assert(validCats[it.category], "invalid category on " .. tostring(it.name))
  assert(type(it.icon) == "string" and it.icon ~= "", "missing icon on " .. tostring(it.name))
end

-- 2. Reward filtering & sorting.
local paladinFiltered = L.FilterRewards(ns.REWARDS, {
  category = "all", onlyMyClass = true, playerClass = "PALADIN", sort = "cost",
})
-- 1 crate + 4 trinkets + 4 cloaks + 4 rings + 2 paladin belts + 4 librams = 19
assert(#paladinFiltered == 19, "expected 19 paladin-usable items, got " .. tostring(#paladinFiltered))
assert(paladinFiltered[1].id == 272151 and paladinFiltered[1].cost == 5, "cheapest item first in cost sort")

local warlockBelts = L.FilterRewards(ns.REWARDS, {
  category = "belts", onlyMyClass = true, playerClass = "WARLOCK",
})
assert(#warlockBelts == 1 and warlockBelts[1].id == 272393, "warlock gets Magician's Cord")

local afford15 = L.FilterRewards(ns.REWARDS, { onlyAffordable = true, currentReals = 15 })
assert(#afford15 == 3, "15 reals affords crate + 2 cheap relics, got " .. tostring(#afford15))

local searchDrape = L.FilterRewards(ns.REWARDS, { search = "recovery" })
assert(#searchDrape == 1 and searchDrape[1].id == 272413, "search matches Drape of Recovery")

-- 3. Dungeon catalog integrity & totals.
assert(#ns.DUNGEONS == 12, "expected 12 endgame dungeons/wings, got " .. tostring(#ns.DUNGEONS))
for i = 1, #ns.DUNGEONS do
  local d = ns.DUNGEONS[i]
  local seenKeys = {}
  for j = 1, #d.bosses do
    local b = d.bosses[j]
    assert(not seenKeys[b.key], "duplicate boss key in " .. d.id .. ": " .. b.key)
    seenKeys[b.key] = true
    assert(b.category == "core" or b.category == "bonus" or b.category == "rare" or b.category == "excluded",
      "invalid category in " .. d.id .. ": " .. tostring(b.category))
  end
end

local st = ns.DUNGEON_BY_ID.sunken_temple
local stTot = L.ComputeDungeonTotals(st, {}, {}, 0)
assert(stTot.core == 5 and stTot.bonus == 1 and stTot.withBonus == 6, "Sunken Temple: 5 core + 1 bonus = 6")

local brd = ns.DUNGEON_BY_ID.blackrock_depths
local brdTot = L.ComputeDungeonTotals(brd, {}, {}, 0)
assert(brdTot.core == 9 and brdTot.bonus == 2 and brdTot.withBonus == 11 and brdTot.rareCount == 2,
  "BRD: 9 core (Thaurissan=2) + 2 bonus = 11, 2 rares")

local shapers = ns.DUNGEON_BY_ID.shapers_terrace
local shTot = L.ComputeDungeonTotals(shapers, {}, {}, 0)
assert(shTot.core == 6 and shTot.bonus == 4 and shTot.withBonus == 10 and shTot.rareCount == 1,
  "Shaper's Terrace: 6 core + 4 crystal bonus = 10, 1 rare")

local grand = L.ComputeGrandTotals(ns.DUNGEONS, {}, {}, 0)
assert(grand.core == 78 and grand.bonus == 11 and grand.withBonus == 89 and grand.rare == 0,
  "Grand totals mismatch: core=" .. grand.core .. " bonus=" .. grand.bonus .. " withBonus=" .. grand.withBonus)

-- 4. Shared instance-name & alias boss matching.
local d1, b1 = L.FindBoss(ns.DUNGEONS, "Stratholme", "Baron Rivendare")
assert(d1 and d1.id == "stratholme_undead" and b1.worth == 2, "Rivendare resolves to Strat Undead")

local d2, b2 = L.FindBoss(ns.DUNGEONS, "Stratholme", "Balnazzar")
assert(d2 and d2.id == "stratholme_living", "Balnazzar resolves to Strat Living")

local d3, b3 = L.FindBoss(ns.DUNGEONS, "Blackrock Spire", "General Drakkisath")
assert(d3 and d3.id == "upper_blackrock_spire" and b3.worth == 3, "Drakkisath resolves to UBRS (3x)")

local d4, b4 = L.FindBoss(ns.DUNGEONS, "Blackrock Spire", "Overlord Wyrmthalak")
assert(d4 and d4.id == "lower_blackrock_spire" and b4.worth == 3, "Wyrmthalak resolves to LBRS (3x)")

local d5, b5 = L.FindBoss(ns.DUNGEONS, "The Temple of Atal'Hakkar", "Jammal'an the Prophet")
assert(d5 and d5.id == "sunken_temple" and b5.key == "Jammal'an & Ogom", "ST alias resolves to shared pair")

-- 5. Daily reset boundary & dynamic learned worth.
local dayStart = L.GetDailyResetStart(100000, 3600) -- resets in 1h -> day started 23h ago
assert(dayStart == 100000 + 3600 - 86400, "daily reset calculation")

local charDB = { looted = {} }
local learned = {}
L.MarkBossLooted(charDB, "dire_maul_north", "King Gordok", 99000)
assert(L.IsBossLootedToday(charDB, "dire_maul_north", "King Gordok", dayStart) == true, "recent kill counts today")
assert(L.IsBossLootedToday(charDB, "dire_maul_north", "King Gordok", 99500) == false, "kill before reset cleared")

assert(L.LearnBossWorth(learned, "dire_maul_north", "King Gordok", 3) == true, "learns King Gordok = 3")
local dmnTot = L.ComputeDungeonTotals(ns.DUNGEON_BY_ID.dire_maul_north, charDB, learned, dayStart)
assert(dmnTot.core == 3 and dmnTot.lootedTotal == 3, "DMN dynamically updates to 3")

-- Learned rare boss worth contributes to withRares!
assert(L.LearnBossWorth(learned, "blackmaw_hold", "Mopes", 1) == true, "learns rare worth")
local bmTot = L.ComputeDungeonTotals(ns.DUNGEON_BY_ID.blackmaw_hold, {}, learned, dayStart)
assert(bmTot.core == 7 and bmTot.rare == 1 and bmTot.withRares == 8 and bmTot.hasLearnedRare == true,
  "learned rare updates withRares")

-- 6. Loot slot & chat message parsers.
local ok1, c1 = L.ParseRealFromLootSlot("|cff00ff00|Hcurrency:3469|h[Tarnished Undermine Real]|h|r", "Tarnished Undermine Real", 3)
assert(ok1 and c1 == 3, "currency link parses count 3")

local ok2, c2 = L.ParseRealFromLootSlot("|cff1eff00|Hitem:226404::::::::60:::::::|h[Tarnished Undermine Real]|h|r", "Tarnished Undermine Real", 2)
assert(ok2 and c2 == 2, "item link parses count 2")

local ok3, c3 = L.ParseRealFromLootSlot(nil, "3x Tarnished Undermine Real", 0)
assert(ok3 and c3 == 3, "fallback name parses count 3")

local ok4 = L.ParseRealFromLootSlot("|Hitem:12345|h[Linen Cloth]|h", "Linen Cloth", 2)
assert(ok4 == false, "non-real item rejected")

local ok5, c5 = L.ParseRealGainFromChatMessage("You receive currency: |Hcurrency:3469|h[Tarnished Undermine Real]|h|r x2.", true)
assert(ok5 and c5 == 2, "chat currency self gain x2")

local ok6 = L.ParseRealGainFromChatMessage("Tankpaladin receives loot: |Hitem:226404|h[Tarnished Undermine Real]|h.", false)
assert(ok6 == false, "party member loot line ignored")

local ok7, c7 = L.ParseRealGainFromChatMessage("You receive loot: |Hitem:226404|h[Tarnished Undermine Real]|h|rx3.", false)
assert(ok7 and c7 == 3, "self loot line x3 parsed")

-- 7. Alert state machine transitions.
local cfg = ns.CopyDefaults({}, ns.DEFAULTS)
local state = L.NewState()

-- Excluded mini-boss does not nag.
local ch = L.OnEncounterKilled(state, brd, brd.bosses[13], "High Interrogator Gerstahn", true, false, false, {}, cfg, 10)
assert(ch == false and state.pendingBoss == nil, "excluded boss does not trigger pending alert")

-- Core boss triggers pending alert after grace delay.
local drakk = ns.DUNGEON_BY_ID.upper_blackrock_spire.bosses[4]
local ubrs = ns.DUNGEON_BY_ID.upper_blackrock_spire
ch = L.OnEncounterKilled(state, ubrs, drakk, "General Drakkisath", true, false, false, {}, cfg, 10)
assert(ch == true and state.pendingBoss ~= nil and state.active == nil, "pending waits grace delay")
L.Tick(state, cfg, 10.5)
assert(state.active == nil, "still inside grace delay")
local tickChanged, tickSound = L.Tick(state, cfg, 11.1)
assert(tickChanged and tickSound == "alert" and state.active.kind == "boss_pending", "boss_pending fires after grace")

-- Already-looted boss does not nag.
local state2 = L.NewState()
ch = L.OnEncounterKilled(state2, ubrs, drakk, "General Drakkisath", true, true, false, {}, cfg, 10)
assert(ch == false and state2.pendingBoss == nil, "already looted boss skipped")

-- Opening loot with Real immediately shows in_loot and cancels boss_pending.
local opened, oSound = L.OnLootOpened(state, { { slot = 2, count = 3 } }, { dungeonId = "upper_blackrock_spire", bossKey = "General Drakkisath", bossName = "General Drakkisath" }, cfg, 12)
assert(opened and oSound == "alert" and state.active.kind == "in_loot" and state.active.count == 3, "in_loot replaces boss_pending")

-- Closing loot WITHOUT clearing slot triggers left_on_corpse after verify grace.
L.OnLootClosed(state, cfg, 13)
assert(state.closeVerify ~= nil, "closeVerify armed")
local lcChanged, lcSound = L.Tick(state, cfg, 13.5)
assert(lcChanged and lcSound == "urgent" and state.active.kind == "left_on_corpse", "left_on_corpse fires urgently")

-- Looting clears alert, matches boss, and triggers looted_toast.
local gChanged, gSound, mDung, mBoss = L.OnRealGained(state, 3, 120, 165, cfg, 15)
assert(gChanged and gSound == "looted" and mDung == "upper_blackrock_spire" and mBoss == "General Drakkisath", "OnRealGained matches boss")
assert(state.active.kind == "looted_toast" and state.active.title == "+3 Reals Looted!", "toast text")
L.Tick(state, cfg, 19.0)
assert(state.active == nil, "toast expires cleanly")

-- Clearing loot slot prevents false left_on_corpse.
L.OnLootOpened(state, { { slot = 1, count = 1 } }, nil, cfg, 30)
L.OnLootSlotCleared(state, 1, 30.1)
L.OnLootClosed(state, cfg, 30.2)
assert(state.closeVerify == nil and state.active == nil, "cleared slot prevents false left_on_corpse")

-- At cap warns immediately on boss kill.
ch, gSound = L.OnEncounterKilled(state, ubrs, drakk, "General Drakkisath", true, false, true, {}, cfg, 40)
assert(ch and gSound == "warning" and state.active.kind == "at_cap", "at cap warns on kill")

-- Zoning out clears sticky dungeon alert.
assert(L.OnZoneChanged(state, false, cfg) == true and state.active == nil, "zone out clears sticky alert")

-- 8. Secret-value safety check.
local secretSentinel = {}
_G.issecretvalue = function(v)
  return v == secretSentinel
end
assert(ns.IsSecret(secretSentinel) == true, "IsSecret detects secret")
assert(ns.SafeNumber(secretSentinel) == nil, "SafeNumber returns nil for secret")
assert(ns.SafeString(secretSentinel) == nil, "SafeString returns nil for secret")
assert(ns.FormatDuration(secretSentinel) == "—", "FormatDuration handles secret safely")
_G.issecretvalue = nil

print("logic_spec OK — all 8 suites passed (38 rewards, 12 dungeons, core=" .. grand.core .. ", withBonus=" .. grand.withBonus .. ")")
