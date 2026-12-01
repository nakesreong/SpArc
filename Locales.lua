---------------------------------------------------------------------------------------
--  SpArc/Locales.lua — Bilingual Localization Registry (EN / RU) & AI Prompt Templates
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module Locales
--  @responsibility
--    1. Provides bilingual localization table (`STRINGS.EN`, `STRINGS.RU`) and `SpArc:L(key)`.
--    2. Exposes `SpArc:RegisterStrings(enTbl, ruTbl)` so feature modules register their own strings.
--    3. Stores the AI Prompt generator templates (`GetAIPromptHeader`, `GetAIPromptTemplate`)
--       and localized preset title resolver (`GetPresetDisplayTitle`).
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc or _G.SparkArc or {}
_G.SpArc = SpArc
_G.SparkArc = SpArc

local GetLocale = _G.GetLocale

function SpArc:GetActiveLang()
  local db = _G.SpArcDB
  local pref = db and db.visual and db.visual.lang
  if pref == "RU" or pref == "EN" then
    return pref
  end
  local loc = (GetLocale and GetLocale()) or "enUS"
  if loc == "ruRU" then
    return "RU"
  end
  return "EN"
end

function SpArc:IsRU()
  return SpArc:GetActiveLang() == "RU"
end

local STRINGS = {
  EN = {
    WINDOW_TITLE = "|cffa335eeSpArc v%s|r — Hybrid Assisted Combat (#1) + .MD Forecast (#2..#5) HUD",
    WINDOW_SUBTITLE = "Authors: |cffffd100Gemini (Tiger) & Anya (5cr3am1ng5oul)|r  •  Blizzard Helper Synergy + .MD Lookahead",
    LANG_BTN = "Lang: EN",

    TAB_1 = "1. Presets (7)",
    TAB_2 = "2. .MD Editor & AI",
    TAB_3 = "3. Visual & HUD",
    TAB_4 = "4. Telemetry / Debug",

    NAV_1 = "Rotation Presets",
    NAV_2 = ".MD Code & AI",
    NAV_3 = "Rotation Arc",
    NAV_4 = "Saves & CDs Wings",
    NAV_5 = "Castbar & Resource",
    NAV_6 = "Combat Camera",
    NAV_7 = "Telemetry & Debug",
    NAV_8 = "Profiles",
    NAV_9 = "Macro Generator",
    NAV_10 = "Nameplates (Metro)",
    NAV_11 = "Combat Text",

    MOD_ENABLE = "Enable",
    MOD_ENABLE_SAVES = "Enable Left Saves Wing",
    MOD_ENABLE_CDS = "Enable Right CDs Wing",
    TOP_EDIT_MODE = "Edit HUD",
    TOP_TEST_HUD = "Test HUD: %s",
    TOP_FIX_CURSOR = "Reset Cursor",

    M3_TITLE = "Rotation Arc (Semicircle / Flat Line / Bowl Queue)",
    M3_ORDER_LBL = "Order:",
    M3_ORDER_LTR = "0-1-2-3-4 (Left)",
    M3_ORDER_RTL = "4-3-2-1-0 (Mirror)",
    M3_ORDER_CENTER = "3-1-0-2-4 (Center)",
    CK_BOSS_ROT = "Enable Bursts on Boss & Rare targets (BOSS condition in .MD)",
    CK_PVP_ROT = "Enable PvP skills on Player targets (PVP condition in .MD)",
    M3_GRP_GEO = "Arc Geometry & Position (-180° Bowl Down  |  0° Flat Line  |  +180° Dome Up)",
    M3_GRP_ICONS = "Queue Icons, Border Thickness & Opacity",
    M3_GRP_FEEDBACK = "Press Animation & Feedback",
    CK_PRESS_FEEDBACK = "Animate icon press feedback (-20% -> +20% bounce) on exact spell cast",

    M4_TITLE = "Defensive Saves & Offensive Cooldowns Wings",
    M4_GRP_POS = "Wings Position & Visibility",
    M4_GRP_EMERG = "Emergency Low-HP Save Alert (Center Screen)",

    M5_TITLE = "Dual-Direction Castbar & Secondary Resource Tracker",
    M5_GRP_SIZE = "Castbar Dimensions & Offset",
    M5_GRP_CLIP = "Channeled Filler Clipping Alert",
    M5_GRP_RES = "Secondary Resource Tracker Under Castbar (Insanity / Combo Points)",
    CK_RES_ENABLE = "Show Secondary Class Resource Tracker under Castbar (Insanity, Combo Points, etc.)",
    CK_RES_ALWAYS = "Always show Resource Bar even out of combat & with no target",
    SL_RES_WIDTH = "Resource Bar Width (px)",
    SL_RES_HEIGHT = "Resource Bar Height (px)",
    SL_RES_OFFSET_X = "Resource Bar Horizontal Offset X (px)",
    SL_RES_OFFSET_Y = "Resource Bar Vertical Offset Y (px)",
    SL_RES_SCALE = "Resource Bar Scale",

    M6_TITLE = "Action Combat Camera (Mouselook)",
    M6_GRP_KEYS = "Camera & Interact Keybinds (Auto-clears if bound in WoW / Bartender4)",
    M6_HOLD_LABEL = "Unlock Cursor while held (onHold):",
    M6_TOGGLE_LABEL = "Unlock / Lock Camera permanently (onPress):",
    M6_INTERACT_LABEL = "Target by Crosshair & Interact (Target + Interact):",
    M6_BIND_WAIT = "Press key... (ESC)",
    M6_RESET_KEY = "Default",
    M6_UNBIND_KEY = "Clear",
    M6_NOT_BOUND = "Not Bound",
    M6_FIX_BTN = "Flush Hardware Cursor (/sparc fixcursor)",
    M6_GRP_CROSS = "Center Reticle / Crosshair (Live Preview while open)",
    SL_CAM_CROSS_Y = "Crosshair Vertical Height Y (px)",
    SL_CAM_CROSS_SCALE = "Crosshair Scale",
    M6_GRP_CLICK = "Mouselook Click-Casting (Bartender4 / ActionBars)",
    CK_CAM_CLICKCAST = "Bind LMB/RMB (+Shift/Ctrl/Alt) to Action Slots 1..8 while camera is locked",
    CK_AUTO_UNSHIFT = "Remove forms, Shaman shields & weapon imbues out of combat on Interact (E) (protects Druid Flight Form)",
    CK_KEEP_FORMS_INSTANCES = "Do not remove forms/shields/imbues in Dungeons, Raids, BGs, Arenas & Delves",
    CK_SMART_TAB_PRIO = "Smart-Target (Tab): Bosses > Elites > Combat Mobs (off by default, ignores pets & totems)",
    CK_SMART_TAB_PLAYERS = "Smart-Target Enemy Players on Tab (separately for Arena / BG)",

    M7_TITLE = "Live SpellBook & Rotation Telemetry",

    M8_TITLE = "Character Profiles (ElvUI-Style HUD, Camera, Keybinds & DoT Aura Rules)",
    M8_GRP_CUR = "Current Character, Active Profile & New Profile Creation",
    M8_CUR_SUMMARY = "Character: |cffffd100%s|r   •   Active Profile: |cff00ff96%s|r   •   DoT Aura Rules: |cff00ccff%d|r\nProfile Keys:  onHold = |cffffd100[%s]|r   |   onPress = |cffffd100[%s]|r   |   Interact = |cffffd100[%s]|r",
    M8_RESET_BTN = "Reset Current Profile",
    M8_CHAR_PROF_BTN = "Character Profile",
    M8_DEF_PROF_BTN = "'Default' Profile",
    M8_NEW_LABEL = "New Profile:",
    M8_NEW_BTN = "+ Create Profile",
    M8_GRP_LIST = "Existing Profiles (Switch Active, Copy From, or Delete)",
    M8_DETAILS_HEADER = "Selected Profile: |cffffd100%s|r\n\n"
      .. "• Hold Cursor (onHold): |cff00ccff%s|r\n"
      .. "• Toggle Camera (onPress): |cff00ccff%s|r\n"
      .. "• Interact Key: |cff00ccff%s|r\n"
      .. "• Crosshair Y / Scale: |cff00ff00%d px / %.2f|r\n"
      .. "• Arc Radius / Spread: |cff00ff00%d px / %d°|r\n"
      .. "• Tracked Nameplate DoT Rules: |cffa335ee%d rules|r\n\n"
      .. "|cffaaaaaaEach profile is 100%% isolated (HUD, Camera, Keybinds, and Nameplate DoT Aura Rules), just like ElvUI.|r",
    CK_M8_COPY_AURAS = "Also copy Nameplate DoT Aura Rules from selected profile",
    M8_ACTIVATE_BTN = "Switch to Selected Profile",
    M8_COPY_BTN = "Copy From Selected -> Current Profile",
    M8_DELETE_BTN = "Delete Selected Profile",
    MSG_PROF_SWITCHED = "|cffa335eeSpArc:|r Switched active profile to |cff00ff96%s|r.",
    MSG_PROF_CREATED = "|cffa335eeSpArc:|r Created and activated new profile |cff00ff96%s|r.",
    MSG_PROF_COPIED = "|cffa335eeSpArc:|r Copied settings from |cffffd100%s|r into |cff00ff96%s|r.",
    MSG_PROF_RESET = "|cffa335eeSpArc:|r Profile |cff00ff96%s|r reset to defaults.",
    MSG_PROF_DELETED = "|cffa335eeSpArc:|r Deleted profile |cffff6060%s|r.",
    MSG_BIND_CONFLICT_CLEARED = "|cffa335eeSpArc:|r Key |cffffd100[%s]|r is bound to '|cff00ccff%s|r' in game/addon — SpArc bind automatically cleared.",
    MSG_INTERACT_AUTO_ADAPTED = "|cffa335eeSpArc:|r Key |cffffd100[%s]|r is used by '|cff00ccff%s|r' — Interact key in SpArc automatically set to |cff00ff96[%s]|r.",

    M9_TITLE = "SpellBook Wrapper Macro Generator (Class & Spec)",
    M9_GRP_INFO = "Naming Scheme & Macro Slot Capacity",
    M9_SUMMARY_TEXT = "Class (%s): |cffffd100%s|r   •   Spec (%s): |cff00ff96%s|r\nCharacter Macros: |cff00ff96%d / %d|r   •   General (Account) Macros (Overflow): |cff00ccff%d / %d|r",
    M9_GRP_TPL = "Macro Template (use 'spell' or '%s' for Spell Name) & SpellBook Filters",
    M9_TPL_DEFAULT_BTN = "Default [@target]",
    M9_TPL_MO_BTN = "[@mouseover] + Target",
    CK_M9_SKIP_EXISTING = "Skip spells that already exist in macros",
    CK_M9_INC_CLASS = "Include General Class Spells (w1, p1, r1, d1...)",
    CK_M9_INC_SPEC = "Include Active Spec Spells (sp1, ar1, fd1, aw1...)",
    M9_GRP_PREVIEW = "SpellBook Scan Preview & Generation Log",
    M9_PREVIEW_BTN = "Rescan SpellBook Preview",
    M9_GENERATE_BTN = "Generate Wrapper Macros Now",
    M9_OPEN_MACROS_BTN = "Open /m Window",
    M9_PREVIEW_HEADER = "|cffffd100SpellBook Scan:|r Found |cffffffff%d|r active spells  ->  Will create: |cff00ff96%d Character|r + |cff00ccff%d General|r  |  Skipped: |cffaaaaaa%d|r",
    M9_OVERFLOW_WARN = "Warning: %d spell(s) will not fit (both Character and General macro tabs are full).",
    M9_ALREADY_HAS = "already in",
    M9_SLOTS_FULL = "Character & General macro slots are full!",
    M9_ERR_COMBAT = "Cannot create macros while in combat! Leave combat and try again.",
    MSG_M9_DONE = "|cffa335eeSpArc Macro Generator:|r Created |cff00ff96%d Character|r and |cff00ccff%d General|r macros (Skipped existing: |cffaaaaaa%d|r).",

    M10_TITLE = "Metro Tile Nameplates, Castbar & Dynamic Aura Colors",
    CK_NP_CLASS_ICON = "Player Class Icon Square (Left)",
    CK_NP_FRIENDLY = "Friendly Players (Class Color)",
    CK_NP_QUEST_NPCS = "Quest NPCs Only (Friendly / Target)",
    CK_NP_FRIENDLY_NPCS = "All Friendly NPCs (Green)",
    CK_NP_NEUTRAL_NPCS = "All Neutral NPCs (Yellow)",
    M10_GRP_GEO = "Metro Tile Geometry & Live Preview",
    SL_NP_WIDTH = "Health Tile Width (px)",
    SL_NP_HEIGHT = "Health Tile Height (px)",
    SL_NP_CAST_H = "Castbar Height (px)",
    SL_NP_FONT = "Name Font Size (pt)",
    M10_PREV_BASE = "Preview: Base Hostile (Red)",
    M10_PREV_RULE = "Preview Rule #%d (%s)",
    M10_CYCLE_PREV_BTN = "Cycle Preview Color",
    M10_GRP_AURAS = "Dynamic Aura / DoT Color Rules (Auto-synced from .MD Pseudocode)",
    CK_NP_AUTO_MD = "Pull tracked DoTs automatically from active .MD rotation preset",
    CK_NP_AURA_ICONS = "Show mini DoT icons with timers above enemy nameplates",
    M10_AURA_HINT = "DoT IDs are pulled automatically from your active .MD preset (or add custom Wowhead IDs; comma = AND combo, e.g. |cffffd100164812, 164815|r).",
    M10_ADD_RULE_BTN = "+ Add Aura Rule",
    M10_RESET_RULES_BTN = "Sync from .MD",
    M10_AND_JOIN = "AND",
    M10_INVALID_IDS = "Enter valid Aura ID(s)",
    MSG_M10_ENTER_ID = "|cffa335eeSpArc Nameplates:|r Please enter at least one numeric Aura/Spell ID (e.g. 164812).",
    NP_CONFLICT_TITLE = "|cffa335eeSpArc|r — Nameplate Addon Conflict",
    NP_CONFLICT_BODY = "SpArc Metro Nameplates are incompatible with |cffffd100%s|r.\n\nWhich nameplates would you like to use?",
    NP_CONFLICT_USE_SPARC = "Use SpArc (Metro)",
    NP_CONFLICT_USE_THEIRS = "Keep %s",
    MSG_NP_CHOICE_SPARC = "|cffa335eeSpArc Nameplates:|r Enabled SpArc Metro Nameplates (disabled %s).",
    MSG_NP_CHOICE_THEIRS = "|cffa335eeSpArc Nameplates:|r Kept %s nameplates (SpArc Metro Nameplates turned off).",

    M11_TITLE = "MSBT Movable Scroll Zones, Tactile Haptic Numbers & Distance Fade",
    M11_UNLOCK_ZONES_ON = "Lock MSBT Zones (Done Dragging)",
    M11_UNLOCK_ZONES_OFF = "Move MSBT Zones (Drag with Mouse)",
    M11_TEST_STREAM_BTN = "Test Number Fountain",
    M11_GRP_CENTER = "1. MSBT Movable Scroll Zones (Incoming & Outgoing) & Center HUD Protection",
    CK_CT_INCOMING_ZONE = "Enable MSBT INCOMING Zone (Heals / Shields / Damage Taken)",
    CK_CT_OUTGOING_ZONE = "Enable MSBT OUTGOING Zone (Target Hits & Crits)",
    CK_CT_HIDE_PLAYER = "Hide default Blizzard center column over character & suppress center spam ('Entering Combat', WindTools Shield)",
    CK_CT_SUPPRESS_ALERTS = "Suppress center-screen spam banners ('Entering/Leaving Combat', WindTools Shield/Swords, 'Target Changed', Threat)",
    M11_SCROLL_STYLE_LBL = "MSBT Curve Style:",
    M11_STYLE_ARC = "MSBT Outward Arc ( )",
    M11_STYLE_UP = "Straight Up ^",
    M11_STYLE_FOUNTAIN = "Fountain Wave ~",
    SL_CT_INC_X = "Incoming Zone X (px)",
    SL_CT_INC_Y = "Incoming Zone Y (px)",
    SL_CT_OUT_X = "Outgoing Zone X (px)",
    SL_CT_OUT_Y = "Outgoing Zone Y (px)",
    SL_CT_ARC_CURVE = "MSBT Arc Curve: ) - | - (",
    SL_CT_FONT_SIZE = "MSBT Font Size (pt)",
    M11_ZONE_INC_TITLE = "MSBT: INCOMING\n(Heals / Shields / Hits)\nDrag with Mouse",
    M11_ZONE_OUT_TITLE = "MSBT: OUTGOING\n(Target Damage & Crits)\nDrag with Mouse",
    M11_GRP_ENEMY = "2. Center Target Yellow Numbers ('Haptic'), Crit Shake & Smart AoE Filter",
    CK_CT_DIRECT_DMG = "Show yellow numbers in center",
    CK_CT_CRIT_SHAKE = "Haptic Crit Shake & Flash",
    M11_DOT_MODE_LBL = "Periodic DoT Ticks:",
    M11_DOT_AUTO = "Smart Auto-AoE (1-2: ON | 3+ pack: OFF)",
    M11_DOT_OFF = "Direct Hits Only (OFF)",
    M11_DOT_ON = "Always ON",
    CK_CT_HIDE_PET = "Hide Pet damage",
    CK_CT_HIDE_HEAL = "Hide 3D world green heals",
    CK_CT_HIDE_MISS = "Hide Dodge / Miss",
    M11_GRP_SCALE = "3. Nameplate Distance, Fade, Out-of-Combat Dimming & Stacking",
    SL_CT_WORLD_SCALE = "Center Text Size (0.65 = Compact)",
    SL_CT_OVERHEAD_ALPHA = "Center Text Brightness (0.60 = Soft)",
    SL_CT_OVERHEAD_Y = "Height Above Target Y (px)",
    SL_CT_DIR_SCALE = "3D Number Spread (0 = Tight Over Target, 2 = Wide)",
    CK_CT_SPREAD_NP = "Stacking Nameplates (ladder)",
    CK_NP_DIST_FADE = "Distance Fade (further = softer)",
    CK_NP_OOC_DIM = "Dim non-combat mobs in fight",
    SL_NP_MAX_DIST = "Nameplate Max Distance (yd)",
    SL_NP_MIN_ALPHA = "Far Nameplate Opacity",
    SL_CT_OVERLAP_V = "Vertical Stacking Step (V)",
    SL_CT_OVERLAP_H = "Horizontal Stacking Step (H)",
    M11_PRESET_HAPTIC_BTN = "'Clean Haptic' Preset",
    M11_PRESET_BLIZZ_BTN = "Restore Blizzard Defaults",
    M11_STATUS_FMT = "Active:  Center = |cff00ff96%.2f (Alpha %.0f%%, +%dpx)|r  •  DoTs = |cffffd100%s|r  •  NP = |cff00ccff%d yd (Fade %.0f%%)|r  •  Combat = |cff00ff96%d|r",
    FOOTER_CREDITS = "Special thanks for the inspiration to the creators of |cffffd100MSBT, Plater, WeakAuras, Hekili, Combat Mode & ElvUI|r —\ntheir finest ideas live on under this single high-FPS roof.",

    P1_SUMMARY = "Total Presets: |cffffd100%d|r  |  Your Class (%s): |cff00ff00%d|r  |  Active: |cffa335ee%s|r (%s)",
    FILTER_CLASS = "Filter: Only %s (%d)",
    FILTER_ALL = "Filter: All Classes (%d)",
    MODE_AUTO = "Mode: AUTO (PvE/Boss/PvP)",
    MODE_MANUAL = "Mode: Manual Preset",
    NEW_PRESET_BTN = "+ New Preset",
    DEL_PRESET_BTN = "Delete Preset",
    NEW_PRESET_TITLE = "%d. Custom %s #%d",
    MSG_PRESET_DELETED = "|cffa335eeSpArc:|r Deleted preset: |cffff6060%s|r",
    PREFIX_ACTIVE = "|cff00ff00[ACTIVE]|r ",
    PREFIX_SELECTED = "|cffffd100[>]|r ",

    DETAILS_BODY = "|cffffd100%s|r\n\n"
      .. "• Class / Mode: |cff00ccff%s (%s)|r\n"
      .. "• FSM Rotation Rules: |cff00ff00%d|r\n"
      .. "• Left Wing Saves (TRACK_SAVES): |cff00ff00%s|r\n"
      .. "• Right Wing CDs (TRACK_CDS): |cff00ff00%s|r\n"
      .. "• Override Blizzard Helper (OVERRIDE_ASSIST): |cffffd100%s|r\n"
      .. "• Nameplate DoTs (.MD): |cffa335ee%s|r\n"
      .. "• Interruptible / Protected: |cffff40a0%s|r / |cff40d0ff%s|r",
    NONE_STR = "none",

    ACTIVATE_BTN = "Set as Active Preset",
    OPEN_MD_BTN = "Edit .MD Pseudocode / AI ->",
    TEST_HUD_BTN = "Preview HUD on Screen (ON/OFF)",
    MSG_ACTIVATED = "|cffa335eeSpArc:|r Activated preset: |cffffd100%s|r",

    AI_BANNER_PREFIX = "AI Helper: ",
    AI_PROMPT_BTN = "AI Prompt (Ctrl+C)",
    AI_BACK_BTN = "<- Back to .MD Code",
    AI_STATUS_COPY = "|cff00ff00Copy this prompt (Ctrl+C), paste it into Gemini or ChatGPT with an Icy Veins / Wowhead guide, and paste the result back into the .MD editor:|r",
    EDITOR_STATUS = "Preset: |cffffd100%s|r  |  FSM Rules: |cff00ff00%d|r  |  Left Saves: |cff00ff00%d|r  |  Right CDs: |cff00ff00%d|r",
    SAVE_MD_BTN = "Save .MD to Preset",
    RESET_MD_BTN = "Reset Preset to Default",
    MSG_MD_SAVED = "|cffa335eeSpArc:|r .MD pseudocode saved and compiled for |cffffd100%s|r!",

    V_HEADER = "Configure Semicircle Rotation Arc, Side Cooldown Wings, Castbar & Minimap Button:",
    SL_ARC_RADIUS = "Arc Radius / Width (px)",
    SL_ARC_SPREAD = "Curvature (°): -180 Bowl | 0 Line | +180 Dome",
    SL_PRIMARY_SCALE = "Primary Slot #1 Scale",
    SL_QUEUE_SCALE = "Queue Slots (#2..#6) Scale",
    SL_QUEUE_LEN = "Number of Arc Icons (3..6)",
    SL_ARC_OFFSET_X = "Arc Horizontal Offset X (px)",
    SL_ARC_OFFSET_Y = "Arc Vertical Offset Y (px)",
    SL_PRIMARY_BORDER = "Primary Slot #1 Border Thickness (px)",
    SL_ARC_ALPHA = "Rotation Arc Opacity (%)",
    SL_CB_WIDTH = "Castbar Width (px)",
    SL_CB_OFFSET_X = "Castbar Horizontal Offset X (px)",
    SL_CB_OFFSET_Y = "Castbar Vertical Offset Y (px)",
    SL_EMERG_HP = "Emergency Save HP Threshold (%)",
    SL_EMERG_X = "Emergency Save X (px)",
    SL_EMERG_Y = "Emergency Save Y (px)",
    SL_WINGS_Y = "Side Wings Vertical Offset Y (px)",
    SL_SAVES_X = "Left Wing X (px)",
    SL_SAVES_Y = "Left Wing Y (px)",
    SL_CDS_X = "Right Wing X (px)",
    SL_CDS_Y = "Right Wing Y (px)",
    SL_CAM_CROSS_X = "Crosshair Horizontal Offset X (px)",

    EM_BAR_TITLE = "|cffa335eeSpArc|r — HUD Edit Mode (Drag elements with LMB  •  Arrows: 1px  •  Shift+Arrows: 10px  •  RMB: Reset element)",
    EM_RESET_ALL_BTN = "Reset All Positions",
    EM_DONE_BTN = "Lock & Save",
    EM_MOVER_ARC = "Rotation Arc",
    EM_MOVER_SAVES = "Left Wing (Saves)",
    EM_MOVER_CDS = "Right Wing (CDs)",
    EM_MOVER_EMERG = "Emergency Save",
    EM_MOVER_CASTBAR = "Player Castbar",
    EM_MOVER_RESBAR = "Secondary Resource",
    EM_MOVER_CROSSHAIR = "Camera Crosshair",

    CK_SAVES_WING = "Show Left Defensive Saves Wing (defined by TRACK_SAVES in .MD)",
    CK_CDS_WING = "Show Right Offensive Cooldowns Wing (defined by TRACK_CDS in .MD)",
    CK_EMERG_SAVE = "Show Center Emergency Save Alert on Low HP (RETURN EMERGENCY in .MD)",
    CK_ALWAYS_CDS = "Always show enabled Side Wings even out of combat & with no target",
    CK_INTERRUPT = "Flash 'CLIP CHANNEL!' when a higher-priority spell comes ready during filler channel",
    CK_CASTBAR = "Show Dual-Direction SpArc Castbar (Left->Right cast / Right->Left channel)",
    CK_MINIMAP = "Show SpArc Minimap Button (Left-Click: Settings, Right-Click: Telemetry)",
    CK_COMBAT_CAM = "Enable SpArc Combat Camera Module (replaces CombatMode; G = hold cursor, ` = toggle)",
    CK_CAM_CROSSHAIR = "Show Combat Camera Center Crosshair when camera is locked",
    CK_TEST_MODE = "Test / Preview Mode (display full rotation arc, wings, and castbar right now)",

    TEL_HEADER = "|cffffd100Telemetry & Debugger:|r compares SpArc queue decisions against live SpellBook & Bartender4 state",
    CK_DEBUG_MODE = "Debug Mode & Contract Assertions (alerts in chat when refactoring breaks module contracts)",
    TEL_SELFTEST_BTN = "Run Module Self-Test",
    TEL_SNAP_BTN = "Capture Snapshot Now",
    TEL_COPY_BTN = "Select All (Ctrl+C)",
    TEL_CLEAR_BTN = "Clear Log & BugSack",
    TEL_TOGGLE = "Log ON",
    MSG_DEBUG_TOGGLE = "|cffa335eeSpArc:|r Debug Mode & Contract Checks: %s",

    HUD_SAVE_ALERT = "SAVE!",
    HUD_CLIP_BANNER = "CLIP CAST!",
    HUD_CHANNEL_BANNER = "CHANNEL...",
    HUD_RANGE_BANNER = "OUT OF RANGE!",
    HUD_KICK_HEALER_BANNER = "KICK HEALER!",
    HUD_KICK_TARGET_BANNER = "INTERRUPT!",
    HUD_KICK_FOCUS_BANNER = "KICK FOCUS!",
    HUD_MASS_DISPEL_BANNER = "MASS DISPEL!",
    HUD_PURGE_BANNER = "PURGE BUFF!",
    HUD_DISPEL_ALLY_BANNER = "DISPEL ALLY!",
    HUD_CB_CLIP = "CLIP FILLER -> PRESS [%s]!",
    HUD_CB_PROTECTED = " [DO NOT CLIP]",
    HUD_TEST_CHANNEL = "Mind Flay (Filler Channel <-)",
    HUD_TEST_CAST = "Vampiric Touch (Normal Cast ->)",

    MM_TT_TITLE = "|cffa335eeSpArc v%s|r — Semicircle Rotation & Cooldown HUD",
    MM_TT_LEFT = "|cffffd100Left-Click:|r Open Presets, .MD Editor & Settings",
    MM_TT_RIGHT = "|cffffd100Right-Click:|r Open SpellBook Telemetry Debugger",
    MM_TT_SHIFT = "|cffffd100Shift + Left-Click:|r Toggle HUD Test Preview (ON/OFF)",
    MM_TT_DRAG = "|cffaaaaaaHold Left-Click: Drag button around Minimap|r",

    MSG_TEST_TOGGLE = "|cffa335eeSpArc:|r HUD Test Preview: %s",
    MSG_CAM_TOGGLE = "|cffa335eeSpArc:|r Combat Camera Module: %s",
    MSG_CURSOR_FIXED = "|cffa335eeSpArc:|r Hardware cursor & freelook centering CVars flushed.",
    MSG_ON = "|cff00ff00ON|r",
    MSG_OFF = "|cffff4040OFF|r",
  },

  RU = {
    WINDOW_TITLE = "|cffa335eeSpArc v%s|r — Синергия с Помощником WoW (#1) и Прогноз .MD (#2..#5)",
    WINDOW_SUBTITLE = "Авторы: |cffffd100Gemini (Tiger) & Anya (5cr3am1ng5oul)|r  •  Blizzard Assisted Combat + .MD Lookahead",
    LANG_BTN = "Язык: RU",

    TAB_1 = "1. Пресеты (7)",
    TAB_2 = "2. Импорт .MD и ИИ",
    TAB_3 = "3. Визуал и HUD",
    TAB_4 = "4. Телеметрия / Дебаг",

    NAV_1 = "Пресеты ротаций",
    NAV_2 = "Псевдокод .MD и ИИ",
    NAV_3 = "Дуга ротации",
    NAV_4 = "Крылья Сейвов и КД",
    NAV_5 = "Кастбар и Ресурс",
    NAV_6 = "Боевая Камера",
    NAV_7 = "Телеметрия и Дебаг",
    NAV_8 = "Профили",
    NAV_9 = "Макросогенератор",
    NAV_10 = "Неймплейты (Metro)",
    NAV_11 = "Боевой Текст",

    MOD_ENABLE = "Включить",
    MOD_ENABLE_SAVES = "Включить левое крыло сейвов",
    MOD_ENABLE_CDS = "Включить правое крыло бурстов/КД",
    TOP_EDIT_MODE = "Редактировать HUD",
    TOP_TEST_HUD = "Тест HUD: %s",
    TOP_FIX_CURSOR = "Сброс курсора",

    M3_TITLE = "Дуга ротации (Полукруг / Прямая линия / Чаша очереди заклинаний)",
    M3_ORDER_LBL = "Порядок:",
    M3_ORDER_LTR = "0-1-2-3-4 (Слева)",
    M3_ORDER_RTL = "4-3-2-1-0 (Зеркало)",
    M3_ORDER_CENTER = "3-1-0-2-4 (Центр)",
    CK_BOSS_ROT = "Босс / Рарник — разрешить бурсты (ветки BOSS в .MD)",
    CK_PVP_ROT = "ПвП — разрешить ПвП-контроль на игроках (ветки PVP в .MD)",
    M3_GRP_GEO = "Геометрия и изгиб дуги (-180° чаша вниз  |  0° прямая линия  |  +180° дуга вверх)",
    M3_GRP_ICONS = "Масштаб, обводка главной иконки и прозрачность",
    M3_GRP_FEEDBACK = "Отклик нажатия кнопок",
    CK_PRESS_FEEDBACK = "Имитировать нажатие иконки (-20% -> +20% размера) при прожиме спелла",

    M4_TITLE = "Боковые крылья Сейвов и Бурстов (КД)",
    M4_GRP_POS = "Положение и видимость крыльев",
    M4_GRP_EMERG = "Экстренный сейв в центре экрана (при низком ХП)",

    M5_TITLE = "Двунаправленный Кастбар и Трекер Доп. Ресурса",
    M5_GRP_SIZE = "Размеры и отступы кастбара",
    M5_GRP_CLIP = "Индикация прерывания потокового филлера",
    M5_GRP_RES = "Трекер доп. ресурса под кастбаром (Безумие / Приёмы серии)",
    CK_RES_ENABLE = "Включить трекер доп. ресурса под кастбаром (Безумие, Приёмы серии + Энергия и др.)",
    CK_RES_ALWAYS = "Всегда показывать панель ресурса (даже вне боя и без цели)",
    SL_RES_WIDTH = "Ширина панели ресурса (px)",
    SL_RES_HEIGHT = "Высота панели ресурса (px)",
    SL_RES_OFFSET_X = "Смещение ресурса по X (px)",
    SL_RES_OFFSET_Y = "Смещение ресурса по Y (px)",
    SL_RES_SCALE = "Масштаб панели ресурса",

    M6_TITLE = "Боевая Камера (Удержание камеры / Mouselook)",
    M6_GRP_KEYS = "Клавиши камеры и взаимодействия (авто-сброс при конфликте с игрой/аддонами)",
    M6_HOLD_LABEL = "Отвязать курсор при удержании (onHold):",
    M6_TOGGLE_LABEL = "Отвязать / привязать камеру насовсем (onPress):",
    M6_INTERACT_LABEL = "Таргет по прицелу и Взаимодействие (Target + Interact):",
    M6_BIND_WAIT = "Нажми клавишу... (ESC)",
    M6_RESET_KEY = "По умолч.",
    M6_UNBIND_KEY = "Снять",
    M6_NOT_BOUND = "Не назначено",
    M6_FIX_BTN = "Сбросить аппаратный курсор (/sparc fixcursor)",
    M6_GRP_CROSS = "Прицел камеры в центре экрана (показывается вживую при настройке)",
    SL_CAM_CROSS_Y = "Высота прицела по Y (px)",
    SL_CAM_CROSS_SCALE = "Масштаб прицела",
    M6_GRP_CLICK = "Боевой клик-каст мыши (Mouselook Click-Casting)",
    CK_CAM_CLICKCAST = "Перехватывать ЛКМ/ПКМ (+Shift/Ctrl/Alt) под способности 1..8 при зажатой камере",
    CK_AUTO_UNSHIFT = "Снимать облик, щиты и чары оружия шамана вне боя по клавише (E) (кроме полётной формы друида)",
    CK_KEEP_FORMS_INSTANCES = "Не снимать облик, щиты и чары в инстах, рейдах, БГ, аренах и вылазках",
    CK_SMART_TAB_PRIO = "Смарт-таргет (Tab): Боссы > Элитки > Мобы в бою (выкл. по умолч., без петов и тотемов)",
    CK_SMART_TAB_PLAYERS = "Смарт-таргет вражеских игроков (отдельно для Арены / БГ)",

    M7_TITLE = "Телеметрия книги заклинаний и отладка ротации",

    M8_TITLE = "Профили (В стиле ElvUI: Изоляция HUD, Камеры, Биндов и Аур Неймплейтов)",
    M8_GRP_CUR = "Текущий профиль и создание нового профиля",
    M8_CUR_SUMMARY = "Персонаж: |cffffd100%s|r   •   Активный профиль: |cff00ff96%s|r   •   Аур DoT: |cff00ccff%d|r\nБинды профиля:  onHold = |cffffd100[%s]|r   |   onPress = |cffffd100[%s]|r   |   Interact = |cffffd100[%s]|r",
    M8_RESET_BTN = "Сбросить профиль",
    M8_CHAR_PROF_BTN = "Профиль персонажа",
    M8_DEF_PROF_BTN = "Общий (Default)",
    M8_NEW_LABEL = "Новый профиль:",
    M8_NEW_BTN = "+ Создать профиль",
    M8_GRP_LIST = "Существующие профили (Выбор активного, «Скопировать из» как в ElvUI, Удаление)",
    M8_DETAILS_HEADER = "Выбранный профиль: |cffffd100%s|r\n\n"
      .. "• Отвязать курсор (onHold): |cff00ccff%s|r\n"
      .. "• Камера вкл/выкл (onPress): |cff00ccff%s|r\n"
      .. "• Клавиша взаимодействия (Interact): |cff00ccff%s|r\n"
      .. "• Прицел (Высота Y / Масштаб): |cff00ff00%d px / %.2f|r\n"
      .. "• Дуга ротации (Радиус / Угол): |cff00ff00%d px / %d°|r\n"
      .. "• Цветовых правил аур неймплейтов (DoT): |cffa335ee%d шт.|r\n\n"
      .. "|cffaaaaaaКаждый профиль полностью изолирован (как в ElvUI): геометрия дуги, боевая камера, бинды и список отслеживаемых DoT-аур неймплейтов хранятся отдельно.|r",
    CK_M8_COPY_AURAS = "Копировать также правила аур неймплейтов (DoT) из выбранного профиля",
    M8_ACTIVATE_BTN = "Выбрать (Сделать активным)",
    M8_COPY_BTN = "Скопировать из выбранного в текущий",
    M8_DELETE_BTN = "Удалить выбранный профиль",
    MSG_PROF_SWITCHED = "|cffa335eeSpArc:|r Активный профиль переключён на |cff00ff96%s|r.",
    MSG_PROF_CREATED = "|cffa335eeSpArc:|r Создан и активирован новый профиль |cff00ff96%s|r.",
    MSG_PROF_COPIED = "|cffa335eeSpArc:|r Настройки скопированы из профиля |cffffd100%s|r в |cff00ff96%s|r.",
    MSG_PROF_RESET = "|cffa335eeSpArc:|r Профиль |cff00ff96%s|r сброшен к значениям по умолчанию.",
    MSG_PROF_DELETED = "|cffa335eeSpArc:|r Профиль |cffff6060%s|r удалён.",
    MSG_BIND_CONFLICT_CLEARED = "|cffa335eeSpArc:|r Клавиша |cffffd100[%s]|r занята действием «|cff00ccff%s|r» в игре/аддоне — бинд в SpArc автоматически снят.",
    MSG_INTERACT_AUTO_ADAPTED = "|cffa335eeSpArc:|r Клавиша |cffffd100[%s]|r занята («|cff00ccff%s|r») — клавиша Interact в SpArc автоматически переключена на |cff00ff96[%s]|r.",

    M9_TITLE = "Макросогенератор (Авто-генерация обвязок по всей книге заклинаний)",
    M9_GRP_INFO = "Схема именования и свободные слоты макросов",
    M9_SUMMARY_TEXT = "Класс (%s): |cffffd100%s|r   •   Спек (%s): |cff00ff96%s|r\nМакросы персонажа: |cff00ff96%d / %d|r   •   Общие макросы (при нехватке места): |cff00ccff%d / %d|r",
    M9_GRP_TPL = "Шаблон макроса ('spell' или '%s' = имя спелла) и фильтры спеллбука",
    M9_TPL_DEFAULT_BTN = "Шаблон [@target]",
    M9_TPL_MO_BTN = "[@mouseover] + Цель",
    CK_M9_SKIP_EXISTING = "Пропускать спеллы, для которых уже есть макрос",
    CK_M9_INC_CLASS = "Общие классовые спеллы (w1, p5, r1, d1...)",
    CK_M9_INC_SPEC = "Спеллы специализации (sp1, ar1, fd1, aw1...)",
    M9_GRP_PREVIEW = "Предпросмотр спеллбука и лог генерации макросов",
    M9_PREVIEW_BTN = "Обновить список спеллов",
    M9_GENERATE_BTN = "Сгенерировать макросы сейчас",
    M9_OPEN_MACROS_BTN = "Открыть окно /m",
    M9_PREVIEW_HEADER = "|cffffd100Сканирование спеллбука:|r Найдено |cffffffff%d|r активных спеллов  ->  Будет создано: |cff00ff96%d Персонажа|r + |cff00ccff%d Общих|r  |  Пропущено: |cffaaaaaa%d|r",
    M9_OVERFLOW_WARN = "Внимание: %d спелл(ов) не поместятся (заполнены и личные, и общие макросы).",
    M9_ALREADY_HAS = "уже есть в",
    M9_SLOTS_FULL = "Слоты макросов персонажа и общих макросов полностью заняты!",
    M9_ERR_COMBAT = "Нельзя создавать макросы в бою! Выйдите из боя и нажмите снова.",
    MSG_M9_DONE = "|cffa335eeSpArc Макросогенератор:|r Создано макросов персонажа: |cff00ff96%d|r, общих макросов: |cff00ccff%d|r (Пропущено существующих: |cffaaaaaa%d|r).",

    M10_TITLE = "Неймплейты в стиле плитки Metro, Кастбар и Цвета по Аурам (DoT)",
    CK_NP_CLASS_ICON = "Иконка класса слева у игроков",
    CK_NP_FRIENDLY = "Дружественные игроки (в цвет класса)",
    CK_NP_QUEST_NPCS = "НПЦ, необходимые для задания (и цель)",
    CK_NP_FRIENDLY_NPCS = "Все дружественные НПЦ (зелёные)",
    CK_NP_NEUTRAL_NPCS = "Все нейтральные НПЦ (жёлтые)",
    M10_GRP_GEO = "Размеры плитки Metro и живой предпросмотр",
    SL_NP_WIDTH = "Ширина плитки ХП (px)",
    SL_NP_HEIGHT = "Высота плитки ХП (px)",
    SL_NP_CAST_H = "Высота кастбара (px)",
    SL_NP_FONT = "Размер шрифта (pt)",
    M10_PREV_BASE = "Превью: Враг без дотов (Красный)",
    M10_PREV_RULE = "Превью правила #%d (%s)",
    M10_CYCLE_PREV_BTN = "Сменить цвет превью",
    M10_GRP_AURAS = "Цвета по аурам и дотам (Авто-подтягивание из .MD псевдокода ротации)",
    CK_NP_AUTO_MD = "Тянуть ID дотов автоматически из активного .MD пресета ротации",
    CK_NP_AURA_ICONS = "Мини-иконки твоих дот с таймерами над неймплейтами",
    M10_AURA_HINT = "ID дотов автоматически подтягиваются из активного .MD пресета (можно менять цвета или добавлять свои ID через запятую для условия «И», напр. |cffffd100164812, 164815|r).",
    M10_ADD_RULE_BTN = "+ Добавить ауру",
    M10_RESET_RULES_BTN = "Из .MD пресета",
    M10_AND_JOIN = "И",
    M10_INVALID_IDS = "Укажи числовой ID ауры",
    MSG_M10_ENTER_ID = "|cffa335eeSpArc Неймплейты:|r Введи хотя бы один числовой ID ауры/спелла с Wowhead (например, 164812).",
    NP_CONFLICT_TITLE = "|cffa335eeSpArc|r — Конфликт неймплейтов",
    NP_CONFLICT_BODY = "Неймплейты SpArc (Metro) несовместимы с неймплейтами |cffffd100%s|r.\n\nЧто используем — меня (SpArc) или их?",
    NP_CONFLICT_USE_SPARC = "Меня — SpArc (Metro)",
    NP_CONFLICT_USE_THEIRS = "Их — %s",
    MSG_NP_CHOICE_SPARC = "|cffa335eeSpArc Неймплейты:|r Выбраны неймплейты SpArc Metro (%s отключены).",
    MSG_NP_CHOICE_THEIRS = "|cffa335eeSpArc Неймплейты:|r Оставлены неймплейты %s (неймплейты SpArc выключены).",

    M11_TITLE = "Подвижные Зоны MSBT, Тактильная «Хаптика» и Дальность Неймплейтов",
    M11_UNLOCK_ZONES_ON = "Закрепить зоны MSBT (Готово)",
    M11_UNLOCK_ZONES_OFF = "Двигать зоны MSBT (Мышкой)",
    M11_TEST_STREAM_BTN = "Тест фонтана цифр",
    M11_GRP_CENTER = "1. Подвижные Зоны MSBT (Входящий и Исходящий текст) и Защита Центра",
    CK_CT_INCOMING_ZONE = "Зона ВХОДЯЩЕГО текста (Хил / Щиты / Урон по тебе)",
    CK_CT_OUTGOING_ZONE = "Зона ИСХОДЯЩЕГО текста (Урон и криты по цели)",
    CK_CT_HIDE_PLAYER = "Убрать стандартный столб цифр по центру персонажа и баннеры («Вход в бой», щит WindTools)",
    CK_CT_SUPPRESS_ALERTS = "Отключить мусорные баннеры посреди экрана («Вход в бой», «Выход из боя», щит/мечи WindTools, «Смена цели!», Угроза)",
    M11_SCROLL_STYLE_LBL = "Траектория MSBT:",
    M11_STYLE_ARC = "Дуга MSBT в стороны ( )",
    M11_STYLE_UP = "Прямо вверх ^",
    M11_STYLE_FOUNTAIN = "Волна / Веер ~",
    SL_CT_INC_X = "Входящий X (px)",
    SL_CT_INC_Y = "Входящий Y (px)",
    SL_CT_OUT_X = "Исходящий X (px)",
    SL_CT_OUT_Y = "Исходящий Y (px)",
    SL_CT_ARC_CURVE = "Изгиб дуги: ) - | - (",
    SL_CT_FONT_SIZE = "Шрифт MSBT (pt)",
    M11_ZONE_INC_TITLE = "MSBT: ВХОДЯЩИЙ\n(Хил / Щиты / Урон)\nТяни мышкой (ЛКМ)",
    M11_ZONE_OUT_TITLE = "MSBT: ИСХОДЯЩИЙ\n(Урон и Криты по цели)\nТяни мышкой (ЛКМ)",
    M11_GRP_ENEMY = "2. Жёлтые Цифры По Центру Над Целью, Крит-Вспышка и Умный АоЕ-Фильтр",
    CK_CT_DIRECT_DMG = "Жёлтые цифры по центру",
    CK_CT_CRIT_SHAKE = "Встряска и вспышка крита",
    M11_DOT_MODE_LBL = "Тики дотов (DoT):",
    M11_DOT_AUTO = "Умное АоЕ (1-2: ВКЛ | 3+ пак: ВЫКЛ)",
    M11_DOT_OFF = "Только прямые (ВЫКЛ)",
    M11_DOT_ON = "Всегда ВКЛ",
    CK_CT_HIDE_PET = "Скрыть питомцев",
    CK_CT_HIDE_HEAL = "Скрыть 3D-хил в мире",
    CK_CT_HIDE_MISS = "Скрыть Промах/Уклон",
    M11_GRP_SCALE = "3. Дальность Неймплейтов, Фейдинг, Приглушение Не-Боевых и Лесенка",
    SL_CT_WORLD_SCALE = "Размер цифр по центру (0.65 = Мелкий)",
    SL_CT_OVERHEAD_ALPHA = "Яркость цифр по центру (0.60 = Мягко)",
    SL_CT_OVERHEAD_Y = "Высота над целью по Y (px)",
    SL_CT_DIR_SCALE = "Разлёт 3D-цифр (0 = Ровно над целью, 2 = Широкий веер)",
    CK_CT_SPREAD_NP = "Лесенка (анти-слипание)",
    CK_NP_DIST_FADE = "Фейдинг по дальности",
    CK_NP_OOC_DIM = "Приглушать не-боевых в бою",
    SL_NP_MAX_DIST = "Дальность неймплейтов (м)",
    SL_NP_MIN_ALPHA = "Прозрачность вдалеке",
    SL_CT_OVERLAP_V = "Шаг лесенки по вертикали (V)",
    SL_CT_OVERLAP_H = "Шаг лесенки по горизонтали (H)",
    M11_PRESET_HAPTIC_BTN = "Пресет «Чистая Хаптика»",
    M11_PRESET_BLIZZ_BTN = "Стандарт Blizzard",
    M11_STATUS_FMT = "Статус:  Центр = |cff00ff96%.2f (Яркость %.0f%%, +%dpx)|r  •  Доты = |cffffd100%s|r  •  Дальность NP = |cff00ccff%d м (Фейд %.0f%%)|r  •  В бою = |cff00ff96%d|r",
    FOOTER_CREDITS = "Отдельное спасибо за вдохновение авторам легендарных аддонов: |cffffd100MSBT, Plater, WeakAuras, Hekili, Combat Mode и ElvUI|r —\nмы собрали ваши лучшие идеи под одной крышей с любовью к чистым фреймам и высокому FPS.",

    P1_SUMMARY = "Всего пресетов: |cffffd100%d|r  |  Для вашего класса (%s): |cff00ff00%d|r  |  Активный: |cffa335ee%s|r (%s)",
    FILTER_CLASS = "Фильтр: Только %s (%d)",
    FILTER_ALL = "Фильтр: Все классы (%d)",
    MODE_AUTO = "Режим: AUTO (ПвЕ/Босс/ПвП)",
    MODE_MANUAL = "Режим: Ручной пресет",
    NEW_PRESET_BTN = "+ Новый пресет",
    DEL_PRESET_BTN = "Удалить пресет",
    NEW_PRESET_TITLE = "%d. Кастомный %s #%d",
    MSG_PRESET_DELETED = "|cffa335eeSpArc:|r Пресет удалён: |cffff6060%s|r",
    PREFIX_ACTIVE = "|cff00ff00[АКТИВЕН]|r ",
    PREFIX_SELECTED = "|cffffd100[>]|r ",

    DETAILS_BODY = "|cffffd100%s|r\n\n"
      .. "• Класс / Режим: |cff00ccff%s (%s)|r\n"
      .. "• Правил ротации в автомате: |cff00ff00%d|r\n"
      .. "• Крыло сейвов слева (TRACK_SAVES): |cff00ff00%s|r\n"
      .. "• Крыло бурстов справа (TRACK_CDS): |cff00ff00%s|r\n"
      .. "• Перекрытие помощника (OVERRIDE_ASSIST): |cffffd100%s|r\n"
      .. "• Доты неймплейтов (из .MD): |cffa335ee%s|r\n"
      .. "• Филлер / Защита канала: |cffff40a0%s|r / |cff40d0ff%s|r",
    NONE_STR = "нет",

    ACTIVATE_BTN = "Сделать активным пресетом",
    OPEN_MD_BTN = "Открыть псевдокод .MD / ИИ ->",
    TEST_HUD_BTN = "Тест HUD на экране (ВКЛ/ВЫКЛ)",
    MSG_ACTIVATED = "|cffa335eeSpArc:|r Активирован пресет: |cffffd100%s|r",

    AI_BANNER_PREFIX = "ИИ-Подсказка: ",
    AI_PROMPT_BTN = "Промпт для ИИ (Ctrl+C)",
    AI_BACK_BTN = "<- Вернуться к .MD коду",
    AI_STATUS_COPY = "|cff00ff00Скопируйте этот промпт (Ctrl+C), отправьте своему Gemini или ChatGPT вместе с гайдом с Icy Veins / Wowhead и вставьте ответ обратно в редактор .MD:|r",
    EDITOR_STATUS = "Пресет: |cffffd100%s|r  |  Правил FSM: |cff00ff00%d|r  |  Сейвов слева: |cff00ff00%d|r  |  КД справа: |cff00ff00%d|r",
    SAVE_MD_BTN = "Сохранить .MD в пресет",
    RESET_MD_BTN = "Сброс пресета по умолч.",
    MSG_MD_SAVED = "|cffa335eeSpArc:|r Псевдокод .MD сохранён и скомпилирован для |cffffd100%s|r!",

    V_HEADER = "Настройки полукруга ротации, боковых крыльев сейвов/КД, кастбара и миникарты:",
    SL_ARC_RADIUS = "Радиус / ширина дуги ротации (px)",
    SL_ARC_SPREAD = "Изгиб дуги (°): -180 вниз | 0 линия | +180 вверх",
    SL_PRIMARY_SCALE = "Масштаб главной иконки #1",
    SL_QUEUE_SCALE = "Масштаб очереди (#2..#6)",
    SL_QUEUE_LEN = "Кол-во иконок в дуге (3..6)",
    SL_ARC_OFFSET_X = "Смещение дуги по X (px)",
    SL_ARC_OFFSET_Y = "Смещение дуги по Y (px)",
    SL_PRIMARY_BORDER = "Толщина обводки главной иконки #1 (px)",
    SL_ARC_ALPHA = "Прозрачность дуги ротации (%)",
    SL_CB_WIDTH = "Ширина кастбара (px)",
    SL_CB_OFFSET_X = "Смещение кастбара по X (px)",
    SL_CB_OFFSET_Y = "Смещение кастбара по Y (px)",
    SL_EMERG_HP = "Порог ХП экстренного сейва (%)",
    SL_EMERG_X = "Экстренный сейв по X (px)",
    SL_EMERG_Y = "Экстренный сейв по Y (px)",
    SL_WINGS_Y = "Высота крыльев сейвов/КД по Y (px)",
    SL_SAVES_X = "Левое крыло по X (px)",
    SL_SAVES_Y = "Левое крыло по Y (px)",
    SL_CDS_X = "Правое крыло по X (px)",
    SL_CDS_Y = "Правое крыло по Y (px)",
    SL_CAM_CROSS_X = "Смещение прицела по X (px)",

    EM_BAR_TITLE = "|cffa335eeSpArc|r — Редактирование интерфейса (ЛКМ: Перетащить  •  Стрелки: 1px  •  Shift+Стрелки: 10px  •  ПКМ: Сброс)",
    EM_RESET_ALL_BTN = "Сбросить все позиции",
    EM_DONE_BTN = "Закрепить (Готово)",
    EM_MOVER_ARC = "Дуга ротации",
    EM_MOVER_SAVES = "Левое крыло (Сейвы)",
    EM_MOVER_CDS = "Правое крыло (Бурсты/КД)",
    EM_MOVER_EMERG = "Экстренный сейв",
    EM_MOVER_CASTBAR = "Кастбар игрока",
    EM_MOVER_RESBAR = "Панель ресурса",
    EM_MOVER_CROSSHAIR = "Прицел камеры",

    CK_SAVES_WING = "Показывать левое крыло сейвов (строка TRACK_SAVES в .MD псевдокоде)",
    CK_CDS_WING = "Показывать правое крыло бурстов и КД (строка TRACK_CDS в .MD псевдокоде)",
    CK_EMERG_SAVE = "Показывать экстренный сейв в центре при низком ХП (RETURN EMERGENCY в .MD)",
    CK_ALWAYS_CDS = "Всегда показывать включенные крылья сейвов/КД (даже вне боя и без цели)",
    CK_INTERRUPT = "Подсвечивать 'ПРЕРВИ КАСТ!', когда во время филлера (Пытка разума) откатился спелл",
    CK_CASTBAR = "Показывать двойной кастбар SpArc (слева->направо каст / справа->налево потоковый)",
    CK_MINIMAP = "Показывать иконку-кнопку SpArc у миникарты (ЛКМ — настройки, ПКМ — телеметрия)",
    CK_COMBAT_CAM = "Включить модуль Combat Camera в SpArc (замена CombatMode; G = курсор при зажатии, ` = вкл/выкл)",
    CK_CAM_CROSSHAIR = "Показывать прицел Combat Camera в центре экрана при зажатой камере",
    CK_TEST_MODE = "Тестовый режим (показать превью всей дуги, кастбара и крыльев прямо сейчас)",

    TEL_HEADER = "|cffffd100Телеметрия и Дебаг:|r сравнивает выбор SpArc с реальным ответом книги заклинаний и панелей Bartender4",
    CK_DEBUG_MODE = "Режим отладки (Debug Mode): проверка контрактов модулей и алерты в чат при поломках рефакторинга",
    TEL_SELFTEST_BTN = "Самодиагностика (Self-Test)",
    TEL_SNAP_BTN = "Снять слепок сейчас",
    TEL_COPY_BTN = "Выделить всё (Ctrl+C)",
    TEL_CLEAR_BTN = "Очистить лог и BugSack",
    TEL_TOGGLE = "Сбор ВКЛ",
    MSG_DEBUG_TOGGLE = "|cffa335eeSpArc:|r Режим отладки и проверки контрактов: %s",

    HUD_SAVE_ALERT = "СЕЙВ!",
    HUD_CLIP_BANNER = "ПРЕРВИ КАСТ!",
    HUD_CHANNEL_BANNER = "КАНАЛ...",
    HUD_RANGE_BANNER = "ДАЛЕКО!",
    HUD_KICK_HEALER_BANNER = "СБЕЙ ХИЛА!",
    HUD_KICK_TARGET_BANNER = "СБЕЙ КАСТ!",
    HUD_KICK_FOCUS_BANNER = "СБЕЙ ФОКУС!",
    HUD_MASS_DISPEL_BANNER = "МАСС ДИСПЕЛ!",
    HUD_PURGE_BANNER = "РАССЕЙ БАФФ!",
    HUD_DISPEL_ALLY_BANNER = "ДИСПЕЛ СВОИХ!",
    HUD_CB_CLIP = "ПРЕРВИ ФИЛЛЕР -> ЖМИ [%s]!",
    HUD_CB_PROTECTED = " [НЕ ПРЕРЫВАЙ]",
    HUD_TEST_CHANNEL = "Пытка разума (Филлер <-)",
    HUD_TEST_CAST = "Прикосновение вампира (Каст ->)",

    MM_TT_TITLE = "|cffa335eeSpArc v%s|r — Rotation & Cooldown HUD",
    MM_TT_LEFT = "|cffffd100ЛКМ:|r Открыть окно настроек, .MD псевдокода и пресетов",
    MM_TT_RIGHT = "|cffffd100ПКМ:|r Открыть Телеметрию / Дебаг книги заклинаний",
    MM_TT_SHIFT = "|cffffd100Shift + ЛКМ:|r Тестовый режим HUD (ВКЛ/ВЫКЛ)",
    MM_TT_DRAG = "|cffaaaaaaЗажать ЛКМ: Перетащить кнопку вокруг миникарты|r",

    MSG_TEST_TOGGLE = "|cffa335eeSpArc:|r Тестовый режим: %s",
    MSG_CAM_TOGGLE = "|cffa335eeSpArc:|r Модуль Combat Camera: %s",
    MSG_CURSOR_FIXED = "|cffa335eeSpArc:|r Аппаратный курсор и CVar центрирования камеры сброшены.",
    MSG_ON = "|cff00ff00ВКЛ|r",
    MSG_OFF = "|cffff4040ВЫКЛ|r",
  },
}

