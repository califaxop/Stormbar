-- Moving Stormbar in Blizzard's Edit Mode (1.7.0), the same way as Hereabouts.
--
-- While Edit Mode is open (or while unlocked: /stb unlock), the bar gets a highlighted box like
-- Blizzard's own frames: blue, gold when selected, its name on it. Drag it to move the bar, click it
-- for a small panel in Edit Mode's own dialog look (the bar's options, snapping, reset).
--
-- Snapping: the bar's edges and middle lines are pulled to the nearest line within reach on
-- Blizzard's main frames (your unit frame, the action bars, the minimap...), the screen (its edges
-- and middle), and Edit Mode's grid while the grid shows. Gold guide lines show what it's caught on.
-- Hold Shift to place it freely. Placed against a frame, the bar stays attached to it: put under
-- your unit frame, it follows when that frame moves. Arrow keys nudge it (Shift: 10).
--
-- Stormbar never calls Edit Mode's own code (that can taint Blizzard's frames): it listens to Edit
-- Mode opening and closing (EventRegistry "EditMode.Enter" / "EditMode.Exit") and reads, never
-- changes, whether its grid shows and how far apart its lines are.
local _, ns = ...
local Edit = {}
ns.EditMode = Edit
local UI = ns.UI

local KEY = "castSwing"   -- the one piece that moves
local LABEL = "Stormbar"
local REACH = 10          -- how close (UI units) a line must be to catch
local MIN_W, MIN_H = 60, 18
local function Try(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and geterrorhandler then geterrorhandler()(err) end
end

-- what the bar can snap to (global frame names). Missing or hidden ones are skipped.
Edit.TARGETS = { "PlayerFrame", "TargetFrame", "FocusFrame", "PartyFrame", "MainActionBar", "MultiBarBottomLeft",
  "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "StanceBar", "PetActionBar", "Minimap", "MinimapCluster",
  "SiobiMinimapFrame", "XPPlannerFrame", "ChatFrame1", "BagsBar", "MicroMenuContainer" }
Edit.TARGET_NAMES = { PlayerFrame = "your unit frame", TargetFrame = "the target frame", FocusFrame = "the focus frame",
  PartyFrame = "the party frames", MainActionBar = "the main action bar", MultiBarBottomLeft = "action bar 2",
  MultiBarBottomRight = "action bar 3", MultiBarRight = "action bar 4", MultiBarLeft = "action bar 5",
  StanceBar = "the stance bar", PetActionBar = "the pet bar", Minimap = "the minimap", MinimapCluster = "the minimap",
  SiobiMinimapFrame = "the minimap", XPPlannerFrame = "Hereabouts", ChatFrame1 = "the chat", BagsBar = "the bags",
  MicroMenuContainer = "the menu" }

local function Frame() local m = ns.movers[KEY]; return m and m.frame end

---------------------------------------------------------------------------
-- Geometry (all in UIParent units)
---------------------------------------------------------------------------
local function U() return UIParent:GetEffectiveScale() end
-- a frame's rectangle: left, bottom, right, top
function Edit.Rect(f)
  if not (f and f.GetLeft) then return end
  local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
  if not (l and b and r and t) then return end
  local k = f:GetEffectiveScale() / U()
  return l * k, b * k, r * k, t * k
end

-- the lines of a rectangle on each axis, keyed by the anchor-point word they stand for
local function Lines(l, b, r, t)
  return { LEFT = l, CENTER = (l + r) / 2, RIGHT = r }, { BOTTOM = b, CENTER = (b + t) / 2, TOP = t }
end

-- what's on screen to snap to: { { name, l, b, r, t }, ... } (the screen itself first, name nil)
function Edit.Targets(self)
  local list = { { nil, 0, 0, UIParent:GetWidth(), UIParent:GetHeight() } }
  for _, name in ipairs(Edit.TARGETS) do
    local f = _G[name]
    if type(f) == "table" and f ~= self and f.IsVisible and f:IsVisible() then
      local l, b, r, t = Edit.Rect(f)
      if l and r - l > 4 and t - b > 4 then list[#list + 1] = { name, l, b, r, t } end
    end
  end
  return list
end

-- Edit Mode's grid, read only: its spacing while it shows, else nil
function Edit.Grid()
  local emf = _G.EditModeManagerFrame
  local grid = type(emf) == "table" and emf.Grid
  if not (type(grid) == "table" and grid.IsShown and grid:IsShown()) then return nil end
  local sp = grid.gridSpacing
  if type(sp) ~= "number" and type(emf.GetGridSpacing) == "function" then
    local ok, v = pcall(emf.GetGridSpacing, emf)
    if ok then sp = v end
  end
  return type(sp) == "number" and sp > 2 and sp or nil
end

-- Snap a rectangle (left, top, width, height) to targets and the grid. Returns the new left and top,
-- and what caught on each axis: { target, ours, theirs, value } (nil when free).
function Edit.Solve(l, t, w, h, targets, grid)
  local ours = { Lines(l, t - h, l + w, t) }
  local best = {}
  for axis = 1, 2 do
    local d0 = REACH + 0.001
    for _, tg in ipairs(targets) do
      local theirs = ({ Lines(tg[2], tg[3], tg[4], tg[5]) })[axis]
      for ok, ov in pairs(ours[axis]) do
        for tk, tv in pairs(theirs) do
          local d = math.abs(tv - ov)
          -- the screen's middle and its far edges only for the matching line (left edge to left...)
          if tg[1] == nil and tk ~= "CENTER" and ok ~= tk then d = math.huge end
          if d < d0 then d0 = d; best[axis] = { target = tg, ours = ok, theirs = tk, shift = tv - ov, value = tv } end
        end
      end
    end
  end
  local nl = l + (best[1] and best[1].shift or 0)
  local nt = t + (best[2] and best[2].shift or 0)
  -- the grid (centred on the screen like Edit Mode's) where nothing else caught
  if grid then
    local cx, cy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if not best[1] then
      local g = cx + math.floor((nl - cx) / grid + 0.5) * grid
      if math.abs(g - nl) <= REACH then best[1] = { grid = true, ours = "LEFT", value = g }; nl = g end
    end
    if not best[2] then
      local g = cy + math.floor((nt - cy) / grid + 0.5) * grid
      if math.abs(g - nt) <= REACH then best[2] = { grid = true, ours = "TOP", value = g }; nt = g end
    end
  end
  return nl, nt, best[1], best[2]
end

-- Where to save it: attached to what it caught (the vertical catch first: "under your unit
-- frame"), else to the screen; horizontally from the line that caught, so it stays aligned when
-- its width changes. Returns a position for db.pos (offsets in UIParent units, v = 2).
function Edit.Anchor(l, t, w, h, cx, cy)
  -- attached only to a frame it sits next to (within NEAR on the other axis): lined up with one
  -- across the screen, it's placed on the screen, so moving that frame doesn't drag the bar along
  local NEAR = 30
  local function near(c, vertical)
    local tg = c and c.target
    if not (tg and tg[1]) then return tg end -- (the screen: always)
    local gap
    if vertical then gap = math.max(0, tg[2] - (l + w), l - tg[4])  -- caught top/bottom: side by side?
    else gap = math.max(0, tg[3] - t, (t - h) - tg[5]) end          -- caught left/right: one above the other?
    return gap <= NEAR and tg or nil
  end
  local tg = near(cy, true) or near(cx, false) or { nil, 0, 0, UIParent:GetWidth(), UIParent:GetHeight() }
  local tx, ty = Lines(tg[2], tg[3], tg[4], tg[5])
  local ox, oy = Lines(l, t - h, l + w, t)
  local ourH = (cx and cx.target == tg and cx.ours) or "CENTER"
  local theirH = (cx and cx.target == tg and cx.theirs) or nil
  if not theirH then -- the target's nearest vertical line to ours
    local d0
    for k, v in pairs(tx) do local d = math.abs(v - ox[ourH]); if not d0 or d < d0 then d0, theirH = d, k end end
  end
  -- vertically: the line that caught (ours to theirs), else our top to their nearest line
  local ourV = (cy and cy.target == tg and cy.ours) or "TOP"
  local theirV = (cy and cy.target == tg and cy.theirs) or nil
  if not theirV then
    local d0
    for k, v in pairs(ty) do local d = math.abs(v - oy[ourV]); if not d0 or d < d0 then d0, theirV = d, k end end
  end
  local function word(v, hz)
    if v == "CENTER" and hz == "CENTER" then return "CENTER" end
    return (v == "CENTER" and "" or v) .. (hz == "CENTER" and "" or hz)
  end
  return { word(ourV, ourH), word(theirV, theirH), ox[ourH] - tx[theirH], oy[ourV] - ty[theirV], rel = tg[1], v = 2,
    abs = { l, t } }
end

-- where it's attached now, in words (the panel)
function Edit.Describe()
  local p = ns.db.pos[KEY]
  if not p then return "In its default spot." end
  if not (p.v and p.rel) then return "Placed on the screen." end
  local name = Edit.TARGET_NAMES[p.rel]
  return name and ("Attached to " .. name .. ".") or "Placed on the screen."
end

---------------------------------------------------------------------------
-- Dragging
---------------------------------------------------------------------------
local guides = CreateFrame("Frame", nil, UIParent)
guides:SetAllPoints(UIParent); guides:SetFrameStrata("TOOLTIP"); guides:Hide()
guides.x = guides:CreateTexture(nil, "OVERLAY"); guides.x:SetColorTexture(1, 0.82, 0.1, 0.85); guides.x:SetWidth(2)
guides.y = guides:CreateTexture(nil, "OVERLAY"); guides.y:SetColorTexture(1, 0.82, 0.1, 0.85); guides.y:SetHeight(2)
local function Guide(tex, catch, vertical)
  tex:SetShown(catch ~= nil)
  if not catch then return end
  tex:ClearAllPoints()
  if vertical then
    tex:SetPoint("TOP", UIParent, "TOPLEFT", catch.value, 0); tex:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", catch.value, 0)
  else
    tex:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, catch.value); tex:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, catch.value)
  end
end

local drag -- { dx, dy, w0, h0, l, t, w, h, cx, cy } while dragging
local driver = CreateFrame("Frame")
driver:Hide()
local function Cursor() local x, y = GetCursorPosition(); local u = U(); return x / u, y / u end
local function Step()
  local f = Frame()
  local x, y = Cursor()
  local w, h = drag.w0, drag.h0
  local s = f:GetEffectiveScale() / U()
  local l, t = x - drag.dx, y - drag.dy
  local cx, cy
  if not (IsShiftKeyDown and IsShiftKeyDown()) then
    local targets = (ns.db.snapFrames ~= false) and Edit.Targets(f) or {}
    local grid = ns.db.snapGrid and Edit.Grid() or nil
    l, t, cx, cy = Edit.Solve(l, t, w, h, targets, grid)
  end
  drag.l, drag.t, drag.w, drag.h, drag.cx, drag.cy = l, t, w, h, cx, cy
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / s, t / s)
  Guide(guides.x, cx, true); Guide(guides.y, cy, false)
  guides:Show()
  if Edit.box then Edit.box:Sync() end
end
driver:SetScript("OnUpdate", function() if drag then Try(Step) end end)
Edit._step = function() if drag then Step() end end -- (the offline tests' frame tick)

function Edit.BeginDrag()
  local l, b, r, t = Edit.Rect(Frame())
  if not l then return end
  local x, y = Cursor()
  drag = { dx = x - l, dy = y - t, w0 = r - l, h0 = t - b }
  driver:Show()
end

function Edit.EndDrag()
  if not drag then return end
  driver:Hide(); guides:Hide()
  local d = drag
  drag = nil
  if not d.l then return end -- (a click, not a drag)
  ns.db.pos[KEY] = Edit.Anchor(d.l, d.t, d.w, d.h, d.cx, d.cy)
  ns.PlaceMover(KEY)
  if Edit.box then Edit.box:Sync() end
  if Edit.panel and Edit.panel:IsShown() then Edit.panel:Refresh() end
end

---------------------------------------------------------------------------
-- Nudging (arrow keys while selected, like Edit Mode's own frames): 1 unit, 10 with Shift
---------------------------------------------------------------------------
function Edit.Nudge(dx, dy, quick)
  local p = ns.db.pos[KEY]
  if not (p and p.v) then
    local l, b, r, t = Edit.Rect(Frame())
    if not l then return end
    p = Edit.Anchor(l, t, r - l, t - b, nil, nil)  -- (where it is now, on the screen)
  end
  p[3], p[4] = p[3] + dx, p[4] + dy
  if p.abs then p.abs[1], p.abs[2] = p.abs[1] + dx, p.abs[2] + dy end
  ns.db.pos[KEY] = p
  ns.PlaceMover(KEY)
  if Edit.box then Edit.box:Sync() end
  if Edit.panel and Edit.panel:IsShown() and not quick then Edit.panel:Refresh() end
end
local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
-- held down, it keeps moving: after a short pause, about 30 steps a second, until it's let go
local HOLD, EVERY = 0.35, 0.03
local held = CreateFrame("Frame")
held:Hide()
held:SetScript("OnUpdate", function(self, dt)
  self.wait = self.wait - dt
  if self.wait > 0 then return end
  self.wait = EVERY
  local d = ARROWS[self.key]
  if not d then self:Hide(); return end
  local n = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
  Try(Edit.Nudge, d[1] * n, d[2] * n, true)
end)
function Edit.StopKey(key)
  if not held:IsShown() or (key and key ~= held.key) then return end
  held:Hide()
  held.key = nil
  Edit.Nudge(0, 0) -- (the panel catches up)
end
function Edit.OnKey(frame, key)
  local d = ARROWS[key]
  if frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput, frame, not d) end
  if not d then return end
  local n = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
  Edit.Nudge(d[1] * n, d[2] * n, true)
  held.key, held.wait = key, HOLD
  held:Show()
end
Edit._held = held -- (the offline tests' frame tick)

---------------------------------------------------------------------------
-- The box and the panel, in Edit Mode's own look
---------------------------------------------------------------------------
-- Blizzard's templates, when this client has them (checked, never assumed); otherwise a close
-- imitation. Using a template only styles our own frame; Blizzard's frames are never touched.
local function HasTemplate(name)
  if not (C_XMLUtil and C_XMLUtil.GetTemplateInfo) then return false end
  local ok, info = pcall(C_XMLUtil.GetTemplateInfo, name)
  return ok and info ~= nil
end
Edit.look = {}

local SCRIPTS = { "OnShow", "OnHide", "OnUpdate", "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnDragStart", "OnDragStop", "OnKeyDown" }
local function MakeBox()
  local b = CreateFrame("Frame", "StormbarEditBox", UIParent)
  b:SetFrameStrata("DIALOG")
  b:EnableMouse(true)
  -- Blizzard's selection box (the blue highlight, yellow when selected, the name on it)
  if HasTemplate("EditModeSystemSelectionTemplate") then
    local ok, sel = pcall(CreateFrame, "Frame", nil, b, "EditModeSystemSelectionTemplate")
    if ok and sel then
      for _, sc in ipairs(SCRIPTS) do pcall(sel.SetScript, sel, sc, nil) end  -- ours handle the mouse
      sel:SetAllPoints(b)
      sel:EnableMouse(false)
      if sel.SetLabelText then pcall(sel.SetLabelText, sel, LABEL)
      elseif sel.Label and sel.Label.SetText then sel.Label:SetText(LABEL) end
      if pcall(sel.ShowHighlighted, sel) then b.blizz = sel; Edit.look.box = "Edit Mode's own" end
      if not b.blizz then sel:Hide() end
    end
  end
  if not b.blizz then
    -- the imitation: Edit Mode's light blue box, gold when selected; the name only when pointed at
    Edit.look.box = "imitation"
    b.fill = b:CreateTexture(nil, "BACKGROUND"); b.fill:SetAllPoints()
    b.edges = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local e = b:CreateTexture(nil, "BORDER")
      e:SetPoint(pts[1]); e:SetPoint(pts[2])
      if i <= 2 then e:SetHeight(1) else e:SetWidth(1) end
      b.edges[i] = e
    end
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.label:SetPoint("CENTER"); b.label:SetText(LABEL)
    b.label:SetShadowOffset(1, -1)
  end
  function b:Paint()
    local sel, hover = self.selected, self:IsMouseOver()
    if self.blizz then
      pcall(sel and self.blizz.ShowSelected or self.blizz.ShowHighlighted, self.blizz)
      return
    end
    local r, g, bl = 0.45, 0.78, 1
    if sel then r, g, bl = 1, 0.82, 0.25 end
    self.fill:SetColorTexture(r, g, bl, sel and 0.12 or (hover and 0.24 or 0.16))
    for _, e in ipairs(self.edges) do e:SetColorTexture(r, g, bl, 0.95) end
    self.label:SetShown(sel or hover)
  end
  -- covers the bar (at least a usable size)
  function b:Sync()
    local l, bt, r, t = Edit.Rect(Frame())
    if not l then return end
    local w, h = math.max(r - l, MIN_W), math.max(t - bt, MIN_H)
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (l + r) / 2, (bt + t) / 2)
    self:SetSize(w, h)
  end
  b:SetScript("OnEnter", function(self) self:Paint() end)
  b:SetScript("OnLeave", function(self) self:Paint() end)
  b:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    Edit.Select(true)
    Edit.BeginDrag()
  end)
  b:SetScript("OnMouseUp", function() Edit.EndDrag() end)
  b:SetScript("OnHide", function() Edit.EndDrag() end)
  b:SetScript("OnKeyDown", function(self, key) Try(Edit.OnKey, self, key) end)
  b:SetScript("OnKeyUp", function(_, key) Try(Edit.StopKey, key) end)
  b:Hide()
  return b
end

-- the panel: Edit Mode's settings dialog (its translucent dialog border, white title, white labels,
-- the settings' sliders and checkboxes, the buttons stacked at the bottom)
local PANEL_W = 430
local function MakePanel()
  local p = CreateFrame("Frame", "StormbarEditPanel", UIParent, "BackdropTemplate")
  p:SetSize(PANEL_W, 400)
  p:SetFrameStrata("DIALOG"); p:SetToplevel(true)
  p:EnableMouse(true); p:SetMovable(true); p:SetClampedToScreen(true)
  p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving); p:SetScript("OnDragStop", p.StopMovingOrSizing)
  if HasTemplate("DialogBorderTranslucentTemplate") then
    local ok, border = pcall(CreateFrame, "Frame", nil, p, "DialogBorderTranslucentTemplate")
    if ok and border then border:SetAllPoints(); border:SetFrameLevel(p:GetFrameLevel()); p.border = border; Edit.look.panel = "Edit Mode's dialog border" end
  end
  if not p.border and p.SetBackdrop then
    Edit.look.panel = "imitation"
    p:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
  end
  local title = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  title:SetPoint("TOP", 0, -16); title:SetText(LABEL)
  local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() Edit.Select(false) end)
  p.where = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  p.where:SetPoint("TOP", 0, -40); p.where:SetWidth(PANEL_W - 50)
  -- the bar's options (the settings window's Bar page), then snapping
  local R = UI.Rows(p, { width = PANEL_W, label = 20, control = 140, y = -56, labelFont = "GameFontHighlight" })
  if ns.BarOptions then ns.BarOptions(R, 150) end
  local function S(key, default) return { function() local v = ns.db[key]; if v == nil then return default end return v end,
    function(v) ns.db[key] = v end } end
  R:Check("Snap to frames", S("snapFrames", true), nil, "Your unit frame, the action bars, the minimap, the chat... and the screen's edges and middle.")
  R:Check("Snap to the grid", S("snapGrid", true), nil, "Edit Mode's grid, while it shows.")
  local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 22, R.y - 6); hint:SetWidth(PANEL_W - 44); hint:SetJustifyH("LEFT")
  hint:SetText("Arrow keys move it (hold to keep going; Shift: faster). Hold Shift while dragging to place it freely.")
  local function Btn(y, text, fn)
    local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    b:SetSize(240, 24); b:SetPoint("BOTTOM", 0, y); b:SetText(text)
    b:SetScript("OnClick", fn)
    return b
  end
  Btn(44, "Reset To Default Position", function()
    ns.ResetPosition(KEY)
    if Edit.box then Edit.box:Sync() end
    p:Refresh()
  end)
  Btn(16, "All Stormbar Settings", function() if ns.OpenOptions then ns.OpenOptions() end end)
  p:SetHeight(-R.y + 6 + 28 + 80)
  function p:Refresh()
    self.where:SetText(Edit.Describe())
    R.Refresh()
  end
  p:Hide()
  return p
