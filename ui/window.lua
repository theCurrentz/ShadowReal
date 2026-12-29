--[[
  Purpose: Main /sreal window with ShadowUI dark chrome, persistent header
           balance & reset timer, Pix Xizzix Booty Bay waypoint button, and
           three tabs: Rewards catalog, Real-focused Dungeon Journal (with &
           without bonus bosses and rares), and Alerts & Options. Also
           registers a Blizzard Settings panel launcher.
  Deps: ns.Chrome, ns.REWARD_CATEGORIES, ns.REWARDS, ns.DUNGEONS,
        ns.DUNGEON_BY_ID, ns.REAL_VENDOR, ns.GUIDE_URL, ns.Logic, ns.Tracker,
        ns.Alert, ns.Minimap, ns.GetDB, ns.GetCharDB, ns.StartPreview,
        ns.ResetSettings, ns.ResetToday, ns.Print
  Public: ns.Window.Init(db), ns.Window.Toggle(), ns.Window.ShowTab(tab),
          ns.Window.Refresh(), ns.Window.IsShown()
]]

local addonName, ns = ...
ns = ns or {}

local Window = {}
ns.Window = Window

local WIN_W = 840
local WIN_H = 592

local win = nil
local currentTab = "rewards"
local tabButtons = {}
local tabPanels = {}

-- Dynamic UI widget handles
local headerBalanceText = nil
local headerBalanceBar = nil
local headerResetText = nil
local tabRightSummary = nil

-- Rewards tab handles
local rewardCatPills = {}
local rewardMyClassBtn = nil
local rewardAffordBtn = nil
local rewardSortBtn = nil
local rewardSearchBox = nil
local rewardScroll = nil
local rewardContent = nil
local rewardRows = {}
local searchText = ""

-- Dungeons tab handles
local djGrandText = nil
local djBonusBtn = nil
local djRareBtn = nil
local djHideDoneBtn = nil
local djListScroll = nil
local djListContent = nil
local djCards = {}
local djDetailHeader = nil
local djDetailTitle = nil
local djDetailMeta = nil
local djDetailStats = nil
local djDetailNote = nil
local djDetailScroll = nil
local djDetailContent = nil
local djBossRows = {}
local djSectionHeaders = {}
local djExcludedToggle = nil

-- Options tab handles
local optRefreshers = {}

local function formatItemMeta(item)
  local parts = {}
  if item.slot then parts[#parts + 1] = item.slot end
  if item.subType and item.subType ~= item.slot then parts[#parts + 1] = item.subType end
  if item.unique then parts[#parts + 1] = "Unique" end
  local classText = ns.FormatClassList(item.classes)
  if classText then parts[#parts + 1] = classText end
  if item.note then parts[#parts + 1] = item.note end
  return table.concat(parts, " • ")
end

local function makeScrollFrame(parent, w, h)
  local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  sf:SetSize(w, h)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(w - 24, 1)
  sf:SetScrollChild(content)
  if sf.ScrollBar then
    sf.ScrollBar:SetAlpha(0.75)
  end
  return sf, content
end

local function makeHeader(frame)
  local C = ns.Chrome
  local header = CreateFrame("Frame", nil, frame)
  header:SetHeight(68)
  header:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -12)
  header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -12)
  C.Box(header, C.BG_PANEL, C.BORDER, 1)

  local coin = C.CoinTexture(header, 40, "OVERLAY")
  coin:SetPoint("LEFT", header, "LEFT", 14, 0)

  local title = C.Text(header, 17, "Shadow Real", C.GOLD, "OUTLINE")
  title:SetPoint("TOPLEFT", coin, "TOPRIGHT", 12, -4)

  local subtitle = C.Text(header, 10, "Tarnished Undermine Real Tracker • WoW Forever", C.TEXT_MUTED)
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

  -- Close button
  local closeBtn = C.Button(header, "×", 24, 24, function() frame:Hide() end, 14)
  closeBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -10, -10)

  -- Vendor waypoint button
  local vendorBtn = C.Button(header, "Pix Xizzix Pin", 98, 24, function()
    ns.Tracker.SetVendorWaypoint(ns.Print)
  end, 11)
  vendorBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
  vendorBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(ns.REAL_VENDOR.name, 1, 0.82, 0.25)
    GameTooltip:AddLine(ns.REAL_VENDOR.zone .. " (" .. ns.REAL_VENDOR.wayText .. ")", 1, 1, 1)
    GameTooltip:AddLine("Click to place a map waypoint.", 0.65, 0.65, 0.65)
    GameTooltip:Show()
  end)
  vendorBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Live balance card
  local balCard = CreateFrame("Frame", nil, header)
  balCard:SetSize(224, 46)
  balCard:SetPoint("RIGHT", vendorBtn, "LEFT", -12, 0)
  C.Box(balCard, { 0.055, 0.055, 0.065, 0.96 }, C.BORDER_GOLD, 1)

  local balCoin = C.CoinTexture(balCard, 18, "OVERLAY")
  balCoin:SetPoint("TOPLEFT", balCard, "TOPLEFT", 10, -7)

  headerBalanceText = C.Text(balCard, 13, "0 / 165", C.GOLD, "OUTLINE")
  headerBalanceText:SetPoint("LEFT", balCoin, "RIGHT", 6, 0)

  headerResetText = C.Text(balCard, 10, "Reset: —", C.TEXT_MUTED)
  headerResetText:SetPoint("RIGHT", balCard, "RIGHT", -10, 8)

  headerBalanceBar = C.Bar(balCard, 204, 7, C.GOLD)
  headerBalanceBar:SetPoint("BOTTOMLEFT", balCard, "BOTTOMLEFT", 10, 8)
end

local function makeTabs(frame)
  local C = ns.Chrome
  local strip = CreateFrame("Frame", nil, frame)
  strip:SetHeight(30)
  strip:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -88)
  strip:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -88)

  local defs = {
    { id = "rewards",  label = "Rewards Shop",    w = 122 },
    { id = "dungeons", label = "Dungeon Journal", w = 136 },
    { id = "options",  label = "Alerts & Options", w = 136 },
  }
  local x = 0
  for i = 1, #defs do
    local d = defs[i]
    local btn = C.Pill(strip, d.label, d.w, 28, function()
      Window.ShowTab(d.id)
    end)
    btn:SetPoint("LEFT", strip, "LEFT", x, 0)
    tabButtons[d.id] = btn
    x = x + d.w + 6
  end

  tabRightSummary = C.Text(strip, 11, "", C.TEXT_MUTED)
  tabRightSummary:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