function SpArc:L(key)
  local lang = SpArc:GetActiveLang()
  local tbl = STRINGS[lang] or STRINGS.EN
  return tbl[key] or STRINGS.EN[key] or key
end

function SpArc:RegisterStrings(enTbl, ruTbl)
  if type(enTbl) == "table" then
    for k, v in pairs(enTbl) do
      STRINGS.EN[k] = v
    end
  end
  if type(ruTbl) == "table" then
    for k, v in pairs(ruTbl) do
      STRINGS.RU[k] = v
    end
  end
end

SpArc.AIPromptHeader_EN =
  "Hybrid Synergy: Slot #1 uses live Blizzard Assisted Combat (+ .MD Interrupts), "
  .. "while Slots #2..#5 forecast your next bound abilities from this .MD priority & cooldowns!"

SpArc.AIPromptHeader_RU =
  "Гибридная синергия: Слот #1 ведёт нативный помощник WoW (+ кики из .MD), "
  .. "а слоты #2..#5 прогнозируют очередь по приоритетам и КД вашего .MD!"

SpArc.AIPromptTemplate_EN = [[Hello Gemini / ChatGPT / Claude!
Please look up the latest rotation guide on Icy Veins or Wowhead for World of Warcraft: Midnight (12.x) and compile a ready-to-import rotation profile for the SpArc addon strictly in the SpArc .MD pseudocode format described below.

====================================================================
1. TARGET CHARACTER & CONTENT
====================================================================
• Class & Spec: [INSERT CLASS & SPEC, e.g., Enhancement Shaman / Stormbringer]
• Hero Talents / Build: [OPTIONAL, e.g., Stormbringer / Totemic / Default Icy Veins]
• Content Mode: [PvE Universal ST + AoE / Raid Boss / PvP Arena]

====================================================================
2. HOW SPARC'S HYBRID SYNERGY ENGINE & .MD COMPILER WORK
====================================================================
SpArc operates in hybrid synergy with Blizzard's native Assisted Combat (12.x):
• Slot #1 (Primary Icon): Driven live by `C_AssistedCombat.GetNextCastSpell()` (which has privileged C++ access to secret resources/stacks/procs in Midnight), overridden only by Priority 0 Interrupts (`INTERRUPT:true`) from your `.MD`.
• Slots #2..#5 (4-Step Forecast Queue): Simulated by SpArc's Finite State Machine (FSM) using your `.MD` priority rules and Cooldown Lookahead across abilities that are actually bound on the player's action bars. When all rotational spells are on cooldown, the engine fast-forwards virtual time (`Cooldown Lookahead`) to the soonest rotational cooldown so the 5-slot queue never goes empty.

Output ONLY a single raw code block following these exact 6 sections:

SECTION A — HEADER METADATA:
# PROFILE: <Preset Title>
# CLASS: <WARRIOR | PALADIN | HUNTER | ROGUE | PRIEST | DEATHKNIGHT | SHAMAN | MAGE | WARLOCK | MONK | DRUID | DEMONHUNTER | EVOKER>
# SPEC: <Spec Name>
# MODE: <PVE | BOSS | PVP>
# TARGET_DEBUFF: ID:<id1,id2> | NAME:"Russian Name","English Name"

SECTION B — ## SPELL_BOOK:
Every spell used anywhere in the profile (rotation, saves, cooldowns, emergency, misc/buffs) MUST be declared here, one per line:
SPELL <KEY> = ID:<id1,id2> | NAME:"Russian Name","English Name" | CD:<sec> | ICON:<FileDataID> [| optional flags]
• Supported optional flags (separated by ` | `):
  - `CD:<seconds>` : Base cooldown in seconds (`0` if none). Always provide accurate base cooldowns so Cooldown Lookahead can sort upcoming abilities!
  - `CHARGES:<N>` : Max charges for multi-charge abilities (e.g., `CHARGES:2`).
  - `GAIN:<N>` : Primary resource generated on cast (0..100 scale; for Combo Point classes 1 CP = 20).
  - `COST:<N> | SPENDER:true` : Primary resource cost (for 4+ CP spenders use `COST:80 | SPENDER:true`).
  - `BURST:<sec>` : Marks ability as a burst window cooldown lasting `<sec>` seconds (enables `player.in_burst`).
  - `AURA_ID:<id1,id2> | AURA_DUR:<sec> | AURA_UNIT:<target|player>` : WeakAuras-style aura metadata! Any DoT, debuff, stackable aura, or player buff is queried uniformly via `target.aura(KEY).rem`, `target.aura(KEY).stacks`, `player.aura(KEY).rem`, `player.aura(KEY).stacks` (or standalone `AURA <KEY> = ID:<id1,id2> | AURA_UNIT:target | NAME:"..."`).
  - `STACKS:+N` / `STACKS:-N | CONSUMES_STACKS:true` : Generates or consumes target aura stacks in lookahead simulation.
  - `PROC_ONLY:true` : Only castable when glowing (`IsSpellOverlayed`) or active as a temporary spell override.
  - `OVERRIDE_OF:<BASE_KEY>` : For combo/transformation spells that replace another spell on the action bar.
  - `GRANTS:<PROC_KEY>` : Casting this spell guarantees a proc of `<PROC_KEY>`.
  - `EXECUTE:true` : Execute ability (usable below 20% target HP or on proc).
  - `LOCK_CHANNEL:true` / `FILLER_INTERRUPTIBLE:true` : Channel protection or interrupt policy.
  - `ICON:<FileDataID>` : Numeric WoW icon texture ID.

SECTION C — ## CHANNEL_POLICY:
INTERRUPT_CHANNEL_ON_HIGHER_PRIORITY: <KEY1, KEY2 or NONE>
PROTECT_CHANNEL: <KEY1, KEY2 or NONE>

SECTION D — ## TRACKERS:
TRACK_SAVES: <DEFENSIVE_1>, <DEFENSIVE_2>, <DEFENSIVE_3>, <DEFENSIVE_4>
TRACK_CDS: <OFFENSIVE_CD_1>, <OFFENSIVE_CD_2>, <OFFENSIVE_CD_3>, <OFFENSIVE_CD_4>
TRACK_DOTS: <TARGET_DOT_1>, <TARGET_DOT_2> (Note: Nameplates also auto-detect any `target.aura(KEY)` in ROTATION_QUEUE!)
OVERRIDE_ASSIST: <BURST_CD_1>, <BURST_CD_2> (Abilities allowed to override Blizzard's Assisted Combat suggestion in Slot #1 when their .MD rule matches, e.g. on Bosses & Rares!)

SECTION E — ## EMERGENCY_SAVE:
IF player.hp_percent <= 25 AND READY(<DEFENSIVE_KEY>) THEN
    RETURN EMERGENCY(<DEFENSIVE_KEY>)
END IF

SECTION F — ## ROTATION_QUEUE (Top-to-Bottom Priority FSM):
Use `IF <condition> THEN` / `ELSE IF <condition> THEN` / `ELSE` / `END IF` with `RETURN CAST(<KEY>)` inside each branch.
• Allowed condition primitives (combinable with `AND` / `OR`):
  - `READY(KEY)` / `NOT READY(KEY)` — spell is off cooldown (or has >= 1 charge).
  - `USABLE(KEY)` — spell is off cooldown AND player has enough resource/mana/target state.
  - `PROC(KEY)` / `NOT PROC(KEY)` — spell has an active proc overlay or active `OVERRIDE_OF` transformation.
  - `target.aura(KEY_OR_ID).rem <= 1` / `target.aura(KEY_OR_ID).rem > 0` — WeakAuras-style remaining duration (in seconds) of aura `KEY` or numeric Wowhead SpellID on `target` (`0` if absent).
  - `target.aura(KEY_OR_ID).stacks >= N` — current stack count of aura `KEY` or numeric SpellID on `target`.
  - `player.aura(KEY_OR_ID).rem > 0` / `player.aura(KEY_OR_ID).stacks >= N` — remaining duration or stack count of buff/debuff on `player`.
  - `player.in_burst` / `NOT player.in_burst` — any `BURST:<sec>` cooldown is currently active.
  - `player.energy <= N` / `player.combo_points <= N` / `player.insanity >= N` — current player resource check.
  - `enemies >= N` (or `AOE`, `CLEAVE`, `SINGLE_TARGET`) — number of nearby enemies in combat range.
  - `player.stealthed` / `NOT player.stealthed` — player is currently in Stealth.
  - `player.in_combat` / `NOT player.in_combat` — player is currently in combat.
  - `target.can_pick_pocket` — stealthed, humanoid/undead/demon NPC target in 10yd range not yet pick-pocketed.
  - `CHARGES(KEY) >= N` — current charge count.
• Always end with an unconditional `ELSE` -> `RETURN CAST(<CORE_BOUND_FILLER_KEY>)` and `END IF` (use a core bound rotational ability, never an unlearned spell!).]]

SpArc.AIPromptTemplate = [[Привет, Gemini / ChatGPT / Claude!
Сходи, пожалуйста, на Icy Veins или Wowhead, изучи актуальный гайд по ротации для World of Warcraft: Midnight (12.x) и напиши мне готовый профиль ротации для аддона SpArc строго на языке псевдокода SpArc .MD по правилам ниже.

====================================================================
1. ПАРАМЕТРЫ ПЕРСОНАЖА И КОНТЕНТА
====================================================================
• Класс и спек: [УКАЖИ КЛАСС И СПЕК, например: Шаман Совершенствование / Друид Сила зверя / Разбойник Ликвидация / Воин Оружие / Маг Льда / Жрец Тьмы]
• Героические таланты / билд: [ПО ЖЕЛАНИЮ, например: Вестник шторма (Stormbringer) / Тотемист (Totemic)]
• Тип контента: [Универсальный СТ + АоЕ (с авто-определением числа врагов рядом и подхватом бурста)]

====================================================================
2. ГИБРИДНАЯ АРХИТЕКТУРА SPARC И СПЕЦИФИКАЦИЯ КОМПИЛЯТОРА .MD
====================================================================
Аддон SpArc в Midnight (12.x) работает в гибридной синергии с нативным боевым помощником игры (Blizzard Assisted Combat):
• Слот #1 (Главная иконка): Всегда синхронизирован вживую с `C_AssistedCombat.GetNextCastSpell()`, который внутри движка WoW видит точные ресурсы, стаки и проки без ограничений `Secret Value`, уступая место только Приоритету 0 — сбитию каста (`INTERRUPT:true`) из вашего `.MD`.
• Слоты #2..#5 (Прогноз очереди на 4 шага вперёд): Рассчитываются конечным автоматом (FSM) SpArc по приоритетам вашего `.MD`-профиля среди способностей, которые реально выставлены на панели и имеют назначенный бинд клавиши. Если все активные кнопки ушли на перезарядку, движок автоматически прокручивает виртуальное время (`Cooldown Lookahead`) к ближайшему откату из `ROTATION_QUEUE`, чтобы очередь из 5 иконок никогда не пустела.

Выведи В ОТВЕТЕ ТОЛЬКО ОДИН кодовый блок без лишнего текста, строго соблюдая структуру из 6 секций:

СЕКЦИЯ А — МЕТАДАННЫЕ ПРОФИЛЯ (ШАПКА):
# PROFILE: <Название пресета>
# CLASS: <WARRIOR | PALADIN | HUNTER | ROGUE | PRIEST | DEATHKNIGHT | SHAMAN | MAGE | WARLOCK | MONK | DRUID | DEMONHUNTER | EVOKER>
# SPEC: <Английское название спека, например: Enhancement, Feral, Frost, Shadow, Assassination, Arms>
# MODE: <PVE | BOSS | PVP>

СЕКЦИЯ Б — ## SPELL_BOOK (КНИГА ЗАКЛИНАНИЙ И АУР):
Каждое заклинание и аура (включая урон, доты, стаки, сейвы, КД, баффы и инвиз/misc), которые используются в профиле, ОБЯЗАТЕЛЬНО объявляются отдельной строкой:
SPELL <КЛЮЧ_КАПСОМ> = ID:<id1,id2> | NAME:"Русское имя","English Name" | CD:<сек> | ICON:<FileDataID> [| доп. флаги]
AURA <КЛЮЧ_КАПСОМ> = ID:<id1,id2> | AURA_UNIT:<target|player> | AURA_DUR:<сек> | NAME:"Русское имя","English Name"
• Доступные флаги поведения (разделяются через ` | `):
  - `CD:<секунды>` — базовое время восстановления (`0`, если без КД). Обязательно указывай реальные КД способностей, чтобы механизм Cooldown Lookahead точно сортировал будущие откаты в слотах #2..#5!
  - `CHARGES:<N>` — максимум зарядов, если у спелла 2+ заряда (например, `CHARGES:2` у Удара бури).
  - `GAIN:<N>` — сколько ресурса генерирует каст (0..100; для комбо-поинтов 1 КП = 20).
  - `COST:<N> | SPENDER:true` — сколько ресурса тратит спелл (для финишеров от 4+ КП ставь `COST:80 | SPENDER:true`).
  - `BURST:<секунды>` — помечает способность как бурст-окно длительностью `<секунды>` (включает `player.in_burst`).
  - `AURA_ID:<id1,id2> | AURA_DUR:<секунды> | AURA_UNIT:<target|player>` — единая система аур (как в WeakAuras)! В игре доты, дебаффы со стаками и баффы — это всё ауры с ID с Wowhead, временем (`rem`) и стаками (`stacks`). Если ID ауры совпадает с ID спелла, достаточно `AURA_DUR:<сек>`.
  - `STACKS:+N` / `STACKS:-N | CONSUMES_STACKS:true` — генерация и трата стаков ауры на цели в симуляции очереди.
  - `PROC_ONLY:true` — спелл доступен ТОЛЬКО при свечении прока (`IsSpellOverlayed`) или активной подмене `OVERRIDE_OF`.
  - `OVERRIDE_OF:<БАЗОВЫЙ_КЛЮЧ>` — для комбо-заклинаний, заменяющих базовую кнопку на панели (например, `TEMPEST` заменяет `LIGHTNING_BOLT`, а `PRIMORDIAL_STORM` заменяет `SUNDERING`).
  - `GRANTS:<КЛЮЧ_ПРОКА>` — каст гарантированно даёт прок `<КЛЮЧ_ПРОКА>`.
  - `EXECUTE:true` — экзекут-способность (активна при ХП цели < 20% или по проку).
  - `LOCK_CHANNEL:true` / `FILLER_INTERRUPTIBLE:true` — защита канала или разрешение прерывать потоковый филлер.
  - `ICON:<FileDataID>` — числовой ID текстуры иконки WoW.

СЕКЦИЯ В — ## CHANNEL_POLICY:
INTERRUPT_CHANNEL_ON_HIGHER_PRIORITY: <КЛЮЧ1, КЛЮЧ2 или NONE>
PROTECT_CHANNEL: <КЛЮЧ1, КЛЮЧ2 или NONE>

СЕКЦИЯ Г — ## TRACKERS (БОКОВЫЕ КРЫЛЬЯ ХУДА, ДОТЫ И ПЕРЕКРЫТИЕ ПОМОЩНИКА BLIZZARD):
TRACK_SAVES: <СЕЙВ_1>, <СЕЙВ_2>, <СЕЙВ_3>, <СЕЙВ_4>
TRACK_CDS: <БУРСТ_1>, <БУРСТ_2>, <БУРСТ_3>, <БУРСТ_4>
TRACK_DOTS: <ДОТ_1>, <ДОТ_2> (Неймплейты также автоматически подтягивают все `target.aura(KEY)` из ROTATION_QUEUE!)
OVERRIDE_ASSIST: <БУРСТ_1>, <БУРСТ_2> (Список спеллов, которым разрешено перекрывать совет боевого помощника Blizzard в Слоте #1, когда срабатывает их условие в ROTATION_QUEUE — например, бурсты на Боссах и Рарниках!)

СЕКЦИЯ Д — ## EMERGENCY_SAVE (ЭКСТРЕННЫЙ СЕЙВ В ЦЕНТРЕ ЭКРАНА):
IF player.hp_percent <= 25 AND READY(<КЛЮЧ_СЕЙВА>) THEN
    RETURN EMERGENCY(<КЛЮЧ_СЕЙВА>)
END IF

СЕКЦИЯ Е — ## ROTATION_QUEUE (ПРИОРИТЕТЫ РОТАЦИИ СВЕРХУ ВНИЗ):
Строится строго конструкцией `IF <условие> THEN` / `ELSE IF <условие> THEN` / `ELSE` / `END IF`, внутри каждой ветки пишется `RETURN CAST(<КЛЮЧ>)`.
• Разрешённые условия (можно комбинировать через `AND` и `OR`):
  - `READY(KEY)` / `NOT READY(KEY)` — спелл откатился (или имеет >= 1 заряда).
  - `USABLE(KEY)` — спелл откатился И хватает ресурса/маны/условий.
  - `PROC(KEY)` / `NOT PROC(KEY)` — активен прок (свечение кнопки) или подмена `OVERRIDE_OF`.
  - `target.aura(KEY_OR_ID).rem <= 1` / `target.aura(KEY_OR_ID).rem > 0` — единая проверка времени ауры (доты, дебаффа или баффа на цели) по ключу или прямо по числовому ID с Wowhead (если ауры нет — `rem` равен `0`, поэтому `rem <= 1` покрывает и первое наложение, и обновление на последней секунде!).
  - `target.aura(KEY_OR_ID).stacks >= N` — проверка числа стаков ауры на цели.
  - `player.aura(KEY_OR_ID).rem > 0` / `player.aura(KEY_OR_ID).stacks >= N` — проверка времени или стаков ауры (баффа/бурста/дебаффа) на самом игроке.
  - `player.in_burst` / `NOT player.in_burst` — активно ли любое бурст-окно (`BURST:<сек>`).
  - `player.energy <= N` / `player.combo_points <= N` / `player.insanity >= N` — проверка ресурсов игрока.
  - `enemies >= N` (или `AOE`, `CLEAVE`, `SINGLE_TARGET`) — количество врагов рядом в радиусе боя (как в WeakAuras по неймплейтам и дистанции).
  - `player.stealthed` / `NOT player.stealthed` — находится ли персонаж в Незаметности (Stealth).
  - `player.in_combat` / `NOT player.in_combat` — находится ли персонаж в бою.
  - `target.can_pick_pocket` — игрок в инвизе, цель — гуманоид/нежить/демон в радиусе 10м с ещё не обчищенными карманами.
  - `CHARGES(KEY) >= N` — проверка числа зарядов.
• В самом конце ОБЯЗАТЕЛЬНО должна быть ветка `ELSE` -> `RETURN CAST(<КЛЮЧ_БАЗОВОЙ_КНОПКИ>)` и закрывающий `END IF` (ставь туда реальную базовую кнопку ротации, которая гарантированно вынесена на панель, например `STORMSTRIKE`, `MIND_FLAY`, `FROSTBOLT`, `SHRED`).]]

function SpArc:GetAIPromptHeader()
  if SpArc:IsRU() then
    return SpArc.AIPromptHeader_RU
  end
  return SpArc.AIPromptHeader_EN
end

function SpArc:GetAIPromptTemplate()
  if SpArc:IsRU() then
    return SpArc.AIPromptTemplate or SpArc.AIPromptTemplate_EN
  end
  return SpArc.AIPromptTemplate_EN
end

local EN_PRESET_TITLES = {
  PRIEST_01_SHADOW_PVE = "1. Priest: Shadow (ST / AoE)",
  MAGE_04_FROST_PVE    = "2. Mage: Frost (ST / AoE)",
  ROGUE_01_ASSA_PVE    = "3. Rogue: Assassination (ST / AoE)",
  WARRIOR_02_ARGS_BOSS = "4. Warrior: Arms (ST / AoE)",
  DRUID_01_FERAL_PVE   = "5. Druid: Feral (ST / AoE)",
  DRUID_02_BALANCE_PVE = "6. Druid: Balance (Moonkin — ST / AoE)",
  SHAMAN_01_ENH_PVE    = "7. Shaman: Enhancement (ST / AoE)",
  MONK_01_WW_PVE       = "8. Monk: Windwalker (ST / AoE)",
  HUNTER_01_SURV_PVE   = "9. Hunter: Survival (ST / AoE)",
}

function SpArc:GetPresetDisplayTitle(pr)
  if not pr then return "" end
  if SpArc:IsRU() then
    return pr.title or pr.id or ""
  end
  if pr.id and EN_PRESET_TITLES[pr.id] then
    return EN_PRESET_TITLES[pr.id]
  end
  return pr.title or pr.id or ""
end

if SpArc.RecordModuleTick then
  SpArc:RecordModuleTick("Locales", "Loaded")
end