end

function Edit.Select(on)
  if not Edit.box then return end
  if not on then Edit.StopKey() end
  Edit.box.selected = on and true or false
  Edit.box:Paint()
  -- arrow keys while selected (other keys go on to the game: Escape still closes Edit Mode)
  if Edit.box.EnableKeyboard then pcall(Edit.box.EnableKeyboard, Edit.box, on and true or false) end
  if on then
    Edit.panel = Edit.panel or MakePanel()
    if not Edit.panel:IsShown() then
      Edit.panel:ClearAllPoints()
      local l, b, r, t = Edit.Rect(Edit.box)
      local ph = Edit.panel:GetHeight()
      if t and t + ph + 20 < UIParent:GetHeight() then
        Edit.panel:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (l + r) / 2, t + 12)
      elseif b then
        Edit.panel:SetPoint("TOP", UIParent, "BOTTOMLEFT", (l + r) / 2, b - 12)
      end
    end
    Edit.panel:Refresh()
    Edit.panel:Show()
  elseif Edit.panel then
    Edit.panel:Hide()
  end
end

-- after any change to the bar (size, scale, place): the box follows, the panel catches up
function Edit.Refresh()
  if Edit.box and Edit.box:IsShown() and not drag then Edit.box:Sync() end
  if Edit.panel and Edit.panel:IsShown() then Edit.panel.where:SetText(Edit.Describe()) end