end

-- =========================================================================
-- Tab 1: Rewards Catalog
-- =========================================================================

local function buildRewardsTab(parent)
  local C = ns.Chrome
  local panel = CreateFrame("Frame", nil, parent)
  panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -124)
  panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)
  C.Box(panel, C.BG_PANEL, C.BORDER, 1)
  tabPanels.rewards = panel

  -- Filter row 1: Categories
  local catX = 10
  for i = 1, #ns.REWARD_CATEGORIES do
    local c = ns.REWARD_CATEGORIES[i]
    local w = (c.id == "all") and 42 or 68
    local pill = C.Pill(panel, c.label, w, 22, function()
      ns.GetDB().ui.rewardCategory = c.id
      Window.RefreshRewards()
    end)
    pill:SetPoint("TOPLEFT", panel, "TOPLEFT", catX, -10)
    rewardCatPills[c.id] = pill
    catX = catX + w + 4
  end

  -- Right side of filter row 1: Search box
  local searchBg = CreateFrame("Frame", nil, panel)
  searchBg:SetSize(200, 22)
  searchBg:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -10)
  C.Box(searchBg, { 0.04, 0.04, 0.05, 1 }, C.BORDER, 1)
  local eb = CreateFrame("EditBox", nil, searchBg)
  eb:SetPoint("TOPLEFT", searchBg, "TOPLEFT", 6, -2)
  eb:SetPoint("BOTTOMRIGHT", searchBg, "BOTTOMRIGHT", -6, 2)
  eb:SetAutoFocus(false)
  C.Font(eb, 11)
  eb:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1)
  local ph = C.Text(searchBg, 10, "Search item, slot, class...", C.TEXT_MUTED)
  ph:SetPoint("LEFT", searchBg, "LEFT", 6, 0)
  eb:SetScript("OnTextChanged", function(self)
    searchText = self:GetText() or ""
    ph:SetShown(searchText == "")
    Window.RefreshRewards()
  end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  rewardSearchBox = eb

  -- Filter row 2: Class / Affordable / Sort
  rewardMyClassBtn = C.Pill(panel, "My Class Only", 104, 22, function()
    local ui = ns.GetDB().ui
    ui.onlyMyClass = not ui.onlyMyClass
    Window.RefreshRewards()
  end)
  rewardMyClassBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -38)

  rewardAffordBtn = C.Pill(panel, "Can Afford", 88, 22, function()
    local ui = ns.GetDB().ui
    ui.onlyAffordable = not ui.onlyAffordable
    Window.RefreshRewards()
  end)
  rewardAffordBtn:SetPoint("LEFT", rewardMyClassBtn, "RIGHT", 6, 0)

  rewardSortBtn = C.Button(panel, "Sort: Category", 112, 22, function()
    local ui = ns.GetDB().ui
    if ui.rewardSort == "category" then
      ui.rewardSort = "cost"
    elseif ui.rewardSort == "cost" then
      ui.rewardSort = "cost_desc"
    else
      ui.rewardSort = "category"
    end
    Window.RefreshRewards()
  end, 11)
  rewardSortBtn:SetPoint("LEFT", rewardAffordBtn, "RIGHT", 6, 0)

  local hint = C.Text(panel, 10, "Hover for tooltip • Shift-click to link in chat", C.TEXT_MUTED)
  hint:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -43)

  -- Column headers
  local colBar = CreateFrame("Frame", nil, panel)
  colBar:SetHeight(22)
  colBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -68)
  colBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -32, -68)
  C.Box(colBar, { 0.055, 0.055, 0.065, 0.95 }, C.BORDER, 1)

  local chItem = C.Text(colBar, 10, "ITEM", C.TEXT_MUTED)
  chItem:SetPoint("LEFT", colBar, "LEFT", 42, 0)
  local chIlvl = C.Text(colBar, 10, "ILVL", C.TEXT_MUTED)
  chIlvl:SetPoint("RIGHT", colBar, "RIGHT", -132, 0)
  local chCost = C.Text(colBar, 10, "COST", C.TEXT_MUTED)
  chCost:SetPoint("RIGHT", colBar, "RIGHT", -14, 0)

  rewardScroll, rewardContent = makeScrollFrame(panel, WIN_W - 44, WIN_H - 252)
  rewardScroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -94)

  local footer = C.Text(panel, 10,
    "Vendor: " .. ns.REAL_VENDOR.name .. " — " .. ns.REAL_VENDOR.zone .. " (" .. ns.REAL_VENDOR.wayText .. ")  •  Source: " .. ns.GUIDE_URL,
    C.TEXT_MUTED)
  footer:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 8)
end

