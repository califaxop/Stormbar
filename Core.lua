-- Stormbar: shared namespace, settings, FlareUI style and moving (Edit Mode / unlock).
local ADDON, ns = ...
ns.name = ADDON

ns.isSecret = issecretvalue or function() return false end
function ns.Readable(v) return v ~= nil and not ns.isSecret(v) end
function ns.Print(...) print("|cff66bbffStormbar:|r", ...) end

ns.DEFAULTS = {
  locked        = true,
  editMode      = true,  -- movable while Blizzard's Edit Mode is open
  snapGrid      = true,  -- in Edit Mode, snap to Blizzard's grid while it shows
  snapFrames    = true,  -- snap to the frames nearby and the screen's edges and middle (1.7.0)
  hideBlizzCast = true,  -- hide Blizzard's cast bar (Stormbar replaces it)
  hideFlareCast = true,  -- hide FlareUI's Player Cast Bar (it replaces Blizzard's when FlareUI is on)
  hideFlareSwing = true, -- hide FlareUI's swing bar for the weapon Stormbar tracks
  swingWeapon   = "main", -- "main" | "off" | "ranged" (wands, guns, bows, thrown)
  scale         = 1.0,
  castSwing     = { width = 260, height = 16, showTime = true, hideIdle = false,
                    showIcon = true,       -- the weapon's icon beside the bar while it times your swings
                    showCastIcon = true,   -- the spell's icon while you cast or channel (1.6.0)
                    castColor = { 0.30, 0.55, 1.00 },     -- the bar while casting (1.6.0: blue, unlike the swing's bronze)
                    channelColor = { 0.30, 0.80, 0.30 },  -- ...while channelling
                    doneColor = { 0.20, 0.95, 0.30 } },  -- the bar's flash when a cast goes off
  pos           = {},
}

-- settings from the old, bigger Stormbar (action bars, weapons, totems) that no longer exist
local OBSOLETE = { "buttonSize", "spacing", "sideGap", "hideBlizzBars", "hideBlizzTotem", "sources",
  "showLeft", "showRight", "weapons", "totems", "pieceScale" }

local function Copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = Copy(x) end
  return t
