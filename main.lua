-- ============================================================================
-- CHICKEN WING BURGER HUB  |  V-1.0.1
-- PART 1 OF 4: Core Services, Config, Persistence, Helpers & Password Gate
-- ============================================================================

local S = {
	Players = game:GetService("Players"),
	UIS = game:GetService("UserInputService"),
	Path = game:GetService("PathfindingService"),
	Http = game:GetService("HttpService"),
	Tween = game:GetService("TweenService"),
	Run = game:GetService("RunService"),
	CoreGui = game:GetService("CoreGui")
}

local player = S.Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local mouse = player:GetMouse()

local envStore = nil
pcall(function()
	if type(getgenv) == "function" then
		envStore = getgenv()
	end
end)

-- Cleanly unload any previous copies via native BoolValue signal
do
	local containers = { playerGui }
	pcall(function()
		if S.CoreGui then containers[#containers + 1] = S.CoreGui end
	end)
	local oldList = {}
	for _, parent in ipairs(containers) do
		for _, child in ipairs(parent:GetChildren()) do
			if child.Name == "ChickenWingBurgerHubUI" or child.Name == "d6chHubUI" or child.Name == "POSCalculatorUI" then
				oldList[#oldList + 1] = child
				local sig = child:FindFirstChild("UnloadSignal")
				if sig and sig:IsA("BoolValue") then
					sig.Value = true
				end
			end
		end
	end
	if #oldList > 0 then
		task.wait(0.06)
		for i = 1, #oldList do
			local g = oldList[i]
			if g and g.Parent then
				pcall(function() g:Destroy() end)
			end
		end
	end
end

-- Constants & Config
local CFG = {
	HUB_NAME = "Chicken Wing Burger Hub",
	CURRENT_VERSION = "V-1.0.1",
	SIDEBAR_WIDTH = 152,
	TAB_HEIGHT = 34,
	TAB_GAP = 6,
	TAB_ORDER = { main = 1, pos = 2, zones = 3, news = 4, theme = 5, settings = 6, debug = 7 },
	TAB_TITLES = {
		main = "Macros",
		pos = "POS Calculator",
		zones = "Zones",
		news = "News",
		theme = "Theme",
		settings = "Settings",
		debug = "Debug (Dev)"
	},
	PRESET_SIZES = {
		vertical = Vector2.new(590, 520),
		horizontal = Vector2.new(804, 396)
	},
	QUICK_PRESETS = {
		"#121318", "#0A0B0F", "#F2F4F8", "#1B2B4B",
		"#0F3D2E", "#4A151B", "#381E5C", "#EAB308"
	},
	POS_METHODS = { "WASD Keys", "OS Keys", "Natural Move", "Natural MoveTo", "Velocity Assist" },
	ZONE_TRIGGERS = { "enter", "floor_inside", "floor_anywhere" },
	ZONE_TRIGGER_LABELS = {
		enter = "On Enter",
		floor_inside = "Floor (In)",
		floor_anywhere = "Floor (Any)"
	},
	POS_TIMINGS = { "after", "during", "before" },
	POS_TIMING_LABELS = {
		after = "After Walk",
		during = "During Walk",
		before = "Before Walk"
	},
	VK_MAP = {
		[Enum.KeyCode.W] = 0x57,
		[Enum.KeyCode.A] = 0x41,
		[Enum.KeyCode.S] = 0x53,
		[Enum.KeyCode.D] = 0x44,
		[Enum.KeyCode.Space] = 0x20
	},
	POS_BLOCKED_KEYS = {
		[Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true,
		[Enum.KeyCode.S] = true, [Enum.KeyCode.D] = true,
		[Enum.KeyCode.Unknown] = true
	},
	SHORT_KEYS = {
		Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5",
		Six = "6", Seven = "7", Eight = "8", Nine = "9", Space = "Spc", Tab = "Tab",
		LeftShift = "LShf", RightShift = "RShf", LeftControl = "LCtl", RightControl = "RCtl",
		LeftAlt = "LAlt", RightAlt = "RAlt", Minus = "-", Equals = "=", Backquote = "`"
	},
	AUTH_DIGEST = {
		152, 174, 106, 218, 150, 220, 152, 171, 18, 143,
		150, 66, 31, 222, 120, 142, 26, 30, 133, 248
	},
	SAVE_FILE = "CWBHub_Macros.json",
	SETTINGS_FILE = "CWBHub_Settings.json",
	POS_FILE = "CWBHub_POS.json",
	ZONES_FILE = "CWBHub_Zones.json",
	hasFileAPI = (writefile ~= nil and readfile ~= nil and isfile ~= nil),
	hasKeyAPI = (type(keypress) == "function" and type(keyrelease) == "function")
}

-- Changelog History
local CHANGELOG = {
	{
		version = "V-1.0.1",
		tag = "NEW",
		tagColor = Color3.fromRGB(52, 222, 134),
		notes = {
			"Added Zones tab: 4-corner polygon creator (C1-C4) with pure 2D (X, Z) detection, multi-zone layering, and optional glowing floor visuals",
			"Added Dual Zone Links (Macro + POS Profile), 3-way Trigger Mode (On Enter / Floor Change Inside / Floor Change Anywhere), and On-Exit Stop vs. Allow to Finish",
			"Upgraded Macros with TG Macro-style Layers (Record, POS Walk, Wait) with Sequential/Parallel execution and Before / During / After POS walk timing",
			"Made the sidebar tab list smoothly scrollable so all tabs stay accessible on smaller window sizes",
			"Added disk persistence for POS Profiles (CWBHub_POS.json) and Zones (CWBHub_Zones.json)"
		}
	},
	{
		version = "V-1.0.0",
		tag = "1'ST RELEASE",
		tagColor = Color3.fromRGB(245, 145, 42),
		notes = {
			"Official launch of Chicken Wing Burger Hub with encrypted password protection on startup",
			"Full Macro Suite: record, pause/resume mid-recording, concurrent multi-macro playback, Loop/Amount/Single Tap modes, per-profile Wait ms delays, and clickable key rebinding",
			"Imported full POS Calculator: O(1) custom rig detection (no Humanoid required), live coordinates, 5 walk methods (WASD Keys default), saved coordinate profiles, and per-profile hotkeys",
			"Full Theme tab with 2D Color Spectrum, Hue Bar, Hex input, Apply Mode (Full Menu / Accents Only), Quick Presets, and multi-layer UI Bloom",
			"Categorized Settings with FPS Optimized Mode, Glowing Border toggle, 8-direction free resize, Macro Notifications, and Dev-only Debug Menu"
		}
	}
}

-- General Hub Settings
local settings = {
	toggleGuiKey = Enum.KeyCode.RightControl,
	recordKey = Enum.KeyCode.F7,
	stopAllKey = Enum.KeyCode.F8,
	loopDelayMs = 50,
	recordLeftClick = false,
	recordRightClick = false,
	windowOrientation = "vertical",
	windowResizeUnlocked = false,
	windowWidth = CFG.PRESET_SIZES.vertical.X,
	windowHeight = CFG.PRESET_SIZES.vertical.Y,
	accentHex = "#845EF7",
	themeApplyMode = "full",
	fpsOptimized = false,
	glowingBorder = true,
	uiBloom = true,
	macroNotifications = false,
	zoneVisualsMaster = true,
	debugMenu = false,
	lastSeenVersion = ""
}

-- Runtime State
local state = {
	unloaded = false,
	authenticated = false,
	isRecording = false,
	isPaused = false,
	isMinimized = false,
	activeTab = "main",
	isResizing = false,
	hasShownMinNotify = false,
	activeMinTween = nil,
	activeRecTween = nil,
	activePauseTween = nil,
	activeIndicatorTween = nil,
	activePageTweens = {},
	activeToast = nil,
	tabTransitionId = 0,
	renderConn = nil,
	bindingTarget = nil,
	bindingProfileName = nil,
	pendingEvents = {},
	recordedHeldKeys = {},
	recordedHeldMouse = {},
	lastEventTime = 0,
	selectedKey = Enum.KeyCode.F6,
	-- Layered Macro Builder State
	pendingLayers = {},
	expandedMacroName = nil,
	profiles = {},
	connections = {},
	borderAngle = 0,
	pickerH = 0.72,
	pickerS = 0.62,
	pickerV = 0.97,
	draggingSV = false,
	draggingHue = false,
	debugLogs = {},
	fpsAccum = 0,
	fpsFrames = 0,
	currentFps = 60,
	vimService = nil,
	vimChecked = false,
	-- POS Calculator Runtime State
	posWalking = false,
	posWalkMode = 1,
	posWalkId = 0,
	posBtnFlashId = 0,
	posSendingKey = false,
	posBindTarget = nil,
	posActiveProfile = nil,
	posActiveZoneId = nil,
	posProfiles = {},
	posRowConns = {},
	posHeldKeys = {},
	posRenderConn = nil,
	posPreAnimConn = nil,
	posStepConn = nil,
	posHeartConn = nil,
	cachedHum = nil,
	cachedRoot = nil,
	lastScan = 0,
	-- Zones Runtime State
	zoneDraftCorners = { nil, nil, nil, nil },
	zoneDraftMacro = nil,
	zoneDraftPos = nil,
	zones = {},
	zoneVisualFolder = nil,
	zonePreviewParts = {},
	zoneVisualParts = {}
}

-- Dynamic Full-GUI Theme Palette
local THEME = {
	Bg = Color3.fromRGB(13, 14, 20),
	BgTop = Color3.fromRGB(24, 26, 38),
	BgMid = Color3.fromRGB(14, 15, 22),
	BgBot = Color3.fromRGB(10, 11, 16),
	Surface = Color3.fromRGB(20, 22, 31),
	Card = Color3.fromRGB(26, 29, 41),
	Row = Color3.fromRGB(30, 33, 47),
	RowActive = Color3.fromRGB(20, 52, 38),
	PillIdle = Color3.fromRGB(38, 42, 58),
	Stroke = Color3.fromRGB(64, 70, 96),
	Accent = Color3.fromRGB(132, 94, 247),
	Accent2 = Color3.fromRGB(92, 124, 250),
	AccentText = Color3.fromRGB(245, 247, 255),
	Red = Color3.fromRGB(235, 68, 88),
	RedDark = Color3.fromRGB(190, 46, 68),
	Orange = Color3.fromRGB(245, 145, 42),
	Green = Color3.fromRGB(16, 165, 105),
	GreenBright = Color3.fromRGB(52, 222, 134),
	Text = Color3.fromRGB(245, 247, 255),
	SubText = Color3.fromRGB(160, 168, 192)
}

-- Shared UI & Function Registries
local UI = {
	bloomLayers = {},
	bloomGradients = {},
	settingRows = {},
	categoryLabels = {},
	toggleRefreshers = {},
	sidebarTabs = {},
	resizeHandles = {},
	gripDots = {},
	pages = {},
	zoneCornerBtns = {}
}

local F = {}

----------------------------------------------------------------
-- PASSWORD VERIFICATION (Obfuscated Bijective Digest)
----------------------------------------------------------------
function F.verifyPassword(input)
	if type(input) ~= "string" then return false end
	local digest = CFG.AUTH_DIGEST
	if #input ~= #digest then return false end
	for i = 1, #digest do
		local b = string.byte(input, i)
		if ((b * 3) + (i * 19) + 47) % 256 ~= digest[i] then
			return false
		end
	end
	return true
end

----------------------------------------------------------------
-- DEBUG LOG, COLOR & PERSISTENCE UTILITIES
----------------------------------------------------------------
function F.debugLog(msg)
	local stamp = os.date("%H:%M:%S")
	table.insert(state.debugLogs, 1, string.format("[%s] %s", stamp, tostring(msg)))
	if #state.debugLogs > 40 then
		table.remove(state.debugLogs)
	end
	if UI.DebugLogText and UI.DebugLogText.Parent then
		UI.DebugLogText.Text = table.concat(state.debugLogs, "\n")
		if UI.DebugLogScroll and UI.DebugLogScroll.Parent then
			local h = math.max(120, #state.debugLogs * 15 + 12)
			UI.DebugLogText.Size = UDim2.new(1, -6, 0, h)
			UI.DebugLogScroll.CanvasSize = UDim2.new(0, 0, 0, h)
		end
	end
end

function F.addConn(c)
	state.connections[#state.connections + 1] = c
	return c
end

function F.parseHexColor(str)
	if type(str) ~= "string" then return nil end
	local clean = str:gsub("%s+", ""):gsub("^#", "")
	if #clean == 3 then
		clean = clean:sub(1, 1):rep(2) .. clean:sub(2, 2):rep(2) .. clean:sub(3, 3):rep(2)
	end
	if #clean ~= 6 or not clean:match("^%x%x%x%x%x%x$") then
		return nil
	end
	local r = tonumber(clean:sub(1, 2), 16)
	local g = tonumber(clean:sub(3, 4), 16)
	local b = tonumber(clean:sub(5, 6), 16)
	return Color3.fromRGB(r, g, b), "#" .. string.upper(clean)
end

function F.colorToHex(c)
	return string.format(
		"#%02X%02X%02X",
		math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	)
end

function F.computePaletteFromHex(hexStr)
	local primary, normalized = F.parseHexColor(hexStr)
	if not primary then
		primary = Color3.fromRGB(132, 94, 247)
		normalized = "#845EF7"
	end
	settings.accentHex = normalized

	local h, s, v = primary:ToHSV()
	if s > 0.001 and v > 0.001 then state.pickerH = h end
	state.pickerS, state.pickerV = s, v

	local secondary = Color3.fromHSV((state.pickerH + 0.075) % 1, math.clamp(s * 0.9 + 0.1, 0, 1), math.clamp(v * 1.12, 0.3, 1))
	local lum = (0.299 * primary.R) + (0.587 * primary.G) + (0.114 * primary.B)

	THEME.Accent = primary
	THEME.Accent2 = secondary
	THEME.AccentText = (lum > 0.72) and Color3.fromRGB(16, 18, 24) or Color3.fromRGB(245, 247, 255)

	if settings.themeApplyMode == "accents" then
		THEME.Bg = Color3.fromRGB(13, 14, 20)
		THEME.BgTop = Color3.fromRGB(22, 24, 34)
		THEME.BgMid = Color3.fromRGB(14, 15, 22)
		THEME.BgBot = Color3.fromRGB(10, 11, 16)
		THEME.Surface = Color3.fromRGB(20, 22, 31)
		THEME.Card = Color3.fromRGB(26, 29, 41)
		THEME.Row = Color3.fromRGB(30, 33, 47)
		THEME.RowActive = Color3.fromRGB(20, 52, 38)
		THEME.PillIdle = Color3.fromRGB(38, 42, 58)
		THEME.Stroke = Color3.fromRGB(64, 70, 96)
		THEME.SubText = Color3.fromRGB(152, 160, 184)
	else
		THEME.Bg = Color3.fromRGB(10, 11, 15):Lerp(primary, 0.14)
		THEME.BgTop = Color3.fromRGB(18, 20, 28):Lerp(primary, 0.23)
		THEME.BgMid = Color3.fromRGB(11, 12, 17):Lerp(primary, 0.14)
		THEME.BgBot = Color3.fromRGB(8, 9, 13):Lerp(primary, 0.08)
		THEME.Surface = Color3.fromRGB(15, 16, 22):Lerp(primary, 0.17)
		THEME.Card = Color3.fromRGB(20, 22, 30):Lerp(primary, 0.21)
		THEME.Row = Color3.fromRGB(23, 25, 34):Lerp(primary, 0.19)
		THEME.RowActive = Color3.fromRGB(18, 48, 36):Lerp(primary, 0.12)
		THEME.PillIdle = Color3.fromRGB(28, 31, 42):Lerp(primary, 0.22)
		THEME.Stroke = Color3.fromRGB(52, 56, 72):Lerp(primary, 0.40)
		THEME.SubText = Color3.fromRGB(148, 156, 178):Lerp(primary, 0.16)
	end
end

function F.getKeyEnum(name, fallback)
	if type(name) ~= "string" then return fallback end
	local ok, val = pcall(function() return Enum.KeyCode[name] end)
	return (ok and val) or fallback
end

function F.keyLabel(kc)
	if not kc then return "Key" end
	local n = kc.Name
	return CFG.SHORT_KEYS[n] or (#n > 4 and string.sub(n, 1, 4) or n)
end

function F.getMinWindowDims()
	if settings.windowOrientation == "horizontal" then
		return 690, 280
	end
	return 540, 340
end

function F.saveSettingsToDisk()
	if not CFG.hasFileAPI then return end
	pcall(function()
		writefile(CFG.SETTINGS_FILE, S.Http:JSONEncode({
			toggleGuiKey = settings.toggleGuiKey.Name,
			recordKey = settings.recordKey.Name,
			stopAllKey = settings.stopAllKey.Name,
			loopDelayMs = settings.loopDelayMs,
			recordLeftClick = settings.recordLeftClick,
			recordRightClick = settings.recordRightClick,
			windowOrientation = settings.windowOrientation,
			windowResizeUnlocked = settings.windowResizeUnlocked,
			windowWidth = settings.windowWidth,
			windowHeight = settings.windowHeight,
			accentHex = settings.accentHex,
			themeApplyMode = settings.themeApplyMode,
			fpsOptimized = settings.fpsOptimized,
			glowingBorder = settings.glowingBorder,
			uiBloom = settings.uiBloom,
			macroNotifications = settings.macroNotifications,
			zoneVisualsMaster = settings.zoneVisualsMaster,
			debugMenu = settings.debugMenu,
			lastSeenVersion = settings.lastSeenVersion
		}))
	end)
end

function F.loadSettingsFromDisk()
	if envStore and type(envStore.cwbHubLastSeenVersion) == "string" then
		settings.lastSeenVersion = envStore.cwbHubLastSeenVersion
	end
	if not CFG.hasFileAPI or not isfile(CFG.SETTINGS_FILE) then return end
	local ok, decoded = pcall(function()
		return S.Http:JSONDecode(readfile(CFG.SETTINGS_FILE))
	end)
	if ok and type(decoded) == "table" then
		settings.toggleGuiKey = F.getKeyEnum(decoded.toggleGuiKey, settings.toggleGuiKey)
		settings.recordKey = F.getKeyEnum(decoded.recordKey, settings.recordKey)
		settings.stopAllKey = F.getKeyEnum(decoded.stopAllKey, settings.stopAllKey)
		if tonumber(decoded.loopDelayMs) then
			settings.loopDelayMs = math.clamp(math.floor(tonumber(decoded.loopDelayMs)), 10, 60000)
		end
		if type(decoded.recordLeftClick) == "boolean" then settings.recordLeftClick = decoded.recordLeftClick end
		if type(decoded.recordRightClick) == "boolean" then settings.recordRightClick = decoded.recordRightClick end
		if decoded.windowOrientation == "vertical" or decoded.windowOrientation == "horizontal" then
			settings.windowOrientation = decoded.windowOrientation
		end
		if type(decoded.windowResizeUnlocked) == "boolean" then settings.windowResizeUnlocked = decoded.windowResizeUnlocked end
		if type(decoded.accentHex) == "string" then
			local _, norm = F.parseHexColor(decoded.accentHex)
			if norm then settings.accentHex = norm end
		end
		if decoded.themeApplyMode == "full" or decoded.themeApplyMode == "accents" then
			settings.themeApplyMode = decoded.themeApplyMode
		end
		if type(decoded.fpsOptimized) == "boolean" then settings.fpsOptimized = decoded.fpsOptimized end
		if type(decoded.glowingBorder) == "boolean" then settings.glowingBorder = decoded.glowingBorder end
		if type(decoded.uiBloom) == "boolean" then settings.uiBloom = decoded.uiBloom end
		if type(decoded.macroNotifications) == "boolean" then settings.macroNotifications = decoded.macroNotifications end
		if type(decoded.zoneVisualsMaster) == "boolean" then settings.zoneVisualsMaster = decoded.zoneVisualsMaster end
		if type(decoded.debugMenu) == "boolean" then settings.debugMenu = decoded.debugMenu end
		if type(decoded.lastSeenVersion) == "string" then settings.lastSeenVersion = decoded.lastSeenVersion end

		local minW, minH = F.getMinWindowDims()
		if tonumber(decoded.windowWidth) then
			settings.windowWidth = math.clamp(math.floor(tonumber(decoded.windowWidth)), minW, 1020)
		else
			settings.windowWidth = CFG.PRESET_SIZES[settings.windowOrientation].X
		end
		if tonumber(decoded.windowHeight) then
			settings.windowHeight = math.clamp(math.floor(tonumber(decoded.windowHeight)), minH, 760)
		else
			settings.windowHeight = CFG.PRESET_SIZES[settings.windowOrientation].Y
		end
	end
end

local function serializeEvents(events)
	local evs = {}
	for _, ev in ipairs(events or {}) do
		evs[#evs + 1] = {
			type = ev.type,
			keyName = ev.keyCode and ev.keyCode.Name or nil,
			button = ev.button,
			x = ev.x,
			y = ev.y,
			isDown = ev.isDown,
			delay = ev.delay
		}
	end
	return evs
end

local function deserializeEvents(rawEvs)
	local evs = {}
	for _, ev in ipairs(rawEvs or {}) do
		evs[#evs + 1] = {
			type = ev.type,
			keyCode = F.getKeyEnum(ev.keyName, nil),
			button = ev.button,
			x = ev.x,
			y = ev.y,
			isDown = ev.isDown,
			delay = ev.delay
		}
	end
	return evs
end

function F.saveProfilesToDisk()
	if not CFG.hasFileAPI then return end
	local serializable = {}
	for name, data in pairs(state.profiles) do
		local serLayers = {}
		for _, lay in ipairs(data.layers or {}) do
			serLayers[#serLayers + 1] = {
				kind = lay.kind, -- "record" | "pos" | "wait"
				enabled = (lay.enabled ~= false),
				parallel = (lay.parallel == true),
				posName = lay.posName,
				timing = lay.timing or "after", -- "before" | "during" | "after"
				waitMs = lay.waitMs or 250,
				events = (lay.kind == "record") and serializeEvents(lay.events) or nil
			}
		end
		serializable[name] = {
			keyName = data.key.Name,
			mode = data.mode or "loop",
			repeatCount = data.repeatCount or 3,
			waitEnabled = data.waitEnabled == true,
			waitMs = math.clamp(math.floor(tonumber(data.waitMs) or 500), 0, 600000),
			events = serializeEvents(data.events),
			layers = serLayers
		}
	end
	pcall(function()
		writefile(CFG.SAVE_FILE, S.Http:JSONEncode(serializable))
	end)
end

function F.loadProfilesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.SAVE_FILE) then return end
	local ok, decoded = pcall(function()
		return S.Http:JSONDecode(readfile(CFG.SAVE_FILE))
	end)
	if ok and type(decoded) == "table" then
		for name, data in pairs(decoded) do
			local evs = deserializeEvents(data.events)
			local layers = {}
			if type(data.layers) == "table" and #data.layers > 0 then
				for _, lay in ipairs(data.layers) do
					layers[#layers + 1] = {
						kind = lay.kind or "record",
						enabled = (lay.enabled ~= false),
						parallel = (lay.parallel == true),
						posName = lay.posName,
						timing = lay.timing or "after",
						waitMs = math.clamp(math.floor(tonumber(lay.waitMs) or 250), 0, 600000),
						events = (lay.kind == "record") and deserializeEvents(lay.events) or {}
					}
				end
			elseif #evs > 0 then
				layers[1] = {
					kind = "record",
					enabled = true,
					parallel = false,
					events = evs
				}
			end
			local mode = data.mode
			if mode ~= "loop" and mode ~= "amount" and mode ~= "single" then mode = "loop" end
			state.profiles[name] = {
				key = F.getKeyEnum(data.keyName, Enum.KeyCode.Unknown),
				mode = mode,
				repeatCount = math.max(1, math.floor(tonumber(data.repeatCount) or 3)),
				waitEnabled = (data.waitEnabled == true),
				waitMs = math.clamp(math.floor(tonumber(data.waitMs) or 500), 0, 600000),
				events = evs,
				layers = layers,
				running = false,
				stopAfterCycle = false,
				runId = 0
			}
		end
	end
end

function F.savePosProfilesToDisk()
	if not CFG.hasFileAPI then return end
	local out = {}
	for _, p in ipairs(state.posProfiles) do
		out[#out + 1] = {
			name = p.name,
			x = p.pos.X,
			y = p.pos.Y,
			z = p.pos.Z,
			keyName = p.key and p.key.Name or nil
		}
	end
	pcall(function()
		writefile(CFG.POS_FILE, S.Http:JSONEncode(out))
	end)
end

function F.loadPosProfilesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.POS_FILE) then return end
	local ok, decoded = pcall(function()
		return S.Http:JSONDecode(readfile(CFG.POS_FILE))
	end)
	if ok and type(decoded) == "table" then
		table.clear(state.posProfiles)
		for _, p in ipairs(decoded) do
			if type(p.x) == "number" and type(p.y) == "number" and type(p.z) == "number" then
				local v = Vector3.new(p.x, p.y, p.z)
				state.posProfiles[#state.posProfiles + 1] = {
					name = tostring(p.name or ("Profile #" .. (#state.posProfiles + 1))),
					pos = v,
					key = F.getKeyEnum(p.keyName, nil),
					text = string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z)
				}
			end
		end
	end
end

function F.saveZonesToDisk()
	if not CFG.hasFileAPI then return end
	local out = {}
	for _, z in ipairs(state.zones) do
		local cs = {}
		for i = 1, 4 do
			local c = z.corners[i]
			cs[i] = { x = c.X, y = c.Y, z = c.Z }
		end
		out[#out + 1] = {
			id = z.id,
			name = z.name,
			corners = cs,
			macroName = z.macroName,
			posName = z.posName,
			triggerMode = z.triggerMode or "enter",
			allowFinish = (z.allowFinish == true),
			armed = (z.armed == true),
			showVisual = (z.showVisual ~= false)
		}
	end
	pcall(function()
		writefile(CFG.ZONES_FILE, S.Http:JSONEncode(out))
	end)
end

function F.loadZonesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.ZONES_FILE) then return end
	local ok, decoded = pcall(function()
		return S.Http:JSONDecode(readfile(CFG.ZONES_FILE))
	end)
	if ok and type(decoded) == "table" then
		table.clear(state.zones)
		for _, z in ipairs(decoded) do
			if type(z.corners) == "table" and #z.corners == 4 then
				local cs = {}
				local valid = true
				for i = 1, 4 do
					local c = z.corners[i]
					if type(c) == "table" and type(c.x) == "number" and type(c.y) == "number" and type(c.z) == "number" then
						cs[i] = Vector3.new(c.x, c.y, c.z)
					else
						valid = false
						break
					end
				end
				if valid then
					state.zones[#state.zones + 1] = {
						id = z.id or ("z_" .. tostring(math.random(10000, 99999))),
						name = tostring(z.name or ("Zone #" .. (#state.zones + 1))),
						corners = cs,
						macroName = z.macroName,
						posName = z.posName,
						triggerMode = z.triggerMode or "enter",
						allowFinish = (z.allowFinish == true),
						armed = (z.armed == true),
						showVisual = (z.showVisual ~= false),
						active = false,
						baseline = nil
					}
				end
			end
		end
	end
end

F.loadSettingsFromDisk()
F.computePaletteFromHex(settings.accentHex)

----------------------------------------------------------------
-- LAZY VIRTUAL INPUT MANAGER & OS KEYPRESS WRAPPER
----------------------------------------------------------------
function F.getVIM()
	if not state.vimChecked then
		state.vimChecked = true
		local ok, svc = pcall(function()
			return game:GetService("VirtualInputManager")
		end)
		if ok and svc then
			state.vimService = svc
		end
	end
	return state.vimService
end

function F.setPosVirtualKey(kc, down, preferOS)
	if down and state.posHeldKeys[kc] then return true end
	if not down and not state.posHeldKeys[kc] then return true end

	local backend = state.posHeldKeys[kc]
	local vk = CFG.VK_MAP[kc]

	if not down then
		if backend == "vim" then
			local vim = F.getVIM()
			if vim then
				state.posSendingKey = true
				pcall(function() vim:SendKeyEvent(false, kc, false, game) end)
				state.posSendingKey = false
			end
		elseif backend == "vk" and vk and CFG.hasKeyAPI then
			state.posSendingKey = true
			pcall(function() keyrelease(vk) end)
			state.posSendingKey = false
		end
		state.posHeldKeys[kc] = nil
		return true
	end

	if preferOS then
		if vk and CFG.hasKeyAPI then
			state.posSendingKey = true
			local ok = pcall(function() keypress(vk) end)
			state.posSendingKey = false
			if ok then
				state.posHeldKeys[kc] = "vk"
				return true
			end
		end
		return false
	end

	local vim = F.getVIM()
	if vim then
		state.posSendingKey = true
		local ok = pcall(function() vim:SendKeyEvent(true, kc, false, game) end)
		state.posSendingKey = false
		if ok then
			state.posHeldKeys[kc] = "vim"
			return true
		end
	end

	if vk and CFG.hasKeyAPI then
		state.posSendingKey = true
		local ok = pcall(function() keypress(vk) end)
		state.posSendingKey = false
		if ok then
			state.posHeldKeys[kc] = "vk"
			return true
		end
	end
	return false
end

function F.releaseAllPosKeys()
	local toRelease = {}
	for kc in pairs(state.posHeldKeys) do
		toRelease[#toRelease + 1] = kc
	end
	for i = 1, #toRelease do
		F.setPosVirtualKey(toRelease[i], false, false)
	end
	table.clear(state.posHeldKeys)
end

function F.tapPosJump(preferOS)
	if F.setPosVirtualKey(Enum.KeyCode.Space, true, preferOS) then
		task.delay(0.08, function()
			F.setPosVirtualKey(Enum.KeyCode.Space, false, preferOS)
		end)
	end
end

----------------------------------------------------------------
-- ANTI-CRASH UI PRIMITIVES (Zero UIStroke, Zero AutomaticSize)
----------------------------------------------------------------
function F.addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function F.tweenProp(obj, props, duration, style, dir)
	if settings.fpsOptimized then
		for k, v in pairs(props) do obj[k] = v end
		return nil
	end
	local t = S.Tween:Create(
		obj,
		TweenInfo.new(duration or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

function F.attachSpringPress(btn)
	local sc = btn:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Scale = 1
		sc.Parent = btn
	end
	btn.MouseButton1Down:Connect(function()
		if settings.fpsOptimized then return end
		F.tweenProp(sc, { Scale = 0.94 }, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	btn.MouseButton1Up:Connect(function()
		if settings.fpsOptimized then sc.Scale = 1 return end
		F.tweenProp(sc, { Scale = 1 }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end)
	btn.MouseLeave:Connect(function()
		if settings.fpsOptimized then sc.Scale = 1 return end
		F.tweenProp(sc, { Scale = 1 }, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
end

function F.makeDraggable(dragHandle, targetFrame)
	local dragging, dragStart, startPos
	F.addConn(dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if state.isResizing or state.draggingSV or state.draggingHue then return end
			if settings.windowResizeUnlocked then
				local relX = input.Position.X - targetFrame.AbsolutePosition.X
				local relY = input.Position.Y - targetFrame.AbsolutePosition.Y
				local w = targetFrame.AbsoluteSize.X
				if relY <= 8 or relX <= 8 or relX >= (w - 8) then return end
			end
			dragging = true
			dragStart = input.Position
			startPos = targetFrame.Position
		end
	end))
	F.addConn(S.UIS.InputChanged:Connect(function(input)
		if dragging and not state.isResizing and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end))
	F.addConn(S.UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))
	F.addConn(S.UIS.WindowFocusReleased:Connect(function()
		dragging = false
	end))
end

function F.makePillButton(parent, text, pos, size, bgColor, noSpring)
	local btn = Instance.new("TextButton")
	btn.Position = pos
	btn.Size = size
	btn.BackgroundColor3 = bgColor
	btn.AutoButtonColor = false
	btn.Text = text
	btn.TextColor3 = THEME.Text
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 12
	btn.BorderSizePixel = 0
	btn.Parent = parent
	F.addCorner(btn, UDim.new(1, 0))

	btn.MouseEnter:Connect(function()
		if settings.fpsOptimized then return end
		F.tweenProp(btn, { BackgroundTransparency = 0.14 }, 0.12)
	end)
	btn.MouseLeave:Connect(function()
		if settings.fpsOptimized then btn.BackgroundTransparency = 0 return end
		F.tweenProp(btn, { BackgroundTransparency = 0 }, 0.14)
	end)

	if not noSpring then F.attachSpringPress(btn) end
	return btn
end

function F.makeGradientPillButton(parent, text, pos, size, bgColor, textSize, font)
	local btn = F.makePillButton(parent, "", pos, size, bgColor)
	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = THEME.Text
	lbl.Font = font or Enum.Font.GothamBold
	lbl.TextSize = textSize or 12
	lbl.Parent = btn
	return btn, lbl
end

function F.makeToggleSwitch(parent, initialState, onToggle)
	local on = initialState
	local track = Instance.new("TextButton")
	track.Size = UDim2.new(0, 44, 0, 24)
	track.Position = UDim2.new(1, -54, 0.5, -12)
	track.BackgroundColor3 = on and THEME.Accent or THEME.PillIdle
	track.Text = ""
	track.AutoButtonColor = false
	track.BorderSizePixel = 0
	track.Parent = parent
	F.addCorner(track, UDim.new(1, 0))

	local knob = Instance.new("Frame", track)
	knob.Size = UDim2.new(0, 18, 0, 18)
	knob.Position = on and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
	knob.BackgroundColor3 = THEME.Text
	knob.BorderSizePixel = 0
	F.addCorner(knob, UDim.new(1, 0))

	local function setVisual(newOn, instant)
		on = newOn
		local tPos = on and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
		local tBg = on and THEME.Accent or THEME.PillIdle
		if instant or settings.fpsOptimized then
			knob.Position = tPos
			track.BackgroundColor3 = tBg
		else
			F.tweenProp(knob, { Position = tPos }, 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			F.tweenProp(track, { BackgroundColor3 = tBg }, 0.18)
		end
	end

	UI.toggleRefreshers[#UI.toggleRefreshers + 1] = function()
		track.BackgroundColor3 = on and THEME.Accent or THEME.PillIdle
	end

	track.MouseButton1Click:Connect(function()
		if state.unloaded then return end
		setVisual(not on, false)
		if onToggle then onToggle(on) end
	end)
	return track, setVisual
end

----------------------------------------------------------------
-- SCREEN GUI ROOT & ENCRYPTED PASSWORD AUTH SCREEN
----------------------------------------------------------------
do
	local gui = Instance.new("ScreenGui")
	gui.Name = "ChickenWingBurgerHubUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function() gui.Parent = S.CoreGui end)
	if not gui.Parent then gui.Parent = playerGui end
	UI.ScreenGui = gui

	local sig = Instance.new("BoolValue")
	sig.Name = "UnloadSignal"
	sig.Value = false
	sig.Parent = gui
	UI.UnloadSignal = sig
end

function F.showPasswordGate(onUnlock)
	local gateOuter = Instance.new("Frame", UI.ScreenGui)
	gateOuter.Name = "AuthGate"
	gateOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	gateOuter.Size = UDim2.new(0, 352, 0, 214)
	gateOuter.Position = UDim2.new(0.5, 0, 0.48, 0)
	gateOuter.BackgroundColor3 = THEME.Accent
	gateOuter.BorderSizePixel = 0
	F.addCorner(gateOuter, UDim.new(0, 20))

	local gateScale = Instance.new("UIScale", gateOuter)
	gateScale.Scale = 0.88
	F.tweenProp(gateScale, { Scale = 1 }, 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	local gate = Instance.new("Frame", gateOuter)
	gate.Position = UDim2.new(0, 2, 0, 2)
	gate.Size = UDim2.new(1, -4, 1, -4)
	gate.BackgroundColor3 = THEME.Bg
	gate.BorderSizePixel = 0
	F.addCorner(gate, UDim.new(0, 18))

	local topBar = Instance.new("Frame", gate)
	topBar.Size = UDim2.new(1, 0, 0, 42)
	topBar.BackgroundTransparency = 1
	F.makeDraggable(topBar, gateOuter)

	local title = Instance.new("TextLabel", topBar)
	title.Position = UDim2.new(0, 16, 0, 0)
	title.Size = UDim2.new(1, -54, 1, 0)
	title.BackgroundTransparency = 1
	title.RichText = true
	title.Text = string.format('Chicken Wing Burger <font color="%s">Hub</font>', F.colorToHex(THEME.Accent))
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = THEME.Text
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 14

	local closeBtn = F.makePillButton(topBar, "×", UDim2.new(1, -34, 0.5, -11), UDim2.new(0, 22, 0, 22), THEME.Red)
	closeBtn.TextSize = 15
	closeBtn.MouseButton1Click:Connect(function()
		if F.unloadScript then F.unloadScript() end
	end)

	local sub = Instance.new("TextLabel", gate)
	sub.Position = UDim2.new(0, 18, 0, 44)
	sub.Size = UDim2.new(1, -36, 0, 18)
	sub.BackgroundTransparency = 1
	sub.Text = "Enter access password to launch the hub:"
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = THEME.SubText
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 11

	local pwBox = Instance.new("TextBox", gate)
	pwBox.Position = UDim2.new(0, 18, 0, 70)
	pwBox.Size = UDim2.new(1, -36, 0, 36)
	pwBox.BackgroundColor3 = THEME.Surface
	pwBox.PlaceholderText = "Password..."
	pwBox.PlaceholderColor3 = THEME.SubText
	pwBox.Text = ""
	pwBox.TextColor3 = THEME.Text
	pwBox.Font = Enum.Font.Code
	pwBox.TextSize = 13
	pwBox.ClearTextOnFocus = false
	pwBox.BorderSizePixel = 0
	F.addCorner(pwBox, UDim.new(0, 10))

	local errLbl = Instance.new("TextLabel", gate)
	errLbl.Position = UDim2.new(0, 18, 0, 112)
	errLbl.Size = UDim2.new(1, -36, 0, 16)
	errLbl.BackgroundTransparency = 1
	errLbl.Text = ""
	errLbl.TextXAlignment = Enum.TextXAlignment.Left
	errLbl.TextColor3 = THEME.Red
	errLbl.Font = Enum.Font.GothamSemibold
	errLbl.TextSize = 11

	local unlockBtn, unlockLbl = F.makeGradientPillButton(
		gate, "Unlock Hub", UDim2.new(0, 18, 0, 136), UDim2.new(1, -36, 0, 36), Color3.new(1, 1, 1), 13, Enum.Font.GothamBold
	)
	local uGrad = Instance.new("UIGradient", unlockBtn)
	uGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(1, THEME.Accent2)
	})
	unlockLbl.TextColor3 = THEME.AccentText

	local credit = Instance.new("TextLabel", gate)
	credit.Position = UDim2.new(0, 0, 1, -22)
	credit.Size = UDim2.new(1, 0, 0, 16)
	credit.BackgroundTransparency = 1
	credit.Text = "@d6ch on discord  •  " .. CFG.CURRENT_VERSION
	credit.TextColor3 = THEME.SubText
	credit.TextTransparency = 0.25
	credit.Font = Enum.Font.SourceSansSemibold
	credit.TextSize = 12

	local function attemptUnlock()
		if state.unloaded or state.authenticated then return end
		local candidate = string.match(pwBox.Text, "^%s*(.-)%s*$") or ""
		if F.verifyPassword(candidate) then
			state.authenticated = true
			errLbl.TextColor3 = THEME.GreenBright
			errLbl.Text = "Access granted!"
			local outT = F.tweenProp(gateScale, { Scale = 0 }, 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(outT and 0.21 or 0.02, function()
				if gateOuter and gateOuter.Parent then
					pcall(function() gateOuter:Destroy() end)
				end
				if not state.unloaded and onUnlock then
					onUnlock()
				end
			end)
		else
			errLbl.TextColor3 = THEME.Red
			errLbl.Text = "Incorrect password. Try again."
			pwBox.Text = ""
		end
	end

	unlockBtn.MouseButton1Click:Connect(attemptUnlock)
	pwBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then attemptUnlock() end
	end)
end
-- ============================================================================
-- PART 2 OF 4: Shell, Scrollable Sidebar, Macros, POS Calculator & Zones Pages
-- ============================================================================

----------------------------------------------------------------
-- BUILD SHELL, BLOOM, ROTATING BORDER, HEADER & FOOTER
----------------------------------------------------------------
do
	local main = Instance.new("Frame")
	main.Name = "MainFrame"
	main.AnchorPoint = Vector2.new(0.5, 0.5)
	main.Size = UDim2.new(0, settings.windowWidth, 0, settings.windowHeight)
	main.Position = UDim2.new(0.5, 0, 0.48, 0)
	main.BackgroundTransparency = 1
	main.BorderSizePixel = 0
	main.Visible = false
	main.Parent = UI.ScreenGui
	UI.MainFrame = main

	local sc = Instance.new("UIScale", main)
	sc.Scale = 1
	UI.MainScale = sc

	-- Ambient Drop Shadows
	local shOut = Instance.new("Frame", main)
	shOut.Position = UDim2.new(0, -10, 0, -6)
	shOut.Size = UDim2.new(1, 20, 1, 20)
	shOut.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shOut.BackgroundTransparency = 0.74
	shOut.BorderSizePixel = 0
	shOut.ZIndex = 0
	F.addCorner(shOut, UDim.new(0, 30))
	UI.ShadowOuter = shOut

	local shMid = Instance.new("Frame", main)
	shMid.Position = UDim2.new(0, -4, 0, -2)
	shMid.Size = UDim2.new(1, 8, 1, 10)
	shMid.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shMid.BackgroundTransparency = 0.58
	shMid.BorderSizePixel = 0
	shMid.ZIndex = 0
	F.addCorner(shMid, UDim.new(0, 26))
	UI.ShadowMid = shMid

	-- 3-Layer Rotating Neon Bloom
	for _, spec in ipairs({
		{ "BloomOuter", 16, 36, 0.89 },
		{ "BloomMid",    9, 29, 0.78 },
		{ "BloomInner",  4, 24, 0.62 }
	}) do
		local layer = Instance.new("Frame", main)
		layer.Name = spec[1]
		layer.Position = UDim2.new(0, -spec[2], 0, -spec[2])
		layer.Size = UDim2.new(1, spec[2] * 2, 1, spec[2] * 2)
		layer.BackgroundColor3 = Color3.new(1, 1, 1)
		layer.BackgroundTransparency = spec[4]
		layer.BorderSizePixel = 0
		layer.ZIndex = 1
		F.addCorner(layer, UDim.new(0, spec[3]))

		local grad = Instance.new("UIGradient", layer)
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME.Accent),
			ColorSequenceKeypoint.new(0.5, THEME.Accent2),
			ColorSequenceKeypoint.new(1, THEME.Accent)
		})
		UI.bloomLayers[#UI.bloomLayers + 1] = layer
		UI.bloomGradients[#UI.bloomGradients + 1] = grad
	end

	-- Rotating Glowing Border Frame
	local borderFrame = Instance.new("Frame", main)
	borderFrame.Name = "BorderFrame"
	borderFrame.Size = UDim2.new(1, 0, 1, 0)
	borderFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	borderFrame.BackgroundTransparency = 0.08
	borderFrame.BorderSizePixel = 0
	borderFrame.ZIndex = 2
	F.addCorner(borderFrame, UDim.new(0, 20))
	UI.BorderFrame = borderFrame
	UI.BorderGradient = Instance.new("UIGradient", borderFrame)

	-- Main Rounded Glass Surface
	local surf = Instance.new("Frame", borderFrame)
	surf.Name = "Surface"
	surf.Position = UDim2.new(0, 2, 0, 2)
	surf.Size = UDim2.new(1, -4, 1, -4)
	surf.BackgroundColor3 = THEME.Bg
	surf.BackgroundTransparency = 0.05
	surf.BorderSizePixel = 0
	surf.ClipsDescendants = true
	surf.ZIndex = 3
	F.addCorner(surf, UDim.new(0, 18))
	UI.Surface = surf

	UI.BgGradient = Instance.new("UIGradient", surf)
	UI.BgGradient.Rotation = 135

	local topGlow = Instance.new("Frame", surf)
	topGlow.Size = UDim2.new(1, 0, 0, 92)
	topGlow.BackgroundColor3 = THEME.Accent
	topGlow.BackgroundTransparency = 0.86
	topGlow.BorderSizePixel = 0
	topGlow.ZIndex = 3
	F.addCorner(topGlow, UDim.new(0, 18))
	UI.TopGlow = topGlow

	local topFade = Instance.new("UIGradient", topGlow)
	topFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	topFade.Rotation = 90

	-- Header Bar
	local hdr = Instance.new("Frame", surf)
	hdr.Size = UDim2.new(1, 0, 0, 48)
	hdr.BackgroundTransparency = 1
	hdr.ZIndex = 5
	F.makeDraggable(hdr, main)

	UI.HeaderLine = Instance.new("Frame", hdr)
	UI.HeaderLine.Position = UDim2.new(0, 0, 1, -1)
	UI.HeaderLine.Size = UDim2.new(1, 0, 0, 1)
	UI.HeaderLine.BackgroundColor3 = THEME.Accent
	UI.HeaderLine.BackgroundTransparency = 0.58
	UI.HeaderLine.BorderSizePixel = 0

	UI.HeaderLineGrad = Instance.new("UIGradient", UI.HeaderLine)
	UI.HeaderLineGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.25, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 0.5)
	})

	UI.StatusHalo = Instance.new("Frame", hdr)
	UI.StatusHalo.AnchorPoint = Vector2.new(0.5, 0.5)
	UI.StatusHalo.Size = UDim2.new(0, 18, 0, 18)
	UI.StatusHalo.Position = UDim2.new(0, 22, 0.5, 0)
	UI.StatusHalo.BackgroundColor3 = THEME.SubText
	UI.StatusHalo.BackgroundTransparency = 0.82
	UI.StatusHalo.BorderSizePixel = 0
	F.addCorner(UI.StatusHalo, UDim.new(1, 0))

	UI.StatusDot = Instance.new("Frame", hdr)
	UI.StatusDot.AnchorPoint = Vector2.new(0.5, 0.5)
	UI.StatusDot.Size = UDim2.new(0, 9, 0, 9)
	UI.StatusDot.Position = UDim2.new(0, 22, 0.5, 0)
	UI.StatusDot.BackgroundColor3 = THEME.SubText
	UI.StatusDot.BorderSizePixel = 0
	F.addCorner(UI.StatusDot, UDim.new(1, 0))

	UI.Title = Instance.new("TextLabel", hdr)
	UI.Title.Position = UDim2.new(0, 36, 0, 0)
	UI.Title.Size = UDim2.new(0, 212, 1, 0)
	UI.Title.BackgroundTransparency = 1
	UI.Title.RichText = true
	UI.Title.TextXAlignment = Enum.TextXAlignment.Left
	UI.Title.TextColor3 = THEME.Text
	UI.Title.Font = Enum.Font.GothamBlack
	UI.Title.TextSize = 14

	UI.BrandDivider = Instance.new("Frame", hdr)
	UI.BrandDivider.Position = UDim2.new(0, 252, 0.5, -9)
	UI.BrandDivider.Size = UDim2.new(0, 1, 0, 18)
	UI.BrandDivider.BackgroundColor3 = THEME.Accent
	UI.BrandDivider.BackgroundTransparency = 0.55
	UI.BrandDivider.BorderSizePixel = 0

	UI.HeaderSubtitle = Instance.new("TextLabel", hdr)
	UI.HeaderSubtitle.Position = UDim2.new(0, 264, 0, 0)
	UI.HeaderSubtitle.Size = UDim2.new(1, -342, 1, 0)
	UI.HeaderSubtitle.BackgroundTransparency = 1
	UI.HeaderSubtitle.Text = "Macros"
	UI.HeaderSubtitle.TextXAlignment = Enum.TextXAlignment.Left
	UI.HeaderSubtitle.TextColor3 = THEME.SubText
	UI.HeaderSubtitle.Font = Enum.Font.GothamMedium
	UI.HeaderSubtitle.TextSize = 12
	UI.HeaderSubtitle.TextTruncate = Enum.TextTruncate.AtEnd

	UI.MinBtn = F.makePillButton(hdr, "–", UDim2.new(1, -68, 0.5, -13), UDim2.new(0, 26, 0, 26), THEME.Card)
	UI.MinBtn.TextSize = 15

	UI.UnloadBtn = F.makePillButton(hdr, "×", UDim2.new(1, -36, 0.5, -13), UDim2.new(0, 26, 0, 26), THEME.Red)
	UI.UnloadBtn.TextSize = 16

	-- Bottom Footer Bar
	local ftr = Instance.new("Frame", surf)
	ftr.Position = UDim2.new(0, 0, 1, -24)
	ftr.Size = UDim2.new(1, 0, 0, 24)
	ftr.BackgroundTransparency = 1
	ftr.ZIndex = 5

	UI.FooterLine = Instance.new("Frame", ftr)
	UI.FooterLine.Position = UDim2.new(0, 14, 0, 0)
	UI.FooterLine.Size = UDim2.new(1, -28, 0, 1)
	UI.FooterLine.BackgroundColor3 = THEME.Accent
	UI.FooterLine.BackgroundTransparency = 0.65
	UI.FooterLine.BorderSizePixel = 0

	UI.FooterLineGrad = Instance.new("UIGradient", UI.FooterLine)
	UI.FooterLineGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1)
	})

	UI.FooterText = Instance.new("TextLabel", ftr)
	UI.FooterText.Position = UDim2.new(0, 0, 0, 2)
	UI.FooterText.Size = UDim2.new(1, 0, 1, -4)
	UI.FooterText.BackgroundTransparency = 1
	UI.FooterText.Text = "@d6ch on discord  •  " .. CFG.CURRENT_VERSION
	UI.FooterText.TextColor3 = THEME.SubText
	UI.FooterText.TextTransparency = 0.18
	UI.FooterText.Font = Enum.Font.SourceSansSemibold
	UI.FooterText.TextSize = 12
end

----------------------------------------------------------------
-- BUILD SCROLLABLE LEFT SIDEBAR
----------------------------------------------------------------
do
	local sb = Instance.new("Frame", UI.Surface)
	sb.Name = "Sidebar"
	sb.Position = UDim2.new(0, 0, 0, 48)
	sb.Size = UDim2.new(0, CFG.SIDEBAR_WIDTH, 1, -72)
	sb.BackgroundTransparency = 1
	sb.BorderSizePixel = 0
	sb.ZIndex = 4

	UI.SidebarDivider = Instance.new("Frame", sb)
	UI.SidebarDivider.Position = UDim2.new(1, -1, 0, 6)
	UI.SidebarDivider.Size = UDim2.new(0, 1, 1, -12)
	UI.SidebarDivider.BackgroundColor3 = THEME.Accent
	UI.SidebarDivider.BackgroundTransparency = 0.6
	UI.SidebarDivider.BorderSizePixel = 0

	UI.SidebarHeader = Instance.new("TextLabel", sb)
	UI.SidebarHeader.Position = UDim2.new(0, 14, 0, 10)
	UI.SidebarHeader.Size = UDim2.new(1, -24, 0, 14)
	UI.SidebarHeader.BackgroundTransparency = 1
	UI.SidebarHeader.Text = "MENU"
	UI.SidebarHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.SidebarHeader.TextColor3 = THEME.SubText
	UI.SidebarHeader.TextTransparency = 0.3
	UI.SidebarHeader.Font = Enum.Font.GothamBold
	UI.SidebarHeader.TextSize = 9

	-- Scrollable Tab Holder (keeps all tabs accessible on small window sizes)
	local holder = Instance.new("ScrollingFrame", sb)
	holder.Name = "TabScroll"
	holder.Position = UDim2.new(0, 8, 0, 28)
	holder.Size = UDim2.new(1, -16, 1, -88)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.ScrollBarThickness = 3
	holder.ScrollBarImageColor3 = THEME.Accent
	holder.ScrollingDirection = Enum.ScrollingDirection.Y
	holder.CanvasSize = UDim2.new(0, 0, 0, 0)
	UI.TabScroll = holder

	local ind = Instance.new("Frame", holder)
	ind.Size = UDim2.new(1, -4, 0, CFG.TAB_HEIGHT)
	ind.BackgroundColor3 = THEME.Card
	ind.BackgroundTransparency = 0.08
	ind.BorderSizePixel = 0
	ind.ZIndex = 1
	F.addCorner(ind, UDim.new(0, 11))
	UI.ActiveTabIndicator = ind

	UI.ActiveTabGrad = Instance.new("UIGradient", ind)
	UI.ActiveTabGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 190, 215))
	})

	UI.ActiveTabBar = Instance.new("Frame", ind)
	UI.ActiveTabBar.Position = UDim2.new(0, 0, 0.5, -10)
	UI.ActiveTabBar.Size = UDim2.new(0, 3, 0, 20)
	UI.ActiveTabBar.BackgroundColor3 = THEME.Accent
	UI.ActiveTabBar.BorderSizePixel = 0
	UI.ActiveTabBar.ZIndex = 2
	F.addCorner(UI.ActiveTabBar, UDim.new(1, 0))

	local tabDefs = {
		{ "main", "Home" },
		{ "pos", "POS Calc" },
		{ "zones", "Zones" },
		{ "news", "News" },
		{ "theme", "Theme" },
		{ "settings", "Settings" },
		{ "debug", "Debug" }
	}

	for idx, spec in ipairs(tabDefs) do
		local tabKey, labelText = spec[1], spec[2]
		local yPos = (idx - 1) * (CFG.TAB_HEIGHT + CFG.TAB_GAP)

		local btn = Instance.new("TextButton", holder)
		btn.Position = UDim2.new(0, 0, 0, yPos)
		btn.Size = UDim2.new(1, -4, 0, CFG.TAB_HEIGHT)
		btn.BackgroundColor3 = THEME.Card
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BorderSizePixel = 0
		btn.ZIndex = 3
		btn.Visible = (tabKey ~= "debug") or settings.debugMenu
		F.addCorner(btn, UDim.new(0, 11))

		local lbl = Instance.new("TextLabel", btn)
		lbl.Position = UDim2.new(0, 14, 0, 0)
		lbl.Size = UDim2.new(1, -20, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = THEME.SubText
		lbl.Font = Enum.Font.GothamSemibold
		lbl.TextSize = 12
		lbl.ZIndex = 4

		btn.MouseEnter:Connect(function()
			if state.unloaded or state.activeTab == tabKey then return end
			if settings.fpsOptimized then
				lbl.TextColor3 = THEME.Text
			else
				F.tweenProp(btn, { BackgroundTransparency = 0.65 }, 0.14)
				F.tweenProp(lbl, { TextColor3 = THEME.Text }, 0.14)
			end
		end)
		btn.MouseLeave:Connect(function()
			if state.unloaded or state.activeTab == tabKey then return end
			if settings.fpsOptimized then
				btn.BackgroundTransparency = 1
				lbl.TextColor3 = THEME.SubText
			else
				F.tweenProp(btn, { BackgroundTransparency = 1 }, 0.14)
				F.tweenProp(lbl, { TextColor3 = THEME.SubText }, 0.14)
			end
		end)
		btn.MouseButton1Click:Connect(function()
			if state.unloaded or state.activeTab == tabKey then return end
			F.setActiveTab(tabKey, false)
		end)

		UI.sidebarTabs[tabKey] = { button = btn, label = lbl, yPos = yPos }
	end

	function F.updateTabScrollCanvas()
		local visibleCount = settings.debugMenu and #tabDefs or (#tabDefs - 1)
		local totalH = visibleCount * (CFG.TAB_HEIGHT + CFG.TAB_GAP)
		UI.TabScroll.CanvasSize = UDim2.new(0, 0, 0, totalH + 4)
	end
	F.updateTabScrollCanvas()

	-- Bottom-Left LocalPlayer Profile Badge
	UI.SidebarFooterLine = Instance.new("Frame", sb)
	UI.SidebarFooterLine.Position = UDim2.new(0, 10, 1, -54)
	UI.SidebarFooterLine.Size = UDim2.new(1, -20, 0, 1)
	UI.SidebarFooterLine.BackgroundColor3 = THEME.Accent
	UI.SidebarFooterLine.BackgroundTransparency = 0.62
	UI.SidebarFooterLine.BorderSizePixel = 0

	local badge = Instance.new("Frame", sb)
	badge.Position = UDim2.new(0, 10, 1, -46)
	badge.Size = UDim2.new(1, -18, 0, 40)
	badge.BackgroundTransparency = 1

	local avRing = Instance.new("Frame", badge)
	avRing.Size = UDim2.new(0, 34, 0, 34)
	avRing.Position = UDim2.new(0, 0, 0.5, -17)
	avRing.BackgroundColor3 = THEME.Accent
	avRing.BorderSizePixel = 0
	F.addCorner(avRing, UDim.new(1, 0))
	UI.AvatarRing = avRing

	local av = Instance.new("Frame", avRing)
	av.Size = UDim2.new(1, -4, 1, -4)
	av.Position = UDim2.new(0, 2, 0, 2)
	av.BackgroundColor3 = THEME.Card
	av.BorderSizePixel = 0
	F.addCorner(av, UDim.new(1, 0))
	UI.AvatarCircle = av

	local displayName = (player.DisplayName ~= "" and player.DisplayName) or player.Name

	local avFb = Instance.new("TextLabel", av)
	avFb.Size = UDim2.new(1, 0, 1, 0)
	avFb.BackgroundTransparency = 1
	avFb.Text = string.upper(string.sub(displayName, 1, 2))
	avFb.TextColor3 = THEME.Text
	avFb.Font = Enum.Font.GothamBlack
	avFb.TextSize = 11
	avFb.ZIndex = 1

	local avImg = Instance.new("ImageLabel", av)
	avImg.Size = UDim2.new(1, 0, 1, 0)
	avImg.BackgroundTransparency = 1
	avImg.Image = ""
	avImg.ScaleType = Enum.ScaleType.Crop
	avImg.ZIndex = 2
	F.addCorner(avImg, UDim.new(1, 0))

	local oDot = Instance.new("Frame", avRing)
	oDot.Size = UDim2.new(0, 9, 0, 9)
	oDot.Position = UDim2.new(1, -8, 1, -8)
	oDot.BackgroundColor3 = THEME.GreenBright
	oDot.BorderSizePixel = 0
	oDot.ZIndex = 4
	F.addCorner(oDot, UDim.new(1, 0))

	task.spawn(function()
		local ok, thumb = pcall(function()
			return S.Players:GetUserThumbnailAsync(
				player.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok and type(thumb) == "string" and thumb ~= "" and avImg and avImg.Parent then
			avImg.Image = thumb
			avFb.Visible = false
		end
	end)

	local uName = Instance.new("TextLabel", badge)
	uName.Position = UDim2.new(0, 40, 0, 4)
	uName.Size = UDim2.new(1, -42, 0, 16)
	uName.BackgroundTransparency = 1
	uName.Text = displayName
	uName.TextXAlignment = Enum.TextXAlignment.Left
	uName.TextColor3 = THEME.Text
	uName.Font = Enum.Font.SourceSansBold
	uName.TextSize = 13
	uName.TextTruncate = Enum.TextTruncate.AtEnd

	UI.UserBioLabel = Instance.new("TextLabel", badge)
	UI.UserBioLabel.Position = UDim2.new(0, 40, 0, 20)
	UI.UserBioLabel.Size = UDim2.new(1, -42, 0, 14)
	UI.UserBioLabel.BackgroundTransparency = 1
	UI.UserBioLabel.Text = "im always watching.."
	UI.UserBioLabel.TextXAlignment = Enum.TextXAlignment.Left
	UI.UserBioLabel.TextColor3 = THEME.SubText
	UI.UserBioLabel.Font = Enum.Font.SourceSansSemibold
	UI.UserBioLabel.TextSize = 11
	UI.UserBioLabel.TextTruncate = Enum.TextTruncate.AtEnd
end

----------------------------------------------------------------
-- CONTENT VIEWPORT + PAGE 1 (MACROS) + PAGE 2 (POS) + PAGE 3 (ZONES)
----------------------------------------------------------------
do
	local vp = Instance.new("Frame", UI.Surface)
	vp.Name = "ContentViewport"
	vp.Position = UDim2.new(0, CFG.SIDEBAR_WIDTH, 0, 48)
	vp.Size = UDim2.new(1, -CFG.SIDEBAR_WIDTH, 1, -72)
	vp.BackgroundTransparency = 1
	vp.ClipsDescendants = true
	vp.ZIndex = 4
	UI.Viewport = vp

	-- ================= PAGE 1: MACROS (WITH LAYERS) =================
	local mainPage = Instance.new("Frame", vp)
	mainPage.Size = UDim2.new(1, 0, 1, 0)
	mainPage.BackgroundTransparency = 1
	UI.pages.main = mainPage

	local ctrl = Instance.new("Frame", mainPage)
	ctrl.BackgroundTransparency = 1
	UI.ControlsPanel = ctrl

	UI.StatusPill = Instance.new("Frame", ctrl)
	UI.StatusPill.Size = UDim2.new(1, 0, 0, 24)
	UI.StatusPill.BackgroundColor3 = THEME.Surface
	UI.StatusPill.BorderSizePixel = 0
	F.addCorner(UI.StatusPill, UDim.new(1, 0))

	UI.StatusLabel = Instance.new("TextLabel", UI.StatusPill)
	UI.StatusLabel.Position = UDim2.new(0, 10, 0, 0)
	UI.StatusLabel.Size = UDim2.new(1, -20, 1, 0)
	UI.StatusLabel.BackgroundTransparency = 1
	UI.StatusLabel.Text = "Idle  •  0 events buffered"
	UI.StatusLabel.TextColor3 = THEME.SubText
	UI.StatusLabel.Font = Enum.Font.GothamMedium
	UI.StatusLabel.TextSize = 11
	UI.StatusLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local recRow = Instance.new("Frame", ctrl)
	recRow.Position = UDim2.new(0, 0, 0, 30)
	recRow.Size = UDim2.new(1, 0, 0, 34)
	recRow.BackgroundTransparency = 1

	UI.RecordBtn, UI.RecordBtnLabel = F.makeGradientPillButton(
		recRow, "●  Record Macro", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), THEME.Red, 12, Enum.Font.GothamBold
	)
	UI.RecordGrad = Instance.new("UIGradient", UI.RecordBtn)
	UI.RecordGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 195, 210))
	})
	UI.RecordGrad.Rotation = 90

	UI.PauseBtn = F.makePillButton(recRow, "", UDim2.new(1, 0, 0.5, 0), UDim2.new(0, 34, 0, 34), THEME.Green, true)
	UI.PauseBtn.AnchorPoint = Vector2.new(1, 0.5)
	UI.PauseBtn.Visible = false

	UI.PauseScale = Instance.new("UIScale", UI.PauseBtn)
	UI.PauseScale.Scale = 0

	UI.PauseIcon = Instance.new("Frame", UI.PauseBtn)
	UI.PauseIcon.Size = UDim2.new(1, 0, 1, 0)
	UI.PauseIcon.BackgroundTransparency = 1
	for _, xOff in ipairs({ -5, 2 }) do
		local bar = Instance.new("Frame", UI.PauseIcon)
		bar.Size = UDim2.new(0, 3, 0, 12)
		bar.Position = UDim2.new(0.5, xOff, 0.5, -6)
		bar.BackgroundColor3 = THEME.Text
		bar.BorderSizePixel = 0
		F.addCorner(bar, UDim.new(1, 0))
	end

	UI.PlayIcon = Instance.new("TextLabel", UI.PauseBtn)
	UI.PlayIcon.Position = UDim2.new(0, 1, 0, 0)
	UI.PlayIcon.Size = UDim2.new(1, 0, 1, 0)
	UI.PlayIcon.BackgroundTransparency = 1
	UI.PlayIcon.Text = "▶"
	UI.PlayIcon.TextColor3 = THEME.Text
	UI.PlayIcon.Font = Enum.Font.GothamBold
	UI.PlayIcon.TextSize = 13
	UI.PlayIcon.Visible = false

	UI.NameBox = Instance.new("TextBox", ctrl)
	UI.NameBox.Position = UDim2.new(0, 0, 0, 70)
	UI.NameBox.Size = UDim2.new(0.58, -4, 0, 30)
	UI.NameBox.BackgroundColor3 = THEME.Surface
	UI.NameBox.PlaceholderText = "Profile name..."
	UI.NameBox.PlaceholderColor3 = THEME.SubText
	UI.NameBox.Text = ""
	UI.NameBox.TextColor3 = THEME.Text
	UI.NameBox.Font = Enum.Font.GothamMedium
	UI.NameBox.TextSize = 11
	UI.NameBox.BorderSizePixel = 0
	F.addCorner(UI.NameBox, UDim.new(1, 0))

	UI.BindBtn = F.makePillButton(ctrl, "Key: F6", UDim2.new(0.58, 4, 0, 70), UDim2.new(0.42, -4, 0, 30), THEME.Surface)
	UI.BindBtn.TextSize = 11

	UI.SaveBtn, UI.SaveBtnLabel = F.makeGradientPillButton(
		ctrl, "Save Profile", UDim2.new(0, 0, 0, 106), UDim2.new(1, 0, 0, 32), Color3.new(1, 1, 1), 12, Enum.Font.GothamBold
	)
	UI.SaveBtnGrad = Instance.new("UIGradient", UI.SaveBtn)

	local profs = Instance.new("Frame", mainPage)
	profs.BackgroundTransparency = 1
	UI.ProfilesPanel = profs

	UI.ListHeader = Instance.new("TextLabel", profs)
	UI.ListHeader.Position = UDim2.new(0, 4, 0, 0)
	UI.ListHeader.Size = UDim2.new(1, -8, 0, 16)
	UI.ListHeader.BackgroundTransparency = 1
	UI.ListHeader.Text = "SAVED PROFILES  •  CLICK LAYERS TO ADD POS / WAITS"
	UI.ListHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.ListHeader.TextColor3 = THEME.SubText
	UI.ListHeader.Font = Enum.Font.GothamBold
	UI.ListHeader.TextSize = 9

	UI.ProfileContainer = Instance.new("Frame", profs)
	UI.ProfileContainer.Position = UDim2.new(0, 0, 0, 18)
	UI.ProfileContainer.Size = UDim2.new(1, 0, 1, -18)
	UI.ProfileContainer.BackgroundColor3 = THEME.Surface
	UI.ProfileContainer.BackgroundTransparency = 0.15
	UI.ProfileContainer.BorderSizePixel = 0
	F.addCorner(UI.ProfileContainer, UDim.new(0, 16))

	UI.ProfileScroll = Instance.new("ScrollingFrame", UI.ProfileContainer)
	UI.ProfileScroll.Position = UDim2.new(0, 7, 0, 7)
	UI.ProfileScroll.Size = UDim2.new(1, -14, 1, -14)
	UI.ProfileScroll.BackgroundTransparency = 1
	UI.ProfileScroll.BorderSizePixel = 0
	UI.ProfileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	UI.ProfileScroll.ScrollBarThickness = 3
	UI.ProfileScroll.ScrollBarImageColor3 = THEME.Accent

	-- ================= PAGE 2: POS CALCULATOR =================
	local posPage = Instance.new("Frame", vp)
	posPage.Size = UDim2.new(1, 0, 1, 0)
	posPage.BackgroundTransparency = 1
	posPage.Visible = false
	UI.pages.pos = posPage

	local pLeft = Instance.new("Frame", posPage)
	pLeft.BackgroundTransparency = 1
	UI.PosLeftCol = pLeft

	UI.PosHeaderLeft = Instance.new("TextLabel", pLeft)
	UI.PosHeaderLeft.Size = UDim2.new(1, 0, 0, 15)
	UI.PosHeaderLeft.BackgroundTransparency = 1
	UI.PosHeaderLeft.Text = "CURRENT POSITION"
	UI.PosHeaderLeft.TextXAlignment = Enum.TextXAlignment.Left
	UI.PosHeaderLeft.TextColor3 = THEME.SubText
	UI.PosHeaderLeft.Font = Enum.Font.GothamBold
	UI.PosHeaderLeft.TextSize = 10

	UI.PosCoordCard = Instance.new("Frame", pLeft)
	UI.PosCoordCard.Position = UDim2.new(0, 0, 0, 18)
	UI.PosCoordCard.Size = UDim2.new(1, 0, 0, 34)
	UI.PosCoordCard.BackgroundColor3 = THEME.Surface
	UI.PosCoordCard.BorderSizePixel = 0
	F.addCorner(UI.PosCoordCard, UDim.new(0, 10))

	UI.PosCoordLbl = Instance.new("TextLabel", UI.PosCoordCard)
	UI.PosCoordLbl.Position = UDim2.new(0, 10, 0, 0)
	UI.PosCoordLbl.Size = UDim2.new(1, -64, 1, 0)
	UI.PosCoordLbl.BackgroundTransparency = 1
	UI.PosCoordLbl.Font = Enum.Font.Code
	UI.PosCoordLbl.TextSize = 12
	UI.PosCoordLbl.TextColor3 = THEME.Text
	UI.PosCoordLbl.TextXAlignment = Enum.TextXAlignment.Left
	UI.PosCoordLbl.Text = "Waiting..."

	UI.PosCopyBtn = F.makePillButton(UI.PosCoordCard, "Copy", UDim2.new(1, -56, 0.5, -11), UDim2.new(0, 50, 0, 22), THEME.PillIdle)
	UI.PosCopyBtn.TextSize = 11

	UI.PosTargetBox = Instance.new("TextBox", pLeft)
	UI.PosTargetBox.Position = UDim2.new(0, 0, 0, 58)
	UI.PosTargetBox.Size = UDim2.new(1, 0, 0, 32)
	UI.PosTargetBox.BackgroundColor3 = THEME.Surface
	UI.PosTargetBox.PlaceholderText = "Target X, Y, Z"
	UI.PosTargetBox.PlaceholderColor3 = THEME.SubText
	UI.PosTargetBox.Text = ""
	UI.PosTargetBox.TextColor3 = THEME.Text
	UI.PosTargetBox.Font = Enum.Font.Gotham
	UI.PosTargetBox.TextSize = 11
	UI.PosTargetBox.ClearTextOnFocus = false
	UI.PosTargetBox.BorderSizePixel = 0
	F.addCorner(UI.PosTargetBox, UDim.new(0, 10))

	UI.PosWalkBtn = F.makePillButton(pLeft, "Walk to Location", UDim2.new(0, 0, 0, 96), UDim2.new(1, 0, 0, 36), THEME.Green)
	UI.PosWalkBtn.Font = Enum.Font.GothamBold
	UI.PosWalkBtn.TextSize = 13

	UI.PosModeBtn = F.makePillButton(pLeft, "Method: " .. CFG.POS_METHODS[1], UDim2.new(0, 0, 0, 138), UDim2.new(1, 0, 0, 28), THEME.Card)
	UI.PosModeBtn.TextSize = 11

	UI.PosStatusPill = Instance.new("Frame", pLeft)
	UI.PosStatusPill.Position = UDim2.new(0, 0, 0, 172)
	UI.PosStatusPill.Size = UDim2.new(1, 0, 0, 24)
	UI.PosStatusPill.BackgroundColor3 = THEME.Surface
	UI.PosStatusPill.BorderSizePixel = 0
	F.addCorner(UI.PosStatusPill, UDim.new(1, 0))

	UI.PosStatusLbl = Instance.new("TextLabel", UI.PosStatusPill)
	UI.PosStatusLbl.Position = UDim2.new(0, 10, 0, 0)
	UI.PosStatusLbl.Size = UDim2.new(1, -20, 1, 0)
	UI.PosStatusLbl.BackgroundTransparency = 1
	UI.PosStatusLbl.Text = "Ready  •  Backspace stops walk"
	UI.PosStatusLbl.TextColor3 = THEME.SubText
	UI.PosStatusLbl.Font = Enum.Font.GothamMedium
	UI.PosStatusLbl.TextSize = 10
	UI.PosStatusLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local pRight = Instance.new("Frame", posPage)
	pRight.BackgroundTransparency = 1
	UI.PosRightCol = pRight

	UI.PosHeaderRight = Instance.new("TextLabel", pRight)
	UI.PosHeaderRight.Size = UDim2.new(1, 0, 0, 15)
	UI.PosHeaderRight.BackgroundTransparency = 1
	UI.PosHeaderRight.Text = "PROFILES & HOTKEYS"
	UI.PosHeaderRight.TextXAlignment = Enum.TextXAlignment.Left
	UI.PosHeaderRight.TextColor3 = THEME.SubText
	UI.PosHeaderRight.Font = Enum.Font.GothamBold
	UI.PosHeaderRight.TextSize = 10

	UI.PosNameBox = Instance.new("TextBox", pRight)
	UI.PosNameBox.Position = UDim2.new(0, 0, 0, 18)
	UI.PosNameBox.Size = UDim2.new(1, -68, 0, 28)
	UI.PosNameBox.BackgroundColor3 = THEME.Surface
	UI.PosNameBox.PlaceholderText = "Profile name (e.g. 3PT)"
	UI.PosNameBox.PlaceholderColor3 = THEME.SubText
	UI.PosNameBox.Text = ""
	UI.PosNameBox.TextColor3 = THEME.Text
	UI.PosNameBox.Font = Enum.Font.Gotham
	UI.PosNameBox.TextSize = 11
	UI.PosNameBox.BorderSizePixel = 0
	F.addCorner(UI.PosNameBox, UDim.new(0, 8))

	UI.PosSaveBtn = F.makePillButton(pRight, "+ Save", UDim2.new(1, -62, 0, 18), UDim2.new(0, 62, 0, 28), THEME.Accent)
	UI.PosSaveBtn.Font = Enum.Font.GothamBold
	UI.PosSaveBtn.TextSize = 11

	UI.PosListCard = Instance.new("Frame", pRight)
	UI.PosListCard.Position = UDim2.new(0, 0, 0, 52)
	UI.PosListCard.Size = UDim2.new(1, 0, 1, -52)
	UI.PosListCard.BackgroundColor3 = THEME.Surface
	UI.PosListCard.BackgroundTransparency = 0.15
	UI.PosListCard.BorderSizePixel = 0
	F.addCorner(UI.PosListCard, UDim.new(0, 14))

	UI.PosList = Instance.new("ScrollingFrame", UI.PosListCard)
	UI.PosList.Position = UDim2.new(0, 6, 0, 6)
	UI.PosList.Size = UDim2.new(1, -12, 1, -12)
	UI.PosList.BackgroundTransparency = 1
	UI.PosList.BorderSizePixel = 0
	UI.PosList.ScrollBarThickness = 3
	UI.PosList.ScrollBarImageColor3 = THEME.Accent
	UI.PosList.CanvasSize = UDim2.new(0, 0, 0, 0)

	UI.PosEmptyLbl = Instance.new("TextLabel", UI.PosList)
	UI.PosEmptyLbl.Position = UDim2.new(0, 0, 0, 10)
	UI.PosEmptyLbl.Size = UDim2.new(1, 0, 0, 44)
	UI.PosEmptyLbl.BackgroundTransparency = 1
	UI.PosEmptyLbl.Text = "No POS profiles yet.\nClick '+ Save', then 'Key' to bind."
	UI.PosEmptyLbl.TextColor3 = THEME.SubText
	UI.PosEmptyLbl.Font = Enum.Font.Gotham
	UI.PosEmptyLbl.TextSize = 11

	-- ================= PAGE 3: ZONES (4-CORNER POLYGON) =================
	local zonesPage = Instance.new("Frame", vp)
	zonesPage.Size = UDim2.new(1, 0, 1, 0)
	zonesPage.BackgroundTransparency = 1
	zonesPage.Visible = false
	UI.pages.zones = zonesPage

	local zCreate = Instance.new("Frame", zonesPage)
	zCreate.BackgroundTransparency = 1
	UI.ZoneCreatorPanel = zCreate

	UI.ZoneHeaderLeft = Instance.new("TextLabel", zCreate)
	UI.ZoneHeaderLeft.Size = UDim2.new(1, -96, 0, 15)
	UI.ZoneHeaderLeft.BackgroundTransparency = 1
	UI.ZoneHeaderLeft.Text = "CREATE 4-CORNER ZONE (2D X/Z)"
	UI.ZoneHeaderLeft.TextXAlignment = Enum.TextXAlignment.Left
	UI.ZoneHeaderLeft.TextColor3 = THEME.SubText
	UI.ZoneHeaderLeft.Font = Enum.Font.GothamBold
	UI.ZoneHeaderLeft.TextSize = 9

	UI.ZoneMasterVisBtn = F.makePillButton(
		zCreate,
		settings.zoneVisualsMaster and "Visuals: ON" or "Visuals: OFF",
		UDim2.new(1, -92, 0, -2),
		UDim2.new(0, 92, 0, 20),
		settings.zoneVisualsMaster and THEME.Accent or THEME.PillIdle
	)
	UI.ZoneMasterVisBtn.TextSize = 10
	UI.ZoneMasterVisBtn.TextColor3 = settings.zoneVisualsMaster and THEME.AccentText or THEME.SubText

	-- Row 1: Zone Name + Clear Corners
	UI.ZoneNameBox = Instance.new("TextBox", zCreate)
	UI.ZoneNameBox.Position = UDim2.new(0, 0, 0, 22)
	UI.ZoneNameBox.Size = UDim2.new(1, -64, 0, 28)
	UI.ZoneNameBox.BackgroundColor3 = THEME.Surface
	UI.ZoneNameBox.PlaceholderText = "Zone name (e.g. Corner 3)"
	UI.ZoneNameBox.PlaceholderColor3 = THEME.SubText
	UI.ZoneNameBox.Text = ""
	UI.ZoneNameBox.TextColor3 = THEME.Text
	UI.ZoneNameBox.Font = Enum.Font.Gotham
	UI.ZoneNameBox.TextSize = 11
	UI.ZoneNameBox.BorderSizePixel = 0
	F.addCorner(UI.ZoneNameBox, UDim.new(0, 8))

	UI.ZoneClearBtn = F.makePillButton(zCreate, "Clear", UDim2.new(1, -58, 0, 22), UDim2.new(0, 58, 0, 28), THEME.PillIdle)
	UI.ZoneClearBtn.TextSize = 10

	-- Row 2: C1, C2, C3, C4 corner setters
	local cRow = Instance.new("Frame", zCreate)
	cRow.Position = UDim2.new(0, 0, 0, 56)
	cRow.Size = UDim2.new(1, 0, 0, 28)
	cRow.BackgroundTransparency = 1
	for i = 1, 4 do
		local cBtn = F.makePillButton(
			cRow,
			"Set C" .. tostring(i),
			UDim2.new((i - 1) * 0.25, (i == 1) and 0 or 2, 0, 0),
			UDim2.new(0.25, (i == 1 or i == 4) and -2 or -4, 1, 0),
			THEME.Card
		)
		cBtn.TextSize = 10
		UI.zoneCornerBtns[i] = cBtn
	end

	-- Row 3: Dual Link Pickers (Macro + POS)
	UI.ZoneMacroLinkBtn = F.makePillButton(zCreate, "Macro: None", UDim2.new(0, 0, 0, 90), UDim2.new(0.5, -3, 0, 26), THEME.Surface)
	UI.ZoneMacroLinkBtn.TextSize = 10
	UI.ZoneMacroLinkBtn.TextTruncate = Enum.TextTruncate.AtEnd

	UI.ZonePosLinkBtn = F.makePillButton(zCreate, "POS: None", UDim2.new(0.5, 3, 0, 90), UDim2.new(0.5, -3, 0, 26), THEME.Surface)
	UI.ZonePosLinkBtn.TextSize = 10
	UI.ZonePosLinkBtn.TextTruncate = Enum.TextTruncate.AtEnd

	-- Row 4: Save Zone Button
	UI.ZoneSaveBtn = F.makePillButton(zCreate, "+ Save Zone (0/4 Corners)", UDim2.new(0, 0, 0, 122), UDim2.new(1, 0, 0, 30), THEME.Accent)
	UI.ZoneSaveBtn.Font = Enum.Font.GothamBold
	UI.ZoneSaveBtn.TextSize = 11
	UI.ZoneSaveBtn.TextColor3 = THEME.AccentText

	-- Saved Zones List
	local zListPanel = Instance.new("Frame", zonesPage)
	zListPanel.BackgroundTransparency = 1
	UI.ZoneListPanel = zListPanel

	UI.ZoneHeaderRight = Instance.new("TextLabel", zListPanel)
	UI.ZoneHeaderRight.Size = UDim2.new(1, 0, 0, 15)
	UI.ZoneHeaderRight.BackgroundTransparency = 1
	UI.ZoneHeaderRight.Text = "SAVED ZONES  •  LAYERABLE & INDEPENDENT"
	UI.ZoneHeaderRight.TextXAlignment = Enum.TextXAlignment.Left
	UI.ZoneHeaderRight.TextColor3 = THEME.SubText
	UI.ZoneHeaderRight.Font = Enum.Font.GothamBold
	UI.ZoneHeaderRight.TextSize = 9

	UI.ZoneListCard = Instance.new("Frame", zListPanel)
	UI.ZoneListCard.Position = UDim2.new(0, 0, 0, 18)
	UI.ZoneListCard.Size = UDim2.new(1, 0, 1, -18)
	UI.ZoneListCard.BackgroundColor3 = THEME.Surface
	UI.ZoneListCard.BackgroundTransparency = 0.15
	UI.ZoneListCard.BorderSizePixel = 0
	F.addCorner(UI.ZoneListCard, UDim.new(0, 14))

	UI.ZoneListScroll = Instance.new("ScrollingFrame", UI.ZoneListCard)
	UI.ZoneListScroll.Position = UDim2.new(0, 6, 0, 6)
	UI.ZoneListScroll.Size = UDim2.new(1, -12, 1, -12)
	UI.ZoneListScroll.BackgroundTransparency = 1
	UI.ZoneListScroll.BorderSizePixel = 0
	UI.ZoneListScroll.ScrollBarThickness = 3
	UI.ZoneListScroll.ScrollBarImageColor3 = THEME.Accent
	UI.ZoneListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
end
-- ============================================================================
-- PART 3 OF 4: Remaining Pages, Resize Handles, POS Engine & Zones Engine
-- ============================================================================

----------------------------------------------------------------
-- PAGE 4: NEWS / CHANGELOG
----------------------------------------------------------------
do
	local newsPage = Instance.new("Frame", UI.Viewport)
	newsPage.Size = UDim2.new(1, 0, 1, 0)
	newsPage.BackgroundTransparency = 1
	newsPage.Visible = false
	UI.pages.news = newsPage

	UI.NewsHeader = Instance.new("TextLabel", newsPage)
	UI.NewsHeader.Position = UDim2.new(0, 16, 0, 12)
	UI.NewsHeader.Size = UDim2.new(1, -32, 0, 16)
	UI.NewsHeader.BackgroundTransparency = 1
	UI.NewsHeader.Text = "WHAT'S NEW  •  CHANGELOG"
	UI.NewsHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.NewsHeader.TextColor3 = THEME.SubText
	UI.NewsHeader.Font = Enum.Font.GothamBold
	UI.NewsHeader.TextSize = 10

	UI.NewsScroll = Instance.new("ScrollingFrame", newsPage)
	UI.NewsScroll.Position = UDim2.new(0, 14, 0, 34)
	UI.NewsScroll.Size = UDim2.new(1, -28, 1, -44)
	UI.NewsScroll.BackgroundTransparency = 1
	UI.NewsScroll.BorderSizePixel = 0
	UI.NewsScroll.ScrollBarThickness = 3
	UI.NewsScroll.ScrollBarImageColor3 = THEME.Accent
	UI.NewsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
end

----------------------------------------------------------------
-- PAGE 5: THEME TAB (2D Color Spectrum, Hue Bar, Hex, Presets)
----------------------------------------------------------------
do
	local themePage = Instance.new("Frame", UI.Viewport)
	themePage.Size = UDim2.new(1, 0, 1, 0)
	themePage.BackgroundTransparency = 1
	themePage.Visible = false
	UI.pages.theme = themePage

	local card = Instance.new("Frame", themePage)
	card.Position = UDim2.new(0, 14, 0, 12)
	card.Size = UDim2.new(1, -28, 1, -24)
	card.BackgroundColor3 = THEME.Surface
	card.BackgroundTransparency = 0.15
	card.BorderSizePixel = 0
	F.addCorner(card, UDim.new(0, 16))
	UI.ThemeCard = card

	local midLine = Instance.new("Frame", card)
	midLine.Position = UDim2.new(0.5, 0, 0, 14)
	midLine.Size = UDim2.new(0, 1, 1, -28)
	midLine.BackgroundColor3 = THEME.Accent
	midLine.BackgroundTransparency = 0.6
	midLine.BorderSizePixel = 0
	UI.ThemeMidLine = midLine

	local leftCol = Instance.new("Frame", card)
	leftCol.Position = UDim2.new(0, 12, 0, 12)
	leftCol.Size = UDim2.new(0.5, -20, 1, -24)
	leftCol.BackgroundTransparency = 1

	UI.SpecHeader = Instance.new("TextLabel", leftCol)
	UI.SpecHeader.Size = UDim2.new(1, 0, 0, 16)
	UI.SpecHeader.BackgroundTransparency = 1
	UI.SpecHeader.Text = "COLOR SPECTRUM"
	UI.SpecHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.SpecHeader.TextColor3 = THEME.SubText
	UI.SpecHeader.Font = Enum.Font.GothamBold
	UI.SpecHeader.TextSize = 10

	local svBox = Instance.new("TextButton", leftCol)
	svBox.Position = UDim2.new(0, 0, 0, 22)
	svBox.Size = UDim2.new(1, 0, 1, -54)
	svBox.BackgroundColor3 = Color3.fromHSV(state.pickerH, 1, 1)
	svBox.Text = ""
	svBox.AutoButtonColor = false
	svBox.BorderSizePixel = 0
	svBox.ClipsDescendants = true
	F.addCorner(svBox, UDim.new(0, 10))
	UI.SVBox = svBox

	local wLayer = Instance.new("Frame", svBox)
	wLayer.Size = UDim2.new(1, 0, 1, 0)
	wLayer.BackgroundColor3 = Color3.new(1, 1, 1)
	wLayer.BorderSizePixel = 0
	local wGrad = Instance.new("UIGradient", wLayer)
	wGrad.Transparency = NumberSequence.new(0, 1)

	local bLayer = Instance.new("Frame", svBox)
	bLayer.Size = UDim2.new(1, 0, 1, 0)
	bLayer.BackgroundColor3 = Color3.new(0, 0, 0)
	bLayer.BorderSizePixel = 0
	bLayer.ZIndex = 2
	local bGrad = Instance.new("UIGradient", bLayer)
	bGrad.Transparency = NumberSequence.new(1, 0)
	bGrad.Rotation = 90

	local svCursor = Instance.new("Frame", svBox)
	svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	svCursor.Size = UDim2.new(0, 12, 0, 12)
	svCursor.Position = UDim2.new(state.pickerS, 0, 1 - state.pickerV, 0)
	svCursor.BackgroundColor3 = THEME.Accent
	svCursor.BorderSizePixel = 1
	svCursor.BorderColor3 = Color3.new(1, 1, 1)
	svCursor.ZIndex = 4
	F.addCorner(svCursor, UDim.new(1, 0))
	UI.SVCursor = svCursor

	local hueBar = Instance.new("TextButton", leftCol)
	hueBar.Position = UDim2.new(0, 0, 1, -22)
	hueBar.Size = UDim2.new(1, 0, 0, 18)
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.Text = ""
	hueBar.AutoButtonColor = false
	hueBar.BorderSizePixel = 0
	F.addCorner(hueBar, UDim.new(0, 6))
	UI.HueBar = hueBar

	local hueGrad = Instance.new("UIGradient", hueBar)
	hueGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
		ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0))
	})

	local hueKnob = Instance.new("Frame", hueBar)
	hueKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	hueKnob.Size = UDim2.new(0, 7, 1, 6)
	hueKnob.Position = UDim2.new(state.pickerH, 0, 0.5, 0)
	hueKnob.BackgroundColor3 = Color3.new(1, 1, 1)
	hueKnob.BorderSizePixel = 0
	hueKnob.ZIndex = 3
	F.addCorner(hueKnob, UDim.new(1, 0))
	UI.HueKnob = hueKnob

	local rightCol = Instance.new("Frame", card)
	rightCol.Position = UDim2.new(0.5, 10, 0, 12)
	rightCol.Size = UDim2.new(0.5, -22, 1, -24)
	rightCol.BackgroundTransparency = 1

	UI.HexHeader = Instance.new("TextLabel", rightCol)
	UI.HexHeader.Size = UDim2.new(1, 0, 0, 16)
	UI.HexHeader.BackgroundTransparency = 1
	UI.HexHeader.Text = "HEX COLOR & THEME"
	UI.HexHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.HexHeader.TextColor3 = THEME.SubText
	UI.HexHeader.Font = Enum.Font.GothamBold
	UI.HexHeader.TextSize = 10

	local hexRow = Instance.new("Frame", rightCol)
	hexRow.Position = UDim2.new(0, 0, 0, 22)
	hexRow.Size = UDim2.new(1, 0, 0, 34)
	hexRow.BackgroundTransparency = 1

	UI.HexPreviewSwatch = Instance.new("Frame", hexRow)
	UI.HexPreviewSwatch.Size = UDim2.new(0, 34, 0, 34)
	UI.HexPreviewSwatch.BackgroundColor3 = THEME.Accent
	UI.HexPreviewSwatch.BorderSizePixel = 0
	F.addCorner(UI.HexPreviewSwatch, UDim.new(0, 9))

	UI.HexBox = Instance.new("TextBox", hexRow)
	UI.HexBox.Position = UDim2.new(0, 42, 0, 0)
	UI.HexBox.Size = UDim2.new(1, -42, 1, 0)
	UI.HexBox.BackgroundColor3 = THEME.Card
	UI.HexBox.Text = settings.accentHex
	UI.HexBox.PlaceholderText = "#845EF7"
	UI.HexBox.PlaceholderColor3 = THEME.SubText
	UI.HexBox.TextColor3 = THEME.Text
	UI.HexBox.Font = Enum.Font.Code
	UI.HexBox.TextSize = 13
	UI.HexBox.ClearTextOnFocus = false
	UI.HexBox.BorderSizePixel = 0
	F.addCorner(UI.HexBox, UDim.new(0, 10))

	UI.ApplyModeBtn = F.makePillButton(
		rightCol,
		settings.themeApplyMode == "accents" and "Apply To: Accents Only" or "Apply To: Full Menu",
		UDim2.new(0, 0, 0, 64),
		UDim2.new(1, 0, 0, 32),
		THEME.PillIdle
	)
	UI.ApplyModeBtn.TextSize = 11
	F.addCorner(UI.ApplyModeBtn, UDim.new(0, 10))

	UI.PreHeader = Instance.new("TextLabel", rightCol)
	UI.PreHeader.Position = UDim2.new(0, 0, 0, 108)
	UI.PreHeader.Size = UDim2.new(1, 0, 0, 16)
	UI.PreHeader.BackgroundTransparency = 1
	UI.PreHeader.Text = "QUICK PRESETS"
	UI.PreHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.PreHeader.TextColor3 = THEME.SubText
	UI.PreHeader.Font = Enum.Font.GothamBold
	UI.PreHeader.TextSize = 10

	local preRow = Instance.new("Frame", rightCol)
	preRow.Position = UDim2.new(0, 0, 0, 128)
	preRow.Size = UDim2.new(1, 0, 0, 28)
	preRow.BackgroundTransparency = 1

	local preLay = Instance.new("UIListLayout", preRow)
	preLay.FillDirection = Enum.FillDirection.Horizontal
	preLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	preLay.VerticalAlignment = Enum.VerticalAlignment.Center
	preLay.Padding = UDim.new(0, 5)
	preLay.SortOrder = Enum.SortOrder.LayoutOrder

	for i, pHex in ipairs(CFG.QUICK_PRESETS) do
		local pCol = F.parseHexColor(pHex)
		local sw = Instance.new("TextButton", preRow)
		sw.LayoutOrder = i
		sw.Size = UDim2.new(0, 19, 0, 19)
		sw.BackgroundColor3 = pCol
		sw.Text = ""
		sw.AutoButtonColor = false
		sw.BorderSizePixel = 0
		F.addCorner(sw, UDim.new(0, 6))
		F.attachSpringPress(sw)
		sw.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			settings.accentHex = pHex
			F.saveSettingsToDisk()
			F.applyTheme()
			F.debugLog("Preset applied: " .. pHex)
		end)
	end

	UI.ResetThemeBtn = F.makePillButton(
		rightCol,
		"Reset Default Theme",
		UDim2.new(0, 0, 1, -32),
		UDim2.new(1, 0, 0, 32),
		THEME.PillIdle
	)
	UI.ResetThemeBtn.TextSize = 11
	F.addCorner(UI.ResetThemeBtn, UDim.new(0, 10))