local function getOrCreateRewardRow(idx)
  local row = rewardRows[idx]
  if row then
    return row
  end
  local C = ns.Chrome
  row = CreateFrame("Button", nil, rewardContent)
  row:SetHeight(40)
  row:SetPoint("RIGHT", rewardContent, "RIGHT", 0, 0)
  C.Box(row, (idx % 2 == 0) and C.BG_ROW_ALT or C.BG_ROW, { 0.16, 0.16, 0.18, 0.85 }, 1)

  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(row)
  hl:SetColorTexture(1.0, 0.82, 0.34, 0.10)

  local iconFrame = CreateFrame("Frame", nil, row)
  iconFrame:SetSize(30, 30)
  iconFrame:SetPoint("LEFT", row, "LEFT", 6, 0)
  C.Box(iconFrame, { 0.02, 0.02, 0.02, 1 }, C.BORDER, 1)
  local icon = iconFrame:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 1, -1)
  icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -1, 1)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.iconFrame = iconFrame
  row.icon = icon

  local name = C.Text(row, 12, "", C.TEXT)
  name:SetPoint("TOPLEFT", iconFrame, "TOPRIGHT", 10, -1)
  name:SetPoint("RIGHT", row, "RIGHT", -176, 0)
  name:SetJustifyH("LEFT")
  row.name = name

  local meta = C.Text(row, 10, "", C.TEXT_MUTED)
  meta:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
  meta:SetPoint("RIGHT", row, "RIGHT", -176, 0)
  meta:SetJustifyH("LEFT")
  row.meta = meta

  local ilvl = C.Text(row, 11, "", C.TEXT_MUTED)
  ilvl:SetPoint("RIGHT", row, "RIGHT", -134, 0)
  row.ilvl = ilvl

  local costCoin = C.CoinTexture(row, 16, "OVERLAY")
  costCoin:SetPoint("RIGHT", row, "RIGHT", -46, 0)
  row.costCoin = costCoin

  local cost = C.Text(row, 13, "", C.GOLD, "OUTLINE")
  cost:SetPoint("LEFT", costCoin, "RIGHT", 5, 0)
  cost:SetWidth(34)
  cost:SetJustifyH("RIGHT")
  row.cost = cost

  local need = C.Text(row, 9, "", C.TEXT_MUTED)
  need:SetPoint("TOPRIGHT", row, "TOPRIGHT", -66, -15)
  row.need = need

  row:SetScript("OnEnter", function(self)
    local item = self._item
    if not item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local ok = false
    if GameTooltip.SetItemByID then
      ok = pcall(GameTooltip.SetItemByID, GameTooltip, item.id)
    end
    if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
      local r, g, b = ns.Tracker.GetQualityColor(item.quality)
      GameTooltip:SetText(item.name, r, g, b)
      GameTooltip:AddLine(formatItemMeta(item), 0.85, 0.85, 0.85, true)
      if item.ilvl then
        GameTooltip:AddLine("Item Level " .. tostring(item.ilvl), 1, 0.82, 0)
      end
      if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, item.id)
      end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format("Cost: %d Tarnished Undermine Real%s", item.cost, item.cost == 1 and "" or "s"), 1, 0.82, 0.25)
    GameTooltip:AddLine("Sold by " .. ns.REAL_VENDOR.name .. " (" .. ns.REAL_VENDOR.zone .. ")", 0.65, 0.65, 0.65)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnClick", function(self)
    local item = self._item
    if not item then return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and HandleModifiedItemClick then
      local _, link = ns.Tracker.GetLiveItemMeta(item.id, ns.GetDB().itemCache)
      if link then
        HandleModifiedItemClick(link)
      end
    end
  end)

  rewardRows[idx] = row
  return row
end

