---------------------------------------------------------------------------------------
--  SpArc/CombatLogger.lua — Dual-Contour Combat Black Box, Coach & Details/DM Harvester
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module CombatLogger
--  @responsibility
--    1. Contour A (Native Disk X-Ray): Automatically enables `advancedCombatLogging=1`
--       and `LoggingCombat(true)` inside Arena, Solo Shuffle, Battlegrounds, Dungeons,
--       Raids, Scenarios (Mage Tower), and Delves, cleanly stopping & flushing on exit.
--    2. Contour B (In-Game Black Box & Mistake Coach): Zero-taint, 100% Secret-Safe
--       per-fight recorder tracking:
--         • Player casts vs SpArc `#1..#3` recommendations & reaction latency (ms);
--         • GCD downtime gaps (`>= 2.3s` idle with ready spell on arc) & active uptime %;
--         • Clipped protected channels (`Void Torrent`, `Convoke`, `Fists of Fury`, etc.);
--         • Unused ready defensive saves (`Dispersion`, `Desperate Prayer`, etc.) at low HP / Death;
--         • Post-combat un-secreted harvest from WoW 12.0 `C_DamageMeter`, `Details!`, `Skada`,
--           PvP Scoreboard (`C_PvP`), and `C_DeathRecap` last-hits forensics!
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc
if not SpArc or SpArc._combatLoggerLoaded then return end
SpArc._combatLoggerLoaded = true

local CreateFrame = _G.CreateFrame
local GetTime = _G.GetTime
local InCombatLockdown = _G.InCombatLockdown
local UnitExists = _G.UnitExists
local UnitCanAttack = _G.UnitCanAttack
local UnitIsDeadOrGhost = _G.UnitIsDeadOrGhost
local UnitGUID = _G.UnitGUID
local UnitName = _G.UnitName
local UnitClass = _G.UnitClass
local IsMounted = _G.IsMounted
local GetZoneText = _G.GetZoneText
local GetRealZoneText = _G.GetRealZoneText
local GetInstanceInfo = _G.GetInstanceInfo
local LoggingCombat = _G.LoggingCombat
local C_Timer = _G.C_Timer
local C_Map = _G.C_Map
local C_PvP = _G.C_PvP
local C_DamageMeter = _G.C_DamageMeter
local C_DeathRecap = _G.C_DeathRecap
local C_RestrictedActions = _G.C_RestrictedActions
local Enum = _G.Enum
local date = _G.date
local pcall = _G.pcall
local ipairs = _G.ipairs
local pairs = _G.pairs
local select = _G.select
local tonumber = _G.tonumber
local tostring = _G.tostring
local type = _G.type
local math = _G.math
local table = _G.table
local string = _G.string

local IsSecret = SpArc.IsSecret
local SafeBool = SpArc.SafeBool
local st = SpArc.state

---------------------------------------------------------------------------------------
--  LOCALIZATION STRINGS (COMBAT COACH & FIGHT LOGGER)
---------------------------------------------------------------------------------------
if SpArc.RegisterStrings then
  SpArc:RegisterStrings({
    NAV_7 = "Combat Log & Debug",
    M7_TITLE = "Combat Black Box, Mistake Coach & Telemetry",
    CL_TAB_COACH = "Combat Coach & Fights",
    CL_TAB_DEBUG = "Tech Telemetry & Debug",
    CK_CL_ENABLE = "Record In-Game Fight History, Mistakes & Details!/DamageMeter Summaries",
    CK_CL_DISK_AUTO = "Auto-Record Full WoWCombatLog.txt in Arena / Shuffle / Mythic+ / Raids / Tower",
    CK_CL_DISK_WORLD = "Also Record WoWCombatLog.txt in Open World & Training Dummies",
    CL_BTN_PREV = "< Newer",
    CL_BTN_NEXT = "Older >",
    CL_BTN_ALL = "Show All Recent",
    CL_BTN_CLEAR = "Clear Fight History",
    CL_DISK_ON = "|cff00ff96● Disk Log: RECORDING (_retail_/Logs/WoWCombatLog)|r",
    CL_DISK_STANDBY = "|cffffd100○ Disk Log: STANDBY (Auto-starts in Arena/Instance)|r",
    CL_DISK_OFF = "|cff8899aa○ Disk Log: OFF|r",
    MSG_CL_DISK_START = "|cffa335ee[SpArc Coach]|r |cff00ff96WoWCombatLog recording STARTED|r (%s).",
    MSG_CL_DISK_STOP = "|cffa335ee[SpArc Coach]|r |cffffd100WoWCombatLog FLUSHED & STOPPED|r (left instance).",
  }, {
    NAV_7 = "Бои и Телеметрия",
    M7_TITLE = "Чёрный ящик боёв, Разбор ошибок (Details!) и Телеметрия",
    CL_TAB_COACH = "Разбор боёв и Ошибки",
    CL_TAB_DEBUG = "Тех-телеметрия и Debug",
    CK_CL_ENABLE = "Записывать историю боёв, ошибки ротации/сейвов и сводку Details! / DamageMeter",
    CK_CL_DISK_AUTO = "Авто-запись полного WoWCombatLog.txt на Арене / в Шаффле / Ключах / Рейдах / Башне",
    CK_CL_DISK_WORLD = "Писать WoWCombatLog.txt также в открытом мире и на манекенах",
    CL_BTN_PREV = "< Свежее",
    CL_BTN_NEXT = "Старее >",
    CL_BTN_ALL = "Все бои подряд",
    CL_BTN_CLEAR = "Очистить историю боёв",
    CL_DISK_ON = "|cff00ff96● Запись на диск: АКТИВНА (_retail_/Logs/WoWCombatLog)|r",
    CL_DISK_STANDBY = "|cffffd100○ Запись на диск: ОЖИДАНИЕ ИНСТА / АРЕНЫ|r",
    CL_DISK_OFF = "|cff8899aa○ Запись на диск: ВЫКЛ|r",
    MSG_CL_DISK_START = "|cffa335ee[SpArc Разбор]|r |cff00ff96Запись WoWCombatLog ВКЛЮЧЕНА|r (%s).",
    MSG_CL_DISK_STOP = "|cffa335ee[SpArc Разбор]|r |cffffd100WoWCombatLog СОХРАНЁН НА ДИСК|r (выход из инста).",
  })
end

---------------------------------------------------------------------------------------
--  1. HELPERS & NUMBER FORMATTERS
---------------------------------------------------------------------------------------
local MAX_SAVED_FIGHTS = 20
local MIN_FIGHT_DURATION_SEC = 4.0
local GCD_GAP_THRESHOLD_SEC = 2.35

local function SafeStr(v, fallback)
  if v == nil or IsSecret(v) then return fallback or "" end
  if type(v) == "string" then return v end
  if type(v) == "number" or type(v) == "boolean" then return tostring(v) end
  return fallback or ""
end

local function SafeNum(v, fallback)
  if v == nil or IsSecret(v) or type(v) ~= "number" then
    return fallback
  end
  return v
end

local function FormatCompactNum(n)
  n = SafeNum(n, 0) or 0
  if n >= 1000000 then
    return string.format("%.2fM", n / 1000000)
  elseif n >= 1000 then
    return string.format("%.1fK", n / 1000)
  end
  return string.format("%d", math.floor(n + 0.5))
end

