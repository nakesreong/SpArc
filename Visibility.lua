---------------------------------------------------------------------------------------
--  SpArc/Visibility.lua — Zero-Taint Dynamic HUD Visibility & State-Driver Compiler
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module Visibility
--  @responsibility
--    1. Evaluates player out-of-combat hurt state (`HP < 100%`), danger state (`HP <= 35%`),
--       and Delve / Dungeon / Raid / PvP instance state in a 100% WoW 12.x Secret-Safe way.
--    2. Compiles human-readable visibility checkbox specifications (`visCombat`, `visTarget`,
--       `visHurt`, `visInstance`, `visGroup`, `visAlways`, `visOocOnly`, `visHideMounted`)
--       into native C++ `RegisterStateDriver` macro conditionals (zero combat taint!).
--    3. Evaluates the same checkbox rules live for non-secure HUD frames (`ResourceBar`, `HUD`).
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc

local UnitExists           = _G.UnitExists
local UnitHealth           = _G.UnitHealth
local UnitHealthMax        = _G.UnitHealthMax
local UnitAffectingCombat  = _G.UnitAffectingCombat
local IsMounted            = _G.IsMounted
local IsFlying             = _G.IsFlying
local UnitInVehicle        = _G.UnitInVehicle
local HasOverrideActionBar = _G.HasOverrideActionBar
local IsInInstance         = _G.IsInInstance
local IsInGroup            = _G.IsInGroup
local IsInRaid             = _G.IsInRaid
local pcall                = _G.pcall
local type                 = _G.type
local tostring             = _G.tostring
local table                = _G.table

local IsSecret = SpArc.IsSecret
local SafeBool = SpArc.SafeBool

local cachedHurtState = false
local cachedLowHPState = false
local cachedInstState = false

function SpArc:IsPlayerHurtSafe()
  local ok1, hp = pcall(UnitHealth, "player")
  local ok2, maxHp = pcall(UnitHealthMax, "player")
  if ok1 and ok2 and not IsSecret(hp) and not IsSecret(maxHp) and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
    cachedHurtState = hp < (maxHp - 1)
    cachedLowHPState = (hp / maxHp) <= 0.35
    return cachedHurtState
  end
  if _G.LowHealthFrame and _G.LowHealthFrame.IsShown and SafeBool(_G.LowHealthFrame.IsShown, _G.LowHealthFrame) then
    cachedHurtState = true
    cachedLowHPState = true
    return true
  end
  return cachedHurtState
end

function SpArc:IsPlayerLowHPSafe()
  local ok1, hp = pcall(UnitHealth, "player")
  local ok2, maxHp = pcall(UnitHealthMax, "player")
  if ok1 and ok2 and not IsSecret(hp) and not IsSecret(maxHp) and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
    cachedLowHPState = (hp / maxHp) <= 0.35
    return cachedLowHPState
  end
  if _G.LowHealthFrame and _G.LowHealthFrame.IsShown and SafeBool(_G.LowHealthFrame.IsShown, _G.LowHealthFrame) then
    cachedLowHPState = true
    return true
  end
  return false
end

function SpArc:IsPlayerInInstanceSafe()
  if _G.C_PartyInfo and _G.C_PartyInfo.IsDelveInProgress and SafeBool(_G.C_PartyInfo.IsDelveInProgress) then
    cachedInstState = true
    return true
  end
  if _G.C_PvP then
    local pvp = _G.C_PvP
    if (pvp.IsSoloShuffle and SafeBool(pvp.IsSoloShuffle))
      or (pvp.IsRatedSoloShuffle and SafeBool(pvp.IsRatedSoloShuffle))
      or (pvp.IsArena and SafeBool(pvp.IsArena))
      or (pvp.IsBattleground and SafeBool(pvp.IsBattleground))
      or (pvp.IsInBrawl and SafeBool(pvp.IsInBrawl)) then
      cachedInstState = true
      return true
    end
  end
  if IsInInstance then
    local ok, inInst, instType = pcall(IsInInstance)
    if ok and not IsSecret(inInst) then
      if inInst then
        cachedInstState = true
        return true
      end
      if not IsSecret(instType) and type(instType) == "string" then
        if instType == "party" or instType == "raid" or instType == "scenario" or instType == "pvp" or instType == "arena" then
          cachedInstState = true
          return true
        end
      end
    end
  end
  cachedInstState = false
  return false
