--[[
  Purpose: Shared ShadowUI dark-chrome primitives (no BackdropTemplate so
           secret width math can never fire): matte fill + hairline border,
           Lorti 8-slice outer drop shadow, Atkinson font helper, round coin
           badge, styled buttons, toggles, pills, and sliders.
  Deps: ns.SHADOW_TEXTURE, ns.FONT_FILE, ns.REAL_ICON, ns.IsSecret
  Public: ns.Chrome.*
]]

local addonName, ns = ...
ns = ns or {}

local Chrome = {}
ns.Chrome = Chrome

Chrome.BG_FRAME     = { 0.05, 0.05, 0.055, 0.96 }
Chrome.BG_PANEL     = { 0.075, 0.075, 0.085, 0.95 }
Chrome.BG_ROW       = { 0.095, 0.095, 0.108, 0.92 }
Chrome.BG_ROW_ALT   = { 0.08, 0.08, 0.092, 0.92 }
Chrome.BG_BUTTON    = { 0.12, 0.11, 0.125, 0.96 }
Chrome.BORDER       = { 0.28, 0.27, 0.26, 0.95 }
Chrome.BORDER_GOLD  = { 0.72, 0.56, 0.24, 0.90 }
Chrome.GOLD         = { 0.98, 0.78, 0.30, 1.0 }
Chrome.TEXT         = { 0.93, 0.92, 0.90, 1.0 }
Chrome.TEXT_MUTED   = { 0.62, 0.60, 0.58, 1.0 }
Chrome.GREEN        = { 0.30, 0.88, 0.45, 1.0 }
Chrome.AMBER        = { 0.98, 0.68, 0.20, 1.0 }
Chrome.RED          = { 0.95, 0.32, 0.28, 1.0 }
Chrome.BLUE         = { 0.40, 0.72, 0.98, 1.0 }
Chrome.PURPLE       = { 0.76, 0.46, 0.96, 1.0 }

local FONT_CACHE = {}

function Chrome.Font(frame, size, flags)
  size = size or 12
  flags = flags or ""
  local key = tostring(size) .. ":" .. flags
  local fo = FONT_CACHE[key]
  if not fo and type(CreateFont) == "function" then
    local name = "ShadowRealFont_" .. tostring(size) .. "_" .. (flags ~= "" and flags or "REG")
    local ok, created = pcall(CreateFont, name)
    if ok and created then
      local loaded = pcall(created.SetFont, created, ns.FONT_FILE, size, flags)
      if not loaded then
        pcall(created.SetFont, created, "Fonts\\FRIZQT__.TTF", size, flags)
      end
      pcall(created.SetShadowOffset, created, 1, -1)
      pcall(created.SetShadowColor, created, 0, 0, 0, 0.85)
      FONT_CACHE[key] = created
      fo = created
    end
  end
  if frame and fo and frame.SetFontObject then
    frame:SetFontObject(fo)
  end
  return fo
end

function Chrome.Text(parent, size, text, color, flags, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlightSmall")
  Chrome.Font(fs, size or 12, flags or "")
  if color then
    fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
  else
    fs:SetTextColor(Chrome.TEXT[1], Chrome.TEXT[2], Chrome.TEXT[3], 1)
  end
  if text then
    fs:SetText(text)
  end
  return fs
end

function Chrome.Box(frame, bg, bd, borderWidth)
  bg = bg or Chrome.BG_PANEL
  bd = bd or Chrome.BORDER
  borderWidth = borderWidth or 1

  local fill = frame._srFill
  if not fill then
    fill = frame:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(frame)
    frame._srFill = fill
  end
  fill:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 1)

  if not frame._srEdges then
    local top = frame:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)

    local bot = frame:CreateTexture(nil, "BORDER")
    bot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    local left = frame:CreateTexture(nil, "BORDER")
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)

    local right = frame:CreateTexture(nil, "BORDER")
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    frame._srEdges = { top = top, bot = bot, left = left, right = right }
  end

  local e = frame._srEdges
  e.top:SetHeight(borderWidth)
  e.bot:SetHeight(borderWidth)
  e.left:SetWidth(borderWidth)
  e.right:SetWidth(borderWidth)
  e.top:SetColorTexture(bd[1], bd[2], bd[3], bd[4] or 1)
  e.bot:SetColorTexture(bd[1], bd[2], bd[3], bd[4] or 1)
  e.left:SetColorTexture(bd[1], bd[2], bd[3], bd[4] or 1)
  e.right:SetColorTexture(bd[1], bd[2], bd[3], bd[4] or 1)
  return fill, e
end

function Chrome.SetBorderColor(frame, r, g, b, a)
  local e = frame and frame._srEdges
  if not e then
    return
  end
  a = a or 1
  e.top:SetColorTexture(r, g, b, a)
  e.bot:SetColorTexture(r, g, b, a)
  e.left:SetColorTexture(r, g, b, a)
  e.right:SetColorTexture(r, g, b, a)