function Window.RefreshRewards()
  if not tabPanels.rewards then
    return
  end
  local C = ns.Chrome
  local db = ns.GetDB()
  local ui = db.ui
  local reals = ns.Tracker.GetRealBalance()
  local playerClass = ns.Tracker.GetPlayerClass()

  for id, pill in pairs(rewardCatPills) do
    pill:SetActive(ui.rewardCategory == id)
  end
  rewardMyClassBtn:SetActive(ui.onlyMyClass)
  rewardAffordBtn:SetActive(ui.onlyAffordable)
  if ui.rewardSort == "cost" then
    rewardSortBtn.label:SetText("Sort: Cost ↑")
  elseif ui.rewardSort == "cost_desc" then
    rewardSortBtn.label:SetText("Sort: Cost ↓")
  else
    rewardSortBtn.label:SetText("Sort: Category")
  end

  local list = ns.Logic.FilterRewards(ns.REWARDS, {
    category = ui.rewardCategory,
    onlyMyClass = ui.onlyMyClass,
    playerClass = playerClass,
    onlyAffordable = ui.onlyAffordable,
    currentReals = reals,
    search = searchText,
    sort = ui.rewardSort,
  })

  local rowH, gap = 40, 3
  local y = 0
  for i = 1, #list do
    local item = list[i]
    local row = getOrCreateRewardRow(i)
    row._item = item
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", rewardContent, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", rewardContent, "RIGHT", 0, 0)

    local liveName, _, liveQuality, liveIcon, liveIlvl = ns.Tracker.GetLiveItemMeta(item.id, db.itemCache)
    local q = liveQuality or item.quality or 1
    local r, g, b = ns.Tracker.GetQualityColor(q)
    row.icon:SetTexture(liveIcon or item.icon or ns.REAL_ICON)
    C.SetBorderColor(row.iconFrame, r, g, b, 0.85)
    row.name:SetText(liveName or item.name)
    row.name:SetTextColor(r, g, b, 1)
    row.meta:SetText(formatItemMeta(item))
    row.ilvl:SetText(tostring(liveIlvl or item.ilvl or "—"))

    local canAfford = reals >= item.cost
    row.cost:SetText(tostring(item.cost))
    if canAfford then
      row.cost:SetTextColor(C.GREEN[1], C.GREEN[2], C.GREEN[3], 1)
      row.costCoin:SetDesaturated(false)
      row.costCoin:SetAlpha(1)
      row.need:SetText("")
    else
      local diff = item.cost - reals
      row.cost:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1)
      row.costCoin:SetDesaturated(true)
      row.costCoin:SetAlpha(0.55)
      row.need:SetText("-" .. diff)
      row.need:SetTextColor(0.85, 0.55, 0.35, 0.90)
    end
    row:Show()
    y = y + rowH + gap
  end

  for i = #list + 1, #rewardRows do
    rewardRows[i]:Hide()
    rewardRows[i]._item = nil
  end
  rewardContent:SetHeight(math.max(1, y))

  if currentTab == "rewards" and tabRightSummary then
    tabRightSummary:SetText(string.format("Showing %d of %d items", #list, #ns.REWARDS))
  end
end

-- =========================================================================
-- Tab 2: Dungeon Journal (focused on Tarnished Undermine Reals)
-- =========================================================================

local function buildDungeonsTab(parent)
  local C = ns.Chrome
  local panel = CreateFrame("Frame", nil, parent)
  panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -124)
  panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)
  C.Box(panel, C.BG_PANEL, C.BORDER, 1)
  tabPanels.dungeons = panel

  -- Top summary & toggle strip
  local topBar = CreateFrame("Frame", nil, panel)
  topBar:SetHeight(34)
  topBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10)
  topBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -10)
  C.Box(topBar, { 0.055, 0.055, 0.065, 0.95 }, C.BORDER, 1)

  djGrandText = C.Text(topBar, 11, "", C.TEXT)
  djGrandText:SetPoint("LEFT", topBar, "LEFT", 12, 0)

  djHideDoneBtn = C.Pill(topBar, "Hide Done", 76, 22, function()
    ns.GetDB().ui.hideCompleted = not ns.GetDB().ui.hideCompleted
    Window.RefreshDungeons()
  end)
  djHideDoneBtn:SetPoint("RIGHT", topBar, "RIGHT", -8, 0)

  djRareBtn = C.Pill(topBar, "Rares", 62, 22, function()
    ns.GetDB().ui.includeRares = not ns.GetDB().ui.includeRares
    Window.RefreshDungeons()
  end)
  djRareBtn:SetPoint("RIGHT", djHideDoneBtn, "LEFT", -6, 0)

  djBonusBtn = C.Pill(topBar, "Bonus Bosses", 96, 22, function()
    ns.GetDB().ui.includeBonus = not ns.GetDB().ui.includeBonus
    Window.RefreshDungeons()
  end)
  djBonusBtn:SetPoint("RIGHT", djRareBtn, "LEFT", -6, 0)

  -- Left Pane: Dungeon cards
  local leftPane = CreateFrame("Frame", nil, panel)
  leftPane:SetWidth(274)
  leftPane:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -52)
  leftPane:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 10)
  C.Box(leftPane, { 0.055, 0.055, 0.065, 0.95 }, C.BORDER, 1)

  djListScroll, djListContent = makeScrollFrame(leftPane, 262, WIN_H - 198)
  djListScroll:SetPoint("TOPLEFT", leftPane, "TOPLEFT", 6, -6)

  -- Right Pane: Boss Journal Detail
  local rightPane = CreateFrame("Frame", nil, panel)
  rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 10, 0)
  rightPane:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -10, 10)
  C.Box(rightPane, { 0.055, 0.055, 0.065, 0.95 }, C.BORDER, 1)

  djDetailHeader = CreateFrame("Frame", nil, rightPane)
  djDetailHeader:SetHeight(78)
  djDetailHeader:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 8, -8)
  djDetailHeader:SetPoint("TOPRIGHT", rightPane, "TOPRIGHT", -8, -8)
  C.Box(djDetailHeader, { 0.085, 0.08, 0.09, 0.98 }, C.BORDER_GOLD, 1)

  djDetailTitle = C.Text(djDetailHeader, 15, "", C.GOLD, "OUTLINE")
  djDetailTitle:SetPoint("TOPLEFT", djDetailHeader, "TOPLEFT", 12, -9)

  djDetailMeta = C.Text(djDetailHeader, 10, "", C.TEXT_MUTED)
  djDetailMeta:SetPoint("TOPRIGHT", djDetailHeader, "TOPRIGHT", -12, -12)

  djDetailStats = C.Text(djDetailHeader, 11, "", C.TEXT)
  djDetailStats:SetPoint("TOPLEFT", djDetailTitle, "BOTTOMLEFT", 0, -6)

  djDetailNote = C.Text(djDetailHeader, 10, "", C.TEXT_MUTED)
  djDetailNote:SetPoint("TOPLEFT", djDetailStats, "BOTTOMLEFT", 0, -5)
  djDetailNote:SetPoint("RIGHT", djDetailHeader, "RIGHT", -12, 0)
  djDetailNote:SetJustifyH("LEFT")

  djDetailScroll, djDetailContent = makeScrollFrame(rightPane, 502, WIN_H - 304)
  djDetailScroll:SetPoint("TOPLEFT", rightPane, "TOPLEFT", 8, -94)

  local footer = C.Text(rightPane, 10,
    "Click any boss row to manually toggle looted today • Worth auto-updates from live loot",
    C.TEXT_MUTED)
  footer:SetPoint("BOTTOMLEFT", rightPane, "BOTTOMLEFT", 10, 6)
end

local function getOrCreateDungeonCard(idx)
  local card = djCards[idx]
  if card then
    return card
  end
  local C = ns.Chrome
  card = CreateFrame("Button", nil, djListContent)
  card:SetHeight(52)
  C.Box(card, C.BG_ROW, { 0.20, 0.20, 0.22, 0.90 }, 1)

  local hl = card:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(card)
  hl:SetColorTexture(1.0, 0.82, 0.34, 0.10)

  local selBar = card:CreateTexture(nil, "ARTWORK")
  selBar:SetWidth(3)
  selBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
  selBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
  selBar:SetColorTexture(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
  card.selBar = selBar

  local title = C.Text(card, 12, "", C.TEXT)
  title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -7)
  title:SetPoint("RIGHT", card, "RIGHT", -60, 0)
  title:SetJustifyH("LEFT")
  card.title = title

  local lvl = C.Text(card, 10, "", C.TEXT_MUTED)
  lvl:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
  card.lvl = lvl

  local sub = C.Text(card, 10, "", C.TEXT_MUTED)
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  card.sub = sub

  local prog = C.Text(card, 11, "", C.GOLD, "OUTLINE")
  prog:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 10)
  card.prog = prog

  local bar = C.Bar(card, 224, 3, C.GOLD)
  bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 8, 4)
  bar:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 4)
  card.bar = bar

  card:SetScript("OnClick", function(self)
    if self._dungeonId then
      ns.GetDB().ui.selectedDungeon = self._dungeonId
      if djDetailScroll and djDetailScroll.SetVerticalScroll then
        djDetailScroll:SetVerticalScroll(0)
      end
      Window.RefreshDungeons()
    end
  end)

  djCards[idx] = card
  return card
end

local function getOrCreateSectionHeader(idx)
  local fs = djSectionHeaders[idx]
  if not fs then
    fs = ns.Chrome.Text(djDetailContent, 11, "", ns.Chrome.GOLD)
    djSectionHeaders[idx] = fs
  end
  return fs
end