local function FormatDuration(sec)
  sec = math.max(0, SafeNum(sec, 0) or 0)
  local m = math.floor(sec / 60)
  local s = sec - (m * 60)
  if m > 0 then
    return string.format("%dm%04.1fs", m, s)
  end
  return string.format("%.1fs", s)
end

local function GetClockStr(fmt)
  if date then
    local ok, s = pcall(date, fmt or "%Y-%m-%d %H:%M:%S")
    if ok and type(s) == "string" then return s end
  end
  return string.format("%.1fs", GetTime())
end

---------------------------------------------------------------------------------------
--  2. CONTOUR A: SMART NATIVE DISK `WoWCombatLog.txt` AUTO-RECORDER
---------------------------------------------------------------------------------------
local diskStartedBySpArc = false

local function GetCurrentActivityZoneTag()
  if C_PvP then
    if (C_PvP.IsSoloShuffle and SafeBool(C_PvP.IsSoloShuffle))
      or (C_PvP.IsRatedSoloShuffle and SafeBool(C_PvP.IsRatedSoloShuffle)) then
      return true, "Solo Shuffle"
    end
    if C_PvP.IsArena and SafeBool(C_PvP.IsArena) then
      return true, "Arena"
    end
    if C_PvP.IsBattleground and SafeBool(C_PvP.IsBattleground) then
      return true, "Battleground"
    end
    if C_PvP.IsInBrawl and SafeBool(C_PvP.IsInBrawl) then
      return true, "PvP Brawl"
    end
  end
  if C_Map and C_Map.GetBestMapForUnit then
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if okM and not IsSecret(mapID) and mapID == 715 then
      return true, "Mage Tower"
    end
  end
  if GetInstanceInfo then
    local okI, instName, instType, _, diffName, _, _, instanceID = pcall(GetInstanceInfo)
    if okI and not IsSecret(instType) and type(instType) == "string" and instType ~= "none" then
      local cleanName = SafeStr(instName, instType)
      local cleanDiff = SafeStr(diffName, "")
      if cleanDiff ~= "" then
        return true, cleanName .. " (" .. cleanDiff .. ")"
      end
      return true, cleanName
    end
    if okI and not IsSecret(instanceID) and instanceID == 1684 then
      return true, "Mage Tower"
    end
  end
  if SpArc.IsPlayerInInstanceSafe and SpArc:IsPlayerInInstanceSafe() then
    return true, "Instance"
  end
  return false, SafeStr(GetRealZoneText and select(2, pcall(GetRealZoneText)) or nil, "Open World")
end

function SpArc:IsDiskCombatLogging()
  if not LoggingCombat then return false, false end
  local ok, state = pcall(LoggingCombat)
  if ok and not IsSecret(state) and state == true then
    return true, diskStartedBySpArc
  end
  return false, false
end

function SpArc:SyncDiskCombatLog(silent)
  if not LoggingCombat then return end
  local db = SpArc:EnsureDB()
  local v = (db and db.visual) or SpArc.DEFAULT_VISUAL or {}
  local autoOn = (v.clAutoDiskLog ~= false)
  local worldOn = (v.clDiskLogOpenWorld == true)
  local inInst, zoneLabel = GetCurrentActivityZoneTag()
  local wantDiskLog = (autoOn and inInst) or worldOn
  local isCurrentlyLogging = SpArc:IsDiskCombatLogging()

  if wantDiskLog then
    SpArc.SafeSetCVar("advancedCombatLogging", "1")
    if not isCurrentlyLogging then
      local ok, newState = pcall(LoggingCombat, true)
      if ok and newState == true then
        diskStartedBySpArc = true
        if not silent then
          print(string.format(SpArc:L("MSG_CL_DISK_START"), zoneLabel or "Combat"))
        end
      end
    end
  else
    if isCurrentlyLogging and diskStartedBySpArc then
      pcall(LoggingCombat, false)
      diskStartedBySpArc = false
      if not silent then
        print(SpArc:L("MSG_CL_DISK_STOP"))
      end
    end
  end
end

---------------------------------------------------------------------------------------
--  3. CONTOUR B: LIVE IN-GAME BLACK BOX & MISTAKE TRACKER
---------------------------------------------------------------------------------------
local activeFight = nil
local lastHudSnapshot = {
  topKey = nil,
  topBind = "",
  topReady = false,
  topLitSince = 0,
  q2Key = nil,
  q3Key = nil,
  emKey = nil,
  emBind = "",
  emLitSince = 0,
  shouldInt = false,
  intLitSince = 0,
  hpPct = 100,
  hasTarget = false,
  readySaves = {},
  updatedAt = 0,
}

local function IsLoggerEnabled()
  local db = SpArc:EnsureDB()
  return not (db and db.visual and db.visual.enableCombatLogger == false)
end

local function ResolveSpellDefKeyAndName(spellID)
  local sName = nil
  if SpArc.GetSpellNameAndIconSafe then
    sName = SpArc.GetSpellNameAndIconSafe(spellID)
  end
  local defKey = nil
  if SpArc.MatchSpellToDefKey then
    local okM, k = pcall(SpArc.MatchSpellToDefKey, SpArc, spellID, sName)
    if okM and not IsSecret(k) and type(k) == "string" then
      defKey = k
    end
  end
  if not defKey and SpArc.SPELL_DEFS then
    for k, def in pairs(SpArc.SPELL_DEFS) do
      if def.idSet and def.idSet[spellID] then
        defKey = k
        break
      end
    end
  end
  return defKey, sName or (defKey or ("Spell#" .. tostring(spellID)))
end