end

-- Exact Lorti UI Forever 8-slice drop shadow (matches ShadowUI-Forever).
function Chrome.OuterShadow(host, pad, size, alpha)
  if not host or not CreateFrame then
    return nil
  end
  pad = pad or 6
  size = size or 8
  alpha = alpha or 0.85
  local shadow = host._srShadow
  if shadow then
    return shadow
  end
  shadow = CreateFrame("Frame", nil, host)
  host._srShadow = shadow
  shadow:SetPoint("TOPLEFT", host, "TOPLEFT", -pad, pad)
  shadow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", pad, -pad)
  if shadow.EnableMouse then
    shadow:EnableMouse(false)
  end
  local texPath = ns.SHADOW_TEXTURE
  local function corner(point, left, right)
    local t = shadow:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(texPath)
    t:SetVertexColor(0, 0, 0, alpha)
    t:SetTexCoord(left, right, 0.0625, 0.9375)
    t:SetSize(size, size)
    t:SetPoint(point, shadow, point)
    return t
  end
  local tl = corner("TOPLEFT", 0.5078125, 0.6171875)
  local tr = corner("TOPRIGHT", 0.6328125, 0.7421875)
  local bl = corner("BOTTOMLEFT", 0.7578125, 0.8671875)
  local br = corner("BOTTOMRIGHT", 0.8828125, 0.9921875)
  local function side(first, firstPoint, last, lastPoint, left, right, horizontal)
    local t = shadow:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(texPath)
    t:SetVertexColor(0, 0, 0, alpha)
    if horizontal then
      t:SetHeight(size)
      t:SetTexCoord(left, 0.9375, right, 0.9375, left, 0.0625, right, 0.0625)
      t:SetPoint("TOPLEFT", first, firstPoint)
      t:SetPoint("TOPRIGHT", last, lastPoint)
    else
      t:SetWidth(size)
      t:SetTexCoord(left, right, 0.0625, 0.9375)
      t:SetPoint("TOPLEFT", first, firstPoint)
      t:SetPoint("BOTTOMLEFT", last, lastPoint)
    end
  end
  side(tl, "TOPRIGHT", tr, "TOPLEFT", 0.2578125, 0.3671875, true)
  side(bl, "TOPRIGHT", br, "TOPLEFT", 0.3828125, 0.4921875, true)
  side(tl, "BOTTOMLEFT", bl, "TOPLEFT", 0.0078125, 0.1171875)
  side(tr, "BOTTOMLEFT", br, "TOPLEFT", 0.1328125, 0.2421875)

  local level = host.GetFrameLevel and host:GetFrameLevel()
  if type(level) == "number" and not ns.IsSecret(level) and shadow.SetFrameLevel then
    shadow:SetFrameLevel(math.max(0, level - 1))
  end
  return shadow
end

function Chrome.CoinTexture(parent, size, layer)
  local tex = parent:CreateTexture(nil, layer or "ARTWORK")
  tex:SetSize(size or 16, size or 16)
  tex:SetTexture(ns.REAL_ICON)
  tex:SetTexCoord(0.10, 0.90, 0.10, 0.90)
  if parent.CreateMaskTexture and tex.AddMaskTexture then
    local ok, mask = pcall(parent.CreateMaskTexture, parent)
    if ok and mask then
      mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      mask:SetAllPoints(tex)
      pcall(tex.AddMaskTexture, tex, mask)
    end
  end
  return tex
end

function Chrome.Button(parent, label, w, h, onClick, fontSize)
  local btn = CreateFrame("Button", nil, parent)
  btn:SetSize(w, h)
  Chrome.Box(btn, Chrome.BG_BUTTON, Chrome.BORDER, 1)
  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(btn)
  hl:SetColorTexture(1.0, 0.80, 0.32, 0.16)
  local fs = Chrome.Text(btn, fontSize or 11, label, Chrome.TEXT)
  fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
  btn.label = fs
  btn:SetScript("OnClick", onClick)
  return btn
end

function Chrome.Pill(parent, label, w, h, onClick)
  local btn = Chrome.Button(parent, label, w, h, onClick, 11)
  function btn:SetActive(active)
    if active then
      self._srFill:SetColorTexture(0.24, 0.19, 0.08, 0.98)
      Chrome.SetBorderColor(self, 0.92, 0.72, 0.28, 0.95)
      self.label:SetTextColor(1.0, 0.86, 0.42, 1)
    else
      self._srFill:SetColorTexture(Chrome.BG_BUTTON[1], Chrome.BG_BUTTON[2], Chrome.BG_BUTTON[3], 0.92)
      Chrome.SetBorderColor(self, Chrome.BORDER[1], Chrome.BORDER[2], Chrome.BORDER[3], 0.90)
      self.label:SetTextColor(Chrome.TEXT_MUTED[1], Chrome.TEXT_MUTED[2], Chrome.TEXT_MUTED[3], 1)
    end
  end
  btn:SetActive(false)
  return btn
