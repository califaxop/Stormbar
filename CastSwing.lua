-- One bar: your main-hand swing timer (with your equipped weapon's icon), replaced by your
-- cast bar (with the spell's icon) while you cast or channel, then back to the swing timer.
-- Swings come from Forever's own PLAYER_SWING event (your swings only, no combat log needed).
local _, ns = ...
local C = {}
ns.CastSwing = C
local isSecret = ns.isSecret

local f = CreateFrame("Frame", "StormbarCastSwing", UIParent)
f:SetSize(260, 16)
-- above FlareUI's bars (its resource bars use MEDIUM levels 10-114, its cast bar 130)
f:SetFrameStrata("MEDIUM")
f:SetFrameLevel(140)
local bar = CreateFrame("StatusBar", nil, f)
bar:SetMinMaxValues(0, 1)
local bg = bar:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.55)
local icon = f:CreateTexture(nil, "ARTWORK")
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local iconBorder = CreateFrame("Frame", nil, f) -- holds the icon's own border

-- Show `tex` beside the bar (nil hides the icon and its border). `cast`: a spell's icon (its own
-- switch), else the weapon's.
local function SetIcon(tex, cast)
  local db = ns.db.castSwing
  local on = cast and db.showCastIcon or (not cast and db.showIcon)
  if tex and not isSecret(tex) and on then
    icon:SetTexture(tex); icon:Show()
    if iconBorder.SB_Border then iconBorder.SB_Border:Show() end
  else
    icon:Hide()
    if iconBorder.SB_Border then iconBorder.SB_Border:Hide() end
  end
end
local spark = bar:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD"); spark:SetWidth(12)
local leftText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
leftText:SetPoint("LEFT", 6, 0); leftText:SetJustifyH("LEFT")
local rightText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
-- the time on the right is set only when what it shows changes (not every frame)
local rightShown
local function SetRight(t)
  if t ~= rightShown then rightShown = t; rightText:SetText(t) end
end
local function SetRightTime(left)
  if not ns.db.castSwing.showTime then SetRight(""); return end
  local tenths = math.floor(math.max(0, left) * 10 + 0.5)
  if tenths ~= rightShown then rightShown = tenths; rightText:SetText(format("%.1f", tenths / 10)) end
end
rightText:SetPoint("RIGHT", -6, 0)
leftText:SetPoint("RIGHT", rightText, "LEFT", -6, 0); leftText:SetWordWrap(false)