end

-- Movable while Edit Mode is open (when "Move in Edit Mode" is on), or while unlocked
function Edit.Update()
  local movable = (not ns.db.locked) or (ns.db.editMode and ns.inEditMode)
  if movable then
    Edit.box = Edit.box or MakeBox()
    Edit.box:Sync()
    Edit.box:Paint()
    Edit.box:Show()
  elseif Edit.box then
    Edit.EndDrag()
    Edit.Select(false)
    Edit.box:Hide()
  end
end

local function SetEditMode(on)
  ns.inEditMode = on
  if not on and Edit.box then Edit.Select(false) end -- (Edit Mode closed: nothing stays selected)
  if ns.db then Edit.Update() end
end
function Edit.Hook()
  if Edit.hooked then return end
  Edit.hooked = true
  if type(EventRegistry) == "table" and type(EventRegistry.RegisterCallback) == "function" then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Enter", function() Try(SetEditMode, true) end, Edit)
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", function() Try(SetEditMode, false) end, Edit)
  end
  local f = Frame()
  if f and f.HookScript then f:HookScript("OnSizeChanged", function() Try(Edit.Refresh) end) end
  -- selecting one of Blizzard's frames, or clicking off, deselects ours (a hook runs after Edit
  -- Mode's own code and changes nothing of it)
  local emf = _G.EditModeManagerFrame
  for _, m in ipairs({ "SelectSystem", "ClearSelectedSystem" }) do
    if type(emf) == "table" and type(emf[m]) == "function" and hooksecurefunc then
      hooksecurefunc(emf, m, function() if Edit.box and Edit.box.selected then Try(Edit.Select, false) end end)
      Edit.look[m] = true
    end
  end
end

-- /stb editmode: what this client offers (for checking in game)
function Edit.Report()
  local L = {}
  L[#L + 1] = "box: " .. tostring(Edit.look.box or "not made yet (open Edit Mode)") .. ", panel: " .. tostring(Edit.look.panel or "not made yet (click the box)")
  L[#L + 1] = "templates: selection " .. tostring(HasTemplate("EditModeSystemSelectionTemplate")) .. ", dialog border "
    .. tostring(HasTemplate("DialogBorderTranslucentTemplate"))
  local g = Edit.Grid()
  L[#L + 1] = "grid: " .. (g and ("spacing " .. g) or "not showing (or its spacing can't be read)")
  L[#L + 1] = "deselect on Blizzard's selection: " .. tostring(Edit.look.SelectSystem and true or false)
  L[#L + 1] = "position: " .. Edit.Describe()
  return L
end