end
local function Merge(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then dst[k] = Copy(v)
    elseif type(v) == "table" and type(dst[k]) == "table" and k ~= "pos" then Merge(dst[k], v) end
  end
end

function ns.LoadDB()
  StormbarDB = StormbarDB or {}
  for _, k in ipairs(OBSOLETE) do StormbarDB[k] = nil end
  if StormbarDB.pos then -- only the bar's own position is kept
    for k in pairs(StormbarDB.pos) do if k ~= "castSwing" then StormbarDB.pos[k] = nil end end
  end
  local cs = StormbarDB.castSwing
  if cs then
    cs.show = nil
    if cs.width == 0 then cs.width = 260 end -- "match the centre bar" no longer exists
    -- 1.6.0: the one Icon switch became two (swings, casts): casts start as it was
    if cs.showCastIcon == nil and cs.showIcon ~= nil then cs.showCastIcon = cs.showIcon end
  end
  Merge(StormbarDB, ns.DEFAULTS)
  ns.db = StormbarDB
end

function ns.ResetDB()
  wipe(StormbarDB)
  ns.LoadDB()
end

---------------------------------------------------------------------------
-- Combat-safe changes: secure frames can't be moved, shown or reconfigured in combat.
---------------------------------------------------------------------------
local queued = {}
function ns.OutOfCombat(key, fn)
  if InCombatLockdown() then queued[key] = fn; return false end
  fn(); return true
end
local cev = CreateFrame("Frame")
cev:RegisterEvent("PLAYER_REGEN_ENABLED")
cev:SetScript("OnEvent", function()
  local list = queued; queued = {}
  for _, fn in pairs(list) do pcall(fn) end
end)

---------------------------------------------------------------------------
-- FlareUI style (read from your installed FlareUI; nothing of FlareUI's is copied)
---------------------------------------------------------------------------
ns.FLARE_BRONZE = { 0.65, 0.49, 0.27 }       -- FlareUI's frame-border bronze (#A67D45)
ns.FLARE_SWING  = { 0.86, 0.65, 0.39 }       -- FlareUI's main-hand swing colour
local function LSM() return LibStub and LibStub("LibSharedMedia-3.0", true) end

function ns.FlareLoaded()
  return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("FlareUI"))
    or (IsAddOnLoaded and IsAddOnLoaded("FlareUI")) or false
end
function ns.UsingFlare() return ns.FlareLoaded() end -- FlareUI's look whenever it's installed

function ns.FlareMedia(kind, name, fallback)
  local lsm = LSM()
  return (lsm and lsm:Fetch(kind, name, true)) or fallback
end

-- EllesmereUI style (UI.lua: its skinning API): flat bars, a 1 px black border, its font
function ns.UsingEUI() return ns.UI and ns.UI.EUI and ns.UI.EUI() or nil end

-- A border around `region` (an icon or a bar): FlareUI Frames in bronze, or the game's tooltip border.
function ns.Border(owner, region, thin)
  local b = owner.SB_Border
  if not b then
    b = CreateFrame("Frame", nil, owner, "BackdropTemplate")
    owner.SB_Border = b
  end
  -- How far the border frame sits outside `region`. FlareUI draws its border line about 4 px in
  -- from the border frame's edge and keeps its bars 4 px inside (its INSET), so the fill and the
  -- dark background stop at the line instead of poking past it.
  local out
  b:SetFrameLevel(owner:GetFrameLevel() + 2)
  if ns.UsingEUI() then
    b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropBorderColor(0, 0, 0, 1)
    out = 1
  elseif ns.UsingFlare() then
    local file = ns.FlareMedia("border", thin and "FlareUI Thin" or "FlareUI Frames",
      "Interface/AddOns/FlareUI/Media/Borders/FlareUI-Frames.tga")
    local edge = (thin and file:find("Thin")) and 8 or 16
    b:SetBackdrop({ edgeFile = file, edgeSize = edge })
    local c = ns.FLARE_BRONZE
    b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
    out = edge == 8 and 4 or 3
  else
    -- the game's own tooltip border, so the bar looks native; its line sits about 3 px in
    b:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    b:SetBackdropBorderColor(0.86, 0.66, 0.36, 1) -- bronze, like the default frames' borders
    out = 3
  end
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", region, "TOPLEFT", -out, out)
  b:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", out, -out)
  b:Show()
  return b, out
end

function ns.BarTexture()
  if ns.UsingEUI() then return "Interface\\Buttons\\WHITE8X8" end -- (EllesmereUI's flat bars)
  if ns.UsingFlare() then
    return ns.FlareMedia("statusbar", "FlareUI Forever", "Interface\\TargetingFrame\\UI-StatusBar")
  end
  return "Interface\\TargetingFrame\\UI-StatusBar"
end

---------------------------------------------------------------------------
-- Movers: every top-level piece can be dragged while unlocked; positions are saved.
---------------------------------------------------------------------------
ns.movers = {}

-- A piece that can be moved (Edit Mode, or unlocked): EditMode.lua gives it Edit Mode's box,
-- snapping, arrow keys and panel (1.7.0, as Hereabouts). Positions are saved per piece.
function ns.RegisterMover(key, frame, label, default)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
  ns.movers[key] = { frame = frame, label = label, default = default }
end

-- Its saved place: 1.7.0's (v = 2) is attached to what it snapped to (rel, a frame's global name;
-- the screen when nil), offsets in UIParent units; if that frame is gone, its last spot on the
-- screen (abs: left, top). Older saves: { point, relPoint, x, y } on the screen, in the bar's units.
function ns.PlaceMover(key)
  local m = ns.movers[key]
  if not m then return end
  ns.OutOfCombat("place" .. key, function()
    local f = m.frame
    local p = ns.db.pos[key] or m.default
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end -- (no layout-cache position)
    f:ClearAllPoints()
    if p.v then
      local s = f:GetScale()
      local rel = p.rel and _G[p.rel]
      local ok = false
      if p.rel == nil or (type(rel) == "table" and rel.GetLeft) then
        ok = pcall(f.SetPoint, f, p[1], rel or UIParent, p[2], p[3] / s, p[4] / s)
      end
      if not ok and p.abs then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.abs[1] / s, p.abs[2] / s)
      end
    else
      f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    if ns.EditMode then ns.EditMode.Refresh() end
  end)
end

-- Movable when unlocked, or while Blizzard's Edit Mode is open (if that option is on).
ns.inEditMode = false
function ns.ApplyLock()
  if ns.EditMode then ns.EditMode.Update() end
end
function ns.HookEditMode()
  if ns.EditMode then ns.EditMode.Hook() end
end

function ns.ResetPosition(key)
  ns.db.pos[key] = nil
  ns.PlaceMover(key)
end

-- Hide a Blizzard frame by moving it into a hidden container (works even if Blizzard re-shows it).
local hider = CreateFrame("Frame", nil, UIParent)
hider:Hide()
ns.hider = hider
local origParent = {}
-- Another addon's frame (FlareUI's cast/swing bars): made invisible, never moved or changed
-- otherwise, so turning the option off simply shows it again. Re-applied if that addon
-- shows or fades it again.
local faded = {}
function ns.FadeFrame(name, hide)
  local frame = _G[name]
  if not frame then return false end
  -- never touch a frame we haven't hidden ourselves (FlareUI may be fading it on purpose)
  if not hide and not (faded[name] and faded[name].want) then return true end
  if not faded[name] then
    faded[name] = { want = false }
    local state = faded[name]
    local busy = false
    local function reapply(self)
      if state.want and not busy then busy = true; self:SetAlpha(0); busy = false end
    end
    frame:HookScript("OnShow", reapply)
    hooksecurefunc(frame, "SetAlpha", reapply)
  end
  local was = faded[name].want
  faded[name].want = hide
  if hide then frame:SetAlpha(0)
  elseif was then frame:SetAlpha(1) end -- un-hide once; after that it's FlareUI's again
  return true
end

function ns.HideBlizzard(frame, hide)
  if not frame then return end
  ns.OutOfCombat("hide" .. tostring(frame), function()
    if hide then
      if frame:GetParent() ~= hider then
        origParent[frame] = origParent[frame] or frame:GetParent() or UIParent
        pcall(frame.SetParent, frame, hider)
      end
    elseif origParent[frame] and frame:GetParent() == hider then
      pcall(frame.SetParent, frame, origParent[frame])
    end
  end)
end
