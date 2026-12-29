--[[
  Purpose: Addon constants, vendor metadata, default SavedVariables schemas,
           and secret-safe utility helpers for Shadow Real.
  Deps: none
  Public: ns.ADDON_NAME, ns.VERSION, ns.REAL_*, ns.DEFAULTS, ns.CHAR_DEFAULTS,
          ns.CopyDefaults, ns.IsSecret, ns.SafeNumber, ns.SafeString,
          ns.FormatDuration, ns.ClassLabel, ns.CLASS_ORDER
]]

local addonName, ns = ...
ns = ns or {}

ns.ADDON_NAME = addonName or "ShadowReal"
ns.DISPLAY_NAME = "Shadow Real"
ns.VERSION = "0.1.0"

ns.REAL_CURRENCY_ID = 3469
ns.REAL_ITEM_ID = 226404
ns.REAL_FALLBACK_CAP = 165
ns.REAL_ITEM_MAX_COUNT = 250
ns.REAL_NEAR_CAP_MARGIN = 15
ns.REAL_ICON = "Interface\\Icons\\INV_Misc_Coin_16"
ns.REAL_NAME = "Tarnished Undermine Real"
ns.GUIDE_URL = "wowhead.com/forever/guide/currency/tarnished-undermine-real-overview"

ns.REAL_VENDOR = {
  npcID = 227853,
  name = "Pix Xizzix",
  zone = "Booty Bay, Stranglethorn Vale",
  mapID = 1434,
  x = 0.284,
  y = 0.758,
  wayText = "/way 28.4 75.8",
}

ns.SHADOW_TEXTURE = "Interface\\AddOns\\ShadowReal\\media\\outer_shadow"
ns.FONT_FILE = "Interface\\AddOns\\ShadowReal\\media\\AtkinsonHyperlegibleNext-Regular.ttf"

ns.CLASS_LABELS = {
  WARRIOR = "Warrior",
  PALADIN = "Paladin",
  HUNTER = "Hunter",
  ROGUE = "Rogue",
  PRIEST = "Priest",
  SHAMAN = "Shaman",
  MAGE = "Mage",
  WARLOCK = "Warlock",
  DRUID = "Druid",
}

ns.CLASS_ORDER = {
  "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
  "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

ns.DEFAULTS = {
  enabled = true,
  alertInLoot = true,
  alertLeftOnCorpse = true,
  alertBossPending = true,
  bossGraceSeconds = 1.0,
  lootCloseGraceSeconds = 0.35,
  showLootedToast = true,
  toastSeconds = 3.5,
  warnAtCap = true,
  clearOnZoneOut = true,
  alertScale = 1.0,
  alertPoint = "TOP",
  alertRelPoint = "TOP",
  alertX = 0,
  alertY = -140,
  sound = {
    enabled = true,
    channel = "SFX",
  },
  minimap = {
    show = true,
    angle = 215,
  },
  ui = {
    lastTab = "rewards",
    onlyMyClass = false,
    onlyAffordable = false,
    rewardCategory = "all",
    rewardSort = "category",
    includeBonus = true,
    includeRares = true,
    hideCompleted = false,
    selectedDungeon = "blackrock_depths",
    showExcluded = false,
  },
  learnedBossWorth = {},
  itemCache = {},
}

ns.CHAR_DEFAULTS = {
  looted = {},
  lastRealCount = nil,
  seenReals = false,
}

function ns.IsSecret(value)
  return type(issecretvalue) == "function" and issecretvalue(value) == true
end

function ns.SafeNumber(value)
  if ns.IsSecret(value) then
    return nil
  end
  if type(value) == "number" then
    return value
  end
  return tonumber(value)
end

function ns.SafeString(value)
  if ns.IsSecret(value) then
    return nil
  end
  if type(value) == "string" then
    return value
  end
  return nil
end

function ns.CopyDefaults(dst, src)
  if type(dst) ~= "table" then
    dst = {}
  end
  if type(src) ~= "table" then
    return dst
  end
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then
        dst[k] = {}
      end
      ns.CopyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
  return dst
end

function ns.FormatDuration(seconds)
  seconds = ns.SafeNumber(seconds)
  if not seconds or seconds < 0 then
    return "—"
  end
  local total = math.floor(seconds)
  local hours = math.floor(total / 3600)
  local mins = math.floor((total % 3600) / 60)
  local secs = total % 60
  if hours > 0 then
    return string.format("%dh %dm", hours, mins)
  elseif mins > 0 then
    return string.format("%dm %ds", mins, secs)
  else
    return string.format("%ds", secs)
  end
end

function ns.FormatClassList(classes)
  if not classes or #classes == 0 then
    return nil
  end
  local names = {}
  for i = 1, #classes do
    local token = classes[i]
    names[#names + 1] = ns.CLASS_LABELS[token] or token
  end
  return table.concat(names, ", ")
end