end

----------------------------------------------------------------
-- PAGE 6: CATEGORIZED SETTINGS
----------------------------------------------------------------
do
	local setPage = Instance.new("Frame", UI.Viewport)
	setPage.Size = UDim2.new(1, 0, 1, 0)
	setPage.BackgroundTransparency = 1
	setPage.Visible = false
	UI.pages.settings = setPage

	UI.SettingsList = Instance.new("ScrollingFrame", setPage)
	UI.SettingsList.Position = UDim2.new(0, 14, 0, 10)
	UI.SettingsList.Size = UDim2.new(1, -28, 1, -20)
	UI.SettingsList.BackgroundTransparency = 1
	UI.SettingsList.BorderSizePixel = 0
	UI.SettingsList.ScrollBarThickness = 3
	UI.SettingsList.ScrollBarImageColor3 = THEME.Accent
	UI.SettingsList.CanvasSize = UDim2.new(0, 0, 0, 0)

	local sLay = Instance.new("UIListLayout", UI.SettingsList)
	sLay.Padding = UDim.new(0, 7)
	sLay.SortOrder = Enum.SortOrder.LayoutOrder

	local nextOrder, totalH = 0, 0

	local function addCategory(titleText)
		nextOrder += 1
		local h = (nextOrder == 1) and 18 or 24
		local cat = Instance.new("TextLabel", UI.SettingsList)
		cat.LayoutOrder = nextOrder
		cat.Size = UDim2.new(1, -6, 0, h)
		cat.BackgroundTransparency = 1
		cat.Text = "  " .. titleText
		cat.TextXAlignment = Enum.TextXAlignment.Left
		cat.TextYAlignment = Enum.TextYAlignment.Bottom
		cat.TextColor3 = THEME.Accent
		cat.Font = Enum.Font.GothamBold
		cat.TextSize = 10
		UI.categoryLabels[#UI.categoryLabels + 1] = cat
		totalH = totalH + h + 7
		return cat
	end

	local function addRow(labelText, rightReservePx, descText)
		nextOrder += 1
		local hasDesc = (type(descText) == "string" and descText ~= "")
		local h = hasDesc and 48 or 40
		local row = Instance.new("Frame", UI.SettingsList)
		row.LayoutOrder = nextOrder
		row.Size = UDim2.new(1, -6, 0, h)
		row.BackgroundColor3 = THEME.Surface
		row.BorderSizePixel = 0
		F.addCorner(row, UDim.new(0, 13))
		UI.settingRows[#UI.settingRows + 1] = row

		local lbl = Instance.new("TextLabel", row)
		lbl.Position = UDim2.new(0, 14, 0, hasDesc and 6 or 0)
		lbl.Size = UDim2.new(1, -(rightReservePx or 126) - 20, 0, hasDesc and 18 or 40)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = THEME.Text
		lbl.Font = Enum.Font.GothamSemibold
		lbl.TextSize = 12
		lbl.TextTruncate = Enum.TextTruncate.AtEnd

		if hasDesc then
			local sub = Instance.new("TextLabel", row)
			sub.Position = UDim2.new(0, 14, 0, 24)
			sub.Size = UDim2.new(1, -(rightReservePx or 126) - 20, 0, 16)
			sub.BackgroundTransparency = 1
			sub.Text = descText
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.TextColor3 = THEME.SubText
			sub.Font = Enum.Font.SourceSansSemibold
			sub.TextSize = 12
			sub.TextTruncate = Enum.TextTruncate.AtEnd
		end
		totalH = totalH + h + 7
		return row
	end

	addCategory("PERFORMANCE & VISUALS")
	F.makeToggleSwitch(addRow("FPS Optimized Mode", 64, "Disables glow, bloom, shadows & animations"), settings.fpsOptimized, function(val)
		settings.fpsOptimized = val
		F.saveSettingsToDisk()
		F.applyPerformanceSettings()
	end)
	F.makeToggleSwitch(addRow("Glowing Border", 64), settings.glowingBorder, function(val)
		settings.glowingBorder = val
		F.saveSettingsToDisk()
		F.applyPerformanceSettings()
	end)
	F.makeToggleSwitch(addRow("UI Bloom Glow", 64), settings.uiBloom, function(val)
		settings.uiBloom = val
		F.saveSettingsToDisk()
		F.applyPerformanceSettings()
	end)
	F.makeToggleSwitch(addRow("Zone Floor Visuals", 64, "Show optional 4-corner floor outlines"), settings.zoneVisualsMaster, function(val)
		settings.zoneVisualsMaster = val
		F.saveSettingsToDisk()
		if F.refreshZoneVisuals then F.refreshZoneVisuals() end
	end)

	addCategory("WINDOW")
	local oriRow = addRow("Window Layout", 150)
	UI.VertBtn = F.makePillButton(oriRow, "Vertical", UDim2.new(1, -144, 0.5, -12), UDim2.new(0, 60, 0, 24), THEME.PillIdle)
	UI.VertBtn.TextSize = 10
	UI.HorizBtn = F.makePillButton(oriRow, "Horizontal", UDim2.new(1, -78, 0.5, -12), UDim2.new(0, 68, 0, 24), THEME.PillIdle)
	UI.HorizBtn.TextSize = 10

	F.makeToggleSwitch(addRow("Unlock Resize", 64, "Drag any window edge or corner to resize"), settings.windowResizeUnlocked, function(val)
		settings.windowResizeUnlocked = val
		F.saveSettingsToDisk()
		F.updateResizeHandlesVisibility()
	end)

	addCategory("RECORDING & INPUT")
	F.makeToggleSwitch(addRow("Capture Left Click", 64), settings.recordLeftClick, function(val)
		settings.recordLeftClick = val
		F.saveSettingsToDisk()
	end)
	F.makeToggleSwitch(addRow("Capture Right Click", 64), settings.recordRightClick, function(val)
		settings.recordRightClick = val
		F.saveSettingsToDisk()
	end)
	local delayRow = addRow("Default Loop Delay (ms)", 118)
	UI.LoopDelayBox = Instance.new("TextBox", delayRow)
	UI.LoopDelayBox.Position = UDim2.new(1, -114, 0.5, -12)
	UI.LoopDelayBox.Size = UDim2.new(0, 104, 0, 24)
	UI.LoopDelayBox.BackgroundColor3 = THEME.PillIdle
	UI.LoopDelayBox.Text = tostring(settings.loopDelayMs)
	UI.LoopDelayBox.PlaceholderText = "50"
	UI.LoopDelayBox.TextColor3 = THEME.Text
	UI.LoopDelayBox.Font = Enum.Font.GothamSemibold
	UI.LoopDelayBox.TextSize = 12
	UI.LoopDelayBox.BorderSizePixel = 0
	F.addCorner(UI.LoopDelayBox, UDim.new(1, 0))

	addCategory("NOTIFICATIONS")
	F.makeToggleSwitch(addRow("Macro Notifications", 64, "Alert when a macro turns on or off"), settings.macroNotifications, function(val)
		settings.macroNotifications = val
		F.saveSettingsToDisk()
		F.debugLog("Macro notifications -> " .. tostring(val))
	end)

	addCategory("KEYBINDS")
	UI.ToggleKeyBtn = F.makePillButton(addRow("Hide / Show UI Key", 118), settings.toggleGuiKey.Name, UDim2.new(1, -114, 0.5, -12), UDim2.new(0, 104, 0, 24), THEME.PillIdle)
	UI.ToggleKeyBtn.TextSize = 11
	UI.ToggleKeyBtn.TextTruncate = Enum.TextTruncate.AtEnd

	UI.RecordKeyBtn = F.makePillButton(addRow("Record Toggle Key", 118), settings.recordKey.Name, UDim2.new(1, -114, 0.5, -12), UDim2.new(0, 104, 0, 24), THEME.PillIdle)
	UI.RecordKeyBtn.TextSize = 11
	UI.RecordKeyBtn.TextTruncate = Enum.TextTruncate.AtEnd

	UI.StopAllKeyBtn = F.makePillButton(addRow("Stop All Macros Key", 118), settings.stopAllKey.Name, UDim2.new(1, -114, 0.5, -12), UDim2.new(0, 104, 0, 24), THEME.PillIdle)
	UI.StopAllKeyBtn.TextSize = 11
	UI.StopAllKeyBtn.TextTruncate = Enum.TextTruncate.AtEnd

	addCategory("DEVELOPER")
	F.makeToggleSwitch(addRow("Debug Menu", 64, "Dev only"), settings.debugMenu, function(val)
		settings.debugMenu = val
		F.saveSettingsToDisk()
		if UI.sidebarTabs.debug then
			UI.sidebarTabs.debug.button.Visible = val
		end
		if F.updateTabScrollCanvas then F.updateTabScrollCanvas() end
		if not val and state.activeTab == "debug" then
			F.setActiveTab("settings", false)
		end
		F.debugLog("Debug menu -> " .. tostring(val))
	end)

	UI.SettingsList.CanvasSize = UDim2.new(0, 0, 0, totalH + 12)
end

----------------------------------------------------------------
-- PAGE 7: DEBUG TAB (DEV ONLY)
----------------------------------------------------------------
do
	local dbgPage = Instance.new("Frame", UI.Viewport)
	dbgPage.Size = UDim2.new(1, 0, 1, 0)
	dbgPage.BackgroundTransparency = 1
	dbgPage.Visible = false
	UI.pages.debug = dbgPage

	UI.DebugHeader = Instance.new("TextLabel", dbgPage)
	UI.DebugHeader.Position = UDim2.new(0, 16, 0, 12)
	UI.DebugHeader.Size = UDim2.new(1, -32, 0, 16)
	UI.DebugHeader.BackgroundTransparency = 1
	UI.DebugHeader.Text = "DEVELOPER DIAGNOSTICS  •  DEV ONLY"
	UI.DebugHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.DebugHeader.TextColor3 = THEME.SubText
	UI.DebugHeader.Font = Enum.Font.GothamBold
	UI.DebugHeader.TextSize = 10

	local statsCard = Instance.new("Frame", dbgPage)
	statsCard.Position = UDim2.new(0, 14, 0, 34)
	statsCard.Size = UDim2.new(1, -28, 0, 74)
	statsCard.BackgroundColor3 = THEME.Surface
	statsCard.BorderSizePixel = 0
	F.addCorner(statsCard, UDim.new(0, 14))
	UI.DebugStatsCard = statsCard

	UI.DebugStatsText = Instance.new("TextLabel", statsCard)
	statsCard:SetAttribute("Pad", 12)
	UI.DebugStatsText.Position = UDim2.new(0, 12, 0, 8)
	UI.DebugStatsText.Size = UDim2.new(1, -24, 1, -16)
	UI.DebugStatsText.BackgroundTransparency = 1
	UI.DebugStatsText.TextColor3 = THEME.Text
	UI.DebugStatsText.Font = Enum.Font.Code
	UI.DebugStatsText.TextSize = 11
	UI.DebugStatsText.TextXAlignment = Enum.TextXAlignment.Left
	UI.DebugStatsText.TextYAlignment = Enum.TextYAlignment.Top
	UI.DebugStatsText.Text = "Loading diagnostics..."

	local actRow = Instance.new("Frame", dbgPage)
	actRow.Position = UDim2.new(0, 14, 0, 116)
	actRow.Size = UDim2.new(1, -28, 0, 28)
	actRow.BackgroundTransparency = 1

	local testUpdateBtn = F.makePillButton(actRow, "Reset Seen Ver", UDim2.new(0, 0, 0, 0), UDim2.new(0.34, -4, 1, 0), THEME.PillIdle)
	testUpdateBtn.TextSize = 10
	testUpdateBtn.MouseButton1Click:Connect(function()
		settings.lastSeenVersion = ""
		if envStore then envStore.cwbHubLastSeenVersion = "" end
		F.saveSettingsToDisk()
		F.debugLog("Cleared lastSeenVersion (next inject opens News)")
		F.showToast("<b>Debug</b>  •  Next inject will open News tab", THEME.Accent, 2.5)
	end)

	local testToastBtn = F.makePillButton(actRow, "Test Toast", UDim2.new(0.34, 2, 0, 0), UDim2.new(0.33, -4, 1, 0), THEME.PillIdle)
	testToastBtn.TextSize = 10
	testToastBtn.MouseButton1Click:Connect(function()
		F.showToast("<b>Debug</b>  •  Sample macro notification alert", THEME.Green, 2.5)
	end)

	local clearLogBtn = F.makePillButton(actRow, "Clear Log", UDim2.new(0.67, 4, 0, 0), UDim2.new(0.33, -4, 1, 0), THEME.PillIdle)
	clearLogBtn.TextSize = 10
	clearLogBtn.MouseButton1Click:Connect(function()
		table.clear(state.debugLogs)
		if UI.DebugLogText then UI.DebugLogText.Text = "" end
	end)

	local logCard = Instance.new("Frame", dbgPage)
	logCard.Position = UDim2.new(0, 14, 0, 152)
	logCard.Size = UDim2.new(1, -28, 1, -162)
	logCard.BackgroundColor3 = THEME.Surface
	logCard.BorderSizePixel = 0
	F.addCorner(logCard, UDim.new(0, 14))
	UI.DebugLogCard = logCard

	local logScroll = Instance.new("ScrollingFrame", logCard)
	logScroll.Position = UDim2.new(0, 8, 0, 8)
	logScroll.Size = UDim2.new(1, -16, 1, -16)
	logScroll.BackgroundTransparency = 1
	logScroll.BorderSizePixel = 0
	logScroll.ScrollBarThickness = 3
	logScroll.ScrollBarImageColor3 = THEME.Accent
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 120)
	UI.DebugLogScroll = logScroll

	UI.DebugLogText = Instance.new("TextLabel", logScroll)
	UI.DebugLogText.Size = UDim2.new(1, -6, 0, 120)
	UI.DebugLogText.BackgroundTransparency = 1
	UI.DebugLogText.TextColor3 = THEME.SubText
	UI.DebugLogText.Font = Enum.Font.Code
	UI.DebugLogText.TextSize = 11
	UI.DebugLogText.TextWrapped = true
	UI.DebugLogText.TextXAlignment = Enum.TextXAlignment.Left
	UI.DebugLogText.TextYAlignment = Enum.TextYAlignment.Top
	UI.DebugLogText.Text = ""
end

----------------------------------------------------------------
-- WINDOWS-STYLE 8-DIRECTION RESIZE HANDLES
----------------------------------------------------------------
do
	local grip = Instance.new("Frame", UI.Surface)
	grip.Size = UDim2.new(0, 14, 0, 14)
	grip.Position = UDim2.new(1, -18, 1, -18)
	grip.BackgroundTransparency = 1
	grip.ZIndex = 15
	grip.Visible = settings.windowResizeUnlocked
	UI.ResizeGrip = grip

	for _, pt in ipairs({ {-3,-3}, {-7,-3}, {-11,-3}, {-3,-7}, {-7,-7}, {-3,-11} }) do
		local dot = Instance.new("Frame", grip)
		dot.Size = UDim2.new(0, 3, 0, 3)
		dot.Position = UDim2.new(1, pt[1], 1, pt[2])
		dot.BackgroundColor3 = THEME.Accent
		dot.BackgroundTransparency = 0.2
		dot.BorderSizePixel = 0
		F.addCorner(dot, UDim.new(1, 0))
		UI.gripDots[#UI.gripDots + 1] = dot
	end

	local function addHandle(pos, size, dirX, dirY, zIndex)
		local h = Instance.new("TextButton", UI.MainFrame)
		h.Position = pos
		h.Size = size
		h.BackgroundTransparency = 1
		h.Text = ""
		h.AutoButtonColor = false
		h.ZIndex = zIndex
		h.Visible = settings.windowResizeUnlocked

		local active = false
		local startMouse, startSize, startPos

		F.addConn(h.MouseEnter:Connect(function()
			if settings.windowResizeUnlocked and not state.unloaded then
				F.tweenProp(UI.BorderFrame, { BackgroundTransparency = 0 }, 0.12)
			end
		end))
		F.addConn(h.MouseLeave:Connect(function()
			if not active and not state.unloaded then
				local g = settings.glowingBorder and (not settings.fpsOptimized)
				F.tweenProp(UI.BorderFrame, { BackgroundTransparency = g and 0.08 or 0.35 }, 0.14)
			end
		end))
		F.addConn(h.InputBegan:Connect(function(input)
			if not settings.windowResizeUnlocked or state.unloaded then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				active = true
				state.isResizing = true
				startMouse = input.Position
				startSize = UI.MainFrame.AbsoluteSize
				startPos = UI.MainFrame.Position
			end
		end))
		F.addConn(S.UIS.InputChanged:Connect(function(input)
			if not active or state.unloaded then return end
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = input.Position - startMouse
				local minW, minH = F.getMinWindowDims()
				local newW, newH = startSize.X, startSize.Y
				local offX, offY = startPos.X.Offset, startPos.Y.Offset

				if dirX ~= 0 then
					newW = math.clamp(startSize.X + (delta.X * dirX), minW, 1020)
					offX = startPos.X.Offset + ((newW - startSize.X) * 0.5 * dirX)
				end
				if dirY ~= 0 then
					newH = math.clamp(startSize.Y + (delta.Y * dirY), minH, 760)
					offY = startPos.Y.Offset + ((newH - startSize.Y) * 0.5 * dirY)
				end

				UI.MainFrame.Size = UDim2.new(0, math.floor(newW), 0, math.floor(newH))
				UI.MainFrame.Position = UDim2.new(startPos.X.Scale, math.floor(offX), startPos.Y.Scale, math.floor(offY))
			end
		end))
		F.addConn(S.UIS.InputEnded:Connect(function(input)
			if active and input.UserInputType == Enum.UserInputType.MouseButton1 then
				active = false
				state.isResizing = false
				settings.windowWidth = math.floor(UI.MainFrame.AbsoluteSize.X)
				settings.windowHeight = math.floor(UI.MainFrame.AbsoluteSize.Y)
				F.saveSettingsToDisk()
				local g = settings.glowingBorder and (not settings.fpsOptimized)
				F.tweenProp(UI.BorderFrame, { BackgroundTransparency = g and 0.08 or 0.35 }, 0.15)
			end
		end))
		F.addConn(S.UIS.WindowFocusReleased:Connect(function()
			active = false
			state.isResizing = false
		end))

		UI.resizeHandles[#UI.resizeHandles + 1] = h
	end

	addHandle(UDim2.new(0, 12, 0, 0),    UDim2.new(1, -24, 0, 7),  0, -1, 20)
	addHandle(UDim2.new(0, 12, 1, -7),   UDim2.new(1, -24, 0, 7),  0,  1, 20)
	addHandle(UDim2.new(0, 0, 0, 12),    UDim2.new(0, 7, 1, -24), -1,  0, 20)
	addHandle(UDim2.new(1, -7, 0, 12),   UDim2.new(0, 7, 1, -24),  1,  0, 20)
	addHandle(UDim2.new(0, 0, 0, 0),     UDim2.new(0, 14, 0, 14), -1, -1, 22)
	addHandle(UDim2.new(1, -14, 0, 0),   UDim2.new(0, 14, 0, 14),  1, -1, 22)
	addHandle(UDim2.new(0, 0, 1, -14),   UDim2.new(0, 14, 0, 14), -1,  1, 22)
	addHandle(UDim2.new(1, -14, 1, -14), UDim2.new(0, 14, 0, 14),  1,  1, 22)
end

----------------------------------------------------------------
-- POS CALCULATOR: CUSTOM RIG DETECTION & 5-MODE WALKING ENGINE
----------------------------------------------------------------
function F.findRoot(model)
	local candidates = {
		model:FindFirstChild("HumanoidRootPart"),
		model:FindFirstChild("RootPart"),
		model:FindFirstChild("Root"),
		model.PrimaryPart,
		model:FindFirstChild("UpperTorso"),
		model:FindFirstChild("Torso"),
		model:FindFirstChild("LowerTorso"),
		model:FindFirstChild("Head")
	}
	local fallback = nil
	for i = 1, #candidates do
		local p = candidates[i]
		if p and p:IsA("BasePart") then
			if not p.Anchored then return p end
			if not fallback then fallback = p end
		end
	end
	return fallback or model:FindFirstChildWhichIsA("BasePart")
end

function F.extractRig(obj)
	if not obj or not obj:IsDescendantOf(workspace) then return nil, nil end
	if obj:IsA("BasePart") then
		local par = obj.Parent
		if par and par:IsA("Model") and par ~= workspace then
			local h = par:FindFirstChildOfClass("Humanoid")
			local r = F.findRoot(par) or obj
			if not h or h.MaxHealth == 0 or h.Health > 0 then
				return h, r
			end
		end
		return nil, obj
	end
	if obj:IsA("Model") and obj ~= workspace then
		local h = obj:FindFirstChildOfClass("Humanoid")
		local r = F.findRoot(obj)
		if r and (not h or h.MaxHealth == 0 or h.Health > 0) then
			return h, r
		end
	end
	return nil, nil
end

function F.nameMatchesPlayer(objName, pLow, dLow, uidStr)
	local low = string.lower(objName)
	if low == pLow or low == dLow or low == uidStr then return true end
	if #pLow >= 3 and string.find(low, pLow, 1, true) then return true end
	return false
end

function F.getChar()
	if state.cachedRoot and state.cachedRoot.Parent and state.cachedRoot:IsDescendantOf(workspace) then
		if state.cachedHum and (not state.cachedHum.Parent or (state.cachedHum.MaxHealth > 0 and state.cachedHum.Health <= 0)) then
			state.cachedHum = nil
		end
		if not state.cachedHum and state.cachedRoot.Parent and state.cachedRoot.Parent:IsA("Model") then
			state.cachedHum = state.cachedRoot.Parent:FindFirstChildOfClass("Humanoid")
		end
		return state.cachedHum, state.cachedRoot
	end
	state.cachedHum, state.cachedRoot = nil, nil

	local charsFolder = workspace:FindFirstChild("Characters")
	if charsFolder then
		local h, r = F.extractRig(charsFolder:FindFirstChild(player.Name) or charsFolder:FindFirstChild(player.DisplayName))
		if r then
			state.cachedHum, state.cachedRoot = h, r
			return h, r
		end
	end

	local h, r = F.extractRig(player.Character)
	if r then
		state.cachedHum, state.cachedRoot = h, r
		return h, r
	end

	local cam = workspace.CurrentCamera
	if cam and cam.CameraSubject then
		local subj = cam.CameraSubject
		if subj:IsA("Humanoid") then
			h, r = F.extractRig(subj.Parent)
		else
			h, r = F.extractRig(subj)
		end
		if r then
			state.cachedHum, state.cachedRoot = h, r
			return h, r
		end
	end

	local now = os.clock()
	if now - state.lastScan < 1.2 then return nil, nil end
	state.lastScan = now

	local pLow = string.lower(player.Name)
	local dLow = string.lower(player.DisplayName)
	local uidStr = tostring(player.UserId)

	local function scanContainer(container, depth)
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Model") or child:IsA("BasePart") then
				if F.nameMatchesPlayer(child.Name, pLow, dLow, uidStr) then
					local fh, fr = F.extractRig(child)
					if fr then return fh, fr end
				end
			end
			if depth < 2 and (child:IsA("Folder") or child:IsA("Model")) then
				local fh, fr = scanContainer(child, depth + 1)
				if fr then return fh, fr end
			end
		end
		return nil, nil
	end

	h, r = scanContainer(workspace, 0)
	if r then
		state.cachedHum, state.cachedRoot = h, r
		return h, r
	end

	if cam then
		local focusPos = cam.Focus.Position
		local bestH, bestR, bestDist = nil, nil, 10
		local function scanNear(container, depth)
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Model") then
					local cr = child:FindFirstChild("HumanoidRootPart") or child:FindFirstChild("UpperTorso")
						or child:FindFirstChild("Torso") or child:FindFirstChild("RootPart")
					if cr and cr:IsA("BasePart") then
						local d = (cr.Position - focusPos).Magnitude
						if d < bestDist then
							bestDist = d
							bestR = cr
							bestH = child:FindFirstChildOfClass("Humanoid")
						end
					elseif depth < 1 then
						scanNear(child, depth + 1)
					end
				elseif child:IsA("Folder") and depth < 1 then
					scanNear(child, depth + 1)
				end
			end
		end
		scanNear(workspace, 0)
		if bestR then
			state.cachedHum, state.cachedRoot = bestH, bestR
			return bestH, bestR
		end
	end

	return nil, nil
end

F.addConn(player.CharacterAdded:Connect(function()
	state.cachedHum, state.cachedRoot, state.lastScan = nil, nil, 0
end))

function F.parseVec(s)
	if type(s) ~= "string" then return nil end
	local nums = {}
	for tok in string.gmatch(s, "[-+]?%d*%.?%d+") do
		local n = tonumber(tok)
		if n then
			nums[#nums + 1] = n
			if #nums == 3 then break end
		end
	end
	if #nums == 3 then
		return Vector3.new(nums[1], nums[2], nums[3])
	end
	return nil
end

function F.flashPosWalkBtn(btnMsg, btnColor, statusMsg)
	if state.unloaded or not UI.PosWalkBtn or not UI.PosWalkBtn.Parent then return end
	state.posBtnFlashId += 1
	local fid = state.posBtnFlashId

	UI.PosWalkBtn.Text = btnMsg
	UI.PosWalkBtn.BackgroundColor3 = btnColor
	if statusMsg and UI.PosStatusLbl and UI.PosStatusLbl.Parent then
		UI.PosStatusLbl.Text = statusMsg
	end

	task.delay(1.2, function()
		if not state.unloaded and not state.posWalking and fid == state.posBtnFlashId and UI.PosWalkBtn and UI.PosWalkBtn.Parent then
			UI.PosWalkBtn.Text = "Walk to Location"
			UI.PosWalkBtn.BackgroundColor3 = THEME.Green
		end
	end)
end

function F.disconnectPosWalkConns()
	if state.posRenderConn then
		local c = state.posRenderConn; state.posRenderConn = nil
		pcall(function() c:Disconnect() end)
	end
	if state.posPreAnimConn then
		local c = state.posPreAnimConn; state.posPreAnimConn = nil
		pcall(function() c:Disconnect() end)
	end
	if state.posStepConn then
		local c = state.posStepConn; state.posStepConn = nil
		pcall(function() c:Disconnect() end)
	end
	if state.posHeartConn then
		local c = state.posHeartConn; state.posHeartConn = nil
		pcall(function() c:Disconnect() end)
	end
end

function F.stopPosWalk(msg)
	state.posWalkId += 1
	state.posBtnFlashId += 1
	state.posWalking = false
	state.posActiveProfile = nil
	state.posActiveZoneId = nil
	F.disconnectPosWalkConns()
	F.releaseAllPosKeys()

	local h, r = F.getChar()
	if h then
		if h.Parent == player.Character then
			pcall(function() player:Move(Vector3.zero, false) end)
		end
		pcall(function() h:Move(Vector3.zero, false) end)
		local cm = h.Parent and h.Parent:FindFirstChildOfClass("ControllerManager")
		if cm then
			pcall(function() cm.MovingDirection = Vector3.zero end)
		end
		if state.posWalkMode == 4 and r then
			pcall(function() h:MoveTo(r.Position) end)
		end
	end
	if state.posWalkMode == 5 and r and not r.Anchored then
		local v = r.AssemblyLinearVelocity
		r.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
	end

	if not state.unloaded and UI.PosWalkBtn and UI.PosWalkBtn.Parent then
		UI.PosStatusLbl.Text = msg or "Ready  •  Backspace stops walk"
		UI.PosWalkBtn.Text = "Walk to Location"
		UI.PosWalkBtn.BackgroundColor3 = THEME.Green
		if F.updateStatusIndicator then F.updateStatusIndicator() end
	end
end

function F.driveWASD(dir, preferOS)
	if S.UIS:GetFocusedTextBox() then
		F.releaseAllPosKeys()
		return true
	end

	local cam = workspace.CurrentCamera
	if not cam then return true end

	local look = cam.CFrame.LookVector
	local fwd = Vector3.new(look.X, 0, look.Z)
	if fwd.Magnitude < 0.001 then
		local up = cam.CFrame.UpVector
		fwd = Vector3.new(up.X, 0, up.Z)
	end
	local rgtVec = cam.CFrame.RightVector
	local rgt = Vector3.new(rgtVec.X, 0, rgtVec.Z)
	if fwd.Magnitude < 0.001 or rgt.Magnitude < 0.001 then return true end

	fwd, rgt = fwd.Unit, rgt.Unit
	local fd = dir:Dot(fwd)
	local rd = dir:Dot(rgt)

	local wantW = (fd > 0.32)
	local wantS = (fd < -0.32)
	local wantD = (rd > 0.32)
	local wantA = (rd < -0.32)

	if not wantW then F.setPosVirtualKey(Enum.KeyCode.W, false, preferOS) end
	if not wantS then F.setPosVirtualKey(Enum.KeyCode.S, false, preferOS) end
	if not wantD then F.setPosVirtualKey(Enum.KeyCode.D, false, preferOS) end
	if not wantA then F.setPosVirtualKey(Enum.KeyCode.A, false, preferOS) end

	local pressedAny, okAny = false, false
	if wantW then pressedAny = true; okAny = F.setPosVirtualKey(Enum.KeyCode.W, true, preferOS) or okAny end
	if wantS then pressedAny = true; okAny = F.setPosVirtualKey(Enum.KeyCode.S, true, preferOS) or okAny end
	if wantD then pressedAny = true; okAny = F.setPosVirtualKey(Enum.KeyCode.D, true, preferOS) or okAny end
	if wantA then pressedAny = true; okAny = F.setPosVirtualKey(Enum.KeyCode.A, true, preferOS) or okAny end

	return (not pressedAny) or okAny
end

function F.driveHumanoid(h, dir)
	if not h then return end
	if h.Parent == player.Character then
		pcall(function() player:Move(dir, false) end)
	end
	pcall(function() h:Move(dir, false) end)
	local cm = h.Parent and h.Parent:FindFirstChildOfClass("ControllerManager")
	if cm then
		pcall(function() cm.MovingDirection = dir end)
	end
end

function F.applyVelocityAssist(h, r, dir, dt)
	if not r or r.Anchored then return end
	local spd = (h and h.WalkSpeed > 0) and h.WalkSpeed or 16
	local curV = r.AssemblyLinearVelocity
	local desired = Vector3.new(dir.X * spd, curV.Y, dir.Z * spd)
	local alpha = math.clamp((dt or 0.016) * 16, 0.2, 1)
	r.AssemblyLinearVelocity = curV:Lerp(desired, alpha)
end

function F.applyPosMove(h, r, dir, tgtPos, dt)
	local mode = state.posWalkMode
	if mode == 1 then
		return F.driveWASD(dir, false)
	elseif mode == 2 then
		return F.driveWASD(dir, true)
	elseif mode == 3 then
		F.driveHumanoid(h, dir)
	elseif mode == 4 then
		if h then pcall(function() h:MoveTo(tgtPos) end) end
	elseif mode == 5 then
		F.driveHumanoid(h, dir)
		F.applyVelocityAssist(h, r, dir, dt)
	end
	return true
end

function F.startPosWalk(targetPos, prof, opts)
	F.stopPosWalk()
	if state.unloaded then return nil end

	pcall(function() UI.PosTargetBox:ReleaseFocus() end)
	pcall(function() UI.PosNameBox:ReleaseFocus() end)
	pcall(function() UI.NameBox:ReleaseFocus() end)

	local h0, r0 = F.getChar()
	if not r0 then
		F.flashPosWalkBtn("No Rig Found!", Color3.fromRGB(185, 55, 65), "No rig found")
		return nil
	end
	if (state.posWalkMode == 3 or state.posWalkMode == 4) and not h0 then
		F.flashPosWalkBtn("Use WASD Mode!", Color3.fromRGB(185, 55, 65), "No Humanoid")
		return nil
	end
	if state.posWalkMode == 5 and r0.Anchored then
		F.flashPosWalkBtn("Rig Anchored!", Color3.fromRGB(185, 55, 65), "Avatar anchored")
		return nil
	end

	local initialFlat = Vector3.new(targetPos.X - r0.Position.X, 0, targetPos.Z - r0.Position.Z)
	if initialFlat.Magnitude <= 1.6 then
		F.flashPosWalkBtn("Already Here!", Color3.fromRGB(52, 110, 225), "Already at spot")
		return { id = state.posWalkId, arrived = true }
	end

	if h0 and h0.Sit then h0.Sit = false end

	local id = state.posWalkId
	local walkHandle = { id = id, done = false, arrived = false }
	state.posBtnFlashId += 1
	state.posWalking = true
	state.posActiveProfile = prof
	state.posActiveZoneId = (opts and opts.zoneId) or nil
	UI.PosStatusLbl.Text = prof and ("Pathing: " .. prof.name) or "Pathing..."
	UI.PosWalkBtn.Text = "Stop Walking"
	UI.PosWalkBtn.BackgroundColor3 = Color3.fromRGB(215, 130, 30)
	if F.updateStatusIndicator then F.updateStatusIndicator() end

	task.spawn(function()
		local pts = {}
		local path = S.Path:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5,
			AgentCanJump = true,
			WaypointSpacing = 4
		})
		local ok = pcall(function() path:ComputeAsync(r0.Position, targetPos) end)
		if ok and path.Status == Enum.PathStatus.Success then
			local raw = path:GetWaypoints()
			for i = 2, #raw do
				pts[#pts + 1] = { pos = raw[i].Position, jump = (raw[i].Action == Enum.PathWaypointAction.Jump) }
			end
		end
		pcall(function() path:Destroy() end)

		if #pts == 0 or (pts[#pts].pos - targetPos).Magnitude > 1.0 then
			pts[#pts + 1] = { pos = targetPos, jump = false }
		end

		if state.unloaded or not state.posWalking or id ~= state.posWalkId then
			walkHandle.done = true
			return
		end

		local h1, r1 = F.getChar()
		if not r1 then
			walkHandle.done = true
			F.stopPosWalk("Lost rig")
			return
		end

		local idx, stuckT, statusT, noMoveCount = 1, 0, 0, 0
		local lastPos = r1.Position
		local curDir = Vector3.zero
		local curTgtPos = pts[1].pos
		local labelPrefix = prof and prof.name or "Walk"
		local isKeyMode = (state.posWalkMode == 1 or state.posWalkMode == 2)
		local preferOS = (state.posWalkMode == 2)

		UI.PosStatusLbl.Text = labelPrefix .. " (" .. math.floor(initialFlat.Magnitude) .. "m)"

		if state.posWalkMode == 4 and h1 then
			pcall(function() h1:MoveTo(curTgtPos) end)
		elseif state.posWalkMode == 3 or state.posWalkMode == 5 then
			state.posRenderConn = S.Run.RenderStepped:Connect(function()
				if state.unloaded or not state.posWalking or id ~= state.posWalkId then return end
				local h = F.getChar()
				if h and curDir.Magnitude > 0 then
					F.driveHumanoid(h, curDir)
				end
			end)
			pcall(function()
				state.posPreAnimConn = S.Run.PreAnimation:Connect(function()
					if state.unloaded or not state.posWalking or id ~= state.posWalkId then return end
					local h = F.getChar()
					if h and curDir.Magnitude > 0 then
						F.driveHumanoid(h, curDir)
					end
				end)
			end)
		end

		if state.posWalkMode == 5 then
			state.posHeartConn = S.Run.Heartbeat:Connect(function(dt)
				if state.unloaded or not state.posWalking or id ~= state.posWalkId then return end
				local h, r = F.getChar()
				if r and curDir.Magnitude > 0 then
					F.applyVelocityAssist(h, r, curDir, dt)
				end
			end)
		end

		state.posStepConn = S.Run.Stepped:Connect(function(_, dt)
			if state.unloaded or not state.posWalking or id ~= state.posWalkId then
				walkHandle.done = true
				F.stopPosWalk()
				return
			end
			local h, r = F.getChar()
			if not r then
				walkHandle.done = true
				F.stopPosWalk("Lost rig")
				return
			end

			local tgt, off
			while idx <= #pts do
				tgt = pts[idx]
				off = Vector3.new(tgt.pos.X - r.Position.X, 0, tgt.pos.Z - r.Position.Z)
				local tol = (idx == #pts) and 1.6 or 2.6
				if off.Magnitude <= tol then
					idx += 1
					stuckT, noMoveCount = 0, 0
				else
					break
				end
			end

			if idx > #pts then
				walkHandle.arrived = true
				walkHandle.done = true
				F.stopPosWalk("Arrived!")
				return
			end

			if tgt.jump then
				if h then h.Jump = true end
				if isKeyMode then F.tapPosJump(preferOS) end
				tgt.jump = false
			end

			curTgtPos = tgt.pos
			if off.Magnitude > 0.05 then
				curDir = off.Unit
				local movedOk = F.applyPosMove(h, r, curDir, curTgtPos, dt)
				if isKeyMode and not movedOk then
					walkHandle.done = true
					F.stopPosWalk("Keys unsupported")
					F.flashPosWalkBtn("Switch Method!", Color3.fromRGB(185, 55, 65), "Keys unsupported")
					return
				end

				if not isKeyMode then
					local dCopy, pCopy = curDir, curTgtPos
					task.defer(function()
						if state.unloaded or not state.posWalking or id ~= state.posWalkId then return end
						local hd, rd = F.getChar()
						if rd then F.applyPosMove(hd, rd, dCopy, pCopy, dt) end
					end)
				end
			else
				curDir = Vector3.zero
			end

			statusT += dt
			if statusT >= 0.25 then
				statusT = 0
				if noMoveCount < 2 then
					local rem = math.floor(Vector3.new(targetPos.X - r.Position.X, 0, targetPos.Z - r.Position.Z).Magnitude)
					UI.PosStatusLbl.Text = labelPrefix .. " (" .. rem .. "m)"
				end
			end

			stuckT += dt
			if stuckT >= 1.2 then
				local moved = (r.Position - lastPos).Magnitude
				if off.Magnitude > 5.0 and moved < 0.45 then
					noMoveCount += 1
					if h then h.Jump = true end
					if isKeyMode then F.tapPosJump(preferOS) end
					if noMoveCount >= 2 then
						UI.PosStatusLbl.Text = "Blocked? Switch Method"
					end
				else
					noMoveCount = 0
				end
				lastPos, stuckT = r.Position, 0
			end
		end)
	end)

	return walkHandle
end

----------------------------------------------------------------
-- ZONES ENGINE: 4-CORNER 2D POLYGON, VISUALS & FLOOR-CHANGE WATCHER
----------------------------------------------------------------
function F.getZoneCenter(corners)
	local sumX, sumY, sumZ = 0, 0, 0
	for i = 1, 4 do
		sumX += corners[i].X
		sumY += corners[i].Y
		sumZ += corners[i].Z
	end
	return Vector3.new(sumX * 0.25, sumY * 0.25, sumZ * 0.25)
end

-- Pure 2D (X, Z) ray-casting point-in-polygon check (ignores Y height)
function F.isPointInPolygon2D(px, pz, corners)
	local inside = false
	local j = #corners
	for i = 1, #corners do
		local xi, zi = corners[i].X, corners[i].Z
		local xj, zj = corners[j].X, corners[j].Z
		local intersect = ((zi > pz) ~= (zj > pz)) and (px < (xj - xi) * (pz - zi) / ((zj - zi) + 1e-9) + xi)
		if intersect then
			inside = not inside
		end
		j = i
	end
	return inside
end

function F.captureFloorSnapshot(corners)
	local center = F.getZoneCenter(corners)
	local origin = Vector3.new(center.X, center.Y + 4, center.Z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = {}
	if player.Character then excl[#excl + 1] = player.Character end
	if state.zoneVisualFolder then excl[#excl + 1] = state.zoneVisualFolder end
	params.FilterDescendantsInstances = excl

	local res = workspace:Raycast(origin, Vector3.new(0, -18, 0), params)
	if not res or not res.Instance then
		return { missing = true }
	end

	local part = res.Instance
	local childSig = {}
	for _, ch in ipairs(part:GetChildren()) do
		if ch:IsA("Decal") or ch:IsA("Texture") then
			childSig[#childSig + 1] = ch.ClassName .. ":" .. tostring(ch.Texture) .. ":" .. tostring(ch.Color3) .. ":" .. tostring(ch.Transparency)
		elseif ch:IsA("BasePart") then
			childSig[#childSig + 1] = "P:" .. tostring(ch.Color) .. ":" .. tostring(ch.Material.Name) .. ":" .. tostring(ch.Transparency)
		end
	end
	table.sort(childSig)

	return {
		missing = false,
		part = part,
		color = part.Color,
		material = part.Material,
		transparency = part.Transparency,
		sig = table.concat(childSig, "|")
	}
end

function F.hasFloorChanged(zone)
	if not zone.baseline then
		zone.baseline = F.captureFloorSnapshot(zone.corners)
		return false
	end
	local cur = F.captureFloorSnapshot(zone.corners)
	local base = zone.baseline
	if base.missing ~= cur.missing then return true end
	if cur.missing then return false end
	if base.part ~= cur.part then return true end
	if base.color ~= cur.color then return true end
	if base.material ~= cur.material then return true end
	if math.abs(base.transparency - cur.transparency) > 0.02 then return true end
	if base.sig ~= cur.sig then return true end
	return false
end

function F.ensureZoneVisualFolder()
	if state.zoneVisualFolder and state.zoneVisualFolder.Parent then
		return state.zoneVisualFolder
	end
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local folder = Instance.new("Folder")
	folder.Name = "CWBHub_ZoneVisuals"
	folder.Parent = cam
	state.zoneVisualFolder = folder
	return folder
end

function F.clearZoneVisuals()
	for i = 1, #state.zonePreviewParts do
		local p = state.zonePreviewParts[i]
		if p and p.Parent then pcall(function() p:Destroy() end) end
	end
	table.clear(state.zonePreviewParts)

	for _, group in pairs(state.zoneVisualParts) do
		for i = 1, #group do
			local p = group[i]
			if p and p.Parent then pcall(function() p:Destroy() end) end
		end
	end
	table.clear(state.zoneVisualParts)

	if state.zoneVisualFolder and state.zoneVisualFolder.Parent then
		pcall(function() state.zoneVisualFolder:Destroy() end)
	end
	state.zoneVisualFolder = nil
end

local function makeSegmentPart(parent, pA, pB, yOffset, color, trans)
	local a = Vector3.new(pA.X, pA.Y + yOffset, pA.Z)
	local b = Vector3.new(pB.X, pB.Y + yOffset, pB.Z)
	local mid = (a + b) * 0.5
	local flatDiff = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = math.max(0.2, flatDiff.Magnitude)

	local seg = Instance.new("Part")
	seg.Anchored = true
	seg.CanCollide = false
	seg.CanQuery = false
	seg.CanTouch = false
	seg.CastShadow = false
	seg.Material = Enum.Material.Neon
	seg.Color = color
	seg.Transparency = trans
	seg.Size = Vector3.new(0.22, 0.08, len)
	seg.CFrame = CFrame.lookAt(Vector3.new(mid.X, a.Y, mid.Z), Vector3.new(b.X, a.Y, b.Z))
	seg.Parent = parent
	return seg
end

local function makePinPart(parent, pt, yOffset, color)
	local pin = Instance.new("Part")
	pin.Anchored = true
	pin.CanCollide = false
	pin.CanQuery = false
	pin.CanTouch = false
	pin.CastShadow = false
	pin.Shape = Enum.PartType.Cylinder
	pin.Material = Enum.Material.Neon
	pin.Color = color
	pin.Transparency = 0.25
	pin.Size = Vector3.new(0.25, 0.9, 0.9)
	pin.CFrame = CFrame.new(pt.X, pt.Y + yOffset + 0.1, pt.Z) * CFrame.Angles(0, 0, math.rad(90))
	pin.Parent = parent
	return pin
end

function F.refreshZoneVisuals()
	for i = 1, #state.zonePreviewParts do
		local p = state.zonePreviewParts[i]
		if p and p.Parent then pcall(function() p:Destroy() end) end
	end
	table.clear(state.zonePreviewParts)

	for _, group in pairs(state.zoneVisualParts) do
		for i = 1, #group do
			local p = group[i]
			if p and p.Parent then pcall(function() p:Destroy() end) end
		end
	end
	table.clear(state.zoneVisualParts)

	if state.unloaded or not settings.zoneVisualsMaster then return end
	local folder = F.ensureZoneVisualFolder()
	if not folder then return end

	-- Draft 4-corner preview lines & pins (only when on Zones tab)
	if state.activeTab == "zones" then
		local placed = {}
		for i = 1, 4 do
			if state.zoneDraftCorners[i] then
				placed[#placed + 1] = state.zoneDraftCorners[i]
				state.zonePreviewParts[#state.zonePreviewParts + 1] = makePinPart(folder, state.zoneDraftCorners[i], 0.04, THEME.Accent2)
			end
		end
		if #placed >= 2 then
			for i = 1, #placed - 1 do
				state.zonePreviewParts[#state.zonePreviewParts + 1] = makeSegmentPart(folder, placed[i], placed[i + 1], 0.05, THEME.Accent2, 0.2)
			end
			if #placed == 4 then
				state.zonePreviewParts[#state.zonePreviewParts + 1] = makeSegmentPart(folder, placed[4], placed[1], 0.05, THEME.Accent2, 0.2)
			end
		end
	end

	-- Saved Zones outlines (tiny 0.02 stud per-index offset prevents z-fighting on layered zones)
	for idx, z in ipairs(state.zones) do
		if z.showVisual ~= false then
			local group = {}
			local col = z.active and THEME.GreenBright or THEME.Accent
			local yOff = 0.05 + ((idx - 1) * 0.02)
			for i = 1, 4 do
				local a = z.corners[i]
				local b = z.corners[(i % 4) + 1]
				group[#group + 1] = makeSegmentPart(folder, a, b, yOff, col, z.active and 0.15 or 0.35)
			end
			state.zoneVisualParts[z.id] = group
		end
	end
end

function F.findPosProfileByName(name)
	if not name or name == "" then return nil end
	for _, p in ipairs(state.posProfiles) do
		if p.name == name then return p end
	end
	return nil
end

function F.activateZone(zone)
	if state.unloaded or zone.active then return end
	zone.active = true
	F.debugLog("Zone ON: " .. zone.name)
	if settings.macroNotifications then
		F.showToast(string.format("<b>Zone</b>  •  Entered %s", zone.name), THEME.GreenBright, 2.0)
	end

	if zone.posName and zone.posName ~= "" then
		local posProf = F.findPosProfileByName(zone.posName)
		if posProf then
			F.startPosWalk(posProf.pos, posProf, { zoneId = zone.id })
		end
	end

	if zone.macroName and zone.macroName ~= "" then
		local mProf = state.profiles[zone.macroName]
		if mProf and not mProf.running and F.toggleProfile then
			F.toggleProfile(zone.macroName, { zoneId = zone.id })
		end
	end

	F.refreshZoneVisuals()
	if F.renderZonesList then F.renderZonesList() end
end

function F.deactivateZone(zone)
	if not zone.active then return end
	zone.active = false
	F.debugLog("Zone OFF: " .. zone.name .. (zone.allowFinish and " (finish)" or " (stop)"))

	if zone.allowFinish then
		if zone.macroName and zone.macroName ~= "" then
			local mProf = state.profiles[zone.macroName]
			if mProf and mProf.running then
				if mProf.mode == "loop" then
					mProf.stopAfterCycle = true
				end
			end
		end
	else
		if state.posWalking and state.posActiveZoneId == zone.id then
			F.stopPosWalk("Exited zone")
		end
		if zone.macroName and zone.macroName ~= "" then
			local mProf = state.profiles[zone.macroName]
			if mProf and mProf.running and (not mProf.ownerZoneId or mProf.ownerZoneId == zone.id) then
				mProf.running = false
				mProf.stopAfterCycle = false
				mProf.runId = (mProf.runId or 0) + 1
				if F.refreshProfileList then F.refreshProfileList() end
				if F.updateStatusIndicator then F.updateStatusIndicator() end
			end
		end
	end

	F.refreshZoneVisuals()
	if F.renderZonesList then F.renderZonesList() end
end

function F.stepZonesWatcher()
	if state.unloaded or not state.authenticated then return end
	local _, r = F.getChar()
	local px = r and r.Position.X or nil
	local pz = r and r.Position.Z or nil

	for _, z in ipairs(state.zones) do
		if not z.armed then
			if z.active then F.deactivateZone(z) end
		else
			local inZone = (px ~= nil and pz ~= nil) and F.isPointInPolygon2D(px, pz, z.corners) or false
			local mode = z.triggerMode or "enter"
			local shouldBeActive = false

			if mode == "enter" then
				shouldBeActive = inZone
			elseif mode == "floor_inside" then
				shouldBeActive = inZone and F.hasFloorChanged(z)
			elseif mode == "floor_anywhere" then
				shouldBeActive = F.hasFloorChanged(z)
			end

			if shouldBeActive and not z.active then
				F.activateZone(z)
			elseif (not shouldBeActive) and z.active then
				F.deactivateZone(z)
			end
		end
	end
end
-- ============================================================================
-- PART 4 OF 4: Layered Macro Engine, Zones UI, Controllers, Listeners & Startup
-- ============================================================================

----------------------------------------------------------------
-- LAYERED MACRO ENGINE (Sequential/Parallel + Before/During/After POS)
----------------------------------------------------------------
function F.stopAllMacros()
	local stopped = false
	for _, data in pairs(state.profiles) do
		if data.running then
			data.running = false
			data.stopAfterCycle = false
			data.ownerZoneId = nil
			data.runId = (data.runId or 0) + 1
			stopped = true
		end
	end
	if stopped and not state.unloaded then
		UI.StatusLabel.Text = "Stopped all macros"
		F.debugLog("Stopped all running macros")
		if settings.macroNotifications then
			F.showToast("<b>All Macros</b>  •  Stopped", THEME.Red, 2.0)
		end
		F.refreshProfileList()
		F.updateStatusIndicator()
	end
end

function F.ensureProfileLayers(profile)
	if type(profile.layers) == "table" and #profile.layers > 0 then
		return profile.layers
	end
	profile.layers = {}
	if profile.events and #profile.events > 0 then
		profile.layers[1] = {
			kind = "record",
			enabled = true,
			parallel = false,
			events = profile.events
		}
	end
	return profile.layers
end

function F.toggleProfile(name, opts)
	if state.unloaded then return end
	local profile = state.profiles[name]
	if not profile then return end
	local layers = F.ensureProfileLayers(profile)
	if #layers == 0 then return end

	if profile.running then
		profile.running = false
		profile.stopAfterCycle = false
		profile.ownerZoneId = nil
		profile.runId = (profile.runId or 0) + 1
		UI.StatusLabel.Text = "Stopped  •  " .. name
		F.debugLog("Macro OFF: " .. name)
		if settings.macroNotifications then
			F.showToast(string.format("<b>%s</b>  •  Macro OFF", name), THEME.Red, 2.0)
		end
		F.refreshProfileList()
		F.updateStatusIndicator()
		return
	end

	profile.running = true
	profile.stopAfterCycle = false
	profile.ownerZoneId = (opts and opts.zoneId) or nil
	profile.runId = (profile.runId or 0) + 1
	local curRunId = profile.runId
	local mode = profile.mode or "loop"
	local repeatCount = math.max(1, math.floor(tonumber(profile.repeatCount) or 1))

	F.debugLog(string.format("Macro ON: %s (%s, %d layers)", name, mode, #layers))
	if settings.macroNotifications then
		F.showToast(string.format("<b>%s</b>  •  Macro ON (%s)", name, mode), THEME.Green, 2.0)
	end

	F.refreshProfileList()
	F.updateStatusIndicator()

	local heldKeys, heldMouse = {}, {}

	local function releaseStuck()
		local vim = F.getVIM()
		if vim then
			for kc in pairs(heldKeys) do
				pcall(function() vim:SendKeyEvent(false, kc, false, game) end)
			end
			for btn, coords in pairs(heldMouse) do
				pcall(function() vim:SendMouseButtonEvent(coords.x, coords.y + 36, btn, false, game, 1) end)
			end
		end
		table.clear(heldKeys)
		table.clear(heldMouse)
	end

	local function isAlive()
		return profile.running and profile.runId == curRunId and not state.unloaded
	end

	local function waitCancel(sec)
		if sec <= 0 then return isAlive() end
		if sec <= 0.05 then
			task.wait(sec)
			return isAlive()
		end
		local deadline = tick() + sec
		while tick() < deadline do
			if not isAlive() then return false end
			local rem = deadline - tick()
			if rem > 0 then task.wait(math.min(0.05, rem)) end
		end
		return isAlive()
	end

	local function getLoopWaitMs()
		if profile.waitEnabled then
			return math.clamp(math.floor(tonumber(profile.waitMs) or 0), 0, 600000)
		end
		return math.clamp(math.floor(tonumber(settings.loopDelayMs) or 50), 10, 60000)
	end

	local function runEventList(events)
		local vim = F.getVIM()
		if not vim or not events then return false end
		for _, ev in ipairs(events) do
			if not isAlive() then return false end
			if ev.delay and ev.delay > 0 then
				if not waitCancel(ev.delay) then return false end
			end
			if not isAlive() then return false end

			if ev.type == "Key" and ev.keyCode then
				pcall(function() vim:SendKeyEvent(ev.isDown, ev.keyCode, false, game) end)
				heldKeys[ev.keyCode] = ev.isDown or nil
			elseif ev.type == "Mouse" then
				pcall(function() vim:SendMouseButtonEvent(ev.x, ev.y + 36, ev.button, ev.isDown, game, 1) end)
				heldMouse[ev.button] = ev.isDown and { x = ev.x, y = ev.y } or nil
			end
		end
		return true
	end

	local function executeLayer(layer)
		if not isAlive() or layer.enabled == false then return true end
		local kind = layer.kind or "record"

		if kind == "wait" then
			local ms = math.clamp(math.floor(tonumber(layer.waitMs) or 250), 0, 600000)
			if ms > 0 then
				UI.StatusLabel.Text = string.format("Wait %dms  •  %s", ms, name)
				return waitCancel(ms / 1000)
			end
			return true
		end

		if kind == "pos" then
			local posProf = F.findPosProfileByName(layer.posName)
			if not posProf then return true end
			local timing = layer.timing or "after"
			local recEvents = profile.events

			if timing == "before" then
				if recEvents and #recEvents > 0 then
					if not runEventList(recEvents) then return false end
				end
				local wh = F.startPosWalk(posProf.pos, posProf, { zoneId = profile.ownerZoneId })
				if not wh then return true end
				while isAlive() and state.posWalking and state.posActiveProfile == posProf and not wh.done do
					task.wait(0.05)
				end
				return isAlive()
			elseif timing == "during" then
				local wh = F.startPosWalk(posProf.pos, posProf, { zoneId = profile.ownerZoneId })
				if recEvents and #recEvents > 0 then
					while isAlive() and state.posWalking and state.posActiveProfile == posProf and not wh.done do
						if not runEventList(recEvents) then return false end
					end
				else
					while isAlive() and state.posWalking and state.posActiveProfile == posProf and not wh.done do
						task.wait(0.05)
					end
				end
				return isAlive()
			else -- "after"
				local wh = F.startPosWalk(posProf.pos, posProf, { zoneId = profile.ownerZoneId })
				if wh then
					while isAlive() and state.posWalking and state.posActiveProfile == posProf and not wh.done do
						task.wait(0.05)
					end
				end
				if not isAlive() then return false end
				if recEvents and #recEvents > 0 then
					return runEventList(recEvents)
				end
				return true
			end
		end

		-- kind == "record"
		local evs = layer.events
		if (not evs or #evs == 0) and profile.events then
			evs = profile.events
		end
		return runEventList(evs)
	end

	local function playOnce()
		local activeThreads = {}
		local function trackThread(fn)
			local doneFlag = { finished = false }
			activeThreads[#activeThreads + 1] = doneFlag
			task.spawn(function()
				pcall(fn)
				doneFlag.finished = true
			end)
			return doneFlag
		end

		for idx, layer in ipairs(layers) do
			if not isAlive() then break end
			if layer.enabled ~= false then
				if idx > 1 and layer.parallel == true then
					trackThread(function() executeLayer(layer) end)
				else
					if not executeLayer(layer) then return false end
				end
			end
		end

		for _, tInfo in ipairs(activeThreads) do
			while isAlive() and not tInfo.finished do
				task.wait(0.04)
			end
		end
		return isAlive()
	end

	task.spawn(function()
		if mode == "loop" then
			while isAlive() do
				UI.StatusLabel.Text = "Looping  •  " .. name
				if not playOnce() then break end
				if profile.stopAfterCycle then break end
				local wMs = getLoopWaitMs()
				if profile.waitEnabled and wMs > 0 then
					UI.StatusLabel.Text = string.format("Waiting %dms  •  %s", wMs, name)
				end
				if not waitCancel(wMs / 1000) then break end
			end
		elseif mode == "amount" then
			for i = 1, repeatCount do
				if not isAlive() then break end
				UI.StatusLabel.Text = string.format("Running  •  %s (%d/%d)", name, i, repeatCount)
				if not playOnce() then break end
				if i < repeatCount then
					local wMs = getLoopWaitMs()
					if profile.waitEnabled and wMs > 0 then
						UI.StatusLabel.Text = string.format("Waiting %dms  •  %s (%d/%d)", wMs, name, i, repeatCount)
					end
					if not waitCancel(wMs / 1000) then break end
				end
			end
		elseif mode == "single" then
			UI.StatusLabel.Text = "Single Tap  •  " .. name
			playOnce()
		end

		releaseStuck()

		if profile.runId == curRunId then
			profile.running = false
			profile.stopAfterCycle = false
			profile.ownerZoneId = nil
			if not state.unloaded then
				UI.StatusLabel.Text = "Idle  •  " .. name .. " finished"
				F.debugLog("Macro finished: " .. name)
				if settings.macroNotifications and mode ~= "single" then
					F.showToast(string.format("<b>%s</b>  •  Macro OFF (Finished)", name), THEME.Orange, 2.0)
				end
				F.refreshProfileList()
				F.updateStatusIndicator()
			end
		end
	end)
end

-- Manual-Position Macro Profiles List with Expandable TG Macro-Style Layers
function F.refreshProfileList()
	if state.unloaded or not UI.ProfileScroll or not UI.ProfileScroll.Parent then return end
	for _, child in ipairs(UI.ProfileScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end

	local count, yCursor = 0, 2
	for name, data in pairs(state.profiles) do
		count += 1
		local layers = F.ensureProfileLayers(data)
		local mode = data.mode or "loop"
		local repeatCount = data.repeatCount or 3
		local hasWaitRow = (mode == "loop" or mode == "amount")
		local waitEnabled = (data.waitEnabled == true)
		local waitMs = math.clamp(math.floor(tonumber(data.waitMs) or 500), 0, 600000)
		local rebinding = (state.bindingTarget == "profile" and state.bindingProfileName == name)
		local isExpanded = (state.expandedMacroName == name)

		local baseH = hasWaitRow and 126 or 96
		local layerDrawerH = 0
		if isExpanded then
			layerDrawerH = 30 + (#layers * 28) + 28
		end
		local cardH = baseH + layerDrawerH

		local card = Instance.new("Frame", UI.ProfileScroll)
		card.Position = UDim2.new(0, 0, 0, yCursor)
		card.Size = UDim2.new(1, -6, 0, cardH)
		card.BackgroundColor3 = data.running and THEME.RowActive or THEME.Row
		card.BorderSizePixel = 0
		card.ClipsDescendants = true
		F.addCorner(card, UDim.new(0, 14))

		local accentBar = Instance.new("Frame", card)
		accentBar.Position = UDim2.new(0, 0, 0, 10)
		accentBar.Size = UDim2.new(0, 3, 1, -20)
		accentBar.BackgroundColor3 = data.running and THEME.Green or THEME.Accent
		accentBar.BackgroundTransparency = data.running and 0 or 0.15
		accentBar.BorderSizePixel = 0
		F.addCorner(accentBar, UDim.new(1, 0))

		local label = Instance.new("TextLabel", card)
		label.Position = UDim2.new(0, 12, 0, 7)
		label.Size = UDim2.new(1, -162, 0, 22)
		label.BackgroundTransparency = 1
		label.Text = name
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = THEME.Text
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.TextTruncate = Enum.TextTruncate.AtEnd

		local bindBtn = F.makePillButton(card, rebinding and "..." or data.key.Name, UDim2.new(1, -146, 0, 7), UDim2.new(0, 62, 0, 22), rebinding and THEME.Orange or THEME.Surface)
		bindBtn.TextSize = 10
		bindBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindBtn.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			F.resetBindButtonVisuals()
			state.bindingTarget = "profile"
			state.bindingProfileName = name
			UI.StatusLabel.Text = "Press a key to rebind '" .. name .. "' (Esc cancels)"
			F.refreshProfileList()
		end)

		local runBtn = F.makePillButton(card, data.running and "Stop" or "Run", UDim2.new(1, -80, 0, 7), UDim2.new(0, 48, 0, 22), data.running and THEME.Orange or THEME.Green)
		runBtn.TextSize = 11
		runBtn.MouseButton1Click:Connect(function() F.toggleProfile(name) end)

		local delBtn = F.makePillButton(card, "×", UDim2.new(1, -28, 0, 7), UDim2.new(0, 22, 0, 22), THEME.Red)
		delBtn.TextSize = 14
		delBtn.MouseButton1Click:Connect(function()
			if state.bindingProfileName == name then
				state.bindingTarget = nil
				state.bindingProfileName = nil
			end
			if state.expandedMacroName == name then
				state.expandedMacroName = nil
			end
			data.running = false
			data.runId = (data.runId or 0) + 1
			state.profiles[name] = nil
			F.saveProfilesToDisk()
			F.refreshProfileList()
			F.updateStatusIndicator()
		end)

		for _, mSpec in ipairs({ { "Loop", "loop", 12, 46 }, { "Amount", "amount", 62, 58 }, { "Single Tap", "single", 124, 68 } }) do
			local isSel = (mode == mSpec[2])
			local mBtn = F.makePillButton(card, mSpec[1], UDim2.new(0, mSpec[3], 0, 35), UDim2.new(0, mSpec[4], 0, 22), isSel and THEME.Accent or THEME.PillIdle)
			mBtn.TextSize = 10
			mBtn.TextColor3 = isSel and THEME.AccentText or THEME.SubText
			mBtn.MouseButton1Click:Connect(function()
				data.mode = mSpec[2]
				F.saveProfilesToDisk()
				F.refreshProfileList()
			end)
		end

		if mode == "amount" then
			local qtyBox = Instance.new("TextBox", card)
			qtyBox.Position = UDim2.new(1, -60, 0, 35)
			qtyBox.Size = UDim2.new(0, 52, 0, 22)
			qtyBox.BackgroundColor3 = THEME.Surface
			qtyBox.Text = tostring(repeatCount)
			qtyBox.PlaceholderText = "Qty"
			qtyBox.TextColor3 = THEME.Text
			qtyBox.Font = Enum.Font.GothamBold
			qtyBox.TextSize = 11
			qtyBox.BorderSizePixel = 0
			F.addCorner(qtyBox, UDim.new(1, 0))
			qtyBox.FocusLost:Connect(function()
				local num = tonumber(qtyBox.Text)
				data.repeatCount = num and math.clamp(math.floor(num), 1, 9999) or (data.repeatCount or 3)
				qtyBox.Text = tostring(data.repeatCount)
				F.saveProfilesToDisk()
			end)
		end

		local nextY = 63
		if hasWaitRow then
			local wBtn = F.makePillButton(card, waitEnabled and "Wait: ON" or "Wait: OFF", UDim2.new(0, 12, 0, nextY), UDim2.new(0, 74, 0, 22), waitEnabled and THEME.Accent or THEME.PillIdle)
			wBtn.TextSize = 10
			wBtn.TextColor3 = waitEnabled and THEME.AccentText or THEME.SubText
			wBtn.MouseButton1Click:Connect(function()
				data.waitEnabled = not (data.waitEnabled == true)
				if not tonumber(data.waitMs) then data.waitMs = 500 end
				F.saveProfilesToDisk()
				F.refreshProfileList()
			end)

			if waitEnabled then
				local wBox = Instance.new("TextBox", card)
				wBox.Position = UDim2.new(0, 92, 0, nextY)
				wBox.Size = UDim2.new(0, 72, 0, 22)
				wBox.BackgroundColor3 = THEME.Surface
				wBox.Text = tostring(waitMs)
				wBox.PlaceholderText = "ms"
				wBox.TextColor3 = THEME.Text
				wBox.Font = Enum.Font.GothamBold
				wBox.TextSize = 11
				wBox.BorderSizePixel = 0
				F.addCorner(wBox, UDim.new(1, 0))
				wBox.FocusLost:Connect(function()
					local num = tonumber(wBox.Text)
					data.waitMs = num and math.clamp(math.floor(num), 0, 600000) or (data.waitMs or 500)
					wBox.Text = tostring(data.waitMs)
					F.saveProfilesToDisk()
				end)
			else
				local hint = Instance.new("TextLabel", card)
				hint.Position = UDim2.new(0, 94, 0, nextY)
				hint.Size = UDim2.new(1, -102, 0, 22)
				hint.BackgroundTransparency = 1
				hint.Text = "Default delay (" .. tostring(settings.loopDelayMs) .. "ms)"
				hint.TextXAlignment = Enum.TextXAlignment.Left
				hint.TextColor3 = THEME.SubText
				hint.TextTransparency = 0.25
				hint.Font = Enum.Font.Gotham
				hint.TextSize = 10
				hint.TextTruncate = Enum.TextTruncate.AtEnd
			end
			nextY += 28
		end

		-- Layers Drawer Toggle Row
		local layToggle = F.makePillButton(
			card,
			(isExpanded and "▾ Layers (" or "▸ Layers (") .. tostring(#layers) .. ")",
			UDim2.new(0, 12, 0, nextY),
			UDim2.new(1, -24, 0, 22),
			isExpanded and THEME.Surface or THEME.PillIdle
		)
		layToggle.TextSize = 10
		layToggle.TextColor3 = THEME.Text
		layToggle.MouseButton1Click:Connect(function()
			state.expandedMacroName = (state.expandedMacroName == name) and nil or name
			F.refreshProfileList()
		end)

		if isExpanded then
			local ly = nextY + 26
			for lIdx, layer in ipairs(layers) do
				local lRow = Instance.new("Frame", card)
				lRow.Position = UDim2.new(0, 14, 0, ly)
				lRow.Size = UDim2.new(1, -28, 0, 24)
				lRow.BackgroundColor3 = THEME.Surface
				lRow.BorderSizePixel = 0
				F.addCorner(lRow, UDim.new(0, 8))

				local pModeBtn = F.makePillButton(
					lRow,
					(lIdx == 1) and "SEQ" or (layer.parallel and "PAR" or "SEQ"),
					UDim2.new(0, 4, 0.5, -9),
					UDim2.new(0, 34, 0, 18),
					(lIdx > 1 and layer.parallel) and THEME.Accent2 or THEME.PillIdle
				)
				pModeBtn.TextSize = 9
				pModeBtn.MouseButton1Click:Connect(function()
					if lIdx == 1 then return end
					layer.parallel = not (layer.parallel == true)
					F.saveProfilesToDisk()
					F.refreshProfileList()
				end)

				local lText = ""
				if layer.kind == "pos" then
					local tLabel = CFG.POS_TIMING_LABELS[layer.timing or "after"] or "After Walk"
					lText = string.format("POS: %s (%s)", tostring(layer.posName or "None"), tLabel)
				elseif layer.kind == "wait" then
					lText = string.format("Wait: %dms", tonumber(layer.waitMs) or 250)
				else
					lText = string.format("Record (%d ev)", #(layer.events or data.events or {}))
				end

				local infoLbl = Instance.new("TextLabel", lRow)
				infoLbl.Position = UDim2.new(0, 42, 0, 0)
				infoLbl.Size = UDim2.new(1, -138, 1, 0)
				infoLbl.BackgroundTransparency = 1
				infoLbl.Text = lText
				infoLbl.TextXAlignment = Enum.TextXAlignment.Left
				infoLbl.TextColor3 = (layer.enabled ~= false) and THEME.Text or THEME.SubText
				infoLbl.Font = Enum.Font.GothamMedium
				infoLbl.TextSize = 10
				infoLbl.TextTruncate = Enum.TextTruncate.AtEnd

				if layer.kind == "pos" then
					local cyclePosBtn = F.makePillButton(lRow, "Spot", UDim2.new(1, -94, 0.5, -9), UDim2.new(0, 32, 0, 18), THEME.PillIdle)
					cyclePosBtn.TextSize = 9
					cyclePosBtn.MouseButton1Click:Connect(function()
						if #state.posProfiles == 0 then return end
						local curIdx = 0
						for i, p in ipairs(state.posProfiles) do
							if p.name == layer.posName then curIdx = i break end
						end
						layer.posName = state.posProfiles[(curIdx % #state.posProfiles) + 1].name
						F.saveProfilesToDisk()
						F.refreshProfileList()
					end)

					local cycleTimeBtn = F.makePillButton(lRow, "When", UDim2.new(1, -60, 0.5, -9), UDim2.new(0, 36, 0, 18), THEME.PillIdle)
					cycleTimeBtn.TextSize = 9
					cycleTimeBtn.MouseButton1Click:Connect(function()
						local curT = layer.timing or "after"
						local idxT = table.find(CFG.POS_TIMINGS, curT) or 1
						layer.timing = CFG.POS_TIMINGS[(idxT % #CFG.POS_TIMINGS) + 1]
						F.saveProfilesToDisk()
						F.refreshProfileList()
					end)
				end

				local lDel = F.makePillButton(lRow, "×", UDim2.new(1, -22, 0.5, -9), UDim2.new(0, 18, 0, 18), THEME.Red)
				lDel.TextSize = 11
				lDel.MouseButton1Click:Connect(function()
					table.remove(layers, lIdx)
					F.saveProfilesToDisk()
					F.refreshProfileList()
				end)

				ly += 28
			end

			local addPosLayerBtn = F.makePillButton(card, "+ POS Walk", UDim2.new(0, 14, 0, ly), UDim2.new(0.33, -6, 0, 22), THEME.PillIdle)
			addPosLayerBtn.TextSize = 9
			addPosLayerBtn.MouseButton1Click:Connect(function()
				local firstPos = state.posProfiles[1] and state.posProfiles[1].name or "None"
				layers[#layers + 1] = {
					kind = "pos",
					enabled = true,
					parallel = false,
					posName = firstPos,
					timing = "after"
				}
				F.saveProfilesToDisk()
				F.refreshProfileList()
			end)

			local addWaitLayerBtn = F.makePillButton(card, "+ Wait", UDim2.new(0.33, 2, 0, ly), UDim2.new(0.33, -6, 0, 22), THEME.PillIdle)
			addWaitLayerBtn.TextSize = 9
			addWaitLayerBtn.MouseButton1Click:Connect(function()
				layers[#layers + 1] = {
					kind = "wait",
					enabled = true,
					parallel = false,
					waitMs = 250
				}
				F.saveProfilesToDisk()
				F.refreshProfileList()
			end)

			local addRecLayerBtn = F.makePillButton(card, "+ Rec Copy", UDim2.new(0.66, 2, 0, ly), UDim2.new(0.34, -16, 0, 22), THEME.PillIdle)
			addRecLayerBtn.TextSize = 9
			addRecLayerBtn.MouseButton1Click:Connect(function()
				local src = (#state.pendingEvents > 0) and state.pendingEvents or (data.events or {})
				layers[#layers + 1] = {
					kind = "record",
					enabled = true,
					parallel = false,
					events = deserializeEvents(serializeEvents(src))
				}
				F.saveProfilesToDisk()
				F.refreshProfileList()
			end)
		end

		yCursor += cardH + 8
	end

	if count == 0 then
		local emptyLbl = Instance.new("TextLabel", UI.ProfileScroll)
		emptyLbl.Position = UDim2.new(0, 0, 0, 8)
		emptyLbl.Size = UDim2.new(1, -6, 0, 54)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No saved profiles yet.\nRecord a macro above and click Save Profile."
		emptyLbl.TextColor3 = THEME.SubText
		emptyLbl.TextTransparency = 0.25
		emptyLbl.Font = Enum.Font.GothamMedium
		emptyLbl.TextSize = 11
		emptyLbl.TextWrapped = true
		yCursor = 66
	end

	UI.ProfileScroll.CanvasSize = UDim2.new(0, 0, 0, yCursor + 4)
end

----------------------------------------------------------------
-- POS & ZONES LIST RENDERERS
----------------------------------------------------------------
function F.clearPosRows()
	for i = 1, #state.posRowConns do
		local c = state.posRowConns[i]
		pcall(function() c:Disconnect() end)
	end
	table.clear(state.posRowConns)
	if UI.PosList and UI.PosList.Parent then
		for _, ch in ipairs(UI.PosList:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
	end
end

function F.renderPosProfiles()
	if state.unloaded or not UI.PosList or not UI.PosList.Parent then return end
	F.clearPosRows()
	UI.PosEmptyLbl.Visible = (#state.posProfiles == 0)

	for i, p in ipairs(state.posProfiles) do
		local isB = (state.posBindTarget == p)
		local row = Instance.new("Frame", UI.PosList)
		row.Position = UDim2.new(0, 2, 0, 4 + (i - 1) * 42)
		row.Size = UDim2.new(1, -6, 0, 36)
		row.BackgroundColor3 = THEME.Row
		row.BorderSizePixel = 0
		F.addCorner(row, UDim.new(0, 8))

		local nLbl = Instance.new("TextLabel", row)
		nLbl.Position = UDim2.new(0, 8, 0, 3)
		nLbl.Size = UDim2.new(1, -138, 0, 15)
		nLbl.BackgroundTransparency = 1
		nLbl.Text = p.name
		nLbl.TextColor3 = THEME.Text
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 11
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local cLbl = Instance.new("TextLabel", row)
		cLbl.Position = UDim2.new(0, 8, 0, 19)
		cLbl.Size = UDim2.new(1, -138, 0, 13)
		cLbl.BackgroundTransparency = 1
		cLbl.Text = p.text
		cLbl.TextColor3 = THEME.SubText
		cLbl.Font = Enum.Font.Code
		cLbl.TextSize = 10
		cLbl.TextXAlignment = Enum.TextXAlignment.Left
		cLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local kBtn = F.makePillButton(
			row,
			isB and "..." or F.keyLabel(p.key),
			UDim2.new(1, -128, 0.5, -11),
			UDim2.new(0, 36, 0, 22),
			(isB or p.key) and THEME.Accent or THEME.PillIdle
		)
		kBtn.TextSize = 10
		kBtn.TextColor3 = (isB or p.key) and THEME.AccentText or THEME.Text

		local wBtn = F.makePillButton(row, "Walk", UDim2.new(1, -88, 0.5, -11), UDim2.new(0, 36, 0, 22), THEME.Green)
		wBtn.TextSize = 10

		local lBtn = F.makePillButton(row, "←", UDim2.new(1, -48, 0.5, -11), UDim2.new(0, 21, 0, 22), THEME.PillIdle)
		lBtn.TextSize = 11

		local dBtn = F.makePillButton(row, "×", UDim2.new(1, -24, 0.5, -11), UDim2.new(0, 21, 0, 22), THEME.Red)
		dBtn.TextSize = 13

		state.posRowConns[#state.posRowConns + 1] = kBtn.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			F.resetBindButtonVisuals()
			state.posBindTarget = (state.posBindTarget == p) and nil or p
			UI.PosStatusLbl.Text = state.posBindTarget and "Press key (Esc/Backspace clears)" or "Cancelled"
			F.renderPosProfiles()
		end)
		state.posRowConns[#state.posRowConns + 1] = wBtn.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			UI.PosTargetBox.Text = p.text
			F.startPosWalk(p.pos, p)
		end)
		state.posRowConns[#state.posRowConns + 1] = lBtn.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			UI.PosTargetBox.Text = p.text
		end)
		state.posRowConns[#state.posRowConns + 1] = dBtn.MouseButton1Click:Connect(function()
			if state.unloaded then return end
			if state.posBindTarget == p then state.posBindTarget = nil end
			if state.posActiveProfile == p then F.stopPosWalk("Deleted") end
			local posIdx = table.find(state.posProfiles, p)
			if posIdx then table.remove(state.posProfiles, posIdx) end
			F.savePosProfilesToDisk()
			F.renderPosProfiles()
		end)
	end

	UI.PosList.CanvasSize = UDim2.new(0, 0, 0, math.max(0, 8 + #state.posProfiles * 42))
end

function F.refreshZoneCreatorUI()
	if not UI.ZoneSaveBtn then return end
	local placedCount = 0
	for i = 1, 4 do
		local c = state.zoneDraftCorners[i]
		local btn = UI.zoneCornerBtns[i]
		if btn then
			if c then
				placedCount += 1
				btn.Text = "C" .. tostring(i) .. " ✓"
				btn.BackgroundColor3 = THEME.Accent
				btn.TextColor3 = THEME.AccentText
			else
				btn.Text = "Set C" .. tostring(i)
				btn.BackgroundColor3 = THEME.Card
				btn.TextColor3 = THEME.Text
			end
		end
	end
	UI.ZoneMacroLinkBtn.Text = "Macro: " .. (state.zoneDraftMacro or "None")
	UI.ZonePosLinkBtn.Text = "POS: " .. (state.zoneDraftPos or "None")
	UI.ZoneMasterVisBtn.Text = settings.zoneVisualsMaster and "Visuals: ON" or "Visuals: OFF"
	UI.ZoneMasterVisBtn.BackgroundColor3 = settings.zoneVisualsMaster and THEME.Accent or THEME.PillIdle
	UI.ZoneMasterVisBtn.TextColor3 = settings.zoneVisualsMaster and THEME.AccentText or THEME.SubText
	UI.ZoneSaveBtn.Text = string.format("+ Save Zone (%d/4 Corners)", placedCount)
	F.refreshZoneVisuals()
end

function F.renderZonesList()
	if state.unloaded or not UI.ZoneListScroll or not UI.ZoneListScroll.Parent then return end
	for _, ch in ipairs(UI.ZoneListScroll:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
	end

	local yCursor = 2
	for idx, z in ipairs(state.zones) do
		local cardH = 66
		local card = Instance.new("Frame", UI.ZoneListScroll)
		card.Position = UDim2.new(0, 0, 0, yCursor)
		card.Size = UDim2.new(1, -6, 0, cardH)
		card.BackgroundColor3 = z.active and THEME.RowActive or THEME.Row
		card.BorderSizePixel = 0
		F.addCorner(card, UDim.new(0, 12))

		local titleLbl = Instance.new("TextLabel", card)
		titleLbl.Position = UDim2.new(0, 10, 0, 5)
		titleLbl.Size = UDim2.new(1, -150, 0, 18)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = string.format("#%d %s", idx, z.name)
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = z.active and THEME.GreenBright or THEME.Text
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextSize = 11
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local walkCenterBtn = F.makePillButton(card, "Walk", UDim2.new(1, -138, 0, 5), UDim2.new(0, 42, 0, 20), THEME.Green)
		walkCenterBtn.TextSize = 9
		walkCenterBtn.MouseButton1Click:Connect(function()
			F.startPosWalk(F.getZoneCenter(z.corners), { name = z.name })
		end)

		local armBtn = F.makePillButton(card, z.armed and "Armed" or "Off", UDim2.new(1, -92, 0, 5), UDim2.new(0, 62, 0, 20), z.armed and THEME.Accent or THEME.PillIdle)
		armBtn.TextSize = 9
		armBtn.TextColor3 = z.armed and THEME.AccentText or THEME.SubText
		armBtn.MouseButton1Click:Connect(function()
			z.armed = not z.armed
			if z.armed then
				z.baseline = F.captureFloorSnapshot(z.corners)
			else
				F.deactivateZone(z)
			end
			F.saveZonesToDisk()
			F.renderZonesList()
		end)

		local delZBtn = F.makePillButton(card, "×", UDim2.new(1, -26, 0, 5), UDim2.new(0, 20, 0, 20), THEME.Red)
		delZBtn.TextSize = 12
		delZBtn.MouseButton1Click:Connect(function()
			F.deactivateZone(z)
			table.remove(state.zones, idx)
			F.saveZonesToDisk()
			F.refreshZoneVisuals()
			F.renderZonesList()
		end)

		local trigLbl = CFG.ZONE_TRIGGER_LABELS[z.triggerMode or "enter"] or "On Enter"
		local trigBtn = F.makePillButton(card, trigLbl, UDim2.new(0, 10, 0, 32), UDim2.new(0, 74, 0, 22), THEME.PillIdle)
		trigBtn.TextSize = 9
		trigBtn.MouseButton1Click:Connect(function()
			local curIdx = table.find(CFG.ZONE_TRIGGERS, z.triggerMode or "enter") or 1
			z.triggerMode = CFG.ZONE_TRIGGERS[(curIdx % #CFG.ZONE_TRIGGERS) + 1]
			if z.triggerMode ~= "enter" then
				z.baseline = F.captureFloorSnapshot(z.corners)
			end
			F.saveZonesToDisk()
			F.renderZonesList()
		end)

		local exitBtn = F.makePillButton(card, z.allowFinish and "Exit: Finish" or "Exit: Stop", UDim2.new(0, 88, 0, 32), UDim2.new(0, 76, 0, 22), THEME.PillIdle)
		exitBtn.TextSize = 9
		exitBtn.MouseButton1Click:Connect(function()
			z.allowFinish = not (z.allowFinish == true)
			F.saveZonesToDisk()
			F.renderZonesList()
		end)

		local visBtn = F.makePillButton(card, (z.showVisual ~= false) and "Vis: ON" or "Vis: OFF", UDim2.new(0, 168, 0, 32), UDim2.new(0, 58, 0, 22), (z.showVisual ~= false) and THEME.Card or THEME.PillIdle)
		visBtn.TextSize = 9
		visBtn.MouseButton1Click:Connect(function()
			z.showVisual = not (z.showVisual ~= false)
			F.saveZonesToDisk()
			F.refreshZoneVisuals()
			F.renderZonesList()
		end)

		local linkTag = Instance.new("TextLabel", card)
		linkTag.Position = UDim2.new(0, 232, 0, 32)
		linkTag.Size = UDim2.new(1, -240, 0, 22)
		linkTag.BackgroundTransparency = 1
		linkTag.Text = string.format("M:%s | P:%s", z.macroName or "-", z.posName or "-")
		linkTag.TextXAlignment = Enum.TextXAlignment.Left
		linkTag.TextColor3 = THEME.SubText
		linkTag.Font = Enum.Font.Code
		linkTag.TextSize = 9
		linkTag.TextTruncate = Enum.TextTruncate.AtEnd

		yCursor += cardH + 7
	end

	if #state.zones == 0 then
		local emptyLbl = Instance.new("TextLabel", UI.ZoneListScroll)
		emptyLbl.Position = UDim2.new(0, 0, 0, 8)
		emptyLbl.Size = UDim2.new(1, -6, 0, 48)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No zones saved yet.\nMark 4 corners (C1-C4), pick Macro and/or POS, and save."
		emptyLbl.TextColor3 = THEME.SubText
		emptyLbl.TextTransparency = 0.25
		emptyLbl.Font = Enum.Font.GothamMedium
		emptyLbl.TextSize = 11
		emptyLbl.TextWrapped = true
		yCursor = 60
	end

	UI.ZoneListScroll.CanvasSize = UDim2.new(0, 0, 0, yCursor + 4)
end

----------------------------------------------------------------
-- HUB LAYOUT, RENDER LOOP, THEME, NEWS & TAB CONTROLLERS
----------------------------------------------------------------
function F.updateTitleText()
	UI.Title.Text = string.format('Chicken Wing Burger <font color="%s">Hub</font>', F.colorToHex(THEME.Accent))
	UI.HeaderSubtitle.Text = CFG.TAB_TITLES[state.activeTab] or "Macros"
end

function F.updateResizeHandlesVisibility()
	for _, h in ipairs(UI.resizeHandles) do
		h.Visible = settings.windowResizeUnlocked
	end
	UI.ResizeGrip.Visible = settings.windowResizeUnlocked
end

function F.applyWindowLayout(animateResize)
	local isHoriz = (settings.windowOrientation == "horizontal")

	F.tweenProp(UI.VertBtn, { BackgroundColor3 = (not isHoriz) and THEME.Accent or THEME.PillIdle })
	UI.VertBtn.TextColor3 = (not isHoriz) and THEME.AccentText or THEME.SubText

	F.tweenProp(UI.HorizBtn, { BackgroundColor3 = isHoriz and THEME.Accent or THEME.PillIdle })
	UI.HorizBtn.TextColor3 = isHoriz and THEME.AccentText or THEME.SubText

	if isHoriz then
		UI.ControlsPanel.Position = UDim2.new(0, 14, 0, 12)
		UI.ControlsPanel.Size = UDim2.new(0.44, -18, 1, -22)
		UI.ProfilesPanel.Position = UDim2.new(0.44, 6, 0, 12)
		UI.ProfilesPanel.Size = UDim2.new(0.56, -20, 1, -22)

		UI.PosLeftCol.Position = UDim2.new(0, 14, 0, 12)
		UI.PosLeftCol.Size = UDim2.new(0, 228, 1, -24)
		UI.PosRightCol.Position = UDim2.new(0, 254, 0, 12)
		UI.PosRightCol.Size = UDim2.new(1, -268, 1, -24)

		UI.ZoneCreatorPanel.Position = UDim2.new(0, 14, 0, 12)
		UI.ZoneCreatorPanel.Size = UDim2.new(0, 236, 1, -24)
		UI.ZoneListPanel.Position = UDim2.new(0, 260, 0, 12)
		UI.ZoneListPanel.Size = UDim2.new(1, -274, 1, -24)
	else
		UI.ControlsPanel.Position = UDim2.new(0, 14, 0, 12)
		UI.ControlsPanel.Size = UDim2.new(1, -28, 0, 144)
		UI.ProfilesPanel.Position = UDim2.new(0, 14, 0, 162)
		UI.ProfilesPanel.Size = UDim2.new(1, -28, 1, -172)

		UI.PosLeftCol.Position = UDim2.new(0, 14, 0, 12)
		UI.PosLeftCol.Size = UDim2.new(1, -28, 0, 200)
		UI.PosRightCol.Position = UDim2.new(0, 14, 0, 220)
		UI.PosRightCol.Size = UDim2.new(1, -28, 1, -230)

		UI.ZoneCreatorPanel.Position = UDim2.new(0, 14, 0, 10)
		UI.ZoneCreatorPanel.Size = UDim2.new(1, -28, 0, 156)
		UI.ZoneListPanel.Position = UDim2.new(0, 14, 0, 172)
		UI.ZoneListPanel.Size = UDim2.new(1, -28, 1, -180)
	end

	if animateResize then
		local preset = CFG.PRESET_SIZES[settings.windowOrientation]
		settings.windowWidth = preset.X
		settings.windowHeight = preset.Y
		F.tweenProp(UI.MainFrame, { Size = UDim2.new(0, preset.X, 0, preset.Y) }, 0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		F.saveSettingsToDisk()
	end
end

function F.refreshDebugStats()
	if not UI.DebugStatsText then return end
	local totalProfs, runningProfs = 0, 0
	for _, p in pairs(state.profiles) do
		totalProfs += 1
		if p.running then runningProfs += 1 end
	end
	UI.DebugStatsText.Text = string.format(
		"Version: %s (Seen: %s)  |  FPS: %d\nMacros: %d (%d on) | POS: %d | Zones: %d (%s)\nFile API: %s | Size: %dx%d | FPS Opt: %s",
		CFG.CURRENT_VERSION,
		settings.lastSeenVersion ~= "" and settings.lastSeenVersion or "none",
		state.currentFps,
		totalProfs,
		runningProfs,
		#state.posProfiles,
		#state.zones,
		state.posWalking and "walking" or "idle",
		tostring(CFG.hasFileAPI),
		math.floor(UI.MainFrame.AbsoluteSize.X),
		math.floor(UI.MainFrame.AbsoluteSize.Y),
		tostring(settings.fpsOptimized)
	)
end

function F.updateRenderLoop()
	local needDebug = (state.activeTab == "debug" and settings.debugMenu)
	local shouldRun = (not state.unloaded) and state.authenticated and UI.MainFrame.Visible and ((not settings.fpsOptimized) or needDebug)
	if shouldRun and not state.renderConn then
		state.renderConn = S.Run.RenderStepped:Connect(function(dt)
			if state.unloaded or not UI.MainFrame.Visible then
				if state.renderConn then
					local c = state.renderConn; state.renderConn = nil
					pcall(function() c:Disconnect() end)
				end
				return
			end

			if state.activeTab == "debug" and settings.debugMenu then
				state.fpsAccum += dt
				state.fpsFrames += 1
				if state.fpsAccum >= 0.4 then
					state.currentFps = math.floor((state.fpsFrames / state.fpsAccum) + 0.5)
					state.fpsAccum = 0
					state.fpsFrames = 0
					F.refreshDebugStats()
				end
			end

			if settings.fpsOptimized then return end

			if settings.glowingBorder or settings.uiBloom then
				state.borderAngle = (state.borderAngle + dt * 34) % 360
				if settings.glowingBorder then
					UI.BorderGradient.Rotation = state.borderAngle
				end
				if settings.uiBloom then
					for _, grad in ipairs(UI.bloomGradients) do
						grad.Rotation = state.borderAngle
					end
				end
			end

			local anyActive = state.isRecording or state.posWalking
			if not anyActive then
				for _, data in pairs(state.profiles) do
					if data.running then anyActive = true break end
				end
			end

			if anyActive then
				local pulse = (math.sin(tick() * 5.2) + 1) * 0.5
				local sz = 14 + (pulse * 8)
				UI.StatusHalo.Size = UDim2.new(0, sz, 0, sz)
				UI.StatusHalo.BackgroundTransparency = 0.52 + (pulse * 0.38)
			else
				UI.StatusHalo.Size = UDim2.new(0, 15, 0, 15)
				UI.StatusHalo.BackgroundTransparency = 0.84
			end
		end)
	elseif (not shouldRun) and state.renderConn then
		local c = state.renderConn; state.renderConn = nil
		pcall(function() c:Disconnect() end)
	end
end

function F.applyPerformanceSettings()
	local opt = settings.fpsOptimized
	local glowOn = settings.glowingBorder and (not opt)
	local bloomOn = settings.uiBloom and (not opt)

	UI.ShadowOuter.Visible = not opt
	UI.ShadowMid.Visible = not opt
	UI.Surface.BackgroundTransparency = opt and 0 or 0.05
	UI.ProfileContainer.BackgroundTransparency = opt and 0 or 0.15
	UI.PosListCard.BackgroundTransparency = opt and 0 or 0.15
	UI.ZoneListCard.BackgroundTransparency = opt and 0 or 0.15
	UI.ThemeCard.BackgroundTransparency = opt and 0 or 0.15
	UI.StatusHalo.Visible = not opt

	for _, layer in ipairs(UI.bloomLayers) do
		layer.Visible = bloomOn
	end

	UI.BorderGradient.Enabled = glowOn
	UI.BorderFrame.BackgroundColor3 = glowOn and Color3.new(1, 1, 1) or THEME.Accent
	UI.BorderFrame.BackgroundTransparency = glowOn and 0.08 or 0.35
	UI.TopGlow.Visible = glowOn

	UI.BgGradient.Enabled = not opt
	UI.HeaderLineGrad.Enabled = not opt
	UI.FooterLineGrad.Enabled = not opt
	UI.RecordGrad.Enabled = not opt
	UI.ActiveTabGrad.Enabled = not opt

	UI.SaveBtnGrad.Enabled = not opt
	UI.SaveBtn.BackgroundColor3 = opt and THEME.Accent or Color3.new(1, 1, 1)

	F.updateRenderLoop()
end

function F.rebuildNewsList()
	if state.unloaded or not UI.NewsScroll or not UI.NewsScroll.Parent then return end
	for _, child in ipairs(UI.NewsScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	local yCursor = 2
	for idx, entry in ipairs(CHANGELOG) do
		local isLatest = (idx == 1)
		local bulletHeights = {}
		local innerY = 36

		for bIdx, note in ipairs(entry.notes) do
			local lines = math.max(1, math.ceil((#note + 4) / 52))
			local bh = (lines * 14) + 4
			bulletHeights[bIdx] = bh
			innerY += bh + 2
		end
		local cardH = innerY + 8

		local card = Instance.new("Frame", UI.NewsScroll)
		card.Position = UDim2.new(0, 0, 0, yCursor)
		card.Size = UDim2.new(1, -6, 0, cardH)
		card.BackgroundColor3 = THEME.Surface
		card.BorderSizePixel = 0
		F.addCorner(card, UDim.new(0, 14))

		local verBadge = Instance.new("TextLabel", card)
		verBadge.Position = UDim2.new(0, 12, 0, 10)
		verBadge.Size = UDim2.new(0, 68, 0, 20)
		verBadge.BackgroundColor3 = isLatest and THEME.Accent or THEME.PillIdle
		verBadge.Text = entry.version
		verBadge.TextColor3 = isLatest and THEME.AccentText or THEME.Text
		verBadge.Font = Enum.Font.GothamBold
		verBadge.TextSize = 11
		verBadge.BorderSizePixel = 0
		F.addCorner(verBadge, UDim.new(1, 0))

		if entry.tag then
			local tagW = math.max(66, (#entry.tag * 7) + 18)
			local tagPill = Instance.new("TextLabel", card)
			tagPill.Position = UDim2.new(0, 86, 0, 11)
			tagPill.Size = UDim2.new(0, tagW, 0, 18)
			tagPill.BackgroundColor3 = entry.tagColor or THEME.Orange
			tagPill.Text = entry.tag
			tagPill.TextColor3 = Color3.fromRGB(20, 16, 12)
			tagPill.Font = Enum.Font.GothamBlack
			tagPill.TextSize = 9
			tagPill.BorderSizePixel = 0
			F.addCorner(tagPill, UDim.new(1, 0))
		end

		local by = 36
		for bIdx, note in ipairs(entry.notes) do
			local bh = bulletHeights[bIdx]
			local bLbl = Instance.new("TextLabel", card)
			bLbl.Position = UDim2.new(0, 12, 0, by)
			bLbl.Size = UDim2.new(1, -24, 0, bh)
			bLbl.BackgroundTransparency = 1
			bLbl.Text = "•  " .. note
			bLbl.TextColor3 = THEME.SubText
			bLbl.Font = Enum.Font.GothamMedium
			bLbl.TextSize = 11
			bLbl.TextWrapped = true
			bLbl.TextXAlignment = Enum.TextXAlignment.Left
			bLbl.TextYAlignment = Enum.TextYAlignment.Top
			by += bh + 2
		end

		yCursor += cardH + 8
	end

	UI.NewsScroll.CanvasSize = UDim2.new(0, 0, 0, yCursor + 6)
end

function F.applyTheme()
	if state.unloaded then return end
	F.computePaletteFromHex(settings.accentHex)

	UI.SVBox.BackgroundColor3 = Color3.fromHSV(state.pickerH, 1, 1)
	UI.SVCursor.Position = UDim2.new(state.pickerS, 0, 1 - state.pickerV, 0)
	UI.SVCursor.BackgroundColor3 = THEME.Accent
	UI.HueKnob.Position = UDim2.new(state.pickerH, 0, 0.5, 0)
	UI.HexPreviewSwatch.BackgroundColor3 = THEME.Accent
	UI.HexBox.Text = settings.accentHex
	UI.HexBox.BackgroundColor3 = THEME.Card
	UI.ApplyModeBtn.Text = (settings.themeApplyMode == "accents") and "Apply To: Accents Only" or "Apply To: Full Menu"
	UI.ApplyModeBtn.BackgroundColor3 = THEME.PillIdle
	UI.ResetThemeBtn.BackgroundColor3 = THEME.PillIdle
	UI.ThemeCard.BackgroundColor3 = THEME.Surface
	UI.ThemeMidLine.BackgroundColor3 = THEME.Accent

	UI.Surface.BackgroundColor3 = THEME.Bg
	UI.BgGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.BgTop),
		ColorSequenceKeypoint.new(0.55, THEME.BgMid),
		ColorSequenceKeypoint.new(1, THEME.BgBot)
	})
	UI.StatusPill.BackgroundColor3 = THEME.Surface
	UI.NameBox.BackgroundColor3 = THEME.Surface
	UI.NameBox.PlaceholderColor3 = THEME.SubText
	UI.BindBtn.BackgroundColor3 = THEME.Surface
	UI.ProfileContainer.BackgroundColor3 = THEME.Surface
	UI.ActiveTabIndicator.BackgroundColor3 = THEME.Card
	UI.TabScroll.ScrollBarImageColor3 = THEME.Accent
	UI.MinBtn.BackgroundColor3 = THEME.Card
	UI.AvatarRing.BackgroundColor3 = THEME.Accent
	UI.AvatarCircle.BackgroundColor3 = THEME.Card
	UI.LoopDelayBox.BackgroundColor3 = THEME.PillIdle
	UI.ToggleKeyBtn.BackgroundColor3 = THEME.PillIdle
	UI.RecordKeyBtn.BackgroundColor3 = THEME.PillIdle
	UI.StopAllKeyBtn.BackgroundColor3 = THEME.PillIdle
	UI.DebugStatsCard.BackgroundColor3 = THEME.Surface
	UI.DebugLogCard.BackgroundColor3 = THEME.Surface

	-- POS & Zones Surfaces
	UI.PosCoordCard.BackgroundColor3 = THEME.Surface
	UI.PosCopyBtn.BackgroundColor3 = THEME.PillIdle
	UI.PosTargetBox.BackgroundColor3 = THEME.Surface
	UI.PosTargetBox.PlaceholderColor3 = THEME.SubText
	UI.PosModeBtn.BackgroundColor3 = THEME.Card
	UI.PosStatusPill.BackgroundColor3 = THEME.Surface
	UI.PosNameBox.BackgroundColor3 = THEME.Surface
	UI.PosNameBox.PlaceholderColor3 = THEME.SubText
	UI.PosSaveBtn.BackgroundColor3 = THEME.Accent
	UI.PosSaveBtn.TextColor3 = THEME.AccentText
	UI.PosListCard.BackgroundColor3 = THEME.Surface
	UI.PosList.ScrollBarImageColor3 = THEME.Accent

	UI.ZoneNameBox.BackgroundColor3 = THEME.Surface
	UI.ZoneNameBox.PlaceholderColor3 = THEME.SubText
	UI.ZoneClearBtn.BackgroundColor3 = THEME.PillIdle
	UI.ZoneMacroLinkBtn.BackgroundColor3 = THEME.Surface
	UI.ZonePosLinkBtn.BackgroundColor3 = THEME.Surface
	UI.ZoneSaveBtn.BackgroundColor3 = THEME.Accent
	UI.ZoneSaveBtn.TextColor3 = THEME.AccentText
	UI.ZoneListCard.BackgroundColor3 = THEME.Surface
	UI.ZoneListScroll.ScrollBarImageColor3 = THEME.Accent

	for _, row in ipairs(UI.settingRows) do row.BackgroundColor3 = THEME.Surface end
	for _, cat in ipairs(UI.categoryLabels) do cat.TextColor3 = THEME.Accent end
	for _, fn in ipairs(UI.toggleRefreshers) do fn() end

	UI.BorderGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(0.3, THEME.Accent2),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1):Lerp(THEME.Accent, 0.65)),
		ColorSequenceKeypoint.new(0.8, THEME.Accent2),
		ColorSequenceKeypoint.new(1, THEME.Accent)
	})
	local bloomSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(0.5, THEME.Accent2),
		ColorSequenceKeypoint.new(1, THEME.Accent)
	})
	for _, grad in ipairs(UI.bloomGradients) do grad.Color = bloomSeq end

	UI.TopGlow.BackgroundColor3 = THEME.Accent
	UI.HeaderLine.BackgroundColor3 = THEME.Accent
	UI.BrandDivider.BackgroundColor3 = THEME.Accent
	UI.SidebarDivider.BackgroundColor3 = THEME.Accent
	UI.SidebarFooterLine.BackgroundColor3 = THEME.Accent
	UI.FooterLine.BackgroundColor3 = THEME.Accent
	UI.ActiveTabBar.BackgroundColor3 = THEME.Accent
	UI.ProfileScroll.ScrollBarImageColor3 = THEME.Accent
	UI.SettingsList.ScrollBarImageColor3 = THEME.Accent
	UI.NewsScroll.ScrollBarImageColor3 = THEME.Accent
	UI.DebugLogScroll.ScrollBarImageColor3 = THEME.Accent

	UI.SaveBtnGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(1, THEME.Accent2)
	})
	UI.SaveBtnLabel.TextColor3 = THEME.AccentText

	for _, lbl in ipairs({
		UI.HeaderSubtitle, UI.FooterText, UI.SidebarHeader, UI.UserBioLabel,
		UI.StatusLabel, UI.ListHeader, UI.NewsHeader, UI.SpecHeader,
		UI.HexHeader, UI.PreHeader, UI.DebugHeader, UI.PosHeaderLeft,
		UI.PosHeaderRight, UI.PosStatusLbl, UI.PosEmptyLbl,
		UI.ZoneHeaderLeft, UI.ZoneHeaderRight
	}) do
		lbl.TextColor3 = THEME.SubText
	end

	for key, info in pairs(UI.sidebarTabs) do
		info.button.BackgroundColor3 = THEME.Card
		if key ~= state.activeTab then
			info.label.TextColor3 = THEME.SubText
		end
	end
	for _, dot in ipairs(UI.gripDots) do dot.BackgroundColor3 = THEME.Accent end

	F.updateTitleText()
	F.applyWindowLayout(false)
	F.applyPerformanceSettings()
	F.refreshProfileList()
	F.renderPosProfiles()
	F.refreshZoneCreatorUI()
	F.renderZonesList()
	F.rebuildNewsList()
end

function F.resetBindButtonVisuals()
	local wasProf = (state.bindingTarget == "profile" or state.bindingProfileName ~= nil)
	state.bindingTarget = nil
	state.bindingProfileName = nil

	UI.BindBtn.Text = "Key: " .. state.selectedKey.Name
	F.tweenProp(UI.BindBtn, { BackgroundColor3 = THEME.Surface })

	UI.ToggleKeyBtn.Text = settings.toggleGuiKey.Name
	F.tweenProp(UI.ToggleKeyBtn, { BackgroundColor3 = THEME.PillIdle })

	UI.RecordKeyBtn.Text = settings.recordKey.Name
	F.tweenProp(UI.RecordKeyBtn, { BackgroundColor3 = THEME.PillIdle })

	UI.StopAllKeyBtn.Text = settings.stopAllKey.Name
	F.tweenProp(UI.StopAllKeyBtn, { BackgroundColor3 = THEME.PillIdle })

	if wasProf then F.refreshProfileList() end
end

function F.setActiveTab(tabName, skipAnim)
	if state.unloaded or not UI.pages[tabName] then return end

	local prevTab = state.activeTab
	local prevPage = UI.pages[prevTab]
	local nextPage = UI.pages[tabName]
	local targetInfo = UI.sidebarTabs[tabName]

	state.activeTab = tabName
	state.tabTransitionId += 1
	local curTransId = state.tabTransitionId

	F.resetBindButtonVisuals()
	if state.posBindTarget then
		state.posBindTarget = nil
		F.renderPosProfiles()
	end
	F.refreshZoneVisuals()
	F.updateTitleText()
	F.updateRenderLoop()
	if tabName == "debug" then F.refreshDebugStats() end

	if state.activeIndicatorTween then
		state.activeIndicatorTween:Cancel()
		state.activeIndicatorTween = nil
	end
	for _, t in ipairs(state.activePageTweens) do
		if t then t:Cancel() end
	end
	table.clear(state.activePageTweens)

	for key, info in pairs(UI.sidebarTabs) do
		local isSel = (key == tabName)
		info.button.BackgroundTransparency = 1
		info.label.Font = isSel and Enum.Font.GothamBold or Enum.Font.GothamSemibold
		if settings.fpsOptimized or skipAnim then
			info.label.TextColor3 = isSel and THEME.Text or THEME.SubText
		else
			F.tweenProp(info.label, { TextColor3 = isSel and THEME.Text or THEME.SubText }, 0.2)
		end
	end

	if settings.fpsOptimized or skipAnim or prevTab == tabName then
		UI.ActiveTabIndicator.Position = UDim2.new(0, 0, 0, targetInfo.yPos)
		for key, page in pairs(UI.pages) do
			page.Position = UDim2.new(0, 0, 0, 0)
			page.Visible = (key == tabName)
		end
		return
	end

	state.activeIndicatorTween = F.tweenProp(
		UI.ActiveTabIndicator,
		{ Position = UDim2.new(0, 0, 0, targetInfo.yPos) },
		0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out
	)

	for key, page in pairs(UI.pages) do
		if key ~= prevTab and key ~= tabName then
			page.Visible = false
			page.Position = UDim2.new(0, 0, 0, 0)
		end
	end

	local dir = (CFG.TAB_ORDER[tabName] > CFG.TAB_ORDER[prevTab]) and 1 or -1
	nextPage.Position = UDim2.new(0, 0, dir, 0)
	nextPage.Visible = true
	prevPage.Visible = true

	local outT = F.tweenProp(prevPage, { Position = UDim2.new(0, 0, -dir, 0) }, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local inT = F.tweenProp(nextPage, { Position = UDim2.new(0, 0, 0, 0) }, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	if outT then
		state.activePageTweens[#state.activePageTweens + 1] = outT
		outT.Completed:Connect(function(ps)
			if ps == Enum.PlaybackState.Completed and state.tabTransitionId == curTransId then
				prevPage.Visible = false
				prevPage.Position = UDim2.new(0, 0, 0, 0)
			end
		end)
	end
	if inT then state.activePageTweens[#state.activePageTweens + 1] = inT end
end

function F.showToast(richMessage, dotColor, duration)
	if state.unloaded then return end
	if state.activeToast and state.activeToast.Parent then
		pcall(function() state.activeToast:Destroy() end)
		state.activeToast = nil
	end

	local dur = duration or 2.4
	local col = dotColor or THEME.Accent

	local outer = Instance.new("Frame", UI.ScreenGui)
	outer.AnchorPoint = Vector2.new(0.5, 0)
	outer.Size = UDim2.new(0, 356, 0, 44)
	outer.Position = settings.fpsOptimized and UDim2.new(0.5, 0, 0, 22) or UDim2.new(0.5, 0, 0, -64)
	outer.BackgroundColor3 = col
	outer.BorderSizePixel = 0
	F.addCorner(outer, UDim.new(0, 16))
	state.activeToast = outer

	local toast = Instance.new("Frame", outer)
	toast.Position = UDim2.new(0, 2, 0, 2)
	toast.Size = UDim2.new(1, -4, 1, -4)
	toast.BackgroundColor3 = THEME.Bg
	toast.BorderSizePixel = 0
	toast.ClipsDescendants = true
	F.addCorner(toast, UDim.new(0, 14))

	local dot = Instance.new("Frame", toast)
	dot.Size = UDim2.new(0, 8, 0, 8)
	dot.Position = UDim2.new(0, 14, 0.5, -5)
	dot.BackgroundColor3 = col
	dot.BorderSizePixel = 0
	F.addCorner(dot, UDim.new(1, 0))

	local txt = Instance.new("TextLabel", toast)
	txt.Position = UDim2.new(0, 28, 0, 0)
	txt.Size = UDim2.new(1, -40, 1, -4)
	txt.BackgroundTransparency = 1
	txt.RichText = true
	txt.Text = richMessage
	txt.TextColor3 = THEME.Text
	txt.Font = Enum.Font.GothamSemibold
	txt.TextSize = 12
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.TextTruncate = Enum.TextTruncate.AtEnd

	if not settings.fpsOptimized then
		local bar = Instance.new("Frame", toast)
		bar.Position = UDim2.new(0, 10, 1, -4)
		bar.Size = UDim2.new(1, -20, 0, 2)
		bar.BackgroundColor3 = col
		bar.BorderSizePixel = 0
		F.addCorner(bar, UDim.new(1, 0))

		F.tweenProp(outer, { Position = UDim2.new(0.5, 0, 0, 22) }, 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		F.tweenProp(bar, { Size = UDim2.new(0, 0, 0, 2) }, dur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	end

	task.delay(dur, function()
		if outer and outer.Parent then
			if settings.fpsOptimized then
				pcall(function() outer:Destroy() end)
			else
				local outT = F.tweenProp(outer, { Position = UDim2.new(0.5, 0, 0, -64) }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				if outT then
					outT.Completed:Connect(function() pcall(function() outer:Destroy() end) end)
				else
					pcall(function() outer:Destroy() end)
				end
			end
		end
	end)
end

function F.showOneTimeMinNotification()
	if state.hasShownMinNotify or state.unloaded then return end
	state.hasShownMinNotify = true
	F.showToast(
		string.format('Chicken Wing Burger <font color="%s">Hub</font> minimized  •  Press <b>[%s]</b>', F.colorToHex(THEME.Accent), settings.toggleGuiKey.Name),
		THEME.Accent,
		4.5
	)
end

function F.toggleMinimize()
	if state.unloaded or not state.authenticated then return end
	state.isMinimized = not state.isMinimized

	if state.isMinimized and state.posBindTarget then
		state.posBindTarget = nil
		F.renderPosProfiles()
	end

	if state.activeMinTween then
		state.activeMinTween:Cancel()
		state.activeMinTween = nil
	end

	if settings.fpsOptimized then
		UI.MainScale.Scale = 1
		UI.MainFrame.Visible = not state.isMinimized
		F.updateRenderLoop()
		if state.isMinimized then F.showOneTimeMinNotification() end
		return
	end

	if state.isMinimized then
		state.activeMinTween = F.tweenProp(UI.MainScale, { Scale = 0 }, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		if state.activeMinTween then
			state.activeMinTween.Completed:Connect(function(ps)
				if ps == Enum.PlaybackState.Completed and state.isMinimized then
					UI.MainFrame.Visible = false
					F.updateRenderLoop()
				end
			end)
		else
			UI.MainFrame.Visible = false
			F.updateRenderLoop()
		end
		F.showOneTimeMinNotification()
	else
		UI.MainScale.Scale = 0
		UI.MainFrame.Visible = true
		F.updateRenderLoop()
		state.activeMinTween = F.tweenProp(UI.MainScale, { Scale = 1 }, 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

function F.updateStatusIndicator()
	local targetColor = THEME.SubText
	if state.isRecording then
		targetColor = state.isPaused and THEME.Orange or THEME.Red
	elseif state.posWalking then
		targetColor = Color3.fromRGB(241, 196, 15)
	else
		for _, data in pairs(state.profiles) do
			if data.running then targetColor = THEME.Green break end
		end
	end
	F.tweenProp(UI.StatusDot, { BackgroundColor3 = targetColor }, 0.16)
	F.tweenProp(UI.StatusHalo, { BackgroundColor3 = targetColor }, 0.16)
end

function F.flushHeldRecordedInputs()
	for kc in pairs(state.recordedHeldKeys) do
		state.pendingEvents[#state.pendingEvents + 1] = { type = "Key", keyCode = kc, isDown = false, delay = 0 }
	end
	for btn, coords in pairs(state.recordedHeldMouse) do
		state.pendingEvents[#state.pendingEvents + 1] = { type = "Mouse", button = btn, x = coords.x, y = coords.y, isDown = false, delay = 0 }
	end
	table.clear(state.recordedHeldKeys)
	table.clear(state.recordedHeldMouse)
end

function F.togglePauseRecording()
	if not state.isRecording or state.unloaded then return end
	state.isPaused = not state.isPaused

	if state.isPaused then
		F.flushHeldRecordedInputs()
		UI.PauseIcon.Visible = false
		UI.PlayIcon.Visible = true
		F.tweenProp(UI.PauseBtn, { BackgroundColor3 = THEME.GreenBright }, 0.14)
		UI.StatusLabel.Text = "Paused  •  " .. #state.pendingEvents .. " events"
	else
		state.lastEventTime = tick()
		UI.PlayIcon.Visible = false
		UI.PauseIcon.Visible = true
		F.tweenProp(UI.PauseBtn, { BackgroundColor3 = THEME.Green }, 0.14)
		UI.StatusLabel.Text = "Recording  •  " .. #state.pendingEvents .. " events"
	end

	if not settings.fpsOptimized then
		UI.PauseScale.Scale = 0.8
		F.tweenProp(UI.PauseScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	else
		UI.PauseScale.Scale = 1
	end
	F.updateStatusIndicator()
end

function F.toggleRecording()
	if state.unloaded then return end
	state.isRecording = not state.isRecording
	state.isPaused = false

	if state.activeRecTween then state.activeRecTween:Cancel() state.activeRecTween = nil end
	if state.activePauseTween then state.activePauseTween:Cancel() state.activePauseTween = nil end

	if state.isRecording then
		state.pendingEvents = {}
		table.clear(state.recordedHeldKeys)
		table.clear(state.recordedHeldMouse)
		state.lastEventTime = tick()

		UI.RecordBtnLabel.Text = "■  Stop Recording"
		state.activeRecTween = F.tweenProp(UI.RecordBtn, {
			Size = UDim2.new(1, -44, 1, 0),
			BackgroundColor3 = THEME.RedDark
		}, 0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

		UI.PauseIcon.Visible = true
		UI.PlayIcon.Visible = false
		UI.PauseBtn.BackgroundColor3 = THEME.Green
		UI.PauseBtn.Visible = true
		if settings.fpsOptimized then
			UI.PauseScale.Scale = 1
		else
			UI.PauseScale.Scale = 0
			state.activePauseTween = F.tweenProp(UI.PauseScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		UI.StatusLabel.Text = "Recording  •  0 events"
		F.debugLog("Started recording macro")
	else
		F.flushHeldRecordedInputs()
		UI.RecordBtnLabel.Text = "●  Record Macro"
		state.activeRecTween = F.tweenProp(UI.RecordBtn, {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = THEME.Red
		}, 0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

		if settings.fpsOptimized then
			UI.PauseScale.Scale = 0
			UI.PauseBtn.Visible = false
		else
			state.activePauseTween = F.tweenProp(UI.PauseScale, { Scale = 0 }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			if state.activePauseTween then
				state.activePauseTween.Completed:Connect(function(ps)
					if ps == Enum.PlaybackState.Completed and not state.isRecording then
						UI.PauseBtn.Visible = false
					end
				end)
			else
				UI.PauseBtn.Visible = false
			end
		end
		UI.StatusLabel.Text = "Ready to save  •  " .. #state.pendingEvents .. " events"
		F.debugLog("Stopped recording (" .. #state.pendingEvents .. " events)")
	end
	F.updateStatusIndicator()
end

function F.recordInput(input, isDown)
	if not state.isRecording or state.isPaused or state.unloaded then return end

	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == settings.recordKey then return end
		if not isDown and not state.recordedHeldKeys[input.KeyCode] then return end

		local now = tick()
		local delayTime = (#state.pendingEvents == 0) and 0 or (now - state.lastEventTime)
		state.lastEventTime = now
		state.recordedHeldKeys[input.KeyCode] = isDown or nil
		state.pendingEvents[#state.pendingEvents + 1] = { type = "Key", keyCode = input.KeyCode, isDown = isDown, delay = delayTime }
		UI.StatusLabel.Text = "Recording  •  " .. #state.pendingEvents .. " events"
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		local isLeft = (input.UserInputType == Enum.UserInputType.MouseButton1)
		if (isLeft and not settings.recordLeftClick) or (not isLeft and not settings.recordRightClick) then return end

		local btn = isLeft and 0 or 1
		if isDown and UI.MainFrame.Visible then
			local pos, size = UI.MainFrame.AbsolutePosition, UI.MainFrame.AbsoluteSize
			if mouse.X >= pos.X and mouse.X <= pos.X + size.X and mouse.Y >= pos.Y and mouse.Y <= pos.Y + size.Y then return end
		end
		if not isDown and not state.recordedHeldMouse[btn] then return end

		local now = tick()
		local delayTime = (#state.pendingEvents == 0) and 0 or (now - state.lastEventTime)
		state.lastEventTime = now
		state.recordedHeldMouse[btn] = isDown and { x = input.Position.X, y = input.Position.Y } or nil
		state.pendingEvents[#state.pendingEvents + 1] = { type = "Mouse", button = btn, x = input.Position.X, y = input.Position.Y, isDown = isDown, delay = delayTime }
		UI.StatusLabel.Text = "Recording  •  " .. #state.pendingEvents .. " events"
	end
end

----------------------------------------------------------------
-- DEFERRED CRASH-SAFE UNLOAD
----------------------------------------------------------------
function F.unloadScript()
	if state.unloaded then return end
	state.unloaded = true
	state.isRecording = false
	state.isPaused = false
	state.isResizing = false
	state.draggingSV = false
	state.draggingHue = false
	state.bindingTarget = nil
	state.bindingProfileName = nil
	state.posBindTarget = nil

	if UI.ScreenGui then
		UI.ScreenGui.Enabled = false
	end

	F.clearZoneVisuals()
	F.stopPosWalk()
	for _, data in pairs(state.profiles) do
		data.running = false
		data.runId = (data.runId or 0) + 1
	end

	local targetGui = UI.ScreenGui
	task.defer(function()
		if state.renderConn then
			local c = state.renderConn; state.renderConn = nil
			pcall(function() c:Disconnect() end)
		end
		if state.activeIndicatorTween then pcall(function() state.activeIndicatorTween:Cancel() end) end
		for _, t in ipairs(state.activePageTweens) do
			if t then pcall(function() t:Cancel() end) end
		end
		table.clear(state.activePageTweens)

		for i = 1, #state.connections do
			local c = state.connections[i]
			pcall(function() c:Disconnect() end)
		end
		table.clear(state.connections)
		F.clearPosRows()
		table.clear(state.posProfiles)
		table.clear(state.profiles)
		table.clear(state.zones)
		state.cachedHum, state.cachedRoot, state.vimService = nil, nil, nil

		if targetGui and targetGui.Parent then
			pcall(function() targetGui:Destroy() end)
		end
	end)
end

F.addConn(UI.UnloadSignal.Changed:Connect(function(val)
	if val == true then F.unloadScript() end
end))

----------------------------------------------------------------
-- WIRE THEME, ZONES, MACROS, POS, SETTINGS & INPUT LISTENERS
----------------------------------------------------------------
do
	local function setSVFromMouse(pos)
		local absPos, absSize = UI.SVBox.AbsolutePosition, UI.SVBox.AbsoluteSize
		if absSize.X <= 0 or absSize.Y <= 0 then return end
		state.pickerS = math.clamp((pos.X - absPos.X) / absSize.X, 0, 1)
		state.pickerV = math.clamp(1 - ((pos.Y - absPos.Y) / absSize.Y), 0, 1)
		settings.accentHex = F.colorToHex(Color3.fromHSV(state.pickerH, state.pickerS, state.pickerV))
		F.applyTheme()
	end

	local function setHueFromMouse(pos)
		local absPos, absSize = UI.HueBar.AbsolutePosition, UI.HueBar.AbsoluteSize
		if absSize.X <= 0 then return end
		state.pickerH = math.clamp((pos.X - absPos.X) / absSize.X, 0, 0.999)
		settings.accentHex = F.colorToHex(Color3.fromHSV(state.pickerH, state.pickerS, state.pickerV))
		F.applyTheme()
	end

	F.addConn(UI.SVBox.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			state.draggingSV = true
			setSVFromMouse(inp.Position)
		end
	end))
	F.addConn(UI.HueBar.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			state.draggingHue = true
			setHueFromMouse(inp.Position)
		end
	end))
	F.addConn(S.UIS.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseMovement then
			if state.draggingSV then setSVFromMouse(inp.Position)
			elseif state.draggingHue then setHueFromMouse(inp.Position) end
		end
	end))
	F.addConn(S.UIS.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			if state.draggingSV or state.draggingHue then
				state.draggingSV = false
				state.draggingHue = false
				F.saveSettingsToDisk()
				F.debugLog("Theme updated to " .. settings.accentHex)
			end
		end
	end))

	UI.HexBox:GetPropertyChangedSignal("Text"):Connect(function()
		if state.unloaded then return end
		local clean = UI.HexBox.Text:gsub("%s+", ""):gsub("^#", "")
		if #clean == 6 and clean:match("^%x%x%x%x%x%x$") then
			local col = F.parseHexColor(clean)
			if col then UI.HexPreviewSwatch.BackgroundColor3 = col end
		end
	end)
	UI.HexBox.FocusLost:Connect(function()
		if state.unloaded then return end
		local col, norm = F.parseHexColor(UI.HexBox.Text)
		if col and norm then
			settings.accentHex = norm
			UI.HexBox.Text = norm
			F.saveSettingsToDisk()
			F.applyTheme()
		else
			UI.HexBox.Text = settings.accentHex
			UI.HexPreviewSwatch.BackgroundColor3 = THEME.Accent
		end
	end)
	UI.ApplyModeBtn.MouseButton1Click:Connect(function()
		if state.unloaded then return end
		settings.themeApplyMode = (settings.themeApplyMode == "full") and "accents" or "full"
		F.saveSettingsToDisk()
		F.applyTheme()
	end)
	UI.ResetThemeBtn.MouseButton1Click:Connect(function()
		if state.unloaded then return end
		settings.accentHex = "#845EF7"
		settings.themeApplyMode = "full"
		F.saveSettingsToDisk()
		F.applyTheme()
	end)
end

-- Zones Creator Buttons
UI.ZoneMasterVisBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	settings.zoneVisualsMaster = not settings.zoneVisualsMaster
	F.saveSettingsToDisk()
	F.refreshZoneCreatorUI()
end)

for i = 1, 4 do
	UI.zoneCornerBtns[i].MouseButton1Click:Connect(function()
		if state.unloaded then return end
		local _, r = F.getChar()
		if not r then
			F.showToast("<b>Zones</b>  •  No rig found to mark corner", THEME.Red, 2.0)
			return
		end
		state.zoneDraftCorners[i] = r.Position
		F.refreshZoneCreatorUI()
	end)
end

UI.ZoneClearBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	state.zoneDraftCorners = { nil, nil, nil, nil }
	state.zoneDraftMacro = nil
	state.zoneDraftPos = nil
	F.refreshZoneCreatorUI()
end)

UI.ZoneMacroLinkBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	local names = { nil }
	for mName in pairs(state.profiles) do
		names[#names + 1] = mName
	end
	local curIdx = 1
	for i, n in ipairs(names) do
		if n == state.zoneDraftMacro then curIdx = i break end
	end
	state.zoneDraftMacro = names[(curIdx % #names) + 1]
	F.refreshZoneCreatorUI()
end)

UI.ZonePosLinkBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	local names = { nil }
	for _, p in ipairs(state.posProfiles) do
		names[#names + 1] = p.name
	end
	local curIdx = 1
	for i, n in ipairs(names) do
		if n == state.zoneDraftPos then curIdx = i break end
	end
	state.zoneDraftPos = names[(curIdx % #names) + 1]
	F.refreshZoneCreatorUI()
end)

UI.ZoneSaveBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	for i = 1, 4 do
		if not state.zoneDraftCorners[i] then
			F.showToast("<b>Zones</b>  •  Mark all 4 corners (C1-C4) first", THEME.Orange, 2.2)
			return
		end
	end
	local zName = string.match(UI.ZoneNameBox.Text, "^%s*(.-)%s*$")
	if zName == "" then zName = "Zone #" .. (#state.zones + 1) end

	local cs = {
		state.zoneDraftCorners[1],
		state.zoneDraftCorners[2],
		state.zoneDraftCorners[3],
		state.zoneDraftCorners[4]
	}

	local newZone = {
		id = "z_" .. tostring(os.clock()):gsub("%.", "") .. "_" .. tostring(math.random(100, 999)),
		name = zName,
		corners = cs,
		macroName = state.zoneDraftMacro,
		posName = state.zoneDraftPos,
		triggerMode = "enter",
		allowFinish = false,
		armed = true,
		showVisual = true,
		active = false,
		baseline = F.captureFloorSnapshot(cs)
	}

	state.zones[#state.zones + 1] = newZone
	state.zoneDraftCorners = { nil, nil, nil, nil }
	UI.ZoneNameBox.Text = ""
	F.saveZonesToDisk()
	F.refreshZoneCreatorUI()
	F.renderZonesList()
	F.showToast(string.format("<b>Zones</b>  •  Saved %s", zName), THEME.Green, 2.0)
end)

-- Hub & Macro Buttons
UI.MinBtn.MouseButton1Click:Connect(F.toggleMinimize)
UI.UnloadBtn.MouseButton1Click:Connect(F.unloadScript)
UI.RecordBtn.MouseButton1Click:Connect(F.toggleRecording)
UI.PauseBtn.MouseButton1Click:Connect(F.togglePauseRecording)

UI.BindBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	F.resetBindButtonVisuals()
	state.bindingTarget = "macro"
	UI.BindBtn.Text = "Press key..."
	F.tweenProp(UI.BindBtn, { BackgroundColor3 = THEME.Orange })
end)

UI.SaveBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	if state.isRecording then UI.StatusLabel.Text = "Stop recording before saving!" return end

	local hasEvents = (#state.pendingEvents > 0)
	local hasLayers = (#state.pendingLayers > 0)
	if not hasEvents and not hasLayers then
		UI.StatusLabel.Text = "Nothing recorded to save!"
		return
	end

	local name = UI.NameBox.Text:match("^%s*(.-)%s*$")
	if name == "" then name = "Macro_" .. tostring(math.random(100, 999)) end

	local layers = {}
	if hasEvents then
		layers[1] = {
			kind = "record",
			enabled = true,
			parallel = false,
			events = state.pendingEvents
		}
	end
	for _, extra in ipairs(state.pendingLayers) do
		layers[#layers + 1] = extra
	end

	state.profiles[name] = {
		key = state.selectedKey,
		mode = "loop",
		repeatCount = 3,
		waitEnabled = false,
		waitMs = 500,
		events = state.pendingEvents,
		layers = layers,
		running = false,
		stopAfterCycle = false,
		runId = 0
	}
	state.pendingEvents = {}
	table.clear(state.pendingLayers)
	UI.NameBox.Text = ""
	UI.StatusLabel.Text = "Saved '" .. name .. "' [" .. state.selectedKey.Name .. "]"
	F.debugLog("Saved macro '" .. name .. "' [" .. state.selectedKey.Name .. "]")
	F.saveProfilesToDisk()
	F.refreshProfileList()
end)

-- POS Calculator Buttons
UI.PosCopyBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	local _, r = F.getChar()
	if not r then UI.PosStatusLbl.Text = "No rig" return end
	UI.PosTargetBox.Text = string.format("%.1f, %.1f, %.1f", r.Position.X, r.Position.Y, r.Position.Z)
	UI.PosCopyBtn.Text = "Done"
	task.delay(0.8, function()
		if not state.unloaded and UI.PosCopyBtn and UI.PosCopyBtn.Parent then
			UI.PosCopyBtn.Text = "Copy"
		end
	end)
end)

UI.PosSaveBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	local _, r = F.getChar()
	if not r then UI.PosStatusLbl.Text = "No rig" return end
	local n = string.match(UI.PosNameBox.Text, "^%s*(.-)%s*$")
	if n == "" then n = "Profile #" .. (#state.posProfiles + 1) end
	state.posProfiles[#state.posProfiles + 1] = {
		name = n,
		pos = r.Position,
		key = nil,
		text = string.format("%.1f, %.1f, %.1f", r.Position.X, r.Position.Y, r.Position.Z)
	}
	UI.PosNameBox.Text = ""
	F.debugLog("Saved POS profile: " .. n)
	F.savePosProfilesToDisk()
	F.renderPosProfiles()
end)

UI.PosWalkBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	if state.posWalking then F.stopPosWalk("Stopped") return end
	local v = F.parseVec(UI.PosTargetBox.Text)
	if v then
		F.startPosWalk(v, nil)
	else
		F.flashPosWalkBtn("Use X, Y, Z!", Color3.fromRGB(185, 55, 65), "Use X, Y, Z")
	end
end)

UI.PosModeBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	if state.posWalking then F.stopPosWalk("Switched") end
	state.posWalkMode = (state.posWalkMode % #CFG.POS_METHODS) + 1
	UI.PosModeBtn.Text = "Method: " .. CFG.POS_METHODS[state.posWalkMode]
	F.debugLog("POS walk method -> " .. CFG.POS_METHODS[state.posWalkMode])
end)

-- Settings Buttons
UI.VertBtn.MouseButton1Click:Connect(function()
	if state.unloaded or settings.windowOrientation == "vertical" then return end
	settings.windowOrientation = "vertical"
	F.applyWindowLayout(true)
end)
UI.HorizBtn.MouseButton1Click:Connect(function()
	if state.unloaded or settings.windowOrientation == "horizontal" then return end
	settings.windowOrientation = "horizontal"
	F.applyWindowLayout(true)
end)
UI.ToggleKeyBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	F.resetBindButtonVisuals()
	state.bindingTarget = "toggleGui"
	UI.ToggleKeyBtn.Text = "Press key..."
	F.tweenProp(UI.ToggleKeyBtn, { BackgroundColor3 = THEME.Orange })
end)
UI.RecordKeyBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	F.resetBindButtonVisuals()
	state.bindingTarget = "record"
	UI.RecordKeyBtn.Text = "Press key..."
	F.tweenProp(UI.RecordKeyBtn, { BackgroundColor3 = THEME.Orange })
end)
UI.StopAllKeyBtn.MouseButton1Click:Connect(function()
	if state.unloaded then return end
	F.resetBindButtonVisuals()
	state.bindingTarget = "stopAll"
	UI.StopAllKeyBtn.Text = "Press key..."
	F.tweenProp(UI.StopAllKeyBtn, { BackgroundColor3 = THEME.Orange })
end)
UI.LoopDelayBox.FocusLost:Connect(function()
	local num = tonumber(UI.LoopDelayBox.Text)
	if num then settings.loopDelayMs = math.clamp(math.floor(num), 10, 60000) end
	UI.LoopDelayBox.Text = tostring(settings.loopDelayMs)
	F.saveSettingsToDisk()
	F.refreshProfileList()
end)

-- Focus & Global Keyboard / Mouse Listeners
F.addConn(S.UIS.TextBoxFocused:Connect(function()
	if state.unloaded then return end
	F.releaseAllPosKeys()
	if state.posBindTarget then
		state.posBindTarget = nil
		UI.PosStatusLbl.Text = "Cancelled"
		F.renderPosProfiles()
	end
end))

F.addConn(S.UIS.WindowFocusReleased:Connect(function()
	state.draggingSV = false
	state.draggingHue = false
	F.releaseAllPosKeys()
end))

F.addConn(S.UIS.InputBegan:Connect(function(input, gameProcessed)
	if state.unloaded or not state.authenticated or state.posSendingKey then return end

	if input.UserInputType == Enum.UserInputType.Keyboard then
		local kc = input.KeyCode

		if state.posBindTarget then
			if S.UIS:GetFocusedTextBox() then
				state.posBindTarget = nil
				F.renderPosProfiles()
				return
			end
			if kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.Backspace then
				state.posBindTarget.key = nil
				state.posBindTarget = nil
				UI.PosStatusLbl.Text = "Key cleared"
				F.renderPosProfiles()
				return
			end
			if CFG.POS_BLOCKED_KEYS[kc] then
				UI.PosStatusLbl.Text = "Can't bind WASD"
				return
			end
			for i = 1, #state.posProfiles do
				if state.posProfiles[i] ~= state.posBindTarget and state.posProfiles[i].key == kc then
					state.posProfiles[i].key = nil
				end
			end
			state.posBindTarget.key = kc
			UI.PosStatusLbl.Text = "Bound [" .. F.keyLabel(kc) .. "]"
			state.posBindTarget = nil
			F.savePosProfilesToDisk()
			F.renderPosProfiles()
			return
		end

		if state.bindingTarget then
			if kc == Enum.KeyCode.Escape then
				F.resetBindButtonVisuals()
				UI.StatusLabel.Text = "Rebind canceled"
				return
			end
			if state.bindingTarget == "macro" then
				state.selectedKey = kc
			elseif state.bindingTarget == "profile" and state.bindingProfileName and state.profiles[state.bindingProfileName] then
				state.profiles[state.bindingProfileName].key = kc
				F.saveProfilesToDisk()
				UI.StatusLabel.Text = "Rebound '" .. state.bindingProfileName .. "' to [" .. kc.Name .. "]"
			elseif state.bindingTarget == "toggleGui" then
				settings.toggleGuiKey = kc
				F.saveSettingsToDisk()
			elseif state.bindingTarget == "record" then
				settings.recordKey = kc
				F.saveSettingsToDisk()
			elseif state.bindingTarget == "stopAll" then
				settings.stopAllKey = kc
				F.saveSettingsToDisk()
			end
			F.resetBindButtonVisuals()
			return
		end

		if S.UIS:GetFocusedTextBox() then return end

		if state.posWalking and kc == Enum.KeyCode.Backspace then
			F.stopPosWalk("Stopped")
			return
		end

		if kc == settings.recordKey then F.toggleRecording() return end
		if not state.isRecording and kc == settings.toggleGuiKey then F.toggleMinimize() return end
		if not state.isRecording and kc == settings.stopAllKey then F.stopAllMacros() return end

		if not gameProcessed and not state.isRecording then
			for i = 1, #state.posProfiles do
				local p = state.posProfiles[i]
				if p.key == kc then
					if state.posWalking and state.posActiveProfile == p then
						F.stopPosWalk("Stopped")
					else
						UI.PosTargetBox.Text = p.text
						F.startPosWalk(p.pos, p)
					end
					return
				end
			end
		end
		if state.posWalking and state.posWalkMode >= 3 and CFG.POS_BLOCKED_KEYS[kc] and kc ~= Enum.KeyCode.Unknown then
			F.stopPosWalk("Manual override")
		end

		if not state.isRecording and not gameProcessed then
			for name, data in pairs(state.profiles) do
				if data.key == kc then
					F.toggleProfile(name)
				end
			end
		end
	end

	F.recordInput(input, true)
end))

F.addConn(S.UIS.InputEnded:Connect(function(input)
	if state.unloaded or not state.authenticated or state.posSendingKey then return end
	F.recordInput(input, false)
end))

----------------------------------------------------------------
-- LAUNCH SEQUENCE (Password Gate -> Hub Init -> POS & Zones Loops)
----------------------------------------------------------------
F.showPasswordGate(function()
	if state.unloaded then return end

	UI.MainFrame.Visible = true
	if not settings.fpsOptimized then
		UI.MainScale.Scale = 0.88
		F.tweenProp(UI.MainScale, { Scale = 1 }, 0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	F.loadPosProfilesFromDisk()
	F.loadZonesFromDisk()
	F.loadProfilesFromDisk()
	F.applyTheme()
	F.updateResizeHandlesVisibility()
	F.updateStatusIndicator()
	F.debugLog(CFG.HUB_NAME .. " " .. CFG.CURRENT_VERSION .. " initialized")

	if settings.lastSeenVersion ~= CFG.CURRENT_VERSION then
		settings.lastSeenVersion = CFG.CURRENT_VERSION
		if envStore then envStore.cwbHubLastSeenVersion = CFG.CURRENT_VERSION end
		F.saveSettingsToDisk()
		F.setActiveTab("news", true)
	else
		F.setActiveTab("main", true)
	end

	-- Dirty-checked Live POS Coordinates Loop (0.2s)
	task.spawn(function()
		local last = ""
		while not state.unloaded and UI.ScreenGui and UI.ScreenGui.Parent do
			local _, r = F.getChar()
			local txt = r and string.format("%.1f, %.1f, %.1f", r.Position.X, r.Position.Y, r.Position.Z) or "No rig"
			if txt ~= last then
				last = txt
				if not state.unloaded and UI.PosCoordLbl and UI.PosCoordLbl.Parent then
					UI.PosCoordLbl.Text = txt
				end
			end
			task.wait(0.2)
		end
	end)

	-- Zones 2D Polygon & Floor-Change Watcher Loop (0.12s)
	task.spawn(function()
		while not state.unloaded and UI.ScreenGui and UI.ScreenGui.Parent do
			F.stepZonesWatcher()
			task.wait(0.12)
		end
	end)
end)