local function getOrCreateBossRow(idx)
  local row = djBossRows[idx]
  if row then
    return row
  end
  local C = ns.Chrome
  row = CreateFrame("Button", nil, djDetailContent)
  row:SetHeight(28)
  C.Box(row, C.BG_ROW, { 0.16, 0.16, 0.18, 0.85 }, 1)

  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(row)
  hl:SetColorTexture(1.0, 0.82, 0.34, 0.09)

  local check = CreateFrame("Frame", nil, row)
  check:SetSize(14, 14)
  check:SetPoint("LEFT", row, "LEFT", 8, 0)
  C.Box(check, { 0.04, 0.04, 0.05, 1 }, C.BORDER, 1)
  local tick = check:CreateTexture(nil, "ARTWORK")
  tick:SetSize(8, 8)
  tick:SetPoint("CENTER", check, "CENTER", 0, 0)
  tick:SetColorTexture(C.GREEN[1], C.GREEN[2], C.GREEN[3], 1)
  row.check = check
  row.tick = tick

  local name = C.Text(row, 11, "", C.TEXT)
  name:SetPoint("LEFT", check, "RIGHT", 8, 0)
  row.name = name

  local note = C.Text(row, 10, "", C.TEXT_MUTED)
  note:SetPoint("LEFT", name, "RIGHT", 8, 0)
  note:SetPoint("RIGHT", row, "RIGHT", -68, 0)
  note:SetJustifyH("LEFT")
  row.note = note

  local coin = C.CoinTexture(row, 15, "OVERLAY")
  coin:SetPoint("RIGHT", row, "RIGHT", -10, 0)
  row.coin = coin

  local worth = C.Text(row, 11, "", C.GOLD, "OUTLINE")
  worth:SetPoint("RIGHT", coin, "LEFT", -4, 0)
  row.worth = worth

  row:SetScript("OnClick", function(self)
    if not (self._dungeonId and self._bossKey) then
      return
    end
    local cdb = ns.GetCharDB()
    local dayStart = ns.Tracker.GetDayStart()
    if ns.Logic.IsBossLootedToday(cdb, self._dungeonId, self._bossKey, dayStart) then
      ns.Logic.ClearBossLooted(cdb, self._dungeonId, self._bossKey)
    else
      ns.Logic.MarkBossLooted(cdb, self._dungeonId, self._bossKey, ns.Tracker.Now())
    end
    Window.RefreshDungeons()
  end)

  djBossRows[idx] = row
  return row
end

