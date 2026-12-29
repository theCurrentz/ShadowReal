--[[
  Purpose: Tarnished Undermine Real vendor reward catalog sold by Pix Xizzix
           in Booty Bay (NPC 227853, /way 28.4 75.8).
  Source: https://www.wowhead.com/forever/guide/currency/tarnished-undermine-real-overview
  Public: ns.REWARD_CATEGORIES, ns.REWARDS
]]

local addonName, ns = ...
ns = ns or {}

ns.REWARD_CATEGORIES = {
  { id = "all",      label = "All" },
  { id = "crates",   label = "Crates" },
  { id = "trinkets", label = "Trinkets" },
  { id = "cloaks",   label = "Cloaks" },
  { id = "rings",    label = "Rings" },
  { id = "belts",    label = "Belts" },
  { id = "relics",   label = "Relics" },
}

-- Quality: 2 = Uncommon, 3 = Rare, 4 = Epic
ns.REWARDS = {
  -- Supply Crate (Booty Bay exchange for herbs, mats, gold)
  {
    id = 272151, name = "Damaged Undermine Supply Crate", cost = 5,
    category = "crates", slot = "Container", subType = "Supply Crate",
    ilvl = 60, reqLevel = 1, quality = 2,
    icon = "Interface\\Icons\\inv_crate_03",
    note = "Random herbs, reagents & trade goods",
  },

  -- Trinkets (125 Reals, iLvl 65)
  {
    id = 272437, name = "Adaptive Combat Assistant", cost = 125,
    category = "trinkets", slot = "Trinket", subType = "Trinket",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_engineering_90_lightningbox",
  },
  {
    id = 272440, name = "Defender's Grip Stabilizer", cost = 125,
    category = "trinkets", slot = "Trinket", subType = "Trinket",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\ui_profession_engineering",
  },
  {
    id = 272439, name = "Serenity Field", cost = 125,
    category = "trinkets", slot = "Trinket", subType = "Trinket",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_enggizmos_36",
  },
  {
    id = 272438, name = "Weakness Analyzer", cost = 125,
    category = "trinkets", slot = "Trinket", subType = "Trinket",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_blizzcon09_graphicscard",
  },

  -- Cloaks (75 Reals, iLvl 65)
  {
    id = 272411, name = "Arcanoweave Cloak", cost = 75,
    category = "cloaks", slot = "Back", subType = "Cloak",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_cape_05",
  },
  {
    id = 272413, name = "Drape of Recovery", cost = 75,
    category = "cloaks", slot = "Back", subType = "Cloak",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_cape_06",
  },
  {
    id = 272414, name = "Howler's Furs", cost = 75,
    category = "cloaks", slot = "Back", subType = "Cloak",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_cape_10",
  },
  {
    id = 272415, name = "Stalwart Cloak", cost = 75,
    category = "cloaks", slot = "Back", subType = "Cloak",
    ilvl = 65, reqLevel = 60, quality = 3,
    icon = "Interface\\Icons\\inv_misc_cape_16",
  },

  -- Rings (75 Reals, iLvl 65, Unique)
  {
    id = 272407, name = "Blessed Band of Light", cost = 75,
    category = "rings", slot = "Finger", subType = "Ring",
    ilvl = 65, reqLevel = 60, quality = 3, unique = true,
    icon = "Interface\\Icons\\inv_jewelry_ring_60",
  },
  {
    id = 272406, name = "Channeler's Ring", cost = 75,
    category = "rings", slot = "Finger", subType = "Ring",
    ilvl = 65, reqLevel = 60, quality = 3, unique = true,
    icon = "Interface\\Icons\\inv_jewelry_ring_24",
  },
  {
    id = 272408, name = "Cutthroat's Signet", cost = 75,
    category = "rings", slot = "Finger", subType = "Ring",
    ilvl = 65, reqLevel = 60, quality = 3, unique = true,
    icon = "Interface\\Icons\\inv_jewelry_ring_01",
  },
  {
    id = 272409, name = "Ring of Awareness", cost = 75,
    category = "rings", slot = "Finger", subType = "Ring",
    ilvl = 65, reqLevel = 60, quality = 3, unique = true,
    icon = "Interface\\Icons\\inv_jewelry_ring_01",
  },

  -- Epic Belts (100 Reals, iLvl 60)
  {
    id = 272393, name = "Magician's Cord", cost = 100,
    category = "belts", slot = "Waist", subType = "Cloth",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "MAGE", "PRIEST", "WARLOCK" },
    icon = "Interface\\Icons\\inv_belt_43a",
  },
  {
    id = 272394, name = "Penitent's Cinch", cost = 100,
    category = "belts", slot = "Waist", subType = "Cloth",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "PRIEST" },
    icon = "Interface\\Icons\\inv_belt_37b",
  },
  {
    id = 272395, name = "Assassin's Waistguard", cost = 100,
    category = "belts", slot = "Waist", subType = "Leather",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "ROGUE" },
    icon = "Interface\\Icons\\inv_belt_26",
  },
  {
    id = 272398, name = "Caretaker's Cord", cost = 100,
    category = "belts", slot = "Waist", subType = "Leather",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\inv_belt_05",
  },
  {
    id = 272401, name = "Elunite Cord", cost = 100,
    category = "belts", slot = "Waist", subType = "Leather",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\inv_belt_15",
  },
  {
    id = 272396, name = "Shifter's Belt", cost = 100,
    category = "belts", slot = "Waist", subType = "Leather",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\inv_belt_16",
  },
  {
    id = 272402, name = "Prophet's Waistcord", cost = 100,
    category = "belts", slot = "Waist", subType = "Mail",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\inv_belt_43",
  },
  {
    id = 272397, name = "Ranger's Belt", cost = 100,
    category = "belts", slot = "Waist", subType = "Mail",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "HUNTER" },
    icon = "Interface\\Icons\\inv_belt_25",
  },
  {
    id = 272399, name = "Stormseeker's Girdle", cost = 100,
    category = "belts", slot = "Waist", subType = "Mail",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\inv_belt_33",
  },
  {
    id = 272410, name = "Windseeker's Belt", cost = 100,
    category = "belts", slot = "Waist", subType = "Mail",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\inv_belt_16",
  },
  {
    id = 272405, name = "Redeemer's Waistcord", cost = 100,
    category = "belts", slot = "Waist", subType = "Plate",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_belt_11",
  },
  {
    id = 272403, name = "Valiant's Waistguard", cost = 100,
    category = "belts", slot = "Waist", subType = "Plate",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "WARRIOR" },
    icon = "Interface\\Icons\\inv_belt_33",
  },
  {
    id = 272404, name = "Vindicator's Belt", cost = 100,
    category = "belts", slot = "Waist", subType = "Plate",
    ilvl = 60, reqLevel = 60, quality = 4,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_belt_07",
  },

  -- Relics: Idols (Druid, 50 Reals)
  {
    id = 272428, name = "Enraged Idol", cost = 50,
    category = "relics", slot = "Relic", subType = "Idol",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\talentspec_druid_feral_bear",
  },
  {
    id = 272427, name = "Howling Idol", cost = 50,
    category = "relics", slot = "Relic", subType = "Idol",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\inv_relics_idolofferocity",
  },
  {
    id = 272429, name = "Idol of Synthesis", cost = 50,
    category = "relics", slot = "Relic", subType = "Idol",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\inv_elemental_primal_life",
  },
  {
    id = 272430, name = "Swarming Idol", cost = 50,
    category = "relics", slot = "Relic", subType = "Idol",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "DRUID" },
    icon = "Interface\\Icons\\trade_archaeology_insect-in-amber",
  },

  -- Relics: Librams (Paladin, 15 / 50 Reals)
  {
    id = 228175, name = "Libram of Holy Alacrity", cost = 15,
    category = "relics", slot = "Relic", subType = "Libram",
    ilvl = 60, reqLevel = 55, quality = 3,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_relics_libramofhope",
  },
  {
    id = 272436, name = "Libram of Economy", cost = 50,
    category = "relics", slot = "Relic", subType = "Libram",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_misc_book_11",
  },
  {
    id = 272435, name = "Libram of Law", cost = 50,
    category = "relics", slot = "Relic", subType = "Libram",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_misc_book_04",
  },
  {
    id = 272434, name = "Sentinel's Libram", cost = 50,
    category = "relics", slot = "Relic", subType = "Libram",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "PALADIN" },
    icon = "Interface\\Icons\\inv_misc_book_12",
  },

  -- Relics: Totems (Shaman, 15 / 50 Reals)
  {
    id = 228176, name = "Totem of Thunder", cost = 15,
    category = "relics", slot = "Relic", subType = "Totem",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\inv_relics_totemofrebirth",
  },
  {
    id = 272433, name = "Burning Totem", cost = 50,
    category = "relics", slot = "Relic", subType = "Totem",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\spell_fire_totemofwrath",
  },
  {
    id = 272431, name = "Tidal Totem", cost = 50,
    category = "relics", slot = "Relic", subType = "Totem",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\ability_shaman_manatidetotem",
  },
  {
    id = 272432, name = "Totem of the Maelstrom", cost = 50,
    category = "relics", slot = "Relic", subType = "Totem",
    ilvl = 65, reqLevel = 60, quality = 3,
    classes = { "SHAMAN" },
    icon = "Interface\\Icons\\spell_shaman_stormtotem",
  },
}