end

function SpArc:MainVisualToVisSpec(v)
  v = v or SpArc.DEFAULT_VISUAL or {}
  return {
    visAlways      = (v.ufVisAlways == true),
    visCombat      = (v.ufVisCombat ~= false),
    visTarget      = (v.ufVisTarget ~= false),
    visHurt        = (v.ufVisHurt ~= false),
    visInstance    = (v.ufVisInstance ~= false),
    visGroup       = (v.ufVisGroup == true),
    visOocOnly     = (v.ufVisOocOnly == true),
    visHideMounted = (v.ufVisHideMounted ~= false),
  }
end

function SpArc:BuildStateDriverMacro(unit, visSpec, curHurt, curInst)
  if not unit then return "hide" end
  visSpec = visSpec or {}
  if curHurt == nil then curHurt = SpArc:IsPlayerHurtSafe() end
  if curInst == nil then curInst = SpArc:IsPlayerInInstanceSafe() end

  if unit:find("^boss") then
    if visSpec.visOocOnly then
      return "[combat] hide; [@" .. unit .. ",exists] show; hide"
    end
    return "[@" .. unit .. ",exists] show; hide"
  end

  local parts = {}
  if unit ~= "player" then
    parts[#parts + 1] = "[@" .. unit .. ",noexists] hide"
  end

  if visSpec.visOocOnly then
    parts[#parts + 1] = "[combat] hide"
  elseif visSpec.visCombat ~= false then
    parts[#parts + 1] = "[combat] show"
  end

  if visSpec.visHideMounted ~= false then
    if curInst then
      -- Inside Solo Shuffle / Arena / BG / Dungeons / Raids, sitting on a mount before gates open must NOT hide UnitFrames!
      parts[#parts + 1] = "[vehicleui][overridebar] hide"
    else
      parts[#parts + 1] = "[mounted][flying][vehicleui][overridebar] hide"
    end
  end

  if visSpec.visAlways or (visSpec.visHurt and curHurt) or (visSpec.visInstance ~= false and curInst) then
    parts[#parts + 1] = "show"
    return table.concat(parts, "; ")
  end

  if visSpec.visTarget then
    if unit == "target" or unit == "targettarget" then
      parts[#parts + 1] = "show"
      return table.concat(parts, "; ")
    else
      parts[#parts + 1] = "[@target,exists] show"
    end
  end

  if visSpec.visGroup then
    parts[#parts + 1] = "[group] show"
  end

  parts[#parts + 1] = "hide"
  return table.concat(parts, "; ")
end

function SpArc:EvaluateLiveVisibility(visSpec)
  visSpec = visSpec or {}
  local inCombat = SafeBool(UnitAffectingCombat, "player")
  if visSpec.visOocOnly and inCombat then
    return false
  end
  if not visSpec.visOocOnly and visSpec.visCombat ~= false and inCombat then
    return true
  end
  local curInst = SpArc:IsPlayerInInstanceSafe()
  if visSpec.visHideMounted ~= false then
    local mounted = false
    if curInst then
      mounted = SafeBool(UnitInVehicle, "player") or SafeBool(HasOverrideActionBar)
    else
      mounted = SafeBool(IsMounted) or SafeBool(IsFlying) or SafeBool(UnitInVehicle, "player") or SafeBool(HasOverrideActionBar)
    end
    if mounted then
      return false
    end
  end
  if visSpec.visAlways then return true end
  if visSpec.visHurt and SpArc:IsPlayerHurtSafe() then return true end
  if visSpec.visInstance ~= false and curInst then return true end
  if visSpec.visTarget and SafeBool(UnitExists, "target") then return true end
  if visSpec.visGroup and (SafeBool(IsInGroup) or SafeBool(IsInRaid)) then return true end
  return false
end

if SpArc.RecordModuleTick then
  SpArc:RecordModuleTick("Visibility", "Loaded")
end