local function BuildReadySavesList(parsed, states)
  local out = {}
  local seen = {}
  local defs = SpArc.SPELL_DEFS or {}
  local function checkList(list)
    for _, k in ipairs(list or {}) do
      local key = type(k) == "table" and k.spell or k
      if key and not seen[key] then
        seen[key] = true
        local s = states and states[key]
        if s and s.isReady and s.isUsable and not s.isUnavailable then
          local kb = (s.keybind and s.keybind ~= "") and s.keybind or (defs[key] and defs[key].keybind) or "-"
          out[#out + 1] = string.format("%s[%s]", key, kb)
        end
      end
    end
  end
  if parsed then
    checkList(parsed.emergency)
    checkList(parsed.saves)
  end
  return out
end

function SpArc:RecordCombatLoggerHudState(queue, states, parsed, hasHostileTarget, inCombat, activeChannelKey, shouldInterruptChannel, emergencyKey, hpPct)
  if not IsLoggerEnabled() then return end
  local now = GetTime()
  local q1 = queue and queue[1] or nil
  local newTopKey = q1 and q1.key or nil
  local newTopReady = q1 and (q1.isReady ~= false and q1.isUsable ~= false and not q1.isNoResource and not q1.isOutOfRange) or false

  if newTopKey ~= lastHudSnapshot.topKey then
    lastHudSnapshot.topKey = newTopKey
    lastHudSnapshot.topLitSince = now
  elseif newTopReady and not lastHudSnapshot.topReady then
    lastHudSnapshot.topLitSince = now
  end
  lastHudSnapshot.topBind = (q1 and q1.keybind) or ""
  lastHudSnapshot.topReady = newTopReady
  lastHudSnapshot.q2Key = queue and queue[2] and queue[2].key or nil
  lastHudSnapshot.q3Key = queue and queue[3] and queue[3].key or nil
  lastHudSnapshot.hasTarget = hasHostileTarget and true or false
  lastHudSnapshot.hpPct = SafeNum(hpPct, 100) or 100
  lastHudSnapshot.updatedAt = now

  if emergencyKey ~= lastHudSnapshot.emKey then
    if lastHudSnapshot.emKey and activeFight and (now - (lastHudSnapshot.emLitSince or now)) >= 2.2 then
      if (activeFight.lastDefCastAt or 0) < (lastHudSnapshot.emLitSince or 0) then
        activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
          "[+%.1fs] Экстренный сейв %s[%s] горел %.1fс при ХП %.0f%%, но не был нажат",
          (lastHudSnapshot.emLitSince or now) - activeFight.startAt,
          tostring(lastHudSnapshot.emKey),
          tostring(lastHudSnapshot.emBind or "-"),
          now - (lastHudSnapshot.emLitSince or now),
          lastHudSnapshot.emMinHP or lastHudSnapshot.hpPct
        )
        activeFight.missedEmergencyCount = (activeFight.missedEmergencyCount or 0) + 1
      end
    end
    lastHudSnapshot.emKey = emergencyKey
    lastHudSnapshot.emBind = (emergencyKey and states and states[emergencyKey] and states[emergencyKey].keybind) or ""
    lastHudSnapshot.emLitSince = emergencyKey and now or 0
    lastHudSnapshot.emMinHP = lastHudSnapshot.hpPct
  elseif emergencyKey then
    if lastHudSnapshot.hpPct < (lastHudSnapshot.emMinHP or 100) then
      lastHudSnapshot.emMinHP = lastHudSnapshot.hpPct
    end
  end

  if states and parsed then
    lastHudSnapshot.readySaves = BuildReadySavesList(parsed, states)
  end

  if activeFight and inCombat then
    if lastHudSnapshot.hpPct < (activeFight.minHP or 100) then
      activeFight.minHP = lastHudSnapshot.hpPct
    end
    local ins = SafeNum(st and st.trackedInsanity, nil)
    if ins and ins >= 98 and newTopKey == "DEVOURING_PLAGUE" and newTopReady then
      if not activeFight.overcapSince then
        activeFight.overcapSince = now
      end
    elseif activeFight.overcapSince then
      local overDur = now - activeFight.overcapSince
      if overDur >= 2.5 then
        activeFight.overcapSec = (activeFight.overcapSec or 0) + overDur
        activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
          "[+%.1fs] Оверкап ресурса %.1fс (Чума была готова на дуге)",
          activeFight.overcapSince - activeFight.startAt,
          overDur
        )
      end
      activeFight.overcapSince = nil
    end
  end
end

local function StartNewFight(reasonTag, encounterID, encounterName)
  if not IsLoggerEnabled() then return end
  local now = GetTime()
  if activeFight then
    if encounterName and not IsSecret(encounterName) and type(encounterName) == "string" and encounterName ~= "" then
      activeFight.encounterName = encounterName
      activeFight.encounterID = SafeNum(encounterID, nil)
    end
    return
  end

  local db = SpArc:EnsureDB()
  local activePr = db and db.presets and db.activePresetID and db.presets[db.activePresetID] or nil
  local _, activityLabel = GetCurrentActivityZoneTag()
  local targetName = nil
  if UnitExists and SafeBool(UnitExists, "target") and UnitName then
    local okN, nm = pcall(UnitName, "target")
    if okN and not IsSecret(nm) and type(nm) == "string" and nm ~= "" then
      targetName = nm
    end
  end

  activeFight = {
    startAt = now,
    startDate = GetClockStr("%Y-%m-%d %H:%M:%S"),
    shortTime = GetClockStr("%H:%M:%S"),
    reason = reasonTag or "COMBAT",
    zone = activityLabel or "World",
    encounterID = SafeNum(encounterID, nil),
    encounterName = SafeStr(encounterName, nil) or targetName,
    presetID = (db and db.activePresetID) or "-",
    presetTitle = (activePr and SpArc.GetPresetDisplayTitle and SpArc:GetPresetDisplayTitle(activePr)) or ((db and db.activePresetID) or "-"),
    minHP = SafeNum(lastHudSnapshot.hpPct, 100) or 100,
    died = false,
    deathRelSec = nil,
    unusedSavesAtDeath = {},
    casts = {},
    mistakes = {},
    gcdGaps = {},
    totalIdleSec = 0,
    overcapSec = 0,
    matchTop1Count = 0,
    matchQueueCount = 0,
    deviationCount = 0,
    defCastCount = 0,
    reactionSumMs = 0,
    reactionCount = 0,
    clippedChannels = 0,
    interruptedCount = 0,
    missedEmergencyCount = 0,
    lastActionEndAt = now,
    lastDefCastAt = 0,
    activeChan = nil,
    meter = nil,
    deathRecap = nil,
    pvpSummary = nil,
  }
end

---------------------------------------------------------------------------------------
--  4. POST-COMBAT UN-SECRETED HARVESTER (`C_DamageMeter` + `Details!` + `DeathRecap`)
---------------------------------------------------------------------------------------
local function IsMeterRestrictedNow()
  if InCombatLockdown and SafeBool(InCombatLockdown) then
    return true
  end
  if C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState and Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Combat then
    local okR, state = pcall(C_RestrictedActions.GetAddOnRestrictionState, Enum.AddOnRestrictionType.Combat)
    if okR and not IsSecret(state) and type(state) == "number" and state > 0 then
      return true
    end
  end
  return false
end