end

function Chrome.Check(parent, label, x, y, getter, setter, onChange)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(240, 22)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)

  local box = CreateFrame("Frame", nil, row)
  box:SetSize(16, 16)
  box:SetPoint("LEFT", row, "LEFT", 0, 0)
  Chrome.Box(box, { 0.04, 0.04, 0.05, 1 }, Chrome.BORDER, 1)

  local tick = box:CreateTexture(nil, "ARTWORK")
  tick:SetSize(10, 10)
  tick:SetPoint("CENTER", box, "CENTER", 0, 0)
  tick:SetColorTexture(Chrome.GOLD[1], Chrome.GOLD[2], Chrome.GOLD[3], 1)

  local fs = Chrome.Text(row, 11, label, Chrome.TEXT)
  fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
  row.label = fs

  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(row)
  hl:SetColorTexture(1, 0.82, 0.35, 0.08)

  local function paint()
    local on = getter() == true
    tick:SetShown(on)
    if on then
      Chrome.SetBorderColor(box, 0.88, 0.68, 0.28, 0.95)
    else
      Chrome.SetBorderColor(box, Chrome.BORDER[1], Chrome.BORDER[2], Chrome.BORDER[3], 0.95)
    end
  end

  row:SetScript("OnClick", function()
    setter(not (getter() == true))
    paint()
    if onChange then
      onChange()
    end
  end)

  row.Refresh = paint
  paint()
  return row
end

function Chrome.Slider(parent, label, x, y, width, minV, maxV, step, fmtFn, getter, setter, onChange)
  local wrap = CreateFrame("Frame", nil, parent)
  wrap:SetSize(width, 40)
  wrap:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)

  local title = Chrome.Text(wrap, 11, label, Chrome.TEXT)
  title:SetPoint("TOPLEFT", wrap, "TOPLEFT", 0, 0)

  local valText = Chrome.Text(wrap, 11, "", Chrome.GOLD)
  valText:SetPoint("TOPRIGHT", wrap, "TOPRIGHT", 0, 0)

  local sl = CreateFrame("Slider", nil, wrap, "OptionsSliderTemplate")
  sl:SetSize(width, 16)
  sl:SetPoint("TOPLEFT", wrap, "TOPLEFT", 0, -16)
  sl:SetMinMaxValues(minV, maxV)
  sl:SetValueStep(step)
  if sl.SetObeyStepOnDrag then
    sl:SetObeyStepOnDrag(true)
  end
  if sl.Low then sl.Low:SetText("") end
  if sl.High then sl.High:SetText("") end
  if sl.Text then sl.Text:SetText("") end

  local updating = false
  local function roundStep(v)
    return math.floor(v / step + 0.5) * step
  end

  sl:SetScript("OnValueChanged", function(_, v)
    if updating then
      return
    end
    local rounded = roundStep(v)
    setter(rounded)
    valText:SetText(fmtFn(rounded))
    if onChange then
      onChange(rounded)
    end
  end)

  function wrap.Refresh()
    updating = true
    local v = tonumber(getter()) or minV
    sl:SetValue(v)
    valText:SetText(fmtFn(v))
    updating = false
  end

  wrap.Refresh()
  return wrap
end

function Chrome.SectionHeader(parent, text, x, y, width)
  local fs = Chrome.Text(parent, 12, text, Chrome.GOLD)
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 16)
  line:SetWidth(width or 200)
  line:SetColorTexture(0.85, 0.66, 0.28, 0.35)
  return y - 24
end

function Chrome.Bar(parent, w, h, fillColor)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(w, h)
  Chrome.Box(bar, { 0.04, 0.04, 0.045, 0.95 }, { 0.22, 0.22, 0.24, 0.85 }, 1)
  local fill = bar:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 1, 1)
  fill:SetWidth(1)
  fillColor = fillColor or Chrome.GOLD
  fill:SetColorTexture(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
  bar.fill = fill
  function bar:SetProgress(ratio, color)
    ratio = math.max(0, math.min(1, tonumber(ratio) or 0))
    if color then
      self.fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    end
    local width = w or 100
    if self.GetWidth then
      local cur = self:GetWidth()
      if type(cur) == "number" and not ns.IsSecret(cur) and cur > 4 then
        width = cur
      end
    end
    local maxW = math.max(1, width - 2)
    if ratio <= 0 then
      self.fill:Hide()
    else
      self.fill:SetWidth(math.max(1, maxW * ratio))
      self.fill:Show()
    end
  end
  bar:SetProgress(0)
  return bar
end