function Window.RefreshDungeons()
  if not tabPanels.dungeons then
    return
  end
  local C = ns.Chrome
  local db = ns.GetDB()
  local ui = db.ui
  local cdb = ns.GetCharDB()
  local dayStart = ns.Tracker.GetDayStart()
  local learned = db.learnedBossWorth
  local hereMatches = ns.Tracker.GetMatchingDungeonsHere()
  local hereSet = {}
  for i = 1, #hereMatches do
    hereSet[hereMatches[i].id] = true
  end

  djBonusBtn:SetActive(ui.includeBonus)
  djRareBtn:SetActive(ui.includeRares)
  djHideDoneBtn:SetActive(ui.hideCompleted)

  local grand = ns.Logic.ComputeGrandTotals(ns.DUNGEONS, cdb, learned, dayStart)
  local grandTarget = ui.includeBonus and (ui.includeRares and grand.withRares or grand.withBonus) or grand.core
  djGrandText:SetText(string.format(
    "All %d:  |cffffcc44%d|r Core  •  |cff66ccff%d|r w/ Bonus  •  |cffc275f5%d|r w/ Rares*  |  Today: |cff4ee073%d|r",
    grand.dungeonCount, grand.core, grand.withBonus, grand.withRares, grand.lootedTotal
  ))
  if currentTab == "dungeons" and tabRightSummary then
    tabRightSummary:SetText(string.format("Today: %d / %d Reals", grand.lootedTotal, grandTarget))
  end

  -- Populate left pane cards
  local y = 0
  local cardIdx = 0
  for i = 1, #ns.DUNGEONS do
    local d = ns.DUNGEONS[i]
    local t = ns.Logic.ComputeDungeonTotals(d, cdb, learned, dayStart)
    local denom = t.core
    if ui.includeBonus then
      denom = t.withBonus
    end
    if ui.includeRares then
      denom = denom + t.rare
    end
    local done = (denom > 0 and t.lootedTotal >= denom)

    if not (ui.hideCompleted and done) then
      cardIdx = cardIdx + 1
      local card = getOrCreateDungeonCard(cardIdx)
      card._dungeonId = d.id
      card:ClearAllPoints()
      card:SetPoint("TOPLEFT", djListContent, "TOPLEFT", 0, -y)
      card:SetPoint("RIGHT", djListContent, "RIGHT", 0, 0)

      local isSel = (ui.selectedDungeon == d.id)
      local isHere = hereSet[d.id] == true
      card.selBar:SetShown(isSel or isHere)
      if isSel then
        card._srFill:SetColorTexture(0.15, 0.13, 0.08, 0.98)
        C.SetBorderColor(card, 0.90, 0.70, 0.28, 0.95)
        card.selBar:SetColorTexture(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
      elseif isHere then
        card._srFill:SetColorTexture(0.06, 0.11, 0.08, 0.96)
        C.SetBorderColor(card, 0.34, 0.80, 0.48, 0.85)
        card.selBar:SetColorTexture(C.GREEN[1], C.GREEN[2], C.GREEN[3], 1)
      else
        card._srFill:SetColorTexture(C.BG_ROW[1], C.BG_ROW[2], C.BG_ROW[3], 0.92)
        C.SetBorderColor(card, 0.20, 0.20, 0.22, 0.85)
      end

      local titleLabel = d.shortName
      if d.isForeverNew then
        titleLabel = titleLabel .. " |cff55d9ff[NEW]|r"
      end
      card.title:SetText(titleLabel)
      card.title:SetTextColor(isSel and 1 or (done and 0.62 or 0.93), isSel and 0.88 or (done and 0.62 or 0.92), isSel and 0.44 or (done and 0.62 or 0.90), 1)
      card.lvl:SetText(d.levelText)

      local rareTag = (t.rareCount > 0) and (string.format(" • R:%d", t.rare)) or ""
      if ui.includeBonus and t.bonus > 0 then
        card.sub:SetText(string.format("Core %d (+%d bonus)%s", t.core, t.bonus, rareTag))
      elseif t.bonus > 0 then
        card.sub:SetText(string.format("Core %d (+%d opt)%s", t.core, t.bonus, rareTag))
      else
        card.sub:SetText(string.format("Core %d%s", t.core, rareTag))
      end

      card.prog:SetText(string.format("%d/%d", t.lootedTotal, denom))
      if done then
        card.prog:SetTextColor(C.GREEN[1], C.GREEN[2], C.GREEN[3], 1)
      else
        card.prog:SetTextColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
      end
      local ratio = (denom > 0) and (t.lootedTotal / denom) or 0
      card.bar:SetProgress(ratio, done and C.GREEN or C.GOLD)

      card:Show()
      y = y + 56
    end
  end
  for i = cardIdx + 1, #djCards do
    djCards[i]:Hide()
  end
  djListContent:SetHeight(math.max(1, y))

  -- Right pane: Selected Dungeon Boss List
  local sel = ns.DUNGEON_BY_ID[ui.selectedDungeon] or ns.DUNGEONS[1]
  if not sel then
    return
  end
  local st = ns.Logic.ComputeDungeonTotals(sel, cdb, learned, dayStart)
  local titleStr = sel.name
  if sel.isForeverNew then
    titleStr = titleStr .. "  |cff55d9ff(WoW Forever)|r"
  end
  djDetailTitle:SetText(titleStr)
  djDetailMeta:SetText(sel.zone .. " • Lv " .. sel.levelText)
  djDetailStats:SetText(string.format(
    "Standard: |cffffcc44%d|r   •   w/ Bonus: |cff66ccff%d|r (+%d)   •   w/ Rares*: |cffc275f5%d|r (%d rare%s)   •   Today: |cff4ee073%d|r",
    st.core, st.withBonus, st.bonus, st.withRares, st.rareCount, st.rareCount == 1 and "" or "s", st.lootedTotal
  ))
  djDetailNote:SetText(sel.note or "")

  -- Group bosses
  local groups = { core = {}, bonus = {}, rare = {}, excluded = {} }
  for i = 1, #sel.bosses do
    local b = sel.bosses[i]
    local g = groups[b.category] or groups.excluded
    g[#g + 1] = b
  end

  local by = 0
  local hIdx = 0
  local rIdx = 0

  local function renderGroup(label, color, list, dimZero)
    if #list == 0 then
      return
    end
    hIdx = hIdx + 1
    local hfs = getOrCreateSectionHeader(hIdx)
    hfs:ClearAllPoints()
    hfs:SetPoint("TOPLEFT", djDetailContent, "TOPLEFT", 2, -by)
    hfs:SetTextColor(color[1], color[2], color[3], 1)
    hfs:SetText(label)
    hfs:Show()
    by = by + 18

    for i = 1, #list do
      local b = list[i]
      rIdx = rIdx + 1
      local row = getOrCreateBossRow(rIdx)
      row._dungeonId = sel.id
      row._bossKey = b.key
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", djDetailContent, "TOPLEFT", 0, -by)
      row:SetPoint("RIGHT", djDetailContent, "RIGHT", 0, 0)

      local worth = ns.Logic.GetBossWorth(b, sel.id, learned)
      local isLearned = ns.Logic.IsBossLearned(b, sel.id, learned)
      local looted = ns.Logic.IsBossLootedToday(cdb, sel.id, b.key, dayStart)

      row.tick:SetShown(looted)
      if looted then
        C.SetBorderColor(row.check, C.GREEN[1], C.GREEN[2], C.GREEN[3], 0.90)
      else
        C.SetBorderColor(row.check, C.BORDER[1], C.BORDER[2], C.BORDER[3], 0.90)
      end

      row.name:SetText(b.name)
      local noteTxt = b.note or ""
      if isLearned then
        noteTxt = (noteTxt ~= "" and (noteTxt .. " • ") or "") .. "|cff55d9ff[learned]|r"
      end
      row.note:SetText(noteTxt)

      if looted then
        row.name:SetTextColor(0.55, 0.55, 0.55, 1)
        row.worth:SetAlpha(0.40)
        row.coin:SetDesaturated(true)
        row.coin:SetAlpha(0.35)
      elseif dimZero and worth == 0 then
        row.name:SetTextColor(0.68, 0.66, 0.72, 1)
        row.worth:SetAlpha(0.55)
        row.coin:SetDesaturated(true)
        row.coin:SetAlpha(0.35)
      else
        row.name:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1)
        row.worth:SetAlpha(1)
        row.coin:SetDesaturated(false)
        row.coin:SetAlpha(1)
      end

      row.worth:SetText(worth > 0 and (worth .. "x") or "0")
      if worth > 1 then
        row.worth:SetTextColor(1.0, 0.88, 0.36, 1)
      elseif worth == 1 then
        row.worth:SetTextColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
      else
        row.worth:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1)
      end

      row:Show()
      by = by + 31
    end
    by = by + 8
  end

  renderGroup("CORE BOSSES (" .. st.core .. " Reals)", C.GOLD, groups.core, false)
  if ui.includeBonus and #groups.bonus > 0 then
    renderGroup("BONUS / OPTIONAL BOSSES (+" .. st.bonus .. " Reals)", C.BLUE, groups.bonus, false)
  end
  if ui.includeRares and #groups.rare > 0 then
    renderGroup("RARE SPAWNS (" .. st.rare .. " expected • usually 0 unless learned)", C.PURPLE, groups.rare, true)
  end

  if #groups.excluded > 0 then
    if not djExcludedToggle then
      djExcludedToggle = C.Button(djDetailContent, "", 240, 22, function()
        ns.GetDB().ui.showExcluded = not ns.GetDB().ui.showExcluded
        Window.RefreshDungeons()
      end, 10)
    end
    djExcludedToggle:ClearAllPoints()
    djExcludedToggle:SetPoint("TOPLEFT", djDetailContent, "TOPLEFT", 0, -by)
    djExcludedToggle.label:SetText(string.format("%s Excluded / Mini-Bosses (%d • 0 Reals)",
      ui.showExcluded and "▾" or "▸", #groups.excluded))
    djExcludedToggle:Show()
    by = by + 28
    if ui.showExcluded then
      renderGroup("EXCLUDED / MINI-BOSSES / EVENTS (0 Reals)", C.TEXT_MUTED, groups.excluded, true)
    end
  elseif djExcludedToggle then
    djExcludedToggle:Hide()
  end

  for i = hIdx + 1, #djSectionHeaders do
    djSectionHeaders[i]:Hide()
  end
  for i = rIdx + 1, #djBossRows do
    djBossRows[i]:Hide()
  end
  djDetailContent:SetHeight(math.max(1, by))
end

-- =========================================================================
-- Tab 3: Alerts & Options
-- =========================================================================

local CHANNELS = { "SFX", "Master", "Dialog", "Ambience" }

local function buildOptionsTab(parent)
  local C = ns.Chrome
  local panel = CreateFrame("Frame", nil, parent)
  panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -124)
  panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)
  C.Box(panel, C.BG_PANEL, C.BORDER, 1)
  tabPanels.options = panel

  local leftX = 24
  local rightX = 420
  local yL = C.SectionHeader(panel, "On-Screen Notifications", leftX, -20, 356)

  local function addCheck(label, getter, setter, onChange)
    local cb = C.Check(panel, label, leftX, yL, getter, setter, onChange)
    optRefreshers[#optRefreshers + 1] = cb.Refresh
    yL = yL - 28
  end

  addCheck("Enable Real notifications", function() return ns.GetDB().enabled end, function(v) ns.GetDB().enabled = v end)
  addCheck("Alert when Real is in loot window", function() return ns.GetDB().alertInLoot end, function(v) ns.GetDB().alertInLoot = v end)
  addCheck("Sticky alert if Real left on corpse", function() return ns.GetDB().alertLeftOnCorpse end, function(v) ns.GetDB().alertLeftOnCorpse = v end)
  addCheck("Alert when eligible boss dies unlooted", function() return ns.GetDB().alertBossPending end, function(v) ns.GetDB().alertBossPending = v end)
  addCheck("Show confirmation toast when looted", function() return ns.GetDB().showLootedToast end, function(v) ns.GetDB().showLootedToast = v end)
  addCheck("Warn when at Real cap", function() return ns.GetDB().warnAtCap end, function(v) ns.GetDB().warnAtCap = v end)
  addCheck("Clear sticky alert when zoning out", function() return ns.GetDB().clearOnZoneOut end, function(v) ns.GetDB().clearOnZoneOut = v end)
  addCheck("Show minimap button", function() return ns.GetDB().minimap.show end, function(v)
    ns.GetDB().minimap.show = v
    if ns.Minimap and ns.Minimap.Refresh then ns.Minimap.Refresh() end
  end)

  yL = yL - 8
  yL = C.SectionHeader(panel, "Sound", leftX, yL, 356)
  addCheck("Play alert sounds", function() return ns.GetDB().sound.enabled end, function(v) ns.GetDB().sound.enabled = v end)

  local chBtn = C.Button(panel, "Channel: SFX", 150, 26, function(self)
    local cur = ns.GetDB().sound.channel or "SFX"
    local nextCh = CHANNELS[1]
    for i = 1, #CHANNELS do
      if CHANNELS[i] == cur then
        nextCh = CHANNELS[(i % #CHANNELS) + 1]
        break
      end
    end
    ns.GetDB().sound.channel = nextCh
    self.label:SetText("Channel: " .. nextCh)
  end, 11)
  chBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX, yL - 2)
  optRefreshers[#optRefreshers + 1] = function()
    chBtn.label:SetText("Channel: " .. (ns.GetDB().sound.channel or "SFX"))
  end

  local testSoundBtn = C.Button(panel, "Test Sound", 104, 26, function()
    ns.Alert.PlaySound("alert", ns.GetDB())
  end, 11)
  testSoundBtn:SetPoint("LEFT", chBtn, "RIGHT", 8, 0)

  -- Right column: Tuning sliders + Actions + Preview info
  local yR = C.SectionHeader(panel, "Timing & Size", rightX, -20, 360)

  local sScale = C.Slider(panel, "Notification Scale", rightX, yR, 340, 0.70, 1.50, 0.05,
    function(v) return string.format("%.2fx", v) end,
    function() return ns.GetDB().alertScale end,
    function(v) ns.GetDB().alertScale = v end,
    function() ns.Alert.ApplyPosition(ns.GetDB()) end)
  optRefreshers[#optRefreshers + 1] = sScale.Refresh
  yR = yR - 50

  local sBoss = C.Slider(panel, "Boss-Kill Grace Delay (skip auto-loot flash)", rightX, yR, 340, 0.0, 5.0, 0.25,
    function(v) return string.format("%.2fs", v) end,
    function() return ns.GetDB().bossGraceSeconds end,
    function(v) ns.GetDB().bossGraceSeconds = v end)
  optRefreshers[#optRefreshers + 1] = sBoss.Refresh
  yR = yR - 50

  local sToast = C.Slider(panel, "Looted Toast Duration", rightX, yR, 340, 1.5, 8.0, 0.5,
    function(v) return string.format("%.1fs", v) end,
    function() return ns.GetDB().toastSeconds end,
    function(v) ns.GetDB().toastSeconds = v end)
  optRefreshers[#optRefreshers + 1] = sToast.Refresh
  yR = yR - 60

  yR = C.SectionHeader(panel, "Actions", rightX, yR, 360)

  local btnPreview = C.Button(panel, "Preview Alert Sequence (/sreal test)", 240, 28, function()
    ns.StartPreview()
  end, 11)
  btnPreview:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX, yR)

  local btnLock = C.Button(panel, "Unlock Alert Banner", 164, 28, function()
    ns.Alert.ToggleUnlock(ns.GetDB())
    Window.RefreshOptions()
  end, 11)
  btnLock:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX, yR - 36)
  optRefreshers[#optRefreshers + 1] = function()
    btnLock.label:SetText(ns.Alert.IsUnlocked() and "Lock Alert Banner" or "Unlock Alert Banner")
  end

  local btnPin = C.Button(panel, "Set Booty Bay Pin", 164, 28, function()
    ns.Tracker.SetVendorWaypoint(ns.Print)
  end, 11)
  btnPin:SetPoint("LEFT", btnLock, "RIGHT", 12, 0)

  local btnResetToday = C.Button(panel, "Clear Today's Kills", 164, 28, function()
    ns.ResetToday()
  end, 11)
  btnResetToday:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX, yR - 72)

  local btnReset = C.Button(panel, "Reset Settings", 164, 28, function()
    ns.ResetSettings()
  end, 11)
  btnReset:SetPoint("LEFT", btnResetToday, "RIGHT", 12, 0)

  -- Slash command cheat card
  local infoBox = CreateFrame("Frame", nil, panel)
  infoBox:SetSize(340, 96)
  infoBox:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX, yR - 118)
  C.Box(infoBox, { 0.055, 0.055, 0.065, 0.96 }, C.BORDER, 1)
  local infoText = C.Text(infoBox, 10,
    "|cffffcc44Slash Commands|r\n" ..
    "/sreal — open this window\n" ..
    "/sreal rewards  |  /sreal dungeons  |  /sreal options\n" ..
    "/sreal test — preview alerts  |  /sreal lock — drag banner\n" ..
    "/sreal way — Booty Bay pin  |  /sreal status  |  /sreal probe",
    C.TEXT_MUTED)
  infoText:SetPoint("TOPLEFT", infoBox, "TOPLEFT", 12, -10)
  infoText:SetJustifyH("LEFT")
  infoText:SetSpacing(3)
end

function Window.RefreshOptions()
  for i = 1, #optRefreshers do
    optRefreshers[i]()
  end
  if currentTab == "options" and tabRightSummary then
    tabRightSummary:SetText("Shadow Real v" .. ns.VERSION)
  end
end

-- =========================================================================
-- Blizzard Settings API launcher panel
-- =========================================================================

local function registerBlizzardSettings()
  if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
    return
  end
  local panel = CreateFrame("Frame", "ShadowRealSettingsPanel")
  panel:SetSize(400, 200)
  local C = ns.Chrome
  local title = C.Text(panel, 18, "Shadow Real", C.GOLD, "OUTLINE")
  title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
  local desc = C.Text(panel, 12, "Tarnished Undermine Real tracker, vendor catalog, and dungeon journal.", C.TEXT_MUTED)
  desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  local openBtn = C.Button(panel, "Open Shadow Real (/sreal)", 220, 30, function()
    Window.ShowTab(ns.GetDB().ui.lastTab or "rewards")
  end, 12)
  openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -18)
  local category = Settings.RegisterCanvasLayoutCategory(panel, "Shadow Real")
  Settings.RegisterAddOnCategory(category)
end

-- =========================================================================
-- Window lifecycle
-- =========================================================================

local function buildWindow()
  if win then
    return win
  end
  local C = ns.Chrome
  win = CreateFrame("Frame", "ShadowRealMainFrame", UIParent)
  win:SetSize(WIN_W, WIN_H)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  win:SetFrameStrata("HIGH")
  win:SetFrameLevel(20)
  win:EnableMouse(true)
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self) self:StartMoving() end)
  win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  win:Hide()

  C.Box(win, C.BG_FRAME, C.BORDER, 1)
  C.OuterShadow(win, 8, 10, 0.90)

  makeHeader(win)
  makeTabs(win)
  buildRewardsTab(win)
  buildDungeonsTab(win)
  buildOptionsTab(win)

  -- Refresh daily reset timer lightly while open
  local timerAcc = 0
  win:SetScript("OnUpdate", function(_, dt)
    timerAcc = timerAcc + dt
    if timerAcc >= 1.0 then
      timerAcc = 0
      local reset = ns.Tracker.GetSecondsUntilDailyReset()
      if headerResetText then
        headerResetText:SetText("Reset: " .. (reset and ns.FormatDuration(reset) or "—"))
      end
    end
  end)

  win:SetScript("OnShow", function()
    Window.Refresh()
  end)

  if type(UISpecialFrames) == "table" then
    local exists = false
    for i = 1, #UISpecialFrames do
      if UISpecialFrames[i] == "ShadowRealMainFrame" then
        exists = true
        break
      end
    end
    if not exists then
      UISpecialFrames[#UISpecialFrames + 1] = "ShadowRealMainFrame"
    end
  end

  return win
end

function Window.Init(db)
  currentTab = (db and db.ui and db.ui.lastTab) or "rewards"
  buildWindow()
  registerBlizzardSettings()
end

function Window.IsShown()
  return win ~= nil and win:IsShown() == true
end

function Window.ShowTab(tab)
  local f = buildWindow()
  if tab ~= "rewards" and tab ~= "dungeons" and tab ~= "options" then
    tab = "rewards"
  end
  currentTab = tab
  ns.GetDB().ui.lastTab = tab
  f:Show()
  Window.Refresh()
end

function Window.Toggle()
  local f = buildWindow()
  if f:IsShown() then
    f:Hide()
  else
    currentTab = ns.GetDB().ui.lastTab or "rewards"
    f:Show()
    Window.Refresh()
  end
end

function Window.Refresh()
  if not win then
    return
  end
  local C = ns.Chrome
  local qty, cap = ns.Tracker.GetRealBalance()
  local reset = ns.Tracker.GetSecondsUntilDailyReset()
  local ratio = (cap and cap > 0) and (qty / cap) or 0
  local barColor = C.GOLD
  if cap > 0 and qty >= cap then
    barColor = C.RED
    headerBalanceText:SetTextColor(C.RED[1], C.RED[2], C.RED[3], 1)
  elseif cap > 0 and (cap - qty) <= ns.REAL_NEAR_CAP_MARGIN then
    barColor = C.AMBER
    headerBalanceText:SetTextColor(C.AMBER[1], C.AMBER[2], C.AMBER[3], 1)
  else
    headerBalanceText:SetTextColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
  end
  headerBalanceText:SetText(string.format("%d / %d", qty, cap))
  headerBalanceBar:SetProgress(ratio, barColor)
  headerResetText:SetText("Reset: " .. (reset and ns.FormatDuration(reset) or "—"))

  for id, btn in pairs(tabButtons) do
    btn:SetActive(id == currentTab)
  end
  for id, panel in pairs(tabPanels) do
    panel:SetShown(id == currentTab)
  end

  if currentTab == "rewards" then
    Window.RefreshRewards()
  elseif currentTab == "dungeons" then
    Window.RefreshDungeons()
  else
    Window.RefreshOptions()
  end
end