local function HarvestBlizzardDamageMeter(fight)
  if not C_DamageMeter or IsMeterRestrictedNow() then
    return false
  end
  local getFromID = C_DamageMeter.GetCombatSessionFromID
  local getFromType = C_DamageMeter.GetCombatSessionFromType
  local getSrcFromID = C_DamageMeter.GetCombatSessionSourceFromID
  local getSrcFromType = C_DamageMeter.GetCombatSessionSourceFromType
  if not getFromID and not getFromType then
    return false
  end

  local dmEnum = (Enum and Enum.DamageMeterType) or {}
  local TYPE_DMG       = dmEnum.DamageDone or 0
  local TYPE_HEAL      = dmEnum.HealingDone or 2
  local TYPE_ABSORB    = dmEnum.Absorbs or 3
  local TYPE_INT       = dmEnum.Interrupts or 4
  local TYPE_DISPEL    = dmEnum.Dispels or 5
  local TYPE_TAKEN     = dmEnum.DamageTaken or 6
  local TYPE_AVOIDABLE = dmEnum.AvoidableDamageTaken or 8

  local sessionID = nil
  if C_DamageMeter.GetAvailableCombatSessions then
    local okS, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
    if okS and type(list) == "table" and #list > 0 then
      local lastSess = list[#list]
      if type(lastSess) == "table" and not IsSecret(lastSess.sessionID) then
        sessionID = tonumber(lastSess.sessionID)
      end
    end
  end

  local function fetchSession(mType)
    if sessionID and getFromID then
      local ok, seg = pcall(getFromID, sessionID, mType)
      if ok and type(seg) == "table" and type(seg.combatSources) == "table" and #seg.combatSources > 0 then
        return seg, true
      end
    end
    if getFromType then
      local curEnum = (Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current) or 1
      local ok, seg = pcall(getFromType, curEnum, mType)
      if ok and type(seg) == "table" and type(seg.combatSources) == "table" and #seg.combatSources > 0 then
        return seg, false
      end
    end
    return nil, false
  end

  local dmgSeg, usedID = fetchSession(TYPE_DMG)
  local healSeg = fetchSession(TYPE_HEAL)
  if not dmgSeg and not healSeg then
    return false
  end

  local actorsByName = {}
  local actorOrder = {}
  local playerGUID = nil
  if UnitGUID then
    local okG, g = pcall(UnitGUID, "player")
    if okG and not IsSecret(g) then playerGUID = g end
  end

  local function mergeSeg(seg, fieldTotal, fieldPS)
    if not seg or type(seg.combatSources) ~= "table" then return end
    for i = 1, #seg.combatSources do
      local src = seg.combatSources[i]
      if type(src) == "table" and not IsSecret(src.name) and type(src.name) == "string" and src.name ~= "" then
        local a = actorsByName[src.name]
        if not a then
          a = {
            name = src.name,
            class = SafeStr(src.classFilename, ""),
            isPlayer = (not IsSecret(src.isLocalPlayer) and src.isLocalPlayer == true)
              or (playerGUID and not IsSecret(src.sourceGUID) and src.sourceGUID == playerGUID) or false,
            guid = SafeStr(src.sourceGUID, nil),
            damage = 0, dps = 0,
            healing = 0, hps = 0,
            absorbs = 0,
            taken = 0, dtps = 0,
            avoidable = 0,
            interrupts = 0,
            dispels = 0,
          }
          actorsByName[src.name] = a
          actorOrder[#actorOrder + 1] = a
        end
        local tot = SafeNum(src.totalAmount, nil) or SafeNum(src.total, 0) or 0
        local ps = SafeNum(src.amountPerSecond, nil) or SafeNum(src.perSecond, 0) or 0
        a[fieldTotal] = tot
        if fieldPS then a[fieldPS] = ps end
      end
    end
  end

  mergeSeg(dmgSeg, "damage", "dps")
  mergeSeg(healSeg, "healing", "hps")
  mergeSeg((fetchSession(TYPE_ABSORB)), "absorbs", nil)
  mergeSeg((fetchSession(TYPE_TAKEN)), "taken", "dtps")
  mergeSeg((fetchSession(TYPE_AVOIDABLE)), "avoidable", nil)
  mergeSeg((fetchSession(TYPE_INT)), "interrupts", nil)
  mergeSeg((fetchSession(TYPE_DISPEL)), "dispels", nil)

  if #actorOrder == 0 then
    return false
  end

  table.sort(actorOrder, function(a, b)
    return (a.damage or 0) > (b.damage or 0)
  end)

  local function fetchTopSpells(mType, maxN)
    local out = {}
    if not playerGUID then return out end
    local okSp, spCont
    if usedID and sessionID and getSrcFromID then
      okSp, spCont = pcall(getSrcFromID, sessionID, mType, playerGUID)
    elseif getSrcFromType then
      local curEnum = (Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current) or 1
      okSp, spCont = pcall(getSrcFromType, curEnum, mType, playerGUID)
    end
    if okSp and type(spCont) == "table" and type(spCont.combatSpells) == "table" then
      local list = {}
      local sumTot = math.max(1, SafeNum(spCont.totalAmount, 0) or 1)
      for i = 1, #spCont.combatSpells do
        local sp = spCont.combatSpells[i]
        if type(sp) == "table" then
          local sid = SafeNum(sp.spellID, 0) or 0
          local tot = SafeNum(sp.totalAmount, 0) or 0
          if tot > 0 then
            local _, nm = ResolveSpellDefKeyAndName(sid)
            local srcCreature = SafeStr(sp.creatureName, "")
            list[#list + 1] = {
              spellID = sid,
              name = (srcCreature ~= "" and (nm .. " <- " .. srcCreature)) or nm,
              total = tot,
              pct = (tot / sumTot) * 100,
              deadly = (not IsSecret(sp.isDeadly) and sp.isDeadly == true) or false,
              avoidable = (not IsSecret(sp.isAvoidable) and sp.isAvoidable == true) or false,
            }
          end
        end
      end
      table.sort(list, function(a, b) return a.total > b.total end)
      for i = 1, math.min(maxN, #list) do
        out[#out + 1] = list[i]
      end
    end
    return out
  end

  fight.meter = {
    source = (_G.Details and "Details! / C_DamageMeter 12.0") or "Blizzard C_DamageMeter 12.0",
    duration = SafeNum(dmgSeg and dmgSeg.durationSeconds, nil) or fight.duration,
    actors = actorOrder,
    topDmgSpells = fetchTopSpells(TYPE_DMG, 6),
    topTakenSpells = fetchTopSpells(TYPE_TAKEN, 5),
    topAvoidableSpells = fetchTopSpells(TYPE_AVOIDABLE, 4),
  }
  return true
end

local function HarvestLegacyDetailsOrSkada(fight)
  if fight.meter then return true end
  local det = _G.Details or _G._detalhes
  if det and type(det.GetCurrentCombat) == "function" and not IsMeterRestrictedNow() then
    local okC, combat = pcall(det.GetCurrentCombat, det)
    if okC and type(combat) == "table" and type(combat.GetContainer) == "function" then
      local okD, dmgCont = pcall(combat.GetContainer, combat, 1)
      local okH, healCont = pcall(combat.GetContainer, combat, 2)
      local actors = {}
      local byName = {}
      local dur = math.max(1, fight.duration or 1)
      if type(combat.GetCombatTime) == "function" then
        local okT, ct = pcall(combat.GetCombatTime, combat)
        if okT and SafeNum(ct, 0) > 0 then dur = ct end
      end
      local pName = UnitName and select(2, pcall(UnitName, "player")) or nil
      if okD and type(dmgCont) == "table" and type(dmgCont._ActorTable) == "table" then
        for _, ac in ipairs(dmgCont._ActorTable) do
          if type(ac) == "table" and ac.grupo and not IsSecret(ac.nome) and type(ac.nome) == "string" then
            local tot = SafeNum(ac.total, 0) or 0
            local taken = SafeNum(ac.damage_taken, 0) or 0
            local entry = {
              name = ac.nome,
              class = SafeStr(ac.classe, ""),
              isPlayer = (pName and not IsSecret(pName) and ac.nome == pName) or false,
              damage = tot,
              dps = tot / dur,
              healing = 0,
              hps = 0,
              absorbs = 0,
              taken = taken,
              dtps = taken / dur,
              avoidable = 0,
              interrupts = 0,
              dispels = 0,
            }
            byName[ac.nome] = entry
            actors[#actors + 1] = entry
          end
        end
      end
      if okH and type(healCont) == "table" and type(healCont._ActorTable) == "table" then
        for _, ac in ipairs(healCont._ActorTable) do
          if type(ac) == "table" and ac.grupo and not IsSecret(ac.nome) and byName[ac.nome] then
            local hTot = SafeNum(ac.total, 0) or 0
            byName[ac.nome].healing = hTot
            byName[ac.nome].hps = hTot / dur
            byName[ac.nome].absorbs = SafeNum(ac.totalabsorb, 0) or 0
          end
        end
      end
      if #actors > 0 then
        table.sort(actors, function(a, b) return a.damage > b.damage end)
        fight.meter = {
          source = "Details! Combat Container",
          duration = dur,
          actors = actors,
          topDmgSpells = {},
          topTakenSpells = {},
          topAvoidableSpells = {},
        }
        return true
      end
    end
  end

  local skada = _G.Skada
  if skada and (type(skada.last) == "table" or type(skada.current) == "table") then
    local set = skada.current or skada.last
    if type(set.players) == "table" and #set.players > 0 then
      local dur = math.max(1, SafeNum(set.time, fight.duration) or 1)
      local actors = {}
      for _, p in ipairs(set.players) do
        if type(p) == "table" and not IsSecret(p.name) then
          local dmg = SafeNum(p.damage, 0) or 0
          local heal = SafeNum(p.healing, 0) or 0
          actors[#actors + 1] = {
            name = SafeStr(p.name, "?"),
            class = SafeStr(p.class, ""),
            isPlayer = false,
            damage = dmg, dps = dmg / dur,
            healing = heal, hps = heal / dur,
            absorbs = SafeNum(p.shielding, 0) or 0,
            taken = SafeNum(p.damagetaken, 0) or 0, dtps = 0,
            avoidable = 0,
            interrupts = SafeNum(p.interrupts, 0) or 0,
            dispels = SafeNum(p.dispels, 0) or 0,
          }
        end
      end
      if #actors > 0 then
        table.sort(actors, function(a, b) return a.damage > b.damage end)
        fight.meter = {
          source = "Skada Segment",
          duration = dur,
          actors = actors,
          topDmgSpells = {},
          topTakenSpells = {},
          topAvoidableSpells = {},
        }
        return true
      end
    end
  end
  return false
end

local function HarvestDeathRecapForensics(fight)
  if not fight or not fight.died or fight.deathRecap then return end
  if IsMeterRestrictedNow() then return end

  local events = nil
  if C_DeathRecap and type(C_DeathRecap.GetRecapEvents) == "function" then
    local ok, res = pcall(C_DeathRecap.GetRecapEvents)
    if ok and type(res) == "table" and #res > 0 then
      events = res
    end
  end
  if not events and type(_G.DeathRecap_GetEvents) == "function" then
    local ok, res = pcall(_G.DeathRecap_GetEvents)
    if ok and type(res) == "table" and #res > 0 then
      events = res
    end
  end
  if not events then return end

  local parsed = {}
  local latestTs = nil
  for i = #events, math.max(1, #events - 6), -1 do
    local ev = events[i]
    if type(ev) == "table" then
      local ts = SafeNum(ev.timestamp, nil)
      if ts and (not latestTs or ts > latestTs) then
        latestTs = ts
      end
    end
  end

  local startIdx = math.max(1, #events - 5)
  for i = startIdx, #events do
    local ev = events[i]
    if type(ev) == "table" then
      local amt = SafeNum(ev.amount, 0) or 0
      local ovk = SafeNum(ev.overkill, 0) or 0
      local curHP = SafeNum(ev.currentHP, nil)
      local ts = SafeNum(ev.timestamp, nil)
      local rel = (ts and latestTs) and (ts - latestTs) or 0
      local spName = SafeStr(ev.spellName, "")
      if spName == "" and SafeNum(ev.spellId, 0) > 0 then
        _, spName = ResolveSpellDefKeyAndName(ev.spellId)
      end
      local srcName = SafeStr(ev.sourceName, "?")
      parsed[#parsed + 1] = string.format(
        "[%+.2fs] %s (%s): -%s%s%s",
        rel,
        spName ~= "" and spName or "Melee/Hit",
        srcName,
        FormatCompactNum(amt),
        ovk > 0 and string.format(" [ДОБИВАНИЕ +%s]", FormatCompactNum(ovk)) or "",
        curHP and string.format(" (HP до удара: %s)", FormatCompactNum(curHP)) or ""
      )
    end
  end
  if #parsed > 0 then
    fight.deathRecap = parsed
  end
end

local function HarvestPvPScoreboard(fight)
  if not C_PvP or not C_PvP.GetScoreInfo or IsMeterRestrictedNow() then return end
  if not _G.GetNumBattlefieldScores then return end
  local okN, numScores = pcall(_G.GetNumBattlefieldScores)
  if not okN or IsSecret(numScores) or type(numScores) ~= "number" or numScores <= 0 then
    return
  end
  local rows = {}
  for i = 1, math.min(12, numScores) do
    local okS, info = pcall(C_PvP.GetScoreInfo, i)
    if okS and type(info) == "table" and not IsSecret(info.name) and type(info.name) == "string" then
      rows[#rows + 1] = string.format(
        "%s (%s-%s) | Урон:%s Хил:%s | K/D:%d/%d | MMR:%s",
        info.name,
        SafeStr(info.className, "?"),
        SafeStr(info.talentSpec, "?"),
        FormatCompactNum(info.damageDone),
        FormatCompactNum(info.healingDone),
        SafeNum(info.killingBlows, 0) or 0,
        SafeNum(info.deaths, 0) or 0,
        tostring(SafeNum(info.mmr, nil) or SafeNum(info.rating, "-"))
      )
    end
  end
  if #rows > 0 then
    fight.pvpSummary = rows
  end
end

local function EnrichSavedFightPostCombat(fight)
  if not fight then return end
  if not HarvestBlizzardDamageMeter(fight) then
    HarvestLegacyDetailsOrSkada(fight)
  end
  HarvestDeathRecapForensics(fight)
  HarvestPvPScoreboard(fight)
  if SpArc.RefreshControlCenterUI then
    pcall(SpArc.RefreshControlCenterUI)
  end
end

local function FinalizeActiveFight(endReason)
  if not activeFight then return end
  local fight = activeFight
  activeFight = nil

  local now = GetTime()
  fight.duration = math.max(0.1, now - fight.startAt)
  fight.endReason = endReason or "COMBAT_END"

  local isImportant = fight.died
    or (fight.encounterID ~= nil)
    or (endReason == "PVP_MATCH_END" or endReason == "PVP_ROUND_END")
    or (fight.duration >= MIN_FIGHT_DURATION_SEC and #fight.casts >= 2)

  if not isImportant then
    return
  end

  local judgedCasts = fight.matchTop1Count + fight.matchQueueCount + fight.deviationCount
  fight.accuracyPct = (judgedCasts > 0)
    and (((fight.matchTop1Count + fight.matchQueueCount) / judgedCasts) * 100.0)
    or 100.0
  fight.strictTop1Pct = (judgedCasts > 0)
    and ((fight.matchTop1Count / judgedCasts) * 100.0)
    or 100.0
  fight.avgReactionMs = (fight.reactionCount > 0)
    and math.floor((fight.reactionSumMs / fight.reactionCount) + 0.5)
    or 0
  fight.uptimePct = math.max(0, math.min(100, ((fight.duration - (fight.totalIdleSec or 0)) / math.max(1, fight.duration)) * 100.0))

  local db = SpArc:EnsureDB()
  db.combatHistory = db.combatHistory or {}
  table.insert(db.combatHistory, 1, fight)
  while #db.combatHistory > MAX_SAVED_FIGHTS do
    table.remove(db.combatHistory)
  end

  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("CombatLogger", string.format("Saved:%s(%.1fs)", fight.zone or "Fight", fight.duration))
  end

  EnrichSavedFightPostCombat(fight)
  if C_Timer and C_Timer.After then
    C_Timer.After(0.75, function() EnrichSavedFightPostCombat(fight) end)
    C_Timer.After(2.10, function() EnrichSavedFightPostCombat(fight) end)
  end
end

---------------------------------------------------------------------------------------
--  5. EVENT DRIVER (`UNIT_SPELLCAST_*`, `PLAYER_DEAD`, `ENCOUNTER_*`, `PVP_MATCH_*`)
---------------------------------------------------------------------------------------
local clDriver = CreateFrame("Frame", "SpArcCombatLoggerDriver")
clDriver:RegisterEvent("PLAYER_ENTERING_WORLD")
clDriver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
clDriver:RegisterEvent("PLAYER_REGEN_DISABLED")
clDriver:RegisterEvent("PLAYER_REGEN_ENABLED")
clDriver:RegisterEvent("PLAYER_DEAD")
clDriver:RegisterEvent("ENCOUNTER_START")
clDriver:RegisterEvent("ENCOUNTER_END")
clDriver:RegisterEvent("UNIT_SPELLCAST_START")
clDriver:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
clDriver:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
clDriver:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
clDriver:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
pcall(clDriver.RegisterEvent, clDriver, "PVP_MATCH_STATE_CHANGED")
pcall(clDriver.RegisterEvent, clDriver, "PVP_MATCH_COMPLETE")
pcall(clDriver.RegisterEvent, clDriver, "CHALLENGE_MODE_START")
pcall(clDriver.RegisterEvent, clDriver, "CHALLENGE_MODE_COMPLETED")

clDriver:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "CHALLENGE_MODE_START" then
    SpArc:SyncDiskCombatLog(false)
    return
  end

  if event == "PVP_MATCH_STATE_CHANGED" then
    SpArc:SyncDiskCombatLog(false)
    if C_PvP and C_PvP.GetActiveMatchState and Enum and Enum.PvPMatchState then
      local okM, stVal = pcall(C_PvP.GetActiveMatchState)
      if okM and not IsSecret(stVal) then
        if stVal == Enum.PvPMatchState.Engaged then
          StartNewFight("PVP_ENGAGED")
        elseif stVal == Enum.PvPMatchState.PostRound or stVal == Enum.PvPMatchState.Complete then
          FinalizeActiveFight("PVP_ROUND_END")
        end
      end
    end
    return
  end

  if event == "PVP_MATCH_COMPLETE" or event == "CHALLENGE_MODE_COMPLETED" then
    FinalizeActiveFight("PVP_MATCH_END")
    return
  end

  if event == "ENCOUNTER_START" then
    SpArc:SyncDiskCombatLog(true)
    StartNewFight("BOSS_PULL", arg1, arg2)
    return
  end

  if event == "ENCOUNTER_END" then
    if activeFight then
      local success = (SafeNum(arg4, 0) == 1)
      activeFight.bossResult = success and "KILL" or "WIPE"
    end
    FinalizeActiveFight("ENCOUNTER_END")
    return
  end

  if event == "PLAYER_REGEN_DISABLED" then
    StartNewFight("COMBAT_START")
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    local inActiveArena = false
    if C_PvP and C_PvP.IsArena and SafeBool(C_PvP.IsArena) and C_PvP.GetActiveMatchState and Enum and Enum.PvPMatchState then
      local okM, stVal = pcall(C_PvP.GetActiveMatchState)
      if okM and not IsSecret(stVal) and stVal == Enum.PvPMatchState.Engaged then
        inActiveArena = true
      end
    end
    if not inActiveArena then
      FinalizeActiveFight("COMBAT_END")
    end
    return
  end

  if event == "PLAYER_DEAD" then
    if activeFight and not activeFight.died then
      local now = GetTime()
      activeFight.died = true
      activeFight.deathRelSec = now - activeFight.startAt
      activeFight.minHP = 0
      local readySaves = lastHudSnapshot.readySaves or {}
      if #readySaves > 0 then
        for i = 1, #readySaves do
          activeFight.unusedSavesAtDeath[i] = readySaves[i]
        end
        activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
          "[+%.1fs] СМЕРТЬ с готовыми ненажатыми сейвами: %s!",
          activeFight.deathRelSec,
          table.concat(readySaves, ", ")
        )
      else
        activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
          "[+%.1fs] СМЕРТЬ персонажа (все отслеживаемые сейвы были в КД)",
          activeFight.deathRelSec
        )
      end
    end
    return
  end

  -- Player-only cast events below
  if IsSecret(arg1) or arg1 ~= "player" then
    return
  end
  if not activeFight then
    if InCombatLockdown and SafeBool(InCombatLockdown) then
      StartNewFight("MID_COMBAT")
    else
      return
    end
  end

  local now = GetTime()
  if event == "UNIT_SPELLCAST_START" then
    activeFight.lastCastStartAt = now
    activeFight.lastCastingSpellID = SafeNum(arg3, nil)
    return
  end

  if event == "UNIT_SPELLCAST_INTERRUPTED" then
    if activeFight.lastCastStartAt and (now - activeFight.lastCastStartAt) >= 0.18 and (now - (activeFight.lastSuccessCastAt or 0)) > 0.12 then
      local sid = SafeNum(arg3, 0) or 0
      local _, sName = ResolveSpellDefKeyAndName(sid)
      activeFight.interruptedCount = (activeFight.interruptedCount or 0) + 1
      activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
        "[+%.1fs] Прерван каст «%s» (кик / сбитие / движение)",
        now - activeFight.startAt,
        sName
      )
      activeFight.lastCastStartAt = nil
    end
    return
  end

  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    local sid = SafeNum(arg3, 0) or 0
    local defKey, sName = ResolveSpellDefKeyAndName(sid)
    activeFight.activeChan = {
      spellID = sid,
      defKey = defKey,
      name = sName,
      startAt = now,
      protected = (st and st.lastIsProtectedChannel == true)
        or (defKey == "VOID_TORRENT" or defKey == "CONVOKE_THE_SPIRITS" or defKey == "FISTS_OF_FURY" or defKey == "DISINTEGRATE"),
    }
    activeFight.lastActionEndAt = now + 1.5
    return
  end

  if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    if activeFight.activeChan then
      local ch = activeFight.activeChan
      local elapsed = now - ch.startAt
      ch.stoppedAt = now
      ch.elapsed = elapsed
      activeFight.lastStoppedProtectedChan = ch.protected and elapsed < 1.35 and ch or nil
      activeFight.activeChan = nil
      activeFight.lastActionEndAt = now
    end
    return
  end

  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    local spellID = SafeNum(arg3, 0) or 0
    if spellID <= 0 or spellID == 6603 then return end -- ignore Auto Attack
    local defKey, sName = ResolveSpellDefKeyAndName(spellID)
    activeFight.lastSuccessCastAt = now
    activeFight.lastCastStartAt = nil

    -- Check if this cast prematurely clipped a protected channel (`Void Torrent`, etc.)
    local stoppedCh = activeFight.lastStoppedProtectedChan
    if stoppedCh and (now - (stoppedCh.stoppedAt or 0)) <= 0.25 and stoppedCh.defKey ~= defKey then
      activeFight.clippedChannels = (activeFight.clippedChannels or 0) + 1
      activeFight.mistakes[#activeFight.mistakes + 1] = string.format(
        "[+%.1fs] ОБОРВАН ВАЖНЫЙ КАНАЛ «%s» через %.2fс кнопкой «%s»!",
        now - activeFight.startAt,
        stoppedCh.name or tostring(stoppedCh.defKey),
        stoppedCh.elapsed or 0,
        sName
      )
      activeFight.lastStoppedProtectedChan = nil
    end

    -- Check GCD downtime gap before this cast
    local prevEnd = activeFight.lastActionEndAt or activeFight.startAt
    local gap = now - prevEnd
    if gap >= GCD_GAP_THRESHOLD_SEC and lastHudSnapshot.hasTarget and not (IsMounted and SafeBool(IsMounted)) then
      activeFight.totalIdleSec = (activeFight.totalIdleSec or 0) + (gap - 1.1)
      if #activeFight.gcdGaps < 20 then
        activeFight.gcdGaps[#activeFight.gcdGaps + 1] = string.format(
          "[+%.1fs..+%.1fs] Пауза %.1fс без кнопок (на дуге #1: %s[%s])",
          prevEnd - activeFight.startAt,
          now - activeFight.startAt,
          gap,
          tostring(lastHudSnapshot.topKey or "-"),
          tostring(lastHudSnapshot.topBind or "-")
        )
      end
    end
    activeFight.lastActionEndAt = now + 1.15

    -- Classify cast against SpArc recommendation
    local parsed = SpArc.SelectActiveParsedProfile and SpArc:SelectActiveParsedProfile() or nil
    local isDefOrSave = false
    local isBurstCD = false
    if defKey and parsed then
      for _, k in ipairs(parsed.saves or {}) do
        if k == defKey then isDefOrSave = true; break end
      end
      if not isDefOrSave then
        for _, r in ipairs(parsed.emergency or {}) do
          local ek = type(r) == "table" and r.spell or r
          if ek == defKey then isDefOrSave = true; break end
        end
      end
      for _, k in ipairs(parsed.cds or {}) do
        if k == defKey then isBurstCD = true; break end
      end
    end
    if defKey == "SILENCE" or defKey == "PSYCHIC_SCREAM" or defKey == "PSYCHIC_HORROR" or defKey == "PURIFY_DISEASE" or defKey == "MASS_DISPEL" or defKey == "FLASH_HEAL" or defKey == "POWER_WORD_SHIELD" then
      isDefOrSave = true
    end

    local tag = "UTIL"
    local reactMs = nil
    local wantedKey = lastHudSnapshot.topKey
    if isDefOrSave then
      tag = "DEF/CC"
      activeFight.defCastCount = (activeFight.defCastCount or 0) + 1
      activeFight.lastDefCastAt = now
    elseif defKey and defKey == wantedKey then
      tag = "MATCH_#1"
      activeFight.matchTop1Count = (activeFight.matchTop1Count or 0) + 1
      if lastHudSnapshot.topLitSince and lastHudSnapshot.topLitSince > 0 then
        reactMs = math.max(0, math.min(5000, math.floor((now - lastHudSnapshot.topLitSince) * 1000 + 0.5)))
        activeFight.reactionSumMs = (activeFight.reactionSumMs or 0) + reactMs
        activeFight.reactionCount = (activeFight.reactionCount or 0) + 1
      end
    elseif defKey and (defKey == lastHudSnapshot.q2Key or defKey == lastHudSnapshot.q3Key) then
      tag = "LOOKAHEAD"
      activeFight.matchQueueCount = (activeFight.matchQueueCount or 0) + 1
    elseif isBurstCD then
      tag = "BURST_CD"
      activeFight.matchQueueCount = (activeFight.matchQueueCount or 0) + 1
    elseif defKey and wantedKey and lastHudSnapshot.topReady then
      tag = "OFF_QUEUE"
      activeFight.deviationCount = (activeFight.deviationCount or 0) + 1
    end

    if #activeFight.casts < 160 then
      activeFight.casts[#activeFight.casts + 1] = {
        t = tonumber(string.format("%.2f", now - activeFight.startAt)) or 0,
        id = spellID,
        key = defKey or sName,
        name = sName,
        tag = tag,
        wanted = (tag == "OFF_QUEUE") and wantedKey or nil,
        ms = reactMs,
        hp = math.floor(SafeNum(lastHudSnapshot.hpPct, 100) + 0.5),
      }
    end
  end
end)

---------------------------------------------------------------------------------------
--  6. REPORT FORMATTER FOR IN-GAME COACH TAB & AI ANALYSIS
---------------------------------------------------------------------------------------
local function FormatSingleFightReport(f, idx, isRU)
  local lines = {}
  local statusBadge = f.died and (isRU and "💀 СМЕРТЬ" or "💀 DIED")
    or (f.bossResult == "KILL" and "🏆 KILL")
    or (f.bossResult == "WIPE" and "wipe")
    or (isRU and "✓ ВЫЖИЛА" or "✓ SURVIVED")

  lines[#lines + 1] = string.format(
    "=========================================================================\n[#%d] %s  |  %s — %s  |  %s  |  %s",
    idx,
    tostring(f.startDate or f.shortTime or "-"),
    tostring(f.zone or "World"),
    tostring(f.encounterName or f.reason or "Combat"),
    FormatDuration(f.duration or 0),
    statusBadge
  )
  lines[#lines + 1] = string.format(
    isRU
      and "Пресет: %s  |  Точность очереди: %.0f%% (Строго #1: %.0f%%)  |  Аптайм ГКД: %.0f%%  |  Реакция: %d мс  |  Мин. ХП: %.0f%%"
      or "Preset: %s  |  Queue Match: %.0f%% (Strict #1: %.0f%%)  |  GCD Uptime: %.0f%%  |  Avg React: %d ms  |  Min HP: %.0f%%",
    tostring(f.presetTitle or f.presetID or "-"),
    tonumber(f.accuracyPct) or 100,
    tonumber(f.strictTop1Pct) or 100,
    tonumber(f.uptimePct) or 100,
    tonumber(f.avgReactionMs) or 0,
    tonumber(f.minHP) or 100
  )

  -- 1. Key Mistakes & Coach Warnings
  lines[#lines + 1] = ""
  lines[#lines + 1] = isRU and "▸ 1. КЛЮЧЕВЫЕ ОШИБКИ И КРИТИЧЕСКИЕ МОМЕНТЫ:" or "▸ 1. KEY MISTAKES & CRITICAL MOMENTS:"
  local hasMistakes = false
  if f.mistakes and #f.mistakes > 0 then
    hasMistakes = true
    for _, m in ipairs(f.mistakes) do
      lines[#lines + 1] = "  ⚠️ " .. tostring(m)
    end
  end
  if f.gcdGaps and #f.gcdGaps > 0 then
    hasMistakes = true
    for i = 1, math.min(8, #f.gcdGaps) do
      lines[#lines + 1] = "  ⏳ " .. tostring(f.gcdGaps[i])
    end
  end
  if not hasMistakes then
    lines[#lines + 1] = isRU
      and "  ✓ Критических сбоев (смертей с готовыми сейвами, оборванных каналов и долгих простоев) не обнаружено!"
      or "  ✓ Zero critical mistakes (no unused saves at death, clipped channels, or major GCD gaps)!"
  end

  -- 2. Death Recap Forensics
  if f.deathRecap and #f.deathRecap > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = isRU and "▸ 2. ПОСМЕРТНЫЙ РАЗБОР УРОНА (BLIZZARD DEATH RECAP):" or "▸ 2. DEATH RECAP FORENSICS:"
    for _, dr in ipairs(f.deathRecap) do
      lines[#lines + 1] = "  💀 " .. tostring(dr)
    end
  end

  -- 3. Details! / Blizzard 12.0 C_DamageMeter Summary
  if f.meter and f.meter.actors and #f.meter.actors > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = string.format(
      isRU and "▸ 3. СВОДКА БОЯ (%s):" or "▸ 3. COMBAT METER SUMMARY (%s):",
      tostring(f.meter.source or "Meter")
    )
    for _, a in ipairs(f.meter.actors) do
      local mark = a.isPlayer and "★ " or "  "
      lines[#lines + 1] = string.format(
        "%s%-18s [%-11s] Урон: %-7s (%s/s) | Хил: %-7s | Абсорб: %-7s | Получено: %-7s | Лужи: %-6s | Кики:%d Дисп:%d",
        mark,
        tostring(a.name or "?"),
        tostring(a.class or "-"),
        FormatCompactNum(a.damage),
        FormatCompactNum(a.dps),
        FormatCompactNum(a.healing),
        FormatCompactNum(a.absorbs),
        FormatCompactNum(a.taken),
        FormatCompactNum(a.avoidable),
        tonumber(a.interrupts) or 0,
        tonumber(a.dispels) or 0
      )
    end
    if f.meter.topDmgSpells and #f.meter.topDmgSpells > 0 then
      local spParts = {}
      for _, sp in ipairs(f.meter.topDmgSpells) do
        spParts[#spParts + 1] = string.format("%s: %s (%.0f%%)", sp.name, FormatCompactNum(sp.total), sp.pct or 0)
      end
      lines[#lines + 1] = (isRU and "  • Топ твоего урона: " or "  • Your Top Damage: ") .. table.concat(spParts, "  |  ")
    end
    if f.meter.topTakenSpells and #f.meter.topTakenSpells > 0 then
      local tkParts = {}
      for _, sp in ipairs(f.meter.topTakenSpells) do
        tkParts[#tkParts + 1] = string.format("%s: %s%s", sp.name, FormatCompactNum(sp.total), sp.avoidable and " [ЛУЖА]" or "")
      end
      lines[#lines + 1] = (isRU and "  • От чего прилетело больше всего: " or "  • Top Damage Taken: ") .. table.concat(tkParts, "  |  ")
    end
  end

  -- 4. PvP Scoreboard (Solo Shuffle / Arena / BG)
  if f.pvpSummary and #f.pvpSummary > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = isRU and "▸ 4. ТАБЛО АРЕНЫ / СОЛО ШАФФЛА:" or "▸ 4. PVP MATCH SCOREBOARD:"
    for _, r in ipairs(f.pvpSummary) do
      lines[#lines + 1] = "  • " .. tostring(r)
    end
  end

  -- 5. Cast-by-Cast Execution Timeline
  if f.casts and #f.casts > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = string.format(
      isRU and "▸ 5. ПОСЕКУНДНАЯ ЛЕНТА НАЖАТИЙ (%d кастов):" or "▸ 5. CAST TIMELINE (%d casts):",
      #f.casts
    )
    for i = 1, math.min(90, #f.casts) do
      local c = f.casts[i]
      local note = ""
      if c.tag == "MATCH_#1" then
        note = c.ms and string.format("✓ #1 (%dмс)", c.ms) or "✓ #1"
      elseif c.tag == "LOOKAHEAD" then
        note = "✓ #2/#3"
      elseif c.tag == "DEF/CC" then
        note = "🛡️ Сейв/СС/Хил"
      elseif c.tag == "BURST_CD" then
        note = "🔥 Бурст КД"
      elseif c.tag == "OFF_QUEUE" then
        note = string.format("≠ Мимо очереди (#1 просил: %s)", tostring(c.wanted or "?"))
      end
      lines[#lines + 1] = string.format(
        "  [+%05.2fs | HP:%3d%%] %-24s  %s",
        tonumber(c.t) or 0,
        tonumber(c.hp) or 100,
        tostring(c.name or c.key or "?"),
        note
      )
    end
    if #f.casts > 90 then
      lines[#lines + 1] = string.format("  ... (+%d кастов далее)", #f.casts - 90)
    end
  end

  return table.concat(lines, "\n")
end

function SpArc:BuildCombatCoachReportText(selectedIndex)
  local db = SpArc:EnsureDB()
  local isRU = SpArc:IsRU()
  local hist = (db and db.combatHistory) or {}
  local isDiskOn = SpArc:IsDiskCombatLogging()
  local lines = {}

  if isRU then
    lines[#lines + 1] = "=== SPARC v" .. tostring(SpArc.VERSION) .. " — ЧЁРНЫЙ ЯЩИК БОЁВ И РАЗБОР ОШИБОК (SPARC + DETAILS! 12.0) ==="
    lines[#lines + 1] = "Записано боёв в памяти: " .. tostring(#hist) .. " / " .. tostring(MAX_SAVED_FIGHTS)
      .. "  |  Дисковый рентген (WoWCombatLog.txt): " .. (isDiskOn and "ПИШЕТ НА ДИСК" or "ОЖИДАНИЕ ИНСТА/АРЕНЫ")
  else
    lines[#lines + 1] = "=== SPARC v" .. tostring(SpArc.VERSION) .. " — COMBAT BLACK BOX & MISTAKE COACH (SPARC + DETAILS! 12.0) ==="
    lines[#lines + 1] = "Recorded Fights: " .. tostring(#hist) .. " / " .. tostring(MAX_SAVED_FIGHTS)
      .. "  |  Disk X-Ray (WoWCombatLog.txt): " .. (isDiskOn and "RECORDING TO DISK" or "STANDBY")
  end
  lines[#lines + 1] = ""

  if #hist == 0 then
    lines[#lines + 1] = isRU
      and "Пока нет записанных боёв длиннее 4 секунд.\nПроведи любой бой на манекене, арене, в Соло Шаффле, ключе или Башне Магов — сразу после выхода из боя здесь появится полный посекундный разбор нажатий, простоев ГКД, ненажатых сейвов, сводка из Details! / C_DamageMeter и Death Recap!"
      or "No fights (>= 4s) recorded yet.\nFinish any combat encounter (Dummy, Arena, Solo Shuffle, Mythic+, Raid, or Mage Tower) to see your full execution breakdown, GCD gaps, unused saves, Details! / C_DamageMeter summary, and Death Recap!"
    return table.concat(lines, "\n")
  end

  if selectedIndex and selectedIndex >= 1 and selectedIndex <= #hist then
    lines[#lines + 1] = FormatSingleFightReport(hist[selectedIndex], selectedIndex, isRU)
  else
    for i = 1, math.min(8, #hist) do
      lines[#lines + 1] = FormatSingleFightReport(hist[i], i, isRU)
      lines[#lines + 1] = ""
    end
  end

  return table.concat(lines, "\n")
end

if C_Timer and C_Timer.After then
  C_Timer.After(1.5, function()
    SpArc:SyncDiskCombatLog(true)
  end)
end

if SpArc.RecordModuleTick then
  SpArc:RecordModuleTick("CombatLogger", "Loaded")
end