local COLORS = {
  cast    = { 0.30, 0.55, 1.00 },   -- (the settings' Cast colour; these are only the fallbacks)
  channel = { 0.30, 0.80, 0.30 },
  fail    = { 0.90, 0.20, 0.20 },
  done    = { 0.20, 0.95, 0.30 },  -- a cast that went off
  swing   = { 0.80, 0.62, 0.36 },
}
-- The weapon whose swings are shown: its swing type (Forever's PLAYER_SWING), inventory slot,
-- label (the game's own text), FlareUI's matching swing bar and FlareUI's colour for it.
local SWING = Enum and Enum.PlayerSwingType or {}
local WEAPONS = {
  main   = { type = SWING.MainHand, slot = 16, text = _G.SWING_TIMER_MAIN_HAND or "Main Hand",
             flare = "FlareUI_Resource_swingMain",   color = { 0.86, 0.65, 0.39 } },
  off    = { type = SWING.OffHand,  slot = 17, text = _G.SWING_TIMER_OFF_HAND or "Off Hand",
             flare = "FlareUI_Resource_swingOff",    color = { 0.72, 0.54, 0.32 } },
  ranged = { type = SWING.Ranged,   slot = 18, text = _G.SWING_TIMER_RANGED or "Ranged",
             flare = "FlareUI_Resource_swingRanged", color = { 0.45, 0.68, 0.40 } },
}
C.WEAPONS = WEAPONS
local function Tracked() return WEAPONS[ns.db.swingWeapon] or WEAPONS.main end

-- state
local mode = "idle"       -- "idle" | "swing" | "cast" | "channel" | "fail" | "done" | "pending"
local castStart, castEnd = 0, 0
local swingStart, swingDur = 0, 0
local failUntil = 0
local castGUID            -- the cast on the bar (events about other casts are ignored)
local castName
local failAt, pendingUntil, pendingText = 0, 0, nil

-- How long to wait for the game to confirm a cast before showing "Interrupted" (1.7.1): moving in
-- the last moment, the client says "interrupted" and the server confirms the cast went off one
-- round trip later. So the waits follow your latency (GetNetStats: the higher of home and world,
-- capped at 1 s; read each time, as it changes), never shorter than before (1.2.1's 0.3 s and 0.6 s).
local function Latency()
  if type(GetNetStats) ~= "function" then return nil end
  local ok, _, _, home, world = pcall(GetNetStats)
  if not ok then return nil end
  local function ms(v) if ns.Readable(v) and type(v) == "number" and v > 0 then return v end return 0 end
  local l = math.max(ms(home), ms(world))
  if l <= 0 then return nil end
  return math.min(l, 1000) / 1000
end
C.Latency = Latency
-- (1) an interrupt this close to the cast's end waits this long for the confirmation;
-- (2) a confirmation this soon after "Interrupted" showed still turns it green
function C.Windows()
  local lat = Latency() or 0
  return math.max(0.3, lat + 0.15), math.max(0.6, lat * 1.5 + 0.2)
end

local function SwingColor()
  return ns.UsingFlare() and Tracked().color or COLORS.swing
end

local function SetColor(c) bar:SetStatusBarColor(c[1], c[2], c[3]) end

-- The icon beside the bar while it's a swing timer: the main-hand weapon you have equipped.
local function ShowWeaponIcon()
  SetIcon(GetInventoryItemTexture("player", Tracked().slot))
end

local function ShowSwingIdle()
  mode = (GetTime() < swingStart + swingDur) and "swing" or "idle"
  SetColor(SwingColor())
  ShowWeaponIcon()
  leftText:SetText(Tracked().text)
  if mode == "idle" then
    bar:SetValue(0); spark:Hide(); SetRight(ns.db.castSwing.showTime and "0.0" or "")
  end
  f:SetAlpha((mode == "idle" and ns.db.castSwing.hideIdle) and 0 or 1)
end

local function StartCast(channel)
  local name, _, tex, startMS, endMS
  if channel then name, _, tex, startMS, endMS = UnitChannelInfo("player")
  else name, _, tex, startMS, endMS = UnitCastingInfo("player") end
  if not name or isSecret(startMS) or isSecret(endMS) then return end
  mode = channel and "channel" or "cast"
  castStart, castEnd = startMS / 1000, endMS / 1000
  local cs = ns.db.castSwing
  SetColor(channel and (cs.channelColor or COLORS.channel) or (cs.castColor or COLORS.cast))
  castName = ns.Readable(name) and name or ""
  -- some objects' casts come with the game's missing-text placeholder ("Opening - No Text")
  castName = castName:gsub("%s*%-%s*[Nn]o [Tt]ext%s*$", "")
  leftText:SetText(castName)
  SetIcon(tex, true) -- the spell being cast
  f:SetAlpha(1)
end

-- is this event about the cast on the bar? (if the game hides the ID, assume it is)
local function Mine(guid)
  if castGUID == nil or guid == nil or isSecret(guid) or isSecret(castGUID) then return true end
  return guid == castGUID
end

-- a cast (or channel) that completed: the full bar flashes green for a moment. Also overrides an
-- interrupt shown in the last moment, when the game then confirms the cast went through.
local function CastDone()
  local _, late = C.Windows()
  local lateFail = (mode == "fail" and GetTime() - failAt < late)
  if mode ~= "cast" and mode ~= "channel" and mode ~= "pending" and not lateFail then return end
  mode = "done"; failUntil = GetTime() + 0.4
  SetColor(ns.db.castSwing.doneColor or COLORS.done); bar:SetValue(1); spark:Hide(); SetRight("")
  if castName then leftText:SetText(castName) end
end

local function EndCast(failed)
  if mode ~= "cast" and mode ~= "channel" then return end
  if failed then
    local now = GetTime()
    -- moving in the last moment: the client says "interrupted" before the server confirms the cast
    -- went through. Wait a moment for that before showing red.
    local wait, late = C.Windows()
    if mode == "cast" and now >= castEnd - wait then
      mode = "pending"; pendingUntil = now + wait; pendingText = failed
      bar:SetValue(1); spark:Hide(); SetRight("")
      return
    end
    mode = "fail"; failUntil = now + math.max(0.5, late); failAt = now
    SetColor(COLORS.fail); bar:SetValue(1); spark:Hide()
    leftText:SetText(failed); SetRight("")
  elseif mode == "channel" and GetTime() >= castEnd - 0.25 then
    CastDone() -- the channel ran to its end
  else
    ShowSwingIdle() -- cancelled
  end
end

f:SetScript("OnUpdate", function()
  local now = GetTime()
  if mode == "cast" or mode == "channel" then
    local total = castEnd - castStart
    local p = total > 0 and (now - castStart) / total or 1
    if p >= 1 then
      if mode == "channel" then CastDone(); return end
      -- a cast: hold it full until the game says it went off (then green) or stopped
      bar:SetValue(1); spark:Hide(); SetRight("")
      if now > castEnd + math.max(0.5, (C.Windows()) + 0.2) then ShowSwingIdle() end
      return
    end
    if mode == "channel" then p = 1 - p end
    bar:SetValue(p)
    spark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * p, 0); spark:Show()
    SetRightTime(castEnd - now)
  elseif mode == "pending" then
    -- no confirmation came: it really was interrupted
    if now >= pendingUntil then
      local _, late = C.Windows()
      mode = "fail"; failUntil = now + math.max(0.5, late); failAt = now
      SetColor(COLORS.fail); leftText:SetText(pendingText or (_G.INTERRUPTED or "Interrupted"))
    end
  elseif mode == "fail" or mode == "done" then
    if now >= failUntil then ShowSwingIdle() end
  elseif mode == "swing" then
    local p = swingDur > 0 and (now - swingStart) / swingDur or 1
    if p >= 1 then ShowSwingIdle(); return end
    bar:SetValue(p)
    spark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * p, 0); spark:Show()
    SetRightTime(swingStart + swingDur - now)
  end
end)

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "PLAYER_SWING" then
    local duration, swingType = arg1, arg2
    if isSecret(duration) or isSecret(swingType) then return end
    local want = Tracked().type
    if want ~= nil and swingType ~= want then return end -- a different weapon's swing
    swingStart, swingDur = GetTime(), duration or 0
    if mode == "idle" or mode == "swing" then
      mode = "swing"; SetColor(SwingColor()); ShowWeaponIcon(); leftText:SetText(Tracked().text); f:SetAlpha(1)
    end
  elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
    if event == "UNIT_SPELLCAST_START" then castGUID = arg2 end
    StartCast(false)
  elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
    if event == "UNIT_SPELLCAST_CHANNEL_START" then castGUID = arg2 end
    StartCast(true)
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    -- instant casts have no bar: nothing to flash
    if Mine(arg2) and (mode == "cast" or mode == "pending" or mode == "fail") then CastDone() end
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
    if Mine(arg2) then EndCast(_G.INTERRUPTED or "Interrupted") end
  elseif event == "UNIT_SPELLCAST_FAILED" then
    -- e.g. a queued next spell that couldn't start: not about the cast on the bar
    if mode == "cast" and Mine(arg2) then EndCast(_G.FAILED or "Failed") end
  elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    EndCast(nil)
  elseif event == "PLAYER_DEAD" then
    swingDur = 0; ShowSwingIdle()
  elseif event == "PLAYER_ENTERING_WORLD" then
    C.ApplyFlare()
    C_Timer.After(2, C.ApplyFlare) -- FlareUI builds its bars around now
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if mode == "idle" or mode == "swing" then ShowWeaponIcon() end -- swapped weapons
  end
end)

local lastWeapon
function C.Apply()
  if lastWeapon and lastWeapon ~= ns.db.swingWeapon then swingDur = 0 end -- switched weapons
  lastWeapon = ns.db.swingWeapon
  local db = ns.db.castSwing
  local h = db.height
  local w = db.width or 260
  f:SetScale(ns.db.scale)
  f:SetSize(w, h)
  icon:ClearAllPoints()
  icon:SetSize(h, h); icon:SetPoint("LEFT", f, "LEFT", 0, 0)
  iconBorder:SetAllPoints(icon)
  local _, out = ns.Border(iconBorder, icon, true)
  -- room for the icon's border and the bar's border side by side, plus a small gap
  local gap = 2 * (out or 1) + 2
  bar:ClearAllPoints()
  -- (room for the icon if either is shown, so the bar doesn't jump when a cast starts)
  bar:SetPoint("TOPLEFT", f, "TOPLEFT", (db.showIcon or db.showCastIcon) and (h + gap) or 0, 0)
  bar:SetPoint("BOTTOMRIGHT")
  bar:SetStatusBarTexture(ns.BarTexture())
  spark:SetHeight(h * 2.2)
  ns.Border(f, bar, true)
  -- text: EllesmereUI's font in its style, else the game's
  local S = ns.UsingEUI()
  local okF, path, flag = false
  if S then okF, path, flag = pcall(S.GetFont) end
  for _, t in ipairs({ leftText, rightText }) do
    if okF and type(path) == "string" then t:SetFont(path, 11, flag or "") else t:SetFontObject("GameFontHighlightSmall") end
  end
  f:Show()
  if mode == "idle" or mode == "swing" then ShowSwingIdle() end
  C.ApplyBlizzCast()
  C.ApplyFlare()
end

-- Blizzard's own cast bar is replaced by this one. It's switched off the way Blizzard itself does when
-- another bar takes its place (SetAndUpdateShowCastbar, CastingBarFrame.lua: it then never shows on a
-- cast). Hiding it by parking it on a hidden frame (1.5.1) didn't last: Edit Mode's "lock to player
-- frame" puts it back on the player frame (PlayerFrame_AttachCastBar) at every login and loading
-- screen. If Blizzard switches it back on (when another bar stops replacing it), it's switched off
-- again. Clients without the switch: parked as before.
local castHooked = false
function C.ApplyBlizzCast()
  local hide = ns.db.hideBlizzCast and true or false
  local pc = _G.PlayerCastingBarFrame
  if type(pc) == "table" and type(pc.SetAndUpdateShowCastbar) == "function" then
    if not castHooked then
      hooksecurefunc(pc, "SetAndUpdateShowCastbar", function(self, show)
        if show and ns.db.hideBlizzCast then self:SetAndUpdateShowCastbar(false) end
      end)
      castHooked = true
    end
    pc:SetAndUpdateShowCastbar(not hide)
    ns.HideBlizzard(pc, false) -- (puts back a bar 1.5.1 parked this session)
    C.blizzCast = "switched " .. (hide and "off" or "on")
  elseif type(pc) == "table" then
    ns.HideBlizzard(pc, hide)
    C.blizzCast = hide and "parked (no switch on this client)" or "shown"
  end
  local old = _G.CastingBarFrame
  if type(old) == "table" and old ~= pc then ns.HideBlizzard(old, hide) end
end

-- FlareUI's own cast bar and Main Hand swing bar (FlareUI makes them after login,
-- so this runs again a moment later).
-- EllesmereUI's looks changed (its skin arrived at login, or the player recoloured it)
function ns.OnLooksChanged() if ns.db then C.Apply() end end

function C.ApplyFlare()
  ns.FadeFrame("FlareUI_UF_PlayerCastBar", ns.db.hideFlareCast)
  -- only FlareUI's bar for the weapon Stormbar tracks; its other swing bars are left alone
  for key, w in pairs(WEAPONS) do
    ns.FadeFrame(w.flare, ns.db.hideFlareSwing and key == ns.db.swingWeapon)
  end
end

-- /stb debug and the bug report: the bar, what it's doing, the bars it replaces
function C.DebugLines()
  local L = {}
  local p, _, rp, x, y = f:GetPoint()
  L[#L + 1] = format("bar: shown=%s visible=%s alpha=%.2f scale=%.2f size=%dx%d at %s/%s %.0f,%.0f strata=%s level=%d",
    tostring(f:IsShown()), tostring(f:IsVisible()), f:GetEffectiveAlpha() or 0, f:GetEffectiveScale() or 0,
    f:GetWidth() or 0, f:GetHeight() or 0, tostring(p), tostring(rp), x or 0, y or 0, tostring(f:GetFrameStrata()), f:GetFrameLevel() or 0)
  L[#L + 1] = "mode: " .. mode .. ", swing event: " .. tostring(C.swingEventOK)
  local lat = Latency()
  local wait, late = C.Windows()
  L[#L + 1] = format("latency %s: waits %.2f s for a cast's confirmation, %.2f s to turn a red \"Interrupted\" green",
    lat and format("%d ms", lat * 1000 + 0.5) or "unknown", wait, late)
  L[#L + 1] = "tracking: " .. Tracked().text
  local pc = _G.PlayerCastingBarFrame
  if type(pc) == "table" then
    L[#L + 1] = format("Blizzard's cast bar: %s, its switch %s, on %s", tostring(C.blizzCast or "not set"),
      tostring(pc.showCastbar), tostring(pc.GetParent and pc:GetParent() and pc:GetParent().GetName and pc:GetParent():GetName() or "?"))
  end
  for _, name in ipairs({ "PlayerCastingBarFrame", "FlareUI_UF_PlayerCastBar", Tracked().flare }) do
    local o = _G[name]
    L[#L + 1] = name .. ": " .. (o and format("exists, visible=%s, alpha=%.2f", tostring(o:IsVisible()), o:GetEffectiveAlpha() or 0) or "not found")
  end
  return L
end
function C.Debug() for _, l in ipairs(C.DebugLines()) do ns.Print(l) end end
function C.Mode() return mode end

function C.Init()
  ns.RegisterMover("castSwing", f, "Swing / Cast", { "BOTTOM", "BOTTOM", 0, 200 })
  ns.PlaceMover("castSwing")
  C.swingEventOK = pcall(ev.RegisterEvent, ev, "PLAYER_SWING")
  if not C.swingEventOK then
    ns.Print("this client has no swing event; the swing timer is off (the cast bar still works).")
  end
  ev:RegisterEvent("PLAYER_DEAD")
  ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
  ev:RegisterEvent("PLAYER_ENTERING_WORLD")
  for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    ev:RegisterUnitEvent(e, "player")
  end
  C.Apply()
end
