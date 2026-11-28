-- ============================================================================
-- CHICKEN WING BURGER HUB  |  V-1.0.4
-- PART 1 OF 4: Core Config, Persistence, Tooltip/Info Engine & Password Gate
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
	CURRENT_VERSION = "V-1.0.4",
	SIDEBAR_WIDTH = 152,
	TAB_HEIGHT = 34,
	TAB_GAP = 6,
	TAB_ORDER = { main = 1, pos = 2, zones = 3, autojoin = 4, news = 5, theme = 6, settings = 7, debug = 8 },
	TAB_TITLES = {
		main = "Macros",
		pos = "POS Calculator",
		zones = "Zones",
		autojoin = "Auto Join",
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
		"#845EF7", "#0A0B0F", "#F2F4F8", "#1B2B4B",
		"#0F3D2E", "#4A151B", "#381E5C", "#EAB308"
	},
	POS_METHODS = { "WASD Keys", "OS Keys", "Natural Move", "Natural MoveTo", "Velocity Assist" },
	POS_METHOD_DESC = {
		[1] = "WASD Keys: Simulates Roblox virtual WASD keys via VirtualInputManager. Best default for custom rigs.",
		[2] = "OS Keys: Sends OS-level hardware keypresses. Use if the game blocks virtual Roblox input.",
		[3] = "Natural Move: Calls Humanoid:Move() directly. Smooth, requires a standard Humanoid.",
		[4] = "Natural MoveTo: Calls Humanoid:MoveTo() per waypoint. Good fallback for standard Humanoids.",
		[5] = "Velocity Assist: Blends Humanoid:Move() with AssemblyLinearVelocity to push through resistance."
	},
	ZONE_TRIGGERS = { "enter", "floor_inside", "floor_anywhere" },
	ZONE_TRIGGER_LABELS = {
		enter = "On Enter",
		floor_inside = "Floor (In)",
		floor_anywhere = "Floor (Any)"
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
		LeftAlt = "LAlt", RightAlt = "RAlt", Minus = "-", Equals = "=", Backquote = "`",
		RightBracket = "]", LeftBracket = "["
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

-- Changelog History (with dates)
local CHANGELOG = {
	{
		version = "V-1.0.4",
		date = "11/28/26",
		tag = "NEW",
		tagColor = Color3.fromRGB(52, 222, 134),
		notes = {
			"Added live draft Zone corner preview visuals (beacons + connecting lines) before saving, and toggle-to-grey on C1-C4 buttons to remove and reset corners",
			"Upgraded Macro POS Walk layers to sequential 'Walking' and 'Stopped Walking' actions (just like key DOWN/UP) running in exact top-to-bottom order",
			"Added '+ Rec' on saved Macro cards to record and append extra keystrokes directly onto an existing preset",
			"Fixed expanded Macro collapse bug, Escape keybind clearing bug, stuck-key release on macro stop, and Auto Join listener cleanup on unload"
		}
	},
	{
		version = "V-1.0.3",
		date = "11/28/26",
		tag = "PREV",
		tagColor = Color3.fromRGB(132, 94, 247),
		notes = {
			"Added Notifications category in Settings (Macro, POS, Zone, and Other toggles) and made the minimize toast show only once per launch",
			"Added per-macro Delay Between Keys / Layers (ms), editable Wait row durations, and an editable cycle count box for Amount mode",
			"Rebuilt Auto Join with an event-driven cache for zero FPS drop and upgraded FPS Optimized Mode to strip shadows, bloom, glows, and tweens",
			"Fixed POS Calculator & Zones character detection for custom rigs, restored the Theme Studio HSV picker & categorized Settings, added visible resize grip dots, and added release dates to News"
		}
	},
	{
		version = "V-1.0.2",
		date = "11/28/26",
		tag = "PREV",
		tagColor = Color3.fromRGB(132, 94, 247),
		notes = {
			"TG Macro-Style Action Layers: recorded keys, clicks, and waits now appear as individual rows with ▲ / ▼ reordering and highlighted Spot / When buttons",
			"Added Auto Join tab: detects 'Join Spot' on any court (ignores 'Leave Spot'), supports Instant or custom delay (sec), and triggers via Keybind or Box Click",
			"Made POS and Macro profile names directly editable with automatic link syncing across Zones and Macro layers",
			"Added two-tier help system: tiny circled (i) badges on non-obvious controls + 3.5s hover tooltips on obvious buttons",
			"Fixed minimize toast width so the reopen keybind never cuts off, and fixed the Zones tab header overlap"
		}
	},
	{
		version = "V-1.0.1",
		date = "11/27/26",
		tag = "PREV",
		tagColor = Color3.fromRGB(132, 94, 247),
		notes = {
			"Added Zones tab: 4-corner polygon creator (C1-C4) with pure 2D (X, Z) detection, multi-zone layering, and optional glowing floor visuals",
			"Added Dual Zone Links (Macro + POS Profile), 3-way Trigger Mode (On Enter / Floor Change Inside / Floor Change Anywhere), and On-Exit Stop vs. Allow to Finish",
			"Upgraded Macros with Layers (Record, POS Walk, Wait) and scrollable sidebar tabs"
		}
	},
	{
		version = "V-1.0.0",
		date = "11/27/26",
		tag = "1'ST RELEASE",
		tagColor = Color3.fromRGB(245, 145, 42),
		notes = {
			"Official launch of Chicken Wing Burger Hub with encrypted password protection, Macro Suite, POS Calculator, Theme Studio, and Settings"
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
	-- Notification Categories
	macroNotifications = false,
	posNotifications = true,
	zoneNotifications = true,
	otherNotifications = true,
	zoneVisualsMaster = true,
	debugMenu = false,
	lastSeenVersion = "",
	-- Auto Join Settings
	autoJoinEnabled = false,
	autoJoinDelaySec = 0,
	autoJoinMode = "key", -- "key" | "click"
	autoJoinKey = Enum.KeyCode.RightBracket
}

-- Runtime State
local state = {
	unloaded = false,
	authenticated = false,
	isRecording = false,
	isPaused = false,
	recordingTargetMacro = nil, -- nil = new profile buffer; string = append to existing macro
	isMinimized = false,
	hasShownMinNotify = false,
	activeTab = "main",
	isResizing = false,
	activeToast = nil,
	tooltipToken = 0,
	bindingTarget = nil,
	bindingProfileName = nil,
	pendingEvents = {},
	recordedHeldKeys = {},
	recordedHeldMouse = {},
	lastEventTime = 0,
	selectedKey = Enum.KeyCode.F6,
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
	posSendingKey = false,
	posBindTarget = nil,
	posActiveProfile = nil,
	posActiveZoneId = nil,
	posActiveMacro = nil,
	posProfiles = {},
	posHeldKeys = {},
	cachedHum = nil,
	cachedRoot = nil,
	lastCharScan = 0,
	-- Zones Runtime State
	zoneDraftCorners = { nil, nil, nil, nil },
	zoneDraftMacro = nil,
	zoneDraftPos = nil,
	zones = {},
	zoneVisualFolder = nil,
	-- Auto Join Runtime State (Event-Driven Cache = Zero FPS Drop)
	autoJoinCache = {},
	autoJoinCacheBuilt = false,
	autoJoinSeenAt = 0,
	autoJoinCooldownUntil = 0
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

local UI = {
	bloomLayers = {},
	bloomGradients = {},
	surfaceCards = {},
	rowCards = {},
	pillButtons = {},
	scrollFrames = {},
	categoryLabels = {},
	toggleRefreshers = {},
	sidebarTabs = {},
	resizeHandles = {},
	gripDots = {},
	pages = {},
	zoneCornerBtns = {},
	infoBadges = {}
}

local F = {}

----------------------------------------------------------------
-- PASSWORD VERIFICATION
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

function F.computePaletteFromHex(hexStr, preserveHue)
	local primary, normalized = F.parseHexColor(hexStr)
	if not primary then
		primary = Color3.fromRGB(132, 94, 247)
		normalized = "#845EF7"
	end
	settings.accentHex = normalized

	local h, s, v = primary:ToHSV()
	if not preserveHue and s > 0.001 and v > 0.001 then
		state.pickerH = h
	end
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

-- Convert raw recorded events into TG Macro-style individual action layers
function F.eventsToActionLayers(events)
	local out = {}
	for _, ev in ipairs(events or {}) do
		local dMs = math.floor((tonumber(ev.delay) or 0) * 1000 + 0.5)
		if dMs >= 5 then
			out[#out + 1] = {
				kind = "wait",
				enabled = true,
				waitMs = dMs
			}
		end
		if ev.type == "Key" and ev.keyCode then
			out[#out + 1] = {
				kind = "key",
				enabled = true,
				keyCode = ev.keyCode,
				isDown = (ev.isDown == true)
			}
		elseif ev.type == "Mouse" then
			out[#out + 1] = {
				kind = "mouse",
				enabled = true,
				button = ev.button or 0,
				x = ev.x or 0,
				y = ev.y or 0,
				isDown = (ev.isDown == true)
			}
		end
	end
	return out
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
			posNotifications = settings.posNotifications,
			zoneNotifications = settings.zoneNotifications,
			otherNotifications = settings.otherNotifications,
			zoneVisualsMaster = settings.zoneVisualsMaster,
			debugMenu = settings.debugMenu,
			lastSeenVersion = settings.lastSeenVersion,
			autoJoinEnabled = settings.autoJoinEnabled,
			autoJoinDelaySec = settings.autoJoinDelaySec,
			autoJoinMode = settings.autoJoinMode,
			autoJoinKey = settings.autoJoinKey.Name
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
		if type(decoded.posNotifications) == "boolean" then settings.posNotifications = decoded.posNotifications end
		if type(decoded.zoneNotifications) == "boolean" then settings.zoneNotifications = decoded.zoneNotifications end
		if type(decoded.otherNotifications) == "boolean" then settings.otherNotifications = decoded.otherNotifications end
		if type(decoded.zoneVisualsMaster) == "boolean" then settings.zoneVisualsMaster = decoded.zoneVisualsMaster end
		if type(decoded.debugMenu) == "boolean" then settings.debugMenu = decoded.debugMenu end
		if type(decoded.lastSeenVersion) == "string" then settings.lastSeenVersion = decoded.lastSeenVersion end
		if type(decoded.autoJoinEnabled) == "boolean" then settings.autoJoinEnabled = decoded.autoJoinEnabled end
		if tonumber(decoded.autoJoinDelaySec) then
			settings.autoJoinDelaySec = math.clamp(tonumber(decoded.autoJoinDelaySec), 0, 60)
		end
		if decoded.autoJoinMode == "key" or decoded.autoJoinMode == "click" then
			settings.autoJoinMode = decoded.autoJoinMode
		end
		settings.autoJoinKey = F.getKeyEnum(decoded.autoJoinKey, settings.autoJoinKey)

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

function F.saveProfilesToDisk()
	if not CFG.hasFileAPI then return end
	local serializable = {}
	for name, data in pairs(state.profiles) do
		local serLayers = {}
		for _, lay in ipairs(data.layers or {}) do
			serLayers[#serLayers + 1] = {
				kind = lay.kind,
				enabled = (lay.enabled ~= false),
				keyName = lay.keyCode and lay.keyCode.Name or nil,
				isDown = (lay.isDown == true),
				button = lay.button,
				x = lay.x,
				y = lay.y,
				posName = lay.posName,
				posAction = lay.posAction or "start",
				waitMs = lay.waitMs or 250
			}
		end
		serializable[name] = {
			keyName = data.key.Name,
			mode = data.mode or "loop",
			repeatCount = data.repeatCount or 3,
			layerDelayMs = math.clamp(math.floor(tonumber(data.layerDelayMs) or 0), 0, 60000),
			waitEnabled = data.waitEnabled == true,
			waitMs = math.clamp(math.floor(tonumber(data.waitMs) or 500), 0, 600000),
			layers = serLayers
		}
	end
	pcall(function() writefile(CFG.SAVE_FILE, S.Http:JSONEncode(serializable)) end)
end

function F.loadProfilesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.SAVE_FILE) then return end
	local ok, decoded = pcall(function() return S.Http:JSONDecode(readfile(CFG.SAVE_FILE)) end)
	if ok and type(decoded) == "table" then
		for name, data in pairs(decoded) do
			local layers = {}
			if type(data.layers) == "table" and #data.layers > 0 then
				for _, lay in ipairs(data.layers) do
					if lay.kind == "record" and type(lay.events) == "table" then
						local tmp = {}
						for _, ev in ipairs(lay.events) do
							tmp[#tmp + 1] = {
								type = ev.type,
								keyCode = F.getKeyEnum(ev.keyName, nil),
								button = ev.button, x = ev.x, y = ev.y,
								isDown = ev.isDown, delay = ev.delay
							}
						end
						for _, flat in ipairs(F.eventsToActionLayers(tmp)) do
							layers[#layers + 1] = flat
						end
					else
						local act = lay.posAction
						if act ~= "start" and act ~= "stop" then act = "start" end
						layers[#layers + 1] = {
							kind = lay.kind or "wait",
							enabled = (lay.enabled ~= false),
							keyCode = F.getKeyEnum(lay.keyName, nil),
							isDown = (lay.isDown == true),
							button = lay.button,
							x = lay.x,
							y = lay.y,
							posName = lay.posName,
							posAction = act,
							waitMs = math.clamp(math.floor(tonumber(lay.waitMs) or 250), 0, 600000)
						}
					end
				end
			elseif type(data.events) == "table" and #data.events > 0 then
				local tmp = {}
				for _, ev in ipairs(data.events) do
					tmp[#tmp + 1] = {
						type = ev.type,
						keyCode = F.getKeyEnum(ev.keyName, nil),
						button = ev.button, x = ev.x, y = ev.y,
						isDown = ev.isDown, delay = ev.delay
					}
				end
				layers = F.eventsToActionLayers(tmp)
			end
			local mode = data.mode
			if mode ~= "loop" and mode ~= "amount" and mode ~= "single" then mode = "loop" end
			state.profiles[name] = {
				key = F.getKeyEnum(data.keyName, Enum.KeyCode.Unknown),
				mode = mode,
				repeatCount = math.max(1, math.floor(tonumber(data.repeatCount) or 3)),
				layerDelayMs = math.clamp(math.floor(tonumber(data.layerDelayMs) or 0), 0, 60000),
				waitEnabled = (data.waitEnabled == true),
				waitMs = math.clamp(math.floor(tonumber(data.waitMs) or 500), 0, 600000),
				layers = layers,
				running = false,
				stopAfterCycle = false,
				runId = 0,
				heldKeys = {},
				heldMouse = {}
			}
		end
	end
end

function F.savePosProfilesToDisk()
	if not CFG.hasFileAPI then return end
	local out = {}
	for _, p in ipairs(state.posProfiles) do
		out[#out + 1] = {
			name = p.name, x = p.pos.X, y = p.pos.Y, z = p.pos.Z,
			keyName = p.key and p.key.Name or nil
		}
	end
	pcall(function() writefile(CFG.POS_FILE, S.Http:JSONEncode(out)) end)
end

function F.loadPosProfilesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.POS_FILE) then return end
	local ok, decoded = pcall(function() return S.Http:JSONDecode(readfile(CFG.POS_FILE)) end)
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
			id = z.id, name = z.name, corners = cs,
			macroName = z.macroName, posName = z.posName,
			triggerMode = z.triggerMode or "enter",
			allowFinish = (z.allowFinish == true),
			armed = (z.armed == true),
			showVisual = (z.showVisual ~= false)
		}
	end
	pcall(function() writefile(CFG.ZONES_FILE, S.Http:JSONEncode(out)) end)
end

function F.loadZonesFromDisk()
	if not CFG.hasFileAPI or not isfile(CFG.ZONES_FILE) then return end
	local ok, decoded = pcall(function() return S.Http:JSONDecode(readfile(CFG.ZONES_FILE)) end)
	if ok and type(decoded) == "table" then
		table.clear(state.zones)
		for _, z in ipairs(decoded) do
			if type(z.corners) == "table" and #z.corners == 4 then
				local cs, valid = {}, true
				for i = 1, 4 do
					local c = z.corners[i]
					if type(c) == "table" and type(c.x) == "number" and type(c.y) == "number" and type(c.z) == "number" then
						cs[i] = Vector3.new(c.x, c.y, c.z)
					else
						valid = false break
					end
				end
				if valid then
					state.zones[#state.zones + 1] = {
						id = z.id or ("z_" .. tostring(math.random(10000, 99999))),
						name = tostring(z.name or ("Zone #" .. (#state.zones + 1))),
						corners = cs, macroName = z.macroName, posName = z.posName,
						triggerMode = z.triggerMode or "enter",
						allowFinish = (z.allowFinish == true),
						armed = (z.armed == true),
						showVisual = (z.showVisual ~= false),
						active = false, baseline = nil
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
		local ok, svc = pcall(function() return game:GetService("VirtualInputManager") end)
		if ok and svc then state.vimService = svc end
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
			if ok then state.posHeldKeys[kc] = "vk" return true end
		end
		return false
	end
	local vim = F.getVIM()
	if vim then
		state.posSendingKey = true
		local ok = pcall(function() vim:SendKeyEvent(true, kc, false, game) end)
		state.posSendingKey = false
		if ok then state.posHeldKeys[kc] = "vim" return true end
	end
	if vk and CFG.hasKeyAPI then
		state.posSendingKey = true
		local ok = pcall(function() keypress(vk) end)
		state.posSendingKey = false
		if ok then state.posHeldKeys[kc] = "vk" return true end
	end
	return false
end

function F.releaseAllPosKeys()
	local toRelease = {}
	for kc in pairs(state.posHeldKeys) do toRelease[#toRelease + 1] = kc end
	for i = 1, #toRelease do F.setPosVirtualKey(toRelease[i], false, false) end
	table.clear(state.posHeldKeys)
end

function F.tapPosJump(preferOS)
	if F.setPosVirtualKey(Enum.KeyCode.Space, true, preferOS) then
		task.delay(0.08, function() F.setPosVirtualKey(Enum.KeyCode.Space, false, preferOS) end)
	end
end

----------------------------------------------------------------
-- UI PRIMITIVES & TWO-TIER TOOLTIP / (i) BADGE ENGINE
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
		if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end))
	F.addConn(S.UIS.WindowFocusReleased:Connect(function() dragging = false end))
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
-- SCREEN GUI ROOT, FLOATING TOOLTIP & PASSWORD GATE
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

	local tipOuter = Instance.new("Frame", gui)
	tipOuter.Name = "GlobalTooltip"
	tipOuter.Size = UDim2.new(0, 230, 0, 48)
	tipOuter.BackgroundColor3 = THEME.Accent
	tipOuter.BorderSizePixel = 0
	tipOuter.Visible = false
	tipOuter.ZIndex = 90
	F.addCorner(tipOuter, UDim.new(0, 10))
	UI.TooltipOuter = tipOuter

	local tipInner = Instance.new("Frame", tipOuter)
	tipInner.Position = UDim2.new(0, 1, 0, 1)
	tipInner.Size = UDim2.new(1, -2, 1, -2)
	tipInner.BackgroundColor3 = THEME.Bg
	tipInner.BorderSizePixel = 0
	tipInner.ZIndex = 91
	F.addCorner(tipInner, UDim.new(0, 9))
	UI.TooltipInner = tipInner

	local tipLbl = Instance.new("TextLabel", tipInner)
	tipLbl.Position = UDim2.new(0, 8, 0, 6)
	tipLbl.Size = UDim2.new(1, -16, 1, -12)
	tipLbl.BackgroundTransparency = 1
	tipLbl.TextColor3 = THEME.Text
	tipLbl.Font = Enum.Font.GothamMedium
	tipLbl.TextSize = 11
	tipLbl.TextWrapped = true
	tipLbl.TextXAlignment = Enum.TextXAlignment.Left
	tipLbl.TextYAlignment = Enum.TextYAlignment.Top
	tipLbl.ZIndex = 92
	UI.TooltipText = tipLbl
end

function F.showTooltip(textOrFn, anchorObj)
	if state.unloaded or not UI.TooltipOuter then return end
	local msg = (type(textOrFn) == "function") and textOrFn() or tostring(textOrFn or "")
	if msg == "" then return end

	local w = math.clamp(#msg * 6 + 24, 150, 250)
	local charsPerLine = math.max(20, math.floor((w - 16) / 6.2))
	local lines = math.max(1, math.ceil(#msg / charsPerLine))
	local h = (lines * 15) + 14

	UI.TooltipOuter.BackgroundColor3 = THEME.Accent
	UI.TooltipInner.BackgroundColor3 = THEME.Bg
	UI.TooltipText.Text = msg
	UI.TooltipOuter.Size = UDim2.new(0, w, 0, h)

	local cam = workspace.CurrentCamera
	local vpSize = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local px, py
	if anchorObj and anchorObj.Parent then
		local ap, as = anchorObj.AbsolutePosition, anchorObj.AbsoluteSize
		px = ap.X + as.X + 6
		py = ap.Y - 4
		if px + w > vpSize.X - 10 then
			px = ap.X - w - 6
		end
	else
		px, py = mouse.X + 14, mouse.Y + 14
	end
	px = math.clamp(px, 8, math.max(8, vpSize.X - w - 8))
	py = math.clamp(py, 8, math.max(8, vpSize.Y - h - 8))

	UI.TooltipOuter.Position = UDim2.new(0, math.floor(px), 0, math.floor(py))
	UI.TooltipOuter.Visible = true
end

function F.hideTooltip()
	state.tooltipToken += 1
	if UI.TooltipOuter then
		UI.TooltipOuter.Visible = false
	end
end

function F.attachInfoBadge(parent, textOrFn, offsetX, offsetY)
	local badge = Instance.new("TextButton", parent)
	badge.Name = "InfoBadge"
	badge.Size = UDim2.new(0, 14, 0, 14)
	badge.Position = UDim2.new(1, offsetX or -16, 0, offsetY or 2)
	badge.BackgroundColor3 = THEME.PillIdle
	badge.Text = "i"
	badge.TextColor3 = THEME.SubText
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 9
	badge.AutoButtonColor = false
	badge.BorderSizePixel = 0
	badge.ZIndex = (parent.ZIndex or 4) + 5
	F.addCorner(badge, UDim.new(1, 0))

	badge.MouseEnter:Connect(function()
		badge.BackgroundColor3 = THEME.Accent
		badge.TextColor3 = THEME.AccentText
		F.showTooltip(textOrFn, badge)
	end)
	badge.MouseLeave:Connect(function()
		badge.BackgroundColor3 = THEME.PillIdle
		badge.TextColor3 = THEME.SubText
		F.hideTooltip()
	end)
	badge.MouseButton1Click:Connect(function()
		F.showTooltip(textOrFn, badge)
	end)

	UI.infoBadges[#UI.infoBadges + 1] = badge
	return badge
end

function F.attachDelayedTooltip(target, textOrFn, delaySec)
	local waitTime = delaySec or 3.5
	local myToken = 0
	target.MouseEnter:Connect(function()
		state.tooltipToken += 1
		myToken = state.tooltipToken
		task.delay(waitTime, function()
			if not state.unloaded and state.tooltipToken == myToken and target and target.Parent then
				F.showTooltip(textOrFn, target)
			end
		end)
	end)
	target.MouseLeave:Connect(function()
		if state.tooltipToken == myToken then
			F.hideTooltip()
		end
	end)
	target.MouseButton1Down:Connect(function()
		if state.tooltipToken == myToken then
			F.hideTooltip()
		end
	end)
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
				if gateOuter and gateOuter.Parent then pcall(function() gateOuter:Destroy() end) end
				if not state.unloaded and onUnlock then onUnlock() end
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
-- CHICKEN WING BURGER HUB  |  V-1.0.4
-- PART 2 OF 4: Shell, Scrollable Sidebar, Macros, POS, Zones & Auto Join Pages
-- ============================================================================

local function regSurface(obj)
	UI.surfaceCards[#UI.surfaceCards + 1] = obj
	return obj
end

local function regRow(obj)
	UI.rowCards[#UI.rowCards + 1] = obj
	return obj
end

local function regScroll(obj)
	UI.scrollFrames[#UI.scrollFrames + 1] = obj
	return obj
end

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

	-- Ambient Drop Shadows (hidden automatically in FPS Optimized Mode)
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
	F.attachDelayedTooltip(UI.MinBtn, "Minimize the hub window. Press your Hide/Show UI key to reopen.")

	UI.UnloadBtn = F.makePillButton(hdr, "×", UDim2.new(1, -36, 0.5, -13), UDim2.new(0, 26, 0, 26), THEME.Red)
	UI.UnloadBtn.TextSize = 16
	F.attachDelayedTooltip(UI.UnloadBtn, "Completely unload and close Chicken Wing Burger Hub.")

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

	local holder = regScroll(Instance.new("ScrollingFrame", sb))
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
		{ "autojoin", "Auto Join" },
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
-- CONTENT VIEWPORT + PAGES 1..4 (MACROS, POS, ZONES, AUTO JOIN)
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

	-- ================= PAGE 1: HOME (MACROS) =================
	local mainPage = Instance.new("Frame", vp)
	mainPage.Size = UDim2.new(1, 0, 1, 0)
	mainPage.BackgroundTransparency = 1
	UI.pages.main = mainPage

	local ctrl = Instance.new("Frame", mainPage)
	ctrl.BackgroundTransparency = 1
	UI.ControlsPanel = ctrl

	UI.StatusPill = regSurface(Instance.new("Frame", ctrl))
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

	UI.NameBox = regSurface(Instance.new("TextBox", ctrl))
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

	UI.BindBtn = regSurface(F.makePillButton(ctrl, "Key: F6", UDim2.new(0.58, 4, 0, 70), UDim2.new(0.42, -4, 0, 30), THEME.Surface))
	UI.BindBtn.TextSize = 11
	F.attachInfoBadge(UI.BindBtn, "Sets the trigger hotkey for the macro you are about to save.", -15, 2)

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
	UI.ListHeader.Text = "SAVED PROFILES  •  CLICK NAME TO RENAME"
	UI.ListHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.ListHeader.TextColor3 = THEME.SubText
	UI.ListHeader.Font = Enum.Font.GothamBold
	UI.ListHeader.TextSize = 9

	UI.ProfileContainer = regSurface(Instance.new("Frame", profs))
	UI.ProfileContainer.Position = UDim2.new(0, 0, 0, 18)
	UI.ProfileContainer.Size = UDim2.new(1, 0, 1, -18)
	UI.ProfileContainer.BackgroundColor3 = THEME.Surface
	UI.ProfileContainer.BackgroundTransparency = 0.15
	UI.ProfileContainer.BorderSizePixel = 0
	F.addCorner(UI.ProfileContainer, UDim.new(0, 16))

	UI.ProfileScroll = regScroll(Instance.new("ScrollingFrame", UI.ProfileContainer))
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

	UI.PosCoordCard = regSurface(Instance.new("Frame", pLeft))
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

	UI.PosTargetBox = regSurface(Instance.new("TextBox", pLeft))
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
	F.attachInfoBadge(UI.PosModeBtn, function()
		return CFG.POS_METHOD_DESC[state.posWalkMode] or "Cycles between the 5 movement backends."
	end, -16, 2)

	UI.PosStatusPill = regSurface(Instance.new("Frame", pLeft))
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
	UI.PosHeaderRight.Text = "PROFILES & HOTKEYS  •  CLICK NAME TO RENAME"
	UI.PosHeaderRight.TextXAlignment = Enum.TextXAlignment.Left
	UI.PosHeaderRight.TextColor3 = THEME.SubText
	UI.PosHeaderRight.Font = Enum.Font.GothamBold
	UI.PosHeaderRight.TextSize = 9

	UI.PosNameBox = regSurface(Instance.new("TextBox", pRight))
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

	UI.PosListCard = regSurface(Instance.new("Frame", pRight))
	UI.PosListCard.Position = UDim2.new(0, 0, 0, 52)
	UI.PosListCard.Size = UDim2.new(1, 0, 1, -52)
	UI.PosListCard.BackgroundColor3 = THEME.Surface
	UI.PosListCard.BackgroundTransparency = 0.15
	UI.PosListCard.BorderSizePixel = 0
	F.addCorner(UI.PosListCard, UDim.new(0, 14))

	UI.PosList = regScroll(Instance.new("ScrollingFrame", UI.PosListCard))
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

	-- ================= PAGE 3: ZONES =================
	local zonesPage = Instance.new("Frame", vp)
	zonesPage.Size = UDim2.new(1, 0, 1, 0)
	zonesPage.BackgroundTransparency = 1
	zonesPage.Visible = false
	UI.pages.zones = zonesPage

	local zCreate = Instance.new("Frame", zonesPage)
	zCreate.BackgroundTransparency = 1
	UI.ZoneCreatorPanel = zCreate

	UI.ZoneHeaderLeft = Instance.new("TextLabel", zCreate)
	UI.ZoneHeaderLeft.Size = UDim2.new(1, -104, 0, 16)
	UI.ZoneHeaderLeft.BackgroundTransparency = 1
	UI.ZoneHeaderLeft.Text = "CREATE 4-CORNER ZONE"
	UI.ZoneHeaderLeft.TextXAlignment = Enum.TextXAlignment.Left
	UI.ZoneHeaderLeft.TextColor3 = THEME.SubText
	UI.ZoneHeaderLeft.Font = Enum.Font.GothamBold
	UI.ZoneHeaderLeft.TextSize = 9
	UI.ZoneHeaderLeft.TextTruncate = Enum.TextTruncate.AtEnd

	UI.ZoneMasterVisBtn = F.makePillButton(
		zCreate,
		settings.zoneVisualsMaster and "Visuals: ON" or "Visuals: OFF",
		UDim2.new(1, -96, 0, -2),
		UDim2.new(0, 96, 0, 20),
		settings.zoneVisualsMaster and THEME.Accent or THEME.PillIdle
	)
	UI.ZoneMasterVisBtn.TextSize = 10
	UI.ZoneMasterVisBtn.TextColor3 = settings.zoneVisualsMaster and THEME.AccentText or THEME.SubText
	F.attachInfoBadge(UI.ZoneMasterVisBtn, "Master toggle for glowing client-side floor outlines (including live draft corner previews).", -14, -4)

	UI.ZoneNameBox = regSurface(Instance.new("TextBox", zCreate))
	UI.ZoneNameBox.Position = UDim2.new(0, 0, 0, 24)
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

	UI.ZoneClearBtn = F.makePillButton(zCreate, "Clear", UDim2.new(1, -58, 0, 24), UDim2.new(0, 58, 0, 28), THEME.PillIdle)
	UI.ZoneClearBtn.TextSize = 10
	F.attachDelayedTooltip(UI.ZoneClearBtn, "Clears your 4 draft corners and resets Macro/POS links.")

	local cRow = Instance.new("Frame", zCreate)
	cRow.Position = UDim2.new(0, 0, 0, 58)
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
	F.attachInfoBadge(cRow, "Click Set C1-C4 to place corners with live floor preview. Click a green corner again to clear it back to grey, then click again to set a new spot.", -14, -4)

	UI.ZoneMacroLinkBtn = regSurface(F.makePillButton(zCreate, "Macro: None", UDim2.new(0, 0, 0, 92), UDim2.new(0.5, -3, 0, 26), THEME.Surface))
	UI.ZoneMacroLinkBtn.TextSize = 10
	UI.ZoneMacroLinkBtn.TextTruncate = Enum.TextTruncate.AtEnd
	F.attachInfoBadge(UI.ZoneMacroLinkBtn, "Optional: cycles a saved Macro to trigger when this zone activates.", -14, 1)

	UI.ZonePosLinkBtn = regSurface(F.makePillButton(zCreate, "POS: None", UDim2.new(0.5, 3, 0, 92), UDim2.new(0.5, -3, 0, 26), THEME.Surface))
	UI.ZonePosLinkBtn.TextSize = 10
	UI.ZonePosLinkBtn.TextTruncate = Enum.TextTruncate.AtEnd
	F.attachInfoBadge(UI.ZonePosLinkBtn, "Optional: cycles a saved POS spot to walk to when this zone activates.", -14, 1)

	UI.ZoneSaveBtn = F.makePillButton(zCreate, "+ Save Zone (0/4 Corners)", UDim2.new(0, 0, 0, 124), UDim2.new(1, 0, 0, 30), THEME.Accent)
	UI.ZoneSaveBtn.Font = Enum.Font.GothamBold
	UI.ZoneSaveBtn.TextSize = 11
	UI.ZoneSaveBtn.TextColor3 = THEME.AccentText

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

	UI.ZoneListCard = regSurface(Instance.new("Frame", zListPanel))
	UI.ZoneListCard.Position = UDim2.new(0, 0, 0, 18)
	UI.ZoneListCard.Size = UDim2.new(1, 0, 1, -18)
	UI.ZoneListCard.BackgroundColor3 = THEME.Surface
	UI.ZoneListCard.BackgroundTransparency = 0.15
	UI.ZoneListCard.BorderSizePixel = 0
	F.addCorner(UI.ZoneListCard, UDim.new(0, 14))

	UI.ZoneListScroll = regScroll(Instance.new("ScrollingFrame", UI.ZoneListCard))
	UI.ZoneListScroll.Position = UDim2.new(0, 6, 0, 6)
	UI.ZoneListScroll.Size = UDim2.new(1, -12, 1, -12)
	UI.ZoneListScroll.BackgroundTransparency = 1
	UI.ZoneListScroll.BorderSizePixel = 0
	UI.ZoneListScroll.ScrollBarThickness = 3
	UI.ZoneListScroll.ScrollBarImageColor3 = THEME.Accent
	UI.ZoneListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

	-- ================= PAGE 4: AUTO JOIN (COURT SPOT WATCHER) =================
	local ajPage = Instance.new("Frame", vp)
	ajPage.Size = UDim2.new(1, 0, 1, 0)
	ajPage.BackgroundTransparency = 1
	ajPage.Visible = false
	UI.pages.autojoin = ajPage

	UI.AutoJoinHeader = Instance.new("TextLabel", ajPage)
	UI.AutoJoinHeader.Position = UDim2.new(0, 16, 0, 12)
	UI.AutoJoinHeader.Size = UDim2.new(1, -32, 0, 16)
	UI.AutoJoinHeader.BackgroundTransparency = 1
	UI.AutoJoinHeader.Text = "AUTO JOIN COURT SPOTS  •  WORKS ON ALL COURTS"
	UI.AutoJoinHeader.TextXAlignment = Enum.TextXAlignment.Left
	UI.AutoJoinHeader.TextColor3 = THEME.SubText
	UI.AutoJoinHeader.Font = Enum.Font.GothamBold
	UI.AutoJoinHeader.TextSize = 10

	local ajCard = regSurface(Instance.new("Frame", ajPage))
	ajCard.Position = UDim2.new(0, 14, 0, 34)
	ajCard.Size = UDim2.new(1, -28, 0, 224)
	ajCard.BackgroundColor3 = THEME.Surface
	ajCard.BorderSizePixel = 0
	F.addCorner(ajCard, UDim.new(0, 16))
	UI.AutoJoinCard = ajCard

	-- Row 1: Enable Auto Join Toggle
	local ajRow1 = regRow(Instance.new("Frame", ajCard))
	ajRow1.Position = UDim2.new(0, 12, 0, 10)
	ajRow1.Size = UDim2.new(1, -24, 0, 42)
	ajRow1.BackgroundColor3 = THEME.Row
	ajRow1.BorderSizePixel = 0
	F.addCorner(ajRow1, UDim.new(0, 12))
	UI.AutoJoinRow1 = ajRow1

	local ajR1Lbl = Instance.new("TextLabel", ajRow1)
	ajR1Lbl.Position = UDim2.new(0, 12, 0, 0)
	ajR1Lbl.Size = UDim2.new(1, -92, 1, 0)
	ajR1Lbl.BackgroundTransparency = 1
	ajR1Lbl.Text = "Enable Auto Join"
	ajR1Lbl.TextXAlignment = Enum.TextXAlignment.Left
	ajR1Lbl.TextColor3 = THEME.Text
	ajR1Lbl.Font = Enum.Font.GothamBold
	ajR1Lbl.TextSize = 12

	F.makeToggleSwitch(ajRow1, settings.autoJoinEnabled, function(val)
		settings.autoJoinEnabled = val
		state.autoJoinSeenAt = 0
		F.saveSettingsToDisk()
		if val and F.ensureAutoJoinCache then
			F.ensureAutoJoinCache()
		end
		if UI.AutoJoinStatusLbl then
			UI.AutoJoinStatusLbl.Text = val and "Watching for 'Join Spot' on any court..." or "Disabled  •  Toggle ON to watch"
		end
	end)
	F.attachInfoBadge(ajRow1, "Watches your screen for any court's 'Join Spot' prompt and joins automatically. Ignores 'Leave Spot' so it never steps off.", -76, 14)

	-- Row 2: Join Delay (Seconds) — 0 = Instant
	local ajRow2 = regRow(Instance.new("Frame", ajCard))
	ajRow2.Position = UDim2.new(0, 12, 0, 60)
	ajRow2.Size = UDim2.new(1, -24, 0, 42)
	ajRow2.BackgroundColor3 = THEME.Row
	ajRow2.BorderSizePixel = 0
	F.addCorner(ajRow2, UDim.new(0, 12))
	UI.AutoJoinRow2 = ajRow2

	local ajR2Lbl = Instance.new("TextLabel", ajRow2)
	ajR2Lbl.Position = UDim2.new(0, 12, 0, 0)
	ajR2Lbl.Size = UDim2.new(1, -134, 1, 0)
	ajR2Lbl.BackgroundTransparency = 1
	ajR2Lbl.Text = "Join Delay (Seconds, 0 = Instant)"
	ajR2Lbl.TextXAlignment = Enum.TextXAlignment.Left
	ajR2Lbl.TextColor3 = THEME.Text
	ajR2Lbl.Font = Enum.Font.GothamSemibold
	ajR2Lbl.TextSize = 11
	ajR2Lbl.TextTruncate = Enum.TextTruncate.AtEnd

	UI.AutoJoinDelayBox = Instance.new("TextBox", ajRow2)
	UI.AutoJoinDelayBox.Position = UDim2.new(1, -94, 0.5, -12)
	UI.AutoJoinDelayBox.Size = UDim2.new(0, 82, 0, 24)
	UI.AutoJoinDelayBox.BackgroundColor3 = THEME.PillIdle
	UI.AutoJoinDelayBox.Text = tostring(settings.autoJoinDelaySec)
	UI.AutoJoinDelayBox.PlaceholderText = "0"
	UI.AutoJoinDelayBox.TextColor3 = THEME.Text
	UI.AutoJoinDelayBox.Font = Enum.Font.GothamBold
	UI.AutoJoinDelayBox.TextSize = 12
	UI.AutoJoinDelayBox.BorderSizePixel = 0
	F.addCorner(UI.AutoJoinDelayBox, UDim.new(1, 0))
	F.attachInfoBadge(ajRow2, "Set to 0 to join instantly when 'Join Spot' appears, or enter seconds (e.g. 0.5 or 2) to wait before joining.", -116, 14)

	-- Row 3: Trigger Method (Press Keybind vs Click Box)
	local ajRow3 = regRow(Instance.new("Frame", ajCard))
	ajRow3.Position = UDim2.new(0, 12, 0, 110)
	ajRow3.Size = UDim2.new(1, -24, 0, 42)
	ajRow3.BackgroundColor3 = THEME.Row
	ajRow3.BorderSizePixel = 0
	F.addCorner(ajRow3, UDim.new(0, 12))
	UI.AutoJoinRow3 = ajRow3

	local ajR3Lbl = Instance.new("TextLabel", ajRow3)
	ajR3Lbl.Position = UDim2.new(0, 12, 0, 0)
	ajR3Lbl.Size = UDim2.new(1, -200, 1, 0)
	ajR3Lbl.BackgroundTransparency = 1
	ajR3Lbl.Text = "Trigger Method & Key"
	ajR3Lbl.TextXAlignment = Enum.TextXAlignment.Left
	ajR3Lbl.TextColor3 = THEME.Text
	ajR3Lbl.Font = Enum.Font.GothamSemibold
	ajR3Lbl.TextSize = 11
	ajR3Lbl.TextTruncate = Enum.TextTruncate.AtEnd

	UI.AutoJoinModeBtn = F.makePillButton(
		ajRow3,
		settings.autoJoinMode == "click" and "Click Box" or "Press Key",
		UDim2.new(1, -162, 0.5, -12),
		UDim2.new(0, 76, 0, 24),
		THEME.Accent
	)
	UI.AutoJoinModeBtn.TextSize = 10
	UI.AutoJoinModeBtn.TextColor3 = THEME.AccentText

	UI.AutoJoinKeyBtn = F.makePillButton(
		ajRow3,
		"Key: " .. F.keyLabel(settings.autoJoinKey),
		UDim2.new(1, -80, 0.5, -12),
		UDim2.new(0, 68, 0, 24),
		THEME.PillIdle
	)
	UI.AutoJoinKeyBtn.TextSize = 10
	F.attachInfoBadge(ajRow3, "Press Key taps your court interact key (default ] or E). Click Box clicks the on-screen Join Spot prompt directly.", -184, 14)

	-- Row 4: Live Status Pill
	UI.AutoJoinStatusPill = regRow(Instance.new("Frame", ajCard))
	UI.AutoJoinStatusPill.Position = UDim2.new(0, 12, 0, 164)
	UI.AutoJoinStatusPill.Size = UDim2.new(1, -24, 0, 44)
	UI.AutoJoinStatusPill.BackgroundColor3 = THEME.Card
	UI.AutoJoinStatusPill.BorderSizePixel = 0
	F.addCorner(UI.AutoJoinStatusPill, UDim.new(0, 12))

	UI.AutoJoinStatusLbl = Instance.new("TextLabel", UI.AutoJoinStatusPill)
	UI.AutoJoinStatusLbl.Position = UDim2.new(0, 12, 0, 0)
	UI.AutoJoinStatusLbl.Size = UDim2.new(1, -24, 1, 0)
	UI.AutoJoinStatusLbl.BackgroundTransparency = 1
	UI.AutoJoinStatusLbl.Text = settings.autoJoinEnabled and "Watching for 'Join Spot' on any court..." or "Disabled  •  Toggle ON to watch"
	UI.AutoJoinStatusLbl.TextColor3 = THEME.SubText
	UI.AutoJoinStatusLbl.Font = Enum.Font.GothamMedium
	UI.AutoJoinStatusLbl.TextSize = 11
	UI.AutoJoinStatusLbl.TextWrapped = true
	UI.AutoJoinStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
end
-- ============================================================================
-- CHICKEN WING BURGER HUB  |  V-1.0.4
-- PART 3 OF 4: News (Dates), Theme (HSV), Settings, Resize, POS, Zones & Join
-- ============================================================================

local function regSurface3(obj)
	UI.surfaceCards[#UI.surfaceCards + 1] = obj
	return obj
end

local function regRow3(obj)
	UI.rowCards[#UI.rowCards + 1] = obj
	return obj
end

local function regScroll3(obj)
	UI.scrollFrames[#UI.scrollFrames + 1] = obj
	return obj
end

----------------------------------------------------------------
-- PAGES 5..8: NEWS (WITH DATES), THEME STUDIO (HSV), SETTINGS & DEBUG
----------------------------------------------------------------
do
	local vp = UI.Viewport

	-- ================= PAGE 5: NEWS / CHANGELOG (BOTTOM-LEFT DATES) =================
	local newsPage = Instance.new("Frame", vp)
	newsPage.Size = UDim2.new(1, 0, 1, 0)
	newsPage.BackgroundTransparency = 1
	newsPage.Visible = false
	UI.pages.news = newsPage

	local nScroll = regScroll3(Instance.new("ScrollingFrame", newsPage))
	nScroll.Position = UDim2.new(0, 14, 0, 12)
	nScroll.Size = UDim2.new(1, -28, 1, -24)
	nScroll.BackgroundTransparency = 1
	nScroll.BorderSizePixel = 0
	nScroll.ScrollBarThickness = 3
	nScroll.ScrollBarImageColor3 = THEME.Accent
	UI.NewsScroll = nScroll

	local ny = 0
	for _, entry in ipairs(CHANGELOG) do
		local notesH = 0
		for _, line in ipairs(entry.notes) do
			local approxLines = math.max(1, math.ceil(#line / 54))
			notesH += (approxLines * 15) + 6
		end
		local cardH = 38 + notesH + 24

		local card = regSurface3(Instance.new("Frame", nScroll))
		card.Position = UDim2.new(0, 0, 0, ny)
		card.Size = UDim2.new(1, -6, 0, cardH)
		card.BackgroundColor3 = THEME.Surface
		card.BorderSizePixel = 0
		F.addCorner(card, UDim.new(0, 14))

		local verLbl = Instance.new("TextLabel", card)
		verLbl.Position = UDim2.new(0, 14, 0, 10)
		verLbl.Size = UDim2.new(0, 120, 0, 20)
		verLbl.BackgroundTransparency = 1
		verLbl.Text = entry.version
		verLbl.TextXAlignment = Enum.TextXAlignment.Left
		verLbl.TextColor3 = THEME.Text
		verLbl.Font = Enum.Font.GothamBlack
		verLbl.TextSize = 14

		local tag = Instance.new("TextLabel", card)
		tag.Position = UDim2.new(1, -86, 0, 10)
		tag.Size = UDim2.new(0, 74, 0, 18)
		tag.BackgroundColor3 = entry.tagColor
		tag.Text = entry.tag
		tag.TextColor3 = Color3.fromRGB(16, 18, 24)
		tag.Font = Enum.Font.GothamBold
		tag.TextSize = 9
		tag.BorderSizePixel = 0
		F.addCorner(tag, UDim.new(1, 0))

		local ly = 36
		for _, line in ipairs(entry.notes) do
			local approxLines = math.max(1, math.ceil(#line / 54))
			local lh = (approxLines * 15) + 4
			local nl = Instance.new("TextLabel", card)
			nl.Position = UDim2.new(0, 14, 0, ly)
			nl.Size = UDim2.new(1, -28, 0, lh)
			nl.BackgroundTransparency = 1
			nl.Text = "•  " .. line
			nl.TextXAlignment = Enum.TextXAlignment.Left
			nl.TextYAlignment = Enum.TextYAlignment.Top
			nl.TextWrapped = true
			nl.TextColor3 = THEME.SubText
			nl.Font = Enum.Font.GothamMedium
			nl.TextSize = 11
			ly += lh + 2
		end

		if entry.date and entry.date ~= "" then
			local dateLbl = Instance.new("TextLabel", card)
			dateLbl.Position = UDim2.new(0, 14, 1, -20)
			dateLbl.Size = UDim2.new(0, 120, 0, 14)
			dateLbl.BackgroundTransparency = 1
			dateLbl.Text = entry.date
			dateLbl.TextXAlignment = Enum.TextXAlignment.Left
			dateLbl.TextColor3 = THEME.SubText
			dateLbl.TextTransparency = 0.35
			dateLbl.Font = Enum.Font.Code
			dateLbl.TextSize = 10
		end

		ny += cardH + 10
	end
	nScroll.CanvasSize = UDim2.new(0, 0, 0, ny + 6)

	-- ================= PAGE 6: THEME STUDIO (FULL HSV PICKER) =================
	local themePage = Instance.new("Frame", vp)
	themePage.Size = UDim2.new(1, 0, 1, 0)
	themePage.BackgroundTransparency = 1
	themePage.Visible = false
	UI.pages.theme = themePage

	local tScroll = regScroll3(Instance.new("ScrollingFrame", themePage))
	tScroll.Position = UDim2.new(0, 14, 0, 12)
	tScroll.Size = UDim2.new(1, -28, 1, -24)
	tScroll.BackgroundTransparency = 1
	tScroll.BorderSizePixel = 0
	tScroll.ScrollBarThickness = 3
	tScroll.ScrollBarImageColor3 = THEME.Accent
	UI.ThemeScroll = tScroll

	local tCard = regSurface3(Instance.new("Frame", tScroll))
	tCard.Size = UDim2.new(1, -6, 0, 272)
	tCard.BackgroundColor3 = THEME.Surface
	tCard.BorderSizePixel = 0
	F.addCorner(tCard, UDim.new(0, 16))
	UI.ThemeCard = tCard

	local tHdr = Instance.new("TextLabel", tCard)
	tHdr.Position = UDim2.new(0, 14, 0, 10)
	tHdr.Size = UDim2.new(1, -28, 0, 16)
	tHdr.BackgroundTransparency = 1
	tHdr.Text = "THEME STUDIO  •  CUSTOM ACCENT & TINT"
	tHdr.TextXAlignment = Enum.TextXAlignment.Left
	tHdr.TextColor3 = THEME.SubText
	tHdr.Font = Enum.Font.GothamBold
	tHdr.TextSize = 10

	-- Saturation / Value Square
	local svBox = Instance.new("TextButton", tCard)
	svBox.Position = UDim2.new(0, 14, 0, 32)
	svBox.Size = UDim2.new(1, -54, 0, 134)
	svBox.BackgroundColor3 = Color3.fromHSV(state.pickerH, 1, 1)
	svBox.Text = ""
	svBox.AutoButtonColor = false
	svBox.BorderSizePixel = 0
	svBox.ClipsDescendants = true
	F.addCorner(svBox, UDim.new(0, 10))
	UI.SVBox = svBox

	local svWhite = Instance.new("Frame", svBox)
	svWhite.Size = UDim2.new(1, 0, 1, 0)
	svWhite.BackgroundColor3 = Color3.new(1, 1, 1)
	svWhite.BorderSizePixel = 0
	local svWhiteGrad = Instance.new("UIGradient", svWhite)
	svWhiteGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1)
	})

	local svBlack = Instance.new("Frame", svBox)
	svBlack.Size = UDim2.new(1, 0, 1, 0)
	svBlack.BackgroundColor3 = Color3.new(0, 0, 0)
	svBlack.BorderSizePixel = 0
	local svBlackGrad = Instance.new("UIGradient", svBlack)
	svBlackGrad.Rotation = 90
	svBlackGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0)
	})

	local svKnob = Instance.new("Frame", svBox)
	svKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	svKnob.Size = UDim2.new(0, 12, 0, 12)
	svKnob.Position = UDim2.new(state.pickerS, 0, 1 - state.pickerV, 0)
	svKnob.BackgroundColor3 = Color3.new(1, 1, 1)
	svKnob.BorderSizePixel = 0
	svKnob.ZIndex = 5
	F.addCorner(svKnob, UDim.new(1, 0))
	UI.SVKnob = svKnob

	-- Vertical Hue Bar
	local hueBar = Instance.new("TextButton", tCard)
	hueBar.Position = UDim2.new(1, -32, 0, 32)
	hueBar.Size = UDim2.new(0, 18, 0, 134)
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.Text = ""
	hueBar.AutoButtonColor = false
	hueBar.BorderSizePixel = 0
	F.addCorner(hueBar, UDim.new(0, 9))
	UI.HueBar = hueBar

	local hueGrad = Instance.new("UIGradient", hueBar)
	hueGrad.Rotation = 90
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
	hueKnob.Size = UDim2.new(1, 4, 0, 6)
	hueKnob.Position = UDim2.new(0.5, 0, state.pickerH, 0)
	hueKnob.BackgroundColor3 = Color3.new(1, 1, 1)
	hueKnob.BorderSizePixel = 0
	hueKnob.ZIndex = 5
	F.addCorner(hueKnob, UDim.new(1, 0))
	UI.HueKnob = hueKnob

	-- Preview Swatch + Hex Input + Apply Mode
	local previewSwatch = Instance.new("Frame", tCard)
	previewSwatch.Position = UDim2.new(0, 14, 0, 176)
	previewSwatch.Size = UDim2.new(0, 30, 0, 30)
	previewSwatch.BackgroundColor3 = THEME.Accent
	previewSwatch.BorderSizePixel = 0
	F.addCorner(previewSwatch, UDim.new(0, 8))
	UI.ThemePreview = previewSwatch

	UI.HexBox = regRow3(Instance.new("TextBox", tCard))
	UI.HexBox.Position = UDim2.new(0, 50, 0, 176)
	UI.HexBox.Size = UDim2.new(0.52, -54, 0, 30)
	UI.HexBox.BackgroundColor3 = THEME.Row
	UI.HexBox.Text = settings.accentHex
	UI.HexBox.PlaceholderText = "#845EF7"
	UI.HexBox.TextColor3 = THEME.Text
	UI.HexBox.Font = Enum.Font.Code
	UI.HexBox.TextSize = 12
	UI.HexBox.ClearTextOnFocus = false
	UI.HexBox.BorderSizePixel = 0
	F.addCorner(UI.HexBox, UDim.new(0, 8))

	UI.ThemeModeBtn = F.makePillButton(
		tCard,
		settings.themeApplyMode == "full" and "Mode: Full Tint" or "Mode: Accents Only",
		UDim2.new(0.52, 4, 0, 176),
		UDim2.new(0.48, -18, 0, 30),
		THEME.Accent
	)
	UI.ThemeModeBtn.TextSize = 11
	UI.ThemeModeBtn.TextColor3 = THEME.AccentText

	local presetLbl = Instance.new("TextLabel", tCard)
	presetLbl.Position = UDim2.new(0, 14, 0, 214)
	presetLbl.Size = UDim2.new(1, -28, 0, 14)
	presetLbl.BackgroundTransparency = 1
	presetLbl.Text = "QUICK PRESETS"
	presetLbl.TextXAlignment = Enum.TextXAlignment.Left
	presetLbl.TextColor3 = THEME.SubText
	presetLbl.Font = Enum.Font.GothamBold
	presetLbl.TextSize = 9

	local swatchRow = Instance.new("Frame", tCard)
	swatchRow.Position = UDim2.new(0, 14, 0, 232)
	swatchRow.Size = UDim2.new(1, -28, 0, 28)
	swatchRow.BackgroundTransparency = 1

	function F.syncPickerVisuals()
		if UI.SVBox then UI.SVBox.BackgroundColor3 = Color3.fromHSV(state.pickerH, 1, 1) end
		if UI.SVKnob then UI.SVKnob.Position = UDim2.new(state.pickerS, 0, 1 - state.pickerV, 0) end
		if UI.HueKnob then UI.HueKnob.Position = UDim2.new(0.5, 0, state.pickerH, 0) end
		if UI.ThemePreview then UI.ThemePreview.BackgroundColor3 = THEME.Accent end
		if UI.HexBox and not UI.HexBox:IsFocused() then UI.HexBox.Text = settings.accentHex end
	end

	local function applyFromHSV(saveDisk)
		local col = Color3.fromHSV(state.pickerH, state.pickerS, state.pickerV)
		F.computePaletteFromHex(F.colorToHex(col), true)
		F.syncPickerVisuals()
		if F.applyTheme then F.applyTheme() end
		if saveDisk then F.saveSettingsToDisk() end
	end

	local function updateSVFromPos(pos)
		local ap, as = svBox.AbsolutePosition, svBox.AbsoluteSize
		if as.X <= 0 or as.Y <= 0 then return end
		state.pickerS = math.clamp((pos.X - ap.X) / as.X, 0, 1)
		state.pickerV = 1 - math.clamp((pos.Y - ap.Y) / as.Y, 0, 1)
		applyFromHSV(false)
	end

	local function updateHueFromPos(pos)
		local ap, as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
		if as.Y <= 0 then return end
		state.pickerH = math.clamp((pos.Y - ap.Y) / as.Y, 0, 0.999)
		applyFromHSV(false)
	end

	svBox.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			state.draggingSV = true
			updateSVFromPos(inp.Position)
		end
	end)
	hueBar.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			state.draggingHue = true
			updateHueFromPos(inp.Position)
		end
	end)
	F.addConn(S.UIS.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseMovement then
			if state.draggingSV then
				updateSVFromPos(inp.Position)
			elseif state.draggingHue then
				updateHueFromPos(inp.Position)
			end
		end
	end))
	F.addConn(S.UIS.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			if state.draggingSV or state.draggingHue then
				state.draggingSV = false
				state.draggingHue = false
				F.saveSettingsToDisk()
			end
		end
	end))
	F.addConn(S.UIS.WindowFocusReleased:Connect(function()
		state.draggingSV = false
		state.draggingHue = false
		state.isResizing = false
	end))

	for i, hex in ipairs(CFG.QUICK_PRESETS) do
		local c = F.parseHexColor(hex) or THEME.Accent
		local sw = Instance.new("TextButton", swatchRow)
		sw.Position = UDim2.new((i - 1) * 0.125, 2, 0, 0)
		sw.Size = UDim2.new(0.125, -4, 0, 26)
		sw.BackgroundColor3 = c
		sw.Text = ""
		sw.AutoButtonColor = false
		sw.BorderSizePixel = 0
		F.addCorner(sw, UDim.new(0, 8))
		F.attachSpringPress(sw)
		sw.MouseButton1Click:Connect(function()
			F.computePaletteFromHex(hex, false)
			F.syncPickerVisuals()
			F.saveSettingsToDisk()
			if F.applyTheme then F.applyTheme() end
		end)
	end

	UI.HexBox.FocusLost:Connect(function()
		local c, norm = F.parseHexColor(UI.HexBox.Text)
		if c and norm then
			F.computePaletteFromHex(norm, false)
			F.syncPickerVisuals()
			F.saveSettingsToDisk()
			if F.applyTheme then F.applyTheme() end
		else
			UI.HexBox.Text = settings.accentHex
		end
	end)

	UI.ThemeModeBtn.MouseButton1Click:Connect(function()
		settings.themeApplyMode = (settings.themeApplyMode == "full") and "accents" or "full"
		UI.ThemeModeBtn.Text = (settings.themeApplyMode == "full") and "Mode: Full Tint" or "Mode: Accents Only"
		F.computePaletteFromHex(settings.accentHex, true)
		F.saveSettingsToDisk()
		if F.applyTheme then F.applyTheme() end
	end)

	tScroll.CanvasSize = UDim2.new(0, 0, 0, 286)

	-- ================= PAGE 7: CATEGORIZED SETTINGS (+ NOTIFICATIONS) =================
	local setPage = Instance.new("Frame", vp)
	setPage.Size = UDim2.new(1, 0, 1, 0)
	setPage.BackgroundTransparency = 1
	setPage.Visible = false
	UI.pages.settings = setPage

	local sScroll = regScroll3(Instance.new("ScrollingFrame", setPage))
	sScroll.Position = UDim2.new(0, 14, 0, 12)
	sScroll.Size = UDim2.new(1, -28, 1, -24)
	sScroll.BackgroundTransparency = 1
	sScroll.BorderSizePixel = 0
	sScroll.ScrollBarThickness = 3
	sScroll.ScrollBarImageColor3 = THEME.Accent
	UI.SettingsScroll = sScroll

	local sy = 0
	local function addCategory(titleText)
		if sy > 0 then sy += 6 end
		local hdr = Instance.new("TextLabel", sScroll)
		hdr.Position = UDim2.new(0, 4, 0, sy)
		hdr.Size = UDim2.new(1, -12, 0, 16)
		hdr.BackgroundTransparency = 1
		hdr.Text = string.upper(titleText)
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextColor3 = THEME.Accent
		hdr.Font = Enum.Font.GothamBold
		hdr.TextSize = 10
		UI.categoryLabels[#UI.categoryLabels + 1] = hdr
		sy += 20
	end

	local function addSetRow(label, infoTip, badgeOffsetX)
		local row = regSurface3(Instance.new("Frame", sScroll))
		row.Position = UDim2.new(0, 0, 0, sy)
		row.Size = UDim2.new(1, -6, 0, 40)
		row.BackgroundColor3 = THEME.Surface
		row.BorderSizePixel = 0
		F.addCorner(row, UDim.new(0, 11))

		local rightReserve = math.abs(badgeOffsetX or -76) + 12
		local lbl = Instance.new("TextLabel", row)
		lbl.Position = UDim2.new(0, 12, 0, 0)
		lbl.Size = UDim2.new(1, -rightReserve, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = label
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = THEME.Text
		lbl.Font = Enum.Font.GothamSemibold
		lbl.TextSize = 11
		lbl.TextTruncate = Enum.TextTruncate.AtEnd

		if infoTip then
			F.attachInfoBadge(row, infoTip, badgeOffsetX or -76, 13)
		end
		sy += 46
		return row
	end

	-- CATEGORY 1: KEYBINDS
	addCategory("Keybinds")
	local rToggle = addSetRow("Hide / Show Hub Key", "Global hotkey to minimize or reopen the hub window.", -130)
	UI.SetToggleKeyBtn = F.makePillButton(rToggle, settings.toggleGuiKey.Name, UDim2.new(1, -108, 0.5, -12), UDim2.new(0, 96, 0, 24), THEME.PillIdle)
	UI.SetToggleKeyBtn.TextSize = 10

	local rRec = addSetRow("Start / Stop Recording Key", "Starts or stops macro recording from anywhere.", -130)
	UI.SetRecKeyBtn = F.makePillButton(rRec, settings.recordKey.Name, UDim2.new(1, -108, 0.5, -12), UDim2.new(0, 96, 0, 24), THEME.PillIdle)
	UI.SetRecKeyBtn.TextSize = 10

	local rStop = addSetRow("Emergency Stop All Key", "Immediately halts all running macros and POS walks.", -130)
	UI.SetStopAllBtn = F.makePillButton(rStop, settings.stopAllKey.Name, UDim2.new(1, -108, 0.5, -12), UDim2.new(0, 96, 0, 24), THEME.PillIdle)
	UI.SetStopAllBtn.TextSize = 10

	-- CATEGORY 2: MACRO & RECORDING
	addCategory("Macro & Recording")
	local rDelay = addSetRow("Default Loop Delay (ms)", "Minimum pause between macro loop cycles in milliseconds.", -116)
	UI.LoopDelayBox = Instance.new("TextBox", rDelay)
	UI.LoopDelayBox.Position = UDim2.new(1, -94, 0.5, -12)
	UI.LoopDelayBox.Size = UDim2.new(0, 82, 0, 24)
	UI.LoopDelayBox.BackgroundColor3 = THEME.PillIdle
	UI.LoopDelayBox.Text = tostring(settings.loopDelayMs)
	UI.LoopDelayBox.TextColor3 = THEME.Text
	UI.LoopDelayBox.Font = Enum.Font.GothamBold
	UI.LoopDelayBox.TextSize = 11
	UI.LoopDelayBox.BorderSizePixel = 0
	F.addCorner(UI.LoopDelayBox, UDim.new(1, 0))
	UI.LoopDelayBox.FocusLost:Connect(function()
		local v = tonumber(UI.LoopDelayBox.Text)
		if v then
			settings.loopDelayMs = math.clamp(math.floor(v), 10, 60000)
			F.saveSettingsToDisk()
		end
		UI.LoopDelayBox.Text = tostring(settings.loopDelayMs)
	end)

	local rLMB = addSetRow("Record Left Mouse Clicks", "Includes left mouse clicks as individual action rows when recording.", -76)
	F.makeToggleSwitch(rLMB, settings.recordLeftClick, function(v)
		settings.recordLeftClick = v
		F.saveSettingsToDisk()
	end)

	local rRMB = addSetRow("Record Right Mouse Clicks", "Includes right mouse clicks as individual action rows when recording.", -76)
	F.makeToggleSwitch(rRMB, settings.recordRightClick, function(v)
		settings.recordRightClick = v
		F.saveSettingsToDisk()
	end)

	-- CATEGORY 3: NOTIFICATIONS
	addCategory("Notifications")
	local rNotifMacro = addSetRow("Macro Notifications", "Shows toast alerts when macros start, stop, save, or append.", -76)
	F.makeToggleSwitch(rNotifMacro, settings.macroNotifications, function(v)
		settings.macroNotifications = v
		F.saveSettingsToDisk()
	end)

	local rNotifPos = addSetRow("POS Notifications", "Shows toast alerts for POS walks, saves, and arrivals.", -76)
	F.makeToggleSwitch(rNotifPos, settings.posNotifications, function(v)
		settings.posNotifications = v
		F.saveSettingsToDisk()
	end)

	local rNotifZone = addSetRow("Zone Notifications", "Shows toast alerts when saving zones or triggering zone actions.", -76)
	F.makeToggleSwitch(rNotifZone, settings.zoneNotifications, function(v)
		settings.zoneNotifications = v
		F.saveSettingsToDisk()
	end)

	local rNotifOther = addSetRow("Other Notifications", "Shows general hub alerts (Auto Join, first minimize reminder, etc.).", -76)
	F.makeToggleSwitch(rNotifOther, settings.otherNotifications, function(v)
		settings.otherNotifications = v
		F.saveSettingsToDisk()
	end)

	-- CATEGORY 4: WINDOW & LAYOUT
	addCategory("Window & Layout")
	local rOrient = addSetRow("Window Orientation", "Switches between compact Vertical and wide Horizontal two-column layouts.", -130)
	UI.OrientBtn = F.makePillButton(
		rOrient,
		settings.windowOrientation == "horizontal" and "Horizontal" or "Vertical",
		UDim2.new(1, -108, 0.5, -12),
		UDim2.new(0, 96, 0, 24),
		THEME.Accent
	)
	UI.OrientBtn.TextSize = 10
	UI.OrientBtn.TextColor3 = THEME.AccentText

	local rResize = addSetRow("Unlock Free Window Resize", "Enables 8-way edge/corner dragging and shows corner resize grip dots.", -76)
	F.makeToggleSwitch(rResize, settings.windowResizeUnlocked, function(v)
		settings.windowResizeUnlocked = v
		F.saveSettingsToDisk()
		if F.updateResizeHandlesVisibility then F.updateResizeHandlesVisibility() end
	end)

	-- CATEGORY 5: VISUALS & PERFORMANCE
	addCategory("Visuals & Performance")
	local rFps = addSetRow("FPS Optimized Mode", "Disables shadows, bloom, border rotation, and UI tweens, and throttles background ticks.", -76)
	F.makeToggleSwitch(rFps, settings.fpsOptimized, function(v)
		settings.fpsOptimized = v
		F.saveSettingsToDisk()
		if F.applyTheme then F.applyTheme() end
	end)

	local rBorder = addSetRow("Glowing Rotating Border", "Animates the neon accent gradient around the hub window frame.", -76)
	F.makeToggleSwitch(rBorder, settings.glowingBorder, function(v)
		settings.glowingBorder = v
		F.saveSettingsToDisk()
		if F.applyTheme then F.applyTheme() end
	end)

	local rBloom = addSetRow("Outer Neon Bloom", "Soft multi-layer outer glow around the hub window.", -76)
	F.makeToggleSwitch(rBloom, settings.uiBloom, function(v)
		settings.uiBloom = v
		F.saveSettingsToDisk()
		if F.applyTheme then F.applyTheme() end
	end)

	-- CATEGORY 6: DEVELOPER
	addCategory("Developer")
	local rDbg = addSetRow("Developer Debug Tab", "Reveals the Debug tab in the sidebar for live logs and diagnostics.", -76)
	F.makeToggleSwitch(rDbg, settings.debugMenu, function(v)
		settings.debugMenu = v
		F.saveSettingsToDisk()
		if UI.sidebarTabs.debug then
			UI.sidebarTabs.debug.button.Visible = v
		end
		F.updateTabScrollCanvas()
		if not v and state.activeTab == "debug" then
			F.setActiveTab("settings", false)
		end
	end)

	sScroll.CanvasSize = UDim2.new(0, 0, 0, sy + 10)

	-- ================= PAGE 8: DEBUG (DEV) =================
	local dbgPage = Instance.new("Frame", vp)
	dbgPage.Size = UDim2.new(1, 0, 1, 0)
	dbgPage.BackgroundTransparency = 1
	dbgPage.Visible = false
	UI.pages.debug = dbgPage

	local dbgTop = regSurface3(Instance.new("Frame", dbgPage))
	dbgTop.Position = UDim2.new(0, 14, 0, 12)
	dbgTop.Size = UDim2.new(1, -28, 0, 34)
	dbgTop.BackgroundColor3 = THEME.Surface
	dbgTop.BorderSizePixel = 0
	F.addCorner(dbgTop, UDim.new(0, 10))
	UI.DebugTopCard = dbgTop

	UI.DebugStatsLbl = Instance.new("TextLabel", dbgTop)
	UI.DebugStatsLbl.Position = UDim2.new(0, 12, 0, 0)
	UI.DebugStatsLbl.Size = UDim2.new(1, -104, 1, 0)
	UI.DebugStatsLbl.BackgroundTransparency = 1
	UI.DebugStatsLbl.Text = "FPS: 60  •  Macros: 0  •  Zones: 0"
	UI.DebugStatsLbl.TextXAlignment = Enum.TextXAlignment.Left
	UI.DebugStatsLbl.TextColor3 = THEME.SubText
	UI.DebugStatsLbl.Font = Enum.Font.Code
	UI.DebugStatsLbl.TextSize = 11

	local dbgClear = F.makePillButton(dbgTop, "Clear", UDim2.new(1, -68, 0.5, -11), UDim2.new(0, 56, 0, 22), THEME.PillIdle)
	dbgClear.TextSize = 10
	dbgClear.MouseButton1Click:Connect(function()
		table.clear(state.debugLogs)
		if UI.DebugLogText then UI.DebugLogText.Text = "" end
	end)
	F.attachInfoBadge(dbgTop, "Live event stream for macro triggers, zone transitions, and Auto Join.", -88, 10)

	local dbgCard = regSurface3(Instance.new("Frame", dbgPage))
	dbgCard.Position = UDim2.new(0, 14, 0, 54)
	dbgCard.Size = UDim2.new(1, -28, 1, -66)
	dbgCard.BackgroundColor3 = THEME.Surface
	dbgCard.BorderSizePixel = 0
	F.addCorner(dbgCard, UDim.new(0, 12))
	UI.DebugLogCard = dbgCard

	local dbgScroll = regScroll3(Instance.new("ScrollingFrame", dbgCard))
	dbgScroll.Position = UDim2.new(0, 8, 0, 8)
	dbgScroll.Size = UDim2.new(1, -16, 1, -16)
	dbgScroll.BackgroundTransparency = 1
	dbgScroll.BorderSizePixel = 0
	dbgScroll.ScrollBarThickness = 3
	dbgScroll.ScrollBarImageColor3 = THEME.Accent
	UI.DebugLogScroll = dbgScroll

	local dbgText = Instance.new("TextLabel", dbgScroll)
	dbgText.Size = UDim2.new(1, -6, 0, 120)
	dbgText.BackgroundTransparency = 1
	dbgText.Text = ""
	dbgText.TextColor3 = THEME.SubText
	dbgText.Font = Enum.Font.Code
	dbgText.TextSize = 11
	dbgText.TextXAlignment = Enum.TextXAlignment.Left
	dbgText.TextYAlignment = Enum.TextYAlignment.Top
	dbgText.TextWrapped = true
	UI.DebugLogText = dbgText
end

----------------------------------------------------------------
-- RESPONSIVE LAYOUT, 8-WAY RESIZE HANDLES & VISIBLE GRIP DOTS
----------------------------------------------------------------
function F.applyPageLayouts()
	local isHoriz = (settings.windowOrientation == "horizontal")
	if isHoriz then
		UI.ControlsPanel.Position = UDim2.new(0, 14, 0, 12)
		UI.ControlsPanel.Size = UDim2.new(0.42, -18, 1, -24)
		UI.ProfilesPanel.Position = UDim2.new(0.42, 4, 0, 12)
		UI.ProfilesPanel.Size = UDim2.new(0.58, -18, 1, -24)

		UI.PosLeftCol.Position = UDim2.new(0, 14, 0, 12)
		UI.PosLeftCol.Size = UDim2.new(0.44, -18, 1, -24)
		UI.PosRightCol.Position = UDim2.new(0.44, 4, 0, 12)
		UI.PosRightCol.Size = UDim2.new(0.56, -18, 1, -24)

		UI.ZoneCreatorPanel.Position = UDim2.new(0, 14, 0, 12)
		UI.ZoneCreatorPanel.Size = UDim2.new(0.46, -18, 1, -24)
		UI.ZoneListPanel.Position = UDim2.new(0.46, 4, 0, 12)
		UI.ZoneListPanel.Size = UDim2.new(0.54, -18, 1, -24)
	else
		UI.ControlsPanel.Position = UDim2.new(0, 14, 0, 10)
		UI.ControlsPanel.Size = UDim2.new(1, -28, 0, 142)
		UI.ProfilesPanel.Position = UDim2.new(0, 14, 0, 158)
		UI.ProfilesPanel.Size = UDim2.new(1, -28, 1, -168)

		UI.PosLeftCol.Position = UDim2.new(0, 14, 0, 10)
		UI.PosLeftCol.Size = UDim2.new(1, -28, 0, 200)
		UI.PosRightCol.Position = UDim2.new(0, 14, 0, 216)
		UI.PosRightCol.Size = UDim2.new(1, -28, 1, -226)

		UI.ZoneCreatorPanel.Position = UDim2.new(0, 14, 0, 10)
		UI.ZoneCreatorPanel.Size = UDim2.new(1, -28, 0, 158)
		UI.ZoneListPanel.Position = UDim2.new(0, 14, 0, 174)
		UI.ZoneListPanel.Size = UDim2.new(1, -28, 1, -184)
	end
end

do
	local edges = {
		{ "N",  UDim2.new(0, 8, 0, -3),  UDim2.new(1, -16, 0, 8),  0, -1 },
		{ "S",  UDim2.new(0, 8, 1, -5),  UDim2.new(1, -16, 0, 8),  0,  1 },
		{ "W",  UDim2.new(0, -3, 0, 8),  UDim2.new(0, 8, 1, -16), -1,  0 },
		{ "E",  UDim2.new(1, -5, 0, 8),  UDim2.new(0, 8, 1, -16),  1,  0 },
		{ "NW", UDim2.new(0, -3, 0, -3), UDim2.new(0, 14, 0, 14), -1, -1 },
		{ "NE", UDim2.new(1, -11, 0, -3), UDim2.new(0, 14, 0, 14),  1, -1 },
		{ "SW", UDim2.new(0, -3, 1, -11), UDim2.new(0, 14, 0, 14), -1,  1 },
		{ "SE", UDim2.new(1, -11, 1, -11), UDim2.new(0, 14, 0, 14),  1,  1 }
	}
	for _, spec in ipairs(edges) do
		local h = Instance.new("TextButton", UI.MainFrame)
		h.Name = "Resize_" .. spec[1]
		h.Position = spec[2]
		h.Size = spec[3]
		h.BackgroundTransparency = 1
		h.Text = ""
		h.ZIndex = 20
		h.Visible = settings.windowResizeUnlocked
		UI.resizeHandles[#UI.resizeHandles + 1] = h

		local dx, dy = spec[4], spec[5]
		local startMouse, startW, startH, startPos
		h.InputBegan:Connect(function(inp)
			if not settings.windowResizeUnlocked then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				state.isResizing = true
				startMouse = inp.Position
				startW = UI.MainFrame.Size.X.Offset
				startH = UI.MainFrame.Size.Y.Offset
				startPos = UI.MainFrame.Position
			end
		end)
		F.addConn(S.UIS.InputChanged:Connect(function(inp)
			if state.isResizing and startMouse and inp.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = inp.Position - startMouse
				local minW, minH = F.getMinWindowDims()
				local newW = math.clamp(startW + (delta.X * dx), minW, 1020)
				local newH = math.clamp(startH + (delta.Y * dy), minH, 760)
				local shiftX = (newW - startW) * 0.5 * dx
				local shiftY = (newH - startH) * 0.5 * dy
				UI.MainFrame.Size = UDim2.new(0, math.floor(newW), 0, math.floor(newH))
				UI.MainFrame.Position = UDim2.new(
					startPos.X.Scale, math.floor(startPos.X.Offset + shiftX),
					startPos.Y.Scale, math.floor(startPos.Y.Offset + shiftY)
				)
				settings.windowWidth = math.floor(newW)
				settings.windowHeight = math.floor(newH)
			end
		end))
		F.addConn(S.UIS.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 and state.isResizing and startMouse then
				state.isResizing = false
				startMouse = nil
				F.saveSettingsToDisk()
			end
		end))
	end

	-- Visible Bottom-Right Corner Resize Grip Dots
	local dotOffsets = {
		{ -9, -9 }, { -14, -9 }, { -9, -14 },
		{ -19, -9 }, { -14, -14 }, { -9, -19 }
	}
	for _, off in ipairs(dotOffsets) do
		local d = Instance.new("Frame", UI.Surface)
		d.Size = UDim2.new(0, 3, 0, 3)
		d.Position = UDim2.new(1, off[1], 1, off[2])
		d.BackgroundColor3 = THEME.Accent
		d.BackgroundTransparency = 0.2
		d.BorderSizePixel = 0
		d.ZIndex = 12
		d.Visible = settings.windowResizeUnlocked
		F.addCorner(d, UDim.new(1, 0))
		UI.gripDots[#UI.gripDots + 1] = d
	end
end

function F.updateResizeHandlesVisibility()
	for _, h in ipairs(UI.resizeHandles) do
		h.Visible = settings.windowResizeUnlocked
	end
	for _, d in ipairs(UI.gripDots) do
		d.Visible = settings.windowResizeUnlocked
	end
end

UI.OrientBtn.MouseButton1Click:Connect(function()
	settings.windowOrientation = (settings.windowOrientation == "vertical") and "horizontal" or "vertical"
	local preset = CFG.PRESET_SIZES[settings.windowOrientation]
	settings.windowWidth, settings.windowHeight = preset.X, preset.Y
	UI.OrientBtn.Text = (settings.windowOrientation == "horizontal") and "Horizontal" or "Vertical"
	F.tweenProp(UI.MainFrame, { Size = UDim2.new(0, preset.X, 0, preset.Y) }, 0.22)
	F.applyPageLayouts()
	F.saveSettingsToDisk()
end)

----------------------------------------------------------------
-- MULTI-FALLBACK CHARACTER RESOLVER (FIXES CUSTOM RIGS / POS / ZONES)
----------------------------------------------------------------
F.addConn(player.CharacterAdded:Connect(function()
	state.cachedRoot = nil
	state.cachedHum = nil
	state.lastCharScan = 0
end))

local function extractRigParts(model)
	if not model then return nil, nil end
	if model:IsA("BasePart") then
		local p = model.Parent
		local hum = p and p:FindFirstChildOfClass("Humanoid") or nil
		return model, hum
	end
	if not model:IsA("Instance") then return nil, nil end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = (hum and hum.RootPart)
		or model:FindFirstChild("HumanoidRootPart")
		or (model:IsA("Model") and model.PrimaryPart)
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("Head")
		or model:FindFirstChildWhichIsA("BasePart")
	if not root and model:IsA("Model") then
		root = model:FindFirstChildWhichIsA("BasePart", true)
	end
	return root, hum
end

function F.getCharParts()
	if state.cachedRoot and state.cachedRoot:IsDescendantOf(workspace) then
		if not state.cachedHum or not state.cachedHum:IsDescendantOf(workspace) then
			local parent = state.cachedRoot.Parent
			state.cachedHum = parent and parent:FindFirstChildOfClass("Humanoid") or nil
		end
		return state.cachedRoot, state.cachedHum
	end

	state.cachedRoot = nil
	state.cachedHum = nil

	local r, h = extractRigParts(player.Character)
	if r then
		state.cachedRoot, state.cachedHum = r, h
		return r, h
	end

	local cam = workspace.CurrentCamera
	local subj = cam and cam.CameraSubject
	if subj then
		if subj:IsA("Humanoid") then
			r, h = extractRigParts(subj.Parent)
			if r then
				state.cachedRoot, state.cachedHum = r, subj
				return r, subj
			end
		elseif subj:IsA("BasePart") then
			r, h = extractRigParts(subj.Parent)
			r = r or subj
			state.cachedRoot, state.cachedHum = r, h
			return r, h
		end
	end

	local containers = {
		workspace,
		workspace:FindFirstChild("Players"),
		workspace:FindFirstChild("Characters"),
		workspace:FindFirstChild("Entities"),
		workspace:FindFirstChild("Living")
	}
	for _, folder in ipairs(containers) do
		if folder then
			local m = folder:FindFirstChild(player.Name) or (player.DisplayName ~= "" and folder:FindFirstChild(player.DisplayName))
			if m then
				r, h = extractRigParts(m)
				if r then
					state.cachedRoot, state.cachedHum = r, h
					return r, h
				end
			end
		end
	end

	local now = os.clock()
	if (now - (state.lastCharScan or 0)) >= 1.5 then
		state.lastCharScan = now
		local found = workspace:FindFirstChild(player.Name, true)
		if found then
			r, h = extractRigParts(found)
			if r then
				state.cachedRoot, state.cachedHum = r, h
				return r, h
			end
		end
	end

	return nil, nil
end

----------------------------------------------------------------
-- POS CALCULATOR ENGINE (SUPPORTS NON-BLOCKING MACRO WALKING)
----------------------------------------------------------------
function F.parseVector3(str)
	if type(str) ~= "string" then return nil end
	local nums = {}
	for n in str:gmatch("[-+]?%d+%.?%d*") do
		nums[#nums + 1] = tonumber(n)
	end
	if #nums >= 3 then
		return Vector3.new(nums[1], nums[2], nums[3])
	end
	return nil
end

function F.setPosStatus(msg)
	if UI.PosStatusLbl and UI.PosStatusLbl.Parent then
		UI.PosStatusLbl.Text = msg
	end
end

function F.stopPosWalk(reason, notifyUser)
	state.posWalkId += 1
	state.posWalking = false
	state.posActiveProfile = nil
	state.posActiveZoneId = nil
	state.posActiveMacro = nil
	F.releaseAllPosKeys()
	local _, hum = F.getCharParts()
	if hum and hum.Parent then
		pcall(function() hum:Move(Vector3.zero, false) end)
	end
	if UI.PosWalkBtn then
		UI.PosWalkBtn.Text = "Walk to Location"
		UI.PosWalkBtn.BackgroundColor3 = THEME.Green
	end
	if reason then
		F.setPosStatus(reason)
		if notifyUser and F.notify then
			F.notify("pos", "POS: " .. reason, THEME.Accent, 2.0)
		end
	end
	if F.refreshPosList then F.refreshPosList() end
end

function F.walkToPos(targetVec, profileRef, zoneId, macroName)
	if not targetVec then
		F.setPosStatus("Invalid target coordinates")
		return false
	end
	local root, hum = F.getCharParts()
	if not root then
		F.setPosStatus("Character not found")
		if F.notify then F.notify("pos", "POS: Character not found", THEME.Red, 2.0) end
		return false
	end

	F.stopPosWalk()
	state.posWalkId += 1
	local myId = state.posWalkId
	state.posWalking = true
	state.posActiveProfile = profileRef
	state.posActiveZoneId = zoneId
	state.posActiveMacro = macroName

	if UI.PosWalkBtn then
		UI.PosWalkBtn.Text = "Stop Walking"
		UI.PosWalkBtn.BackgroundColor3 = THEME.Red
	end
	F.setPosStatus(string.format("Walking via %s...", CFG.POS_METHODS[state.posWalkMode]))
	if not macroName and F.notify then
		local targetName = (profileRef and profileRef.name) or "Target"
		F.notify("pos", "Walking to " .. targetName, THEME.GreenBright, 1.8)
	end
	if F.refreshPosList then F.refreshPosList() end

	task.spawn(function()
		local mode = state.posWalkMode
		local preferOS = (mode == 2)
		local waypoints = nil

		local ok = pcall(function()
			local path = S.Path:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
			path:ComputeAsync(root.Position, targetVec)
			if path.Status == Enum.PathStatus.Success then
				local wps = path:GetWaypoints()
				if #wps > 0 then waypoints = wps end
			end
		end)
		if not ok or not waypoints or #waypoints == 0 then
			waypoints = { { Position = targetVec, Action = Enum.PathWaypointAction.Walk } }
		end

		for _, wp in ipairs(waypoints) do
			if state.unloaded or not state.posWalking or state.posWalkId ~= myId then break end
			local goal = wp.Position
			local startT = os.clock()
			if wp.Action == Enum.PathWaypointAction.Jump then
				if mode == 1 or mode == 2 then
					F.tapPosJump(preferOS)
				elseif hum then
					hum.Jump = true
				end
			end

			while not state.unloaded and state.posWalking and state.posWalkId == myId do
				root, hum = F.getCharParts()
				if not root then break end
				local flatDelta = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
				if flatDelta.Magnitude <= 2.4 or (os.clock() - startT) > 5.0 then
					break
				end

				local dir = flatDelta.Unit
				if mode == 1 or mode == 2 then
					local cam = workspace.CurrentCamera
					local look = cam and Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) or Vector3.new(0, 0, -1)
					if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) else look = look.Unit end
					local right = Vector3.new(-look.Z, 0, look.X)
					local fwdDot = dir:Dot(look)
					local sideDot = dir:Dot(right)
					F.setPosVirtualKey(Enum.KeyCode.W, fwdDot > 0.25, preferOS)
					F.setPosVirtualKey(Enum.KeyCode.S, fwdDot < -0.25, preferOS)
					F.setPosVirtualKey(Enum.KeyCode.D, sideDot > 0.25, preferOS)
					F.setPosVirtualKey(Enum.KeyCode.A, sideDot < -0.25, preferOS)
				elseif mode == 3 and hum then
					hum:Move(dir, false)
				elseif mode == 4 and hum then
					hum:MoveTo(goal)
				elseif mode == 5 and hum then
					hum:Move(dir, false)
					local spd = hum.WalkSpeed > 0 and hum.WalkSpeed or 16
					root.AssemblyLinearVelocity = Vector3.new(dir.X * spd, root.AssemblyLinearVelocity.Y, dir.Z * spd)
				end
				task.wait(0.03)
			end
		end

		if state.posWalkId == myId then
			F.stopPosWalk("Arrived at destination", not macroName)
		end
	end)
	return true
end

function F.renamePosProfile(prof, newName)
	local clean = string.match(tostring(newName or ""), "^%s*(.-)%s*$") or ""
	if clean == "" or clean == prof.name then return false end
	for _, other in ipairs(state.posProfiles) do
		if other ~= prof and other.name == clean then return false end
	end
	local oldName = prof.name
	prof.name = clean

	for _, z in ipairs(state.zones) do
		if z.posName == oldName then z.posName = clean end
	end
	if state.zoneDraftPos == oldName then
		state.zoneDraftPos = clean
		if UI.ZonePosLinkBtn then UI.ZonePosLinkBtn.Text = "POS: " .. clean end
	end
	for _, m in pairs(state.profiles) do
		for _, lay in ipairs(m.layers or {}) do
			if lay.kind == "pos" and lay.posName == oldName then lay.posName = clean end
		end
	end

	F.savePosProfilesToDisk()
	F.saveZonesToDisk()
	F.saveProfilesToDisk()
	if F.refreshZoneList then F.refreshZoneList() end
	if F.refreshProfilesUI then F.refreshProfilesUI() end
	F.debugLog("Renamed POS profile: " .. oldName .. " -> " .. clean)
	return true
end

function F.refreshPosList()
	for _, child in ipairs(UI.PosList:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	UI.PosEmptyLbl.Visible = (#state.posProfiles == 0)

	local y = 0
	for idx, prof in ipairs(state.posProfiles) do
		local isActive = (state.posWalking and state.posActiveProfile == prof)
		local row = Instance.new("Frame", UI.PosList)
		row.Position = UDim2.new(0, 0, 0, y)
		row.Size = UDim2.new(1, -4, 0, 44)
		row.BackgroundColor3 = isActive and THEME.RowActive or THEME.Row
		row.BorderSizePixel = 0
		F.addCorner(row, UDim.new(0, 10))

		local nameBox = Instance.new("TextBox", row)
		nameBox.Position = UDim2.new(0, 10, 0, 4)
		nameBox.Size = UDim2.new(1, -162, 0, 18)
		nameBox.BackgroundTransparency = 1
		nameBox.Text = prof.name
		nameBox.TextXAlignment = Enum.TextXAlignment.Left
		nameBox.TextColor3 = THEME.Text
		nameBox.Font = Enum.Font.GothamBold
		nameBox.TextSize = 11
		nameBox.ClearTextOnFocus = false
		nameBox.FocusLost:Connect(function()
			if not F.renamePosProfile(prof, nameBox.Text) then nameBox.Text = prof.name end
		end)

		local coords = Instance.new("TextLabel", row)
		coords.Position = UDim2.new(0, 10, 0, 22)
		coords.Size = UDim2.new(1, -162, 0, 16)
		coords.BackgroundTransparency = 1
		coords.Text = prof.text
		coords.TextXAlignment = Enum.TextXAlignment.Left
		coords.TextColor3 = THEME.SubText
		coords.Font = Enum.Font.Code
		coords.TextSize = 10

		local keyBtn = F.makePillButton(
			row,
			(state.posBindTarget == prof) and "..." or (prof.key and F.keyLabel(prof.key) or "Key"),
			UDim2.new(1, -148, 0.5, -12),
			UDim2.new(0, 42, 0, 24),
			(state.posBindTarget == prof) and THEME.Orange or THEME.PillIdle
		)
		keyBtn.TextSize = 10
		F.attachDelayedTooltip(keyBtn, "Bind a hotkey to walk to this POS spot. Press Esc to clear.")
		keyBtn.MouseButton1Click:Connect(function()
			state.posBindTarget = prof
			F.refreshPosList()
		end)

		local walkBtn = F.makePillButton(
			row,
			isActive and "Stop" or "Walk",
			UDim2.new(1, -102, 0.5, -12),
			UDim2.new(0, 46, 0, 24),
			isActive and THEME.Red or THEME.Green
		)
		walkBtn.TextSize = 10
		walkBtn.MouseButton1Click:Connect(function()
			if isActive then
				F.stopPosWalk("Stopped", true)
			else
				UI.PosTargetBox.Text = prof.text
				F.walkToPos(prof.pos, prof, nil, nil)
			end
		end)

		local loadBtn = F.makePillButton(row, "←", UDim2.new(1, -52, 0.5, -12), UDim2.new(0, 22, 0, 24), THEME.PillIdle)
		loadBtn.TextSize = 11
		F.attachDelayedTooltip(loadBtn, "Loads these coordinates into the Target X, Y, Z box.")
		loadBtn.MouseButton1Click:Connect(function()
			UI.PosTargetBox.Text = prof.text
		end)

		local delBtn = F.makePillButton(row, "×", UDim2.new(1, -26, 0.5, -12), UDim2.new(0, 22, 0, 24), THEME.Red)
		delBtn.TextSize = 13
		F.attachDelayedTooltip(delBtn, "Deletes this POS profile.")
		delBtn.MouseButton1Click:Connect(function()
			if state.posActiveProfile == prof then F.stopPosWalk("Deleted active profile") end
			table.remove(state.posProfiles, idx)
			F.savePosProfilesToDisk()
			F.refreshPosList()
		end)

		y += 50
	end
	UI.PosList.CanvasSize = UDim2.new(0, 0, 0, y)
end

UI.PosCopyBtn.MouseButton1Click:Connect(function()
	local root = F.getCharParts()
	if root then
		local txt = string.format("%.1f, %.1f, %.1f", root.Position.X, root.Position.Y, root.Position.Z)
		UI.PosTargetBox.Text = txt
		if type(setclipboard) == "function" then pcall(setclipboard, txt) end
		F.setPosStatus("Copied current position")
		if F.notify then F.notify("pos", "Copied position: " .. txt, THEME.Accent, 1.8) end
	else
		F.setPosStatus("Character not found yet")
	end
end)

UI.PosWalkBtn.MouseButton1Click:Connect(function()
	if state.posWalking then
		F.stopPosWalk("Stopped by user", true)
	else
		local v = F.parseVector3(UI.PosTargetBox.Text)
		if v then
			F.walkToPos(v, nil, nil, nil)
		else
			F.setPosStatus("Enter valid X, Y, Z first")
		end
	end
end)

UI.PosModeBtn.MouseButton1Click:Connect(function()
	state.posWalkMode = (state.posWalkMode % #CFG.POS_METHODS) + 1
	UI.PosModeBtn.Text = "Method: " .. CFG.POS_METHODS[state.posWalkMode]
end)

UI.PosSaveBtn.MouseButton1Click:Connect(function()
	local v = F.parseVector3(UI.PosTargetBox.Text)
	if not v then
		local root = F.getCharParts()
		if root then v = root.Position end
	end
	if not v then
		F.setPosStatus("No position available to save")
		return
	end
	local name = string.match(UI.PosNameBox.Text, "^%s*(.-)%s*$") or ""
	if name == "" then name = "Profile #" .. tostring(#state.posProfiles + 1) end
	state.posProfiles[#state.posProfiles + 1] = {
		name = name,
		pos = v,
		key = nil,
		text = string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z)
	}
	UI.PosNameBox.Text = ""
	F.savePosProfilesToDisk()
	F.refreshPosList()
	F.setPosStatus("Saved POS profile: " .. name)
	if F.notify then F.notify("pos", "Saved POS profile: " .. name, THEME.GreenBright, 1.8) end
end)

----------------------------------------------------------------
-- ZONES ENGINE (LIVE DRAFT CORNER VISUALS + TOGGLE-TO-GREY C1-C4)
----------------------------------------------------------------
function F.pointInQuad2D(px, pz, corners)
	local inside = false
	local j = 4
	for i = 1, 4 do
		local xi, zi = corners[i].X, corners[i].Z
		local xj, zj = corners[j].X, corners[j].Z
		local intersect = ((zi > pz) ~= (zj > pz)) and (px < (xj - xi) * (pz - zi) / ((zj - zi) + 1e-9) + xi)
		if intersect then inside = not inside end
		j = i
	end
	return inside
end

function F.ensureZoneVisualFolder()
	if not state.zoneVisualFolder or not state.zoneVisualFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "CWBHub_ZoneVisuals"
		f.Parent = workspace
		state.zoneVisualFolder = f
	end
	return state.zoneVisualFolder
end

function F.rebuildZoneVisuals()
	if state.zoneVisualFolder and state.zoneVisualFolder.Parent then
		state.zoneVisualFolder:ClearAllChildren()
	end
	if not settings.zoneVisualsMaster then return end
	local folder = F.ensureZoneVisualFolder()

	local function drawEdge(a, b, col, transparency)
		local dist = (b - a).Magnitude
		if dist < 0.05 then return end
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = col
		p.Transparency = transparency or 0.25
		p.Size = Vector3.new(0.18, 0.12, dist)
		p.CFrame = CFrame.lookAt((a + b) * 0.5, b)
		p.Parent = folder
	end

	local function drawDraftMarker(pos, labelText)
		local post = Instance.new("Part")
		post.Anchored = true
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.Material = Enum.Material.Neon
		post.Color = THEME.Orange
		post.Transparency = 0.15
		post.Size = Vector3.new(0.45, 1.4, 0.45)
		post.CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0))
		post.Parent = folder

		local bb = Instance.new("BillboardGui", post)
		bb.Size = UDim2.new(0, 38, 0, 20)
		bb.StudsOffset = Vector3.new(0, 1.4, 0)
		bb.AlwaysOnTop = true

		local lbl = Instance.new("TextLabel", bb)
		lbl.Size = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
		lbl.BackgroundTransparency = 0.2
		lbl.Text = labelText
		lbl.TextColor3 = THEME.Orange
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 11
		lbl.BorderSizePixel = 0
		F.addCorner(lbl, UDim.new(1, 0))
	end

	-- 1. Render saved zones
	for _, z in ipairs(state.zones) do
		if z.showVisual then
			local col = z.active and THEME.GreenBright or (z.armed and THEME.Accent or THEME.SubText)
			for i = 1, 4 do
				drawEdge(z.corners[i], z.corners[(i % 4) + 1], col, 0.25)
			end
		end
	end

	-- 2. Render live draft corners & connecting lines BEFORE saving
	local dc = state.zoneDraftCorners
	for i = 1, 4 do
		if dc[i] then
			drawDraftMarker(dc[i], "C" .. tostring(i))
		end
	end
	for i = 1, 4 do
		local a = dc[i]
		local b = dc[(i % 4) + 1]
		if a and b then
			drawEdge(a, b, THEME.Orange, 0.18)
		end
	end
end

local CORNER_GREY = Color3.fromRGB(76, 80, 94)

function F.updateZoneDraftUI()
	local count = 0
	for i = 1, 4 do
		if state.zoneDraftCorners[i] then
			count += 1
			UI.zoneCornerBtns[i].BackgroundColor3 = THEME.Green
			UI.zoneCornerBtns[i].TextColor3 = THEME.Text
			UI.zoneCornerBtns[i].Text = "C" .. tostring(i) .. " ✓"
		else
			UI.zoneCornerBtns[i].BackgroundColor3 = CORNER_GREY
			UI.zoneCornerBtns[i].TextColor3 = THEME.Text
			UI.zoneCornerBtns[i].Text = "Set C" .. tostring(i)
		end
	end
	UI.ZoneSaveBtn.Text = string.format("+ Save Zone (%d/4 Corners)", count)
	UI.ZoneMacroLinkBtn.Text = "Macro: " .. (state.zoneDraftMacro or "None")
	UI.ZonePosLinkBtn.Text = "POS: " .. (state.zoneDraftPos or "None")
end

-- Click once to set corner (green + live preview); click again to remove (grey); click again to re-set
for i = 1, 4 do
	UI.zoneCornerBtns[i].MouseButton1Click:Connect(function()
		if state.zoneDraftCorners[i] then
			state.zoneDraftCorners[i] = nil
			F.updateZoneDraftUI()
			F.rebuildZoneVisuals()
			F.debugLog("Cleared draft Zone C" .. tostring(i))
			return
		end
		local root, hum = F.getCharParts()
		if root then
			local drop = (hum and hum.HipHeight and hum.HipHeight > 0) and (hum.HipHeight + 1.0) or 2.8
			state.zoneDraftCorners[i] = root.Position - Vector3.new(0, drop, 0)
			F.updateZoneDraftUI()
			F.rebuildZoneVisuals()
			F.debugLog(string.format("Set draft Zone C%d at %.1f, %.1f, %.1f", i, root.Position.X, root.Position.Y, root.Position.Z))
		elseif F.notify then
			F.notify("zone", "Character not found — wait until spawned", THEME.Red, 2.2)
		end
	end)
end

UI.ZoneClearBtn.MouseButton1Click:Connect(function()
	state.zoneDraftCorners = { nil, nil, nil, nil }
	state.zoneDraftMacro = nil
	state.zoneDraftPos = nil
	UI.ZoneNameBox.Text = ""
	F.updateZoneDraftUI()
	F.rebuildZoneVisuals()
end)

UI.ZoneMasterVisBtn.MouseButton1Click:Connect(function()
	settings.zoneVisualsMaster = not settings.zoneVisualsMaster
	UI.ZoneMasterVisBtn.Text = settings.zoneVisualsMaster and "Visuals: ON" or "Visuals: OFF"
	UI.ZoneMasterVisBtn.BackgroundColor3 = settings.zoneVisualsMaster and THEME.Accent or THEME.PillIdle
	UI.ZoneMasterVisBtn.TextColor3 = settings.zoneVisualsMaster and THEME.AccentText or THEME.SubText
	F.saveSettingsToDisk()
	F.rebuildZoneVisuals()
end)

UI.ZoneMacroLinkBtn.MouseButton1Click:Connect(function()
	local names = {}
	for k in pairs(state.profiles) do names[#names + 1] = k end
	table.sort(names)
	if #names == 0 then state.zoneDraftMacro = nil F.updateZoneDraftUI() return end
	local idx = 0
	for i, n in ipairs(names) do if n == state.zoneDraftMacro then idx = i break end end
	state.zoneDraftMacro = names[idx + 1]
	F.updateZoneDraftUI()
end)

UI.ZonePosLinkBtn.MouseButton1Click:Connect(function()
	if #state.posProfiles == 0 then state.zoneDraftPos = nil F.updateZoneDraftUI() return end
	local idx = 0
	for i, p in ipairs(state.posProfiles) do if p.name == state.zoneDraftPos then idx = i break end end
	local nxt = state.posProfiles[idx + 1]
	state.zoneDraftPos = nxt and nxt.name or nil
	F.updateZoneDraftUI()
end)

UI.ZoneSaveBtn.MouseButton1Click:Connect(function()
	for i = 1, 4 do
		if not state.zoneDraftCorners[i] then
			if F.notify then
				F.notify("zone", "Set all 4 corners (C1–C4) before saving", THEME.Orange, 2.2)
			end
			return
		end
	end
	local name = string.match(UI.ZoneNameBox.Text, "^%s*(.-)%s*$") or ""
	if name == "" then name = "Zone #" .. tostring(#state.zones + 1) end
	state.zones[#state.zones + 1] = {
		id = "z_" .. tostring(math.random(10000, 99999)),
		name = name,
		corners = {
			state.zoneDraftCorners[1], state.zoneDraftCorners[2],
			state.zoneDraftCorners[3], state.zoneDraftCorners[4]
		},
		macroName = state.zoneDraftMacro,
		posName = state.zoneDraftPos,
		triggerMode = "enter",
		allowFinish = false,
		armed = true,
		showVisual = true,
		active = false,
		baseline = nil
	}
	state.zoneDraftCorners = { nil, nil, nil, nil }
	state.zoneDraftMacro = nil
	state.zoneDraftPos = nil
	UI.ZoneNameBox.Text = ""
	F.updateZoneDraftUI()
	F.saveZonesToDisk()
	F.refreshZoneList()
	F.rebuildZoneVisuals()
	if F.notify then F.notify("zone", "Saved zone: " .. name, THEME.GreenBright, 2.0) end
end)

function F.refreshZoneList()
	for _, child in ipairs(UI.ZoneListScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	if #state.zones == 0 then
		local emp = Instance.new("TextLabel", UI.ZoneListScroll)
		emp.Position = UDim2.new(0, 0, 0, 10)
		emp.Size = UDim2.new(1, 0, 0, 46)
		emp.BackgroundTransparency = 1
		emp.Text = "No zones saved yet.\nMark 4 corners (C1-C4), pick Macro and/or POS,\nand save."
		emp.TextColor3 = THEME.SubText
		emp.Font = Enum.Font.Gotham
		emp.TextSize = 11
		UI.ZoneListScroll.CanvasSize = UDim2.new(0, 0, 0, 60)
		return
	end

	local y = 0
	for idx, z in ipairs(state.zones) do
		local card = Instance.new("Frame", UI.ZoneListScroll)
		card.Position = UDim2.new(0, 0, 0, y)
		card.Size = UDim2.new(1, -4, 0, 68)
		card.BackgroundColor3 = z.active and THEME.RowActive or THEME.Row
		card.BorderSizePixel = 0
		F.addCorner(card, UDim.new(0, 10))

		local title = Instance.new("TextLabel", card)
		title.Position = UDim2.new(0, 10, 0, 6)
		title.Size = UDim2.new(1, -110, 0, 16)
		title.BackgroundTransparency = 1
		title.Text = z.name .. "  •  " .. (z.macroName or "-") .. " / " .. (z.posName or "-")
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = THEME.Text
		title.Font = Enum.Font.GothamBold
		title.TextSize = 11
		title.TextTruncate = Enum.TextTruncate.AtEnd

		local armBtn = F.makePillButton(card, z.armed and "Armed" or "Off", UDim2.new(1, -98, 0, 6), UDim2.new(0, 48, 0, 20), z.armed and THEME.Green or THEME.PillIdle)
		armBtn.TextSize = 9
		armBtn.MouseButton1Click:Connect(function()
			z.armed = not z.armed
			if not z.armed then z.active = false end
			F.saveZonesToDisk()
			F.refreshZoneList()
			F.rebuildZoneVisuals()
		end)

		local visBtn = F.makePillButton(card, z.showVisual and "👁" or "—", UDim2.new(1, -46, 0, 6), UDim2.new(0, 20, 0, 20), z.showVisual and THEME.Accent or THEME.PillIdle)
		visBtn.TextSize = 10
		visBtn.MouseButton1Click:Connect(function()
			z.showVisual = not z.showVisual
			F.saveZonesToDisk()
			F.refreshZoneList()
			F.rebuildZoneVisuals()
		end)

		local delBtn = F.makePillButton(card, "×", UDim2.new(1, -22, 0, 6), UDim2.new(0, 18, 0, 20), THEME.Red)
		delBtn.TextSize = 12
		delBtn.MouseButton1Click:Connect(function()
			table.remove(state.zones, idx)
			F.saveZonesToDisk()
			F.refreshZoneList()
			F.rebuildZoneVisuals()
		end)

		local trigBtn = F.makePillButton(card, "Trig: " .. (CFG.ZONE_TRIGGER_LABELS[z.triggerMode] or "On Enter"), UDim2.new(0, 10, 0, 34), UDim2.new(0.48, -12, 0, 24), THEME.PillIdle)
		trigBtn.TextSize = 10
		F.attachInfoBadge(trigBtn, "On Enter: triggers when stepping inside. Floor (In/Any): triggers on floor height change.", -16, 5)
		trigBtn.MouseButton1Click:Connect(function()
			local ci = 1
			for i, m in ipairs(CFG.ZONE_TRIGGERS) do if m == z.triggerMode then ci = i break end end
			z.triggerMode = CFG.ZONE_TRIGGERS[(ci % #CFG.ZONE_TRIGGERS) + 1]
			F.saveZonesToDisk()
			F.refreshZoneList()
		end)

		local exitBtn = F.makePillButton(card, z.allowFinish and "Exit: Finish" or "Exit: Stop", UDim2.new(0.5, 2, 0, 34), UDim2.new(0.5, -12, 0, 24), THEME.PillIdle)
		exitBtn.TextSize = 10
		F.attachInfoBadge(exitBtn, "Stop halts the linked macro immediately when leaving. Finish lets the current cycle complete.", -16, 5)
		exitBtn.MouseButton1Click:Connect(function()
			z.allowFinish = not z.allowFinish
			F.saveZonesToDisk()
			F.refreshZoneList()
		end)

		y += 74
	end
	UI.ZoneListScroll.CanvasSize = UDim2.new(0, 0, 0, y)
end

function F.stepZones()
	if #state.zones == 0 then return end
	local root = F.getCharParts()
	if not root then return end
	local px, py, pz = root.Position.X, root.Position.Y, root.Position.Z
	for _, z in ipairs(state.zones) do
		if z.armed then
			local inside = F.pointInQuad2D(px, pz, z.corners)
			local shouldTrigger = false
			if z.triggerMode == "enter" then
				shouldTrigger = inside
			elseif z.triggerMode == "floor_inside" then
				if inside then
					if z.baseline == nil then z.baseline = py end
					shouldTrigger = math.abs(py - z.baseline) > 1.2
				else
					z.baseline = nil
				end
			elseif z.triggerMode == "floor_anywhere" then
				if z.baseline == nil then z.baseline = py end
				shouldTrigger = math.abs(py - z.baseline) > 1.2
			end

			if shouldTrigger and not z.active then
				z.active = true
				F.debugLog("Zone triggered: " .. z.name)
				if F.notify then F.notify("zone", "Zone active: " .. z.name, THEME.Accent, 1.8) end
				if z.posName then
					for _, p in ipairs(state.posProfiles) do
						if p.name == z.posName then F.walkToPos(p.pos, p, z.id, nil) break end
					end
				end
				if z.macroName and state.profiles[z.macroName] and F.startMacro then
					F.startMacro(z.macroName)
				end
				F.rebuildZoneVisuals()
			elseif not shouldTrigger and z.active then
				z.active = false
				if state.posActiveZoneId == z.id then F.stopPosWalk("Exited zone") end
				if z.macroName and state.profiles[z.macroName] then
					if z.allowFinish then
						state.profiles[z.macroName].stopAfterCycle = true
					elseif F.stopMacro then
						F.stopMacro(z.macroName)
					end
				end
				F.rebuildZoneVisuals()
			end
		end
	end
end

----------------------------------------------------------------
-- LAG-FREE & LEAK-FREE EVENT-DRIVEN AUTO JOIN ENGINE
----------------------------------------------------------------
UI.AutoJoinDelayBox.FocusLost:Connect(function()
	local v = tonumber(UI.AutoJoinDelayBox.Text)
	if v then
		settings.autoJoinDelaySec = math.clamp(v, 0, 60)
		F.saveSettingsToDisk()
	end
	UI.AutoJoinDelayBox.Text = tostring(settings.autoJoinDelaySec)
end)

UI.AutoJoinModeBtn.MouseButton1Click:Connect(function()
	settings.autoJoinMode = (settings.autoJoinMode == "key") and "click" or "key"
	UI.AutoJoinModeBtn.Text = (settings.autoJoinMode == "click") and "Click Box" or "Press Key"
	F.saveSettingsToDisk()
end)

UI.AutoJoinKeyBtn.MouseButton1Click:Connect(function()
	state.bindingTarget = "autoJoinKey"
	UI.AutoJoinKeyBtn.Text = "Press key..."
	UI.AutoJoinKeyBtn.BackgroundColor3 = THEME.Orange
end)

local autoJoinTextConns = {}

function F.cleanupAutoJoinConns()
	for obj, conn in pairs(autoJoinTextConns) do
		pcall(function() conn:Disconnect() end)
		autoJoinTextConns[obj] = nil
	end
	table.clear(state.autoJoinCache)
end

local function isSpotText(txt)
	if type(txt) ~= "string" or #txt == 0 or #txt > 64 then return false end
	local low = string.lower(txt)
	return string.find(low, "join spot", 1, true) ~= nil or string.find(low, "leave spot", 1, true) ~= nil
end

local function watchCandidateGui(obj)
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
	if autoJoinTextConns[obj] then return end
	if isSpotText(obj.Text) then
		state.autoJoinCache[obj] = true
	end
	autoJoinTextConns[obj] = obj:GetPropertyChangedSignal("Text"):Connect(function()
		if state.unloaded then return end
		if isSpotText(obj.Text) then
			state.autoJoinCache[obj] = true
		else
			state.autoJoinCache[obj] = nil
		end
	end)
end

function F.ensureAutoJoinCache()
	if state.autoJoinCacheBuilt then return end
	state.autoJoinCacheBuilt = true
	task.spawn(function()
		for _, desc in ipairs(playerGui:GetDescendants()) do
			if state.unloaded then return end
			if desc:IsA("TextLabel") or desc:IsA("TextButton") then
				watchCandidateGui(desc)
			end
		end
	end)
	F.addConn(playerGui.DescendantAdded:Connect(function(desc)
		if state.unloaded then return end
		if desc:IsA("TextLabel") or desc:IsA("TextButton") then
			watchCandidateGui(desc)
		end
	end))
	F.addConn(playerGui.DescendantRemoving:Connect(function(desc)
		state.autoJoinCache[desc] = nil
		local conn = autoJoinTextConns[desc]
		if conn then
			pcall(function() conn:Disconnect() end)
			autoJoinTextConns[desc] = nil
		end
	end))
end

local function isGuiChainVisible(obj)
	if not obj or not obj.Parent or not obj.Visible then return false end
	local cur = obj.Parent
	while cur and cur ~= playerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("LayerCollector") and not cur.Enabled then return false end
		cur = cur.Parent
	end
	return cur == playerGui
end

function F.findJoinSpotGui()
	local foundJoin = nil
	for obj in pairs(state.autoJoinCache) do
		if not obj or not obj.Parent then
			state.autoJoinCache[obj] = nil
		elseif isGuiChainVisible(obj) then
			local low = string.lower(obj.Text or "")
			if string.find(low, "leave spot", 1, true) then
				return nil, true
			elseif not foundJoin and string.find(low, "join spot", 1, true) then
				foundJoin = obj
			end
		end
	end
	return foundJoin, false
end

function F.triggerAutoJoin(targetGui)
	local vim = F.getVIM()
	if settings.autoJoinMode == "click" and targetGui and targetGui.Parent then
		local ap = targetGui.AbsolutePosition
		local as = targetGui.AbsoluteSize
		local cx = math.floor(ap.X + as.X * 0.5)
		local cy = math.floor(ap.Y + as.Y * 0.5 + 36)
		if vim then
			pcall(function()
				vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
				task.wait(0.05)
				vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
			end)
		end
	else
		local kc = settings.autoJoinKey or Enum.KeyCode.RightBracket
		if vim then
			pcall(function()
				vim:SendKeyEvent(true, kc, false, game)
				task.wait(0.06)
				vim:SendKeyEvent(false, kc, false, game)
			end)
		end
	end
	state.autoJoinCooldownUntil = os.clock() + 1.2
	state.autoJoinSeenAt = 0
	F.debugLog("Auto Join triggered (" .. settings.autoJoinMode .. ")")
	if F.notify then F.notify("other", "Auto Join triggered!", THEME.GreenBright, 1.8) end
	if UI.AutoJoinStatusLbl then
		UI.AutoJoinStatusLbl.Text = "Joined spot! Watching for next prompt..."
	end
end

function F.stepAutoJoin()
	if not settings.autoJoinEnabled then return end
	if not state.autoJoinCacheBuilt then F.ensureAutoJoinCache() end
	local now = os.clock()
	if now < state.autoJoinCooldownUntil then return end

	local joinLbl, isLeave = F.findJoinSpotGui()
	if isLeave then
		state.autoJoinSeenAt = 0
		if UI.AutoJoinStatusLbl then
			UI.AutoJoinStatusLbl.Text = "On spot ('Leave Spot' detected — staying on)"
		end
		return
	end

	if joinLbl then
		if state.autoJoinSeenAt == 0 then state.autoJoinSeenAt = now end
		local elapsed = now - state.autoJoinSeenAt
		local delaySec = tonumber(settings.autoJoinDelaySec) or 0
		if elapsed >= delaySec then
			F.triggerAutoJoin(joinLbl)
		elseif UI.AutoJoinStatusLbl then
			UI.AutoJoinStatusLbl.Text = string.format("Join Spot found! Joining in %.1fs...", math.max(0, delaySec - elapsed))
		end
	else
		state.autoJoinSeenAt = 0
		if UI.AutoJoinStatusLbl then
			UI.AutoJoinStatusLbl.Text = "Watching for 'Join Spot' on any court..."
		end
	end
end
-- ============================================================================
-- CHICKEN WING BURGER HUB  |  V-1.0.4
-- PART 4 OF 4: Notification Router, TG Macro Layers, Theme/FPS, Keys & Boot
-- ============================================================================

----------------------------------------------------------------
-- DYNAMIC-WIDTH TOASTS & CATEGORY NOTIFICATION ROUTER
----------------------------------------------------------------
function F.showToast(msg, accentCol, duration)
	if state.unloaded or not UI.ScreenGui then return end
	if state.activeToast and state.activeToast.Parent then
		pcall(function() state.activeToast:Destroy() end)
	end

	local col = accentCol or THEME.Accent
	local dur = duration or 3.2
	local plain = tostring(msg):gsub("<[^>]+>", "")
	local width = math.clamp((#plain * 7.4) + 52, 220, 520)

	local outer = Instance.new("Frame", UI.ScreenGui)
	outer.Name = "HubToast"
	outer.AnchorPoint = Vector2.new(0.5, 0)
	outer.Position = UDim2.new(0.5, 0, 0, -48)
	outer.Size = UDim2.new(0, math.floor(width), 0, 38)
	outer.BackgroundColor3 = col
	outer.BorderSizePixel = 0
	outer.ZIndex = 80
	F.addCorner(outer, UDim.new(1, 0))
	state.activeToast = outer

	local inner = Instance.new("Frame", outer)
	inner.Position = UDim2.new(0, 2, 0, 2)
	inner.Size = UDim2.new(1, -4, 1, -4)
	inner.BackgroundColor3 = THEME.Bg
	inner.BorderSizePixel = 0
	inner.ZIndex = 81
	F.addCorner(inner, UDim.new(1, 0))

	local dot = Instance.new("Frame", inner)
	dot.Size = UDim2.new(0, 8, 0, 8)
	dot.Position = UDim2.new(0, 14, 0.5, -4)
	dot.BackgroundColor3 = col
	dot.BorderSizePixel = 0
	dot.ZIndex = 82
	F.addCorner(dot, UDim.new(1, 0))

	local lbl = Instance.new("TextLabel", inner)
	lbl.Position = UDim2.new(0, 28, 0, 0)
	lbl.Size = UDim2.new(1, -40, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.RichText = true
	lbl.Text = msg
	lbl.TextColor3 = THEME.Text
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 82

	local bar = Instance.new("Frame", inner)
	bar.Position = UDim2.new(0, 16, 1, -3)
	bar.Size = UDim2.new(1, -32, 0, 2)
	bar.BackgroundColor3 = col
	bar.BorderSizePixel = 0
	bar.ZIndex = 82
	F.addCorner(bar, UDim.new(1, 0))

	if settings.fpsOptimized then
		outer.Position = UDim2.new(0.5, 0, 0, 18)
	else
		F.tweenProp(outer, { Position = UDim2.new(0.5, 0, 0, 18) }, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		F.tweenProp(bar, { Size = UDim2.new(0, 0, 0, 2) }, dur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	end

	task.delay(dur, function()
		if outer and outer.Parent then
			if settings.fpsOptimized then
				pcall(function() outer:Destroy() end)
			else
				local outT = F.tweenProp(outer, { Position = UDim2.new(0.5, 0, 0, -48) }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(outT and 0.21 or 0.02, function()
					if outer and outer.Parent then pcall(function() outer:Destroy() end) end
				end)
			end
		end
	end)
end

-- Routes toast notifications through the Settings > Notifications category toggles
function F.notify(category, msg, accentCol, duration)
	if category == "macro" and not settings.macroNotifications then return end
	if category == "pos" and not settings.posNotifications then return end
	if category == "zone" and not settings.zoneNotifications then return end
	if category == "other" and not settings.otherNotifications then return end
	F.showToast(msg, accentCol, duration)
end

----------------------------------------------------------------
-- FULL THEME & FPS OPTIMIZED APPLIER + TAB SWITCHER
----------------------------------------------------------------
function F.applyTheme()
	local fpsOpt = settings.fpsOptimized

	UI.Title.Text = string.format('Chicken Wing Burger <font color="%s">Hub</font>', F.colorToHex(THEME.Accent))
	UI.Surface.BackgroundColor3 = THEME.Bg
	UI.Surface.BackgroundTransparency = fpsOpt and 0 or 0.05

	if UI.ShadowOuter then UI.ShadowOuter.Visible = not fpsOpt end
	if UI.ShadowMid then UI.ShadowMid.Visible = not fpsOpt end
	if UI.TopGlow then
		UI.TopGlow.BackgroundColor3 = THEME.Accent
		UI.TopGlow.Visible = not fpsOpt
	end

	UI.HeaderLine.BackgroundColor3 = THEME.Accent
	UI.BrandDivider.BackgroundColor3 = THEME.Accent
	UI.FooterLine.BackgroundColor3 = THEME.Accent
	UI.SidebarDivider.BackgroundColor3 = THEME.Accent
	UI.SidebarFooterLine.BackgroundColor3 = THEME.Accent
	UI.ActiveTabBar.BackgroundColor3 = THEME.Accent
	UI.ActiveTabIndicator.BackgroundColor3 = THEME.Card
	UI.AvatarRing.BackgroundColor3 = THEME.Accent
	UI.AvatarCircle.BackgroundColor3 = THEME.Card

	UI.BgGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.BgTop),
		ColorSequenceKeypoint.new(0.5, THEME.BgMid),
		ColorSequenceKeypoint.new(1, THEME.BgBot)
	})
	UI.BgGradient.Enabled = not fpsOpt

	UI.BorderGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(0.5, THEME.Accent2),
		ColorSequenceKeypoint.new(1, THEME.Accent)
	})
	local showGlowBorder = settings.glowingBorder and not fpsOpt
	UI.BorderFrame.BackgroundColor3 = showGlowBorder and Color3.new(1, 1, 1) or THEME.Stroke
	UI.BorderGradient.Enabled = showGlowBorder

	for i, layer in ipairs(UI.bloomLayers) do
		layer.Visible = settings.uiBloom and not fpsOpt
		if UI.bloomGradients[i] then
			UI.bloomGradients[i].Color = UI.BorderGradient.Color
		end
	end

	for _, card in ipairs(UI.surfaceCards) do
		if card and card.Parent then card.BackgroundColor3 = THEME.Surface end
	end
	for _, row in ipairs(UI.rowCards) do
		if row and row.Parent then row.BackgroundColor3 = THEME.Row end
	end
	for _, sf in ipairs(UI.scrollFrames) do
		if sf and sf.Parent then sf.ScrollBarImageColor3 = THEME.Accent end
	end
	for _, lbl in ipairs(UI.categoryLabels) do
		if lbl and lbl.Parent then lbl.TextColor3 = THEME.Accent end
	end
	for _, dot in ipairs(UI.gripDots) do
		if dot and dot.Parent then dot.BackgroundColor3 = THEME.Accent end
	end
	for _, b in ipairs(UI.infoBadges) do
		if b and b.Parent then
			b.BackgroundColor3 = THEME.PillIdle
			b.TextColor3 = THEME.SubText
		end
	end

	UI.SaveBtnGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(1, THEME.Accent2)
	})
	UI.SaveBtnLabel.TextColor3 = THEME.AccentText
	UI.PosSaveBtn.BackgroundColor3 = THEME.Accent
	UI.PosSaveBtn.TextColor3 = THEME.AccentText
	UI.ZoneSaveBtn.BackgroundColor3 = THEME.Accent
	UI.ZoneSaveBtn.TextColor3 = THEME.AccentText
	if UI.ThemeModeBtn then
		UI.ThemeModeBtn.BackgroundColor3 = THEME.Accent
		UI.ThemeModeBtn.TextColor3 = THEME.AccentText
	end
	if UI.OrientBtn then
		UI.OrientBtn.BackgroundColor3 = THEME.Accent
		UI.OrientBtn.TextColor3 = THEME.AccentText
	end
	if UI.AutoJoinModeBtn then
		UI.AutoJoinModeBtn.BackgroundColor3 = THEME.Accent
		UI.AutoJoinModeBtn.TextColor3 = THEME.AccentText
	end
	if UI.ZoneMasterVisBtn then
		UI.ZoneMasterVisBtn.BackgroundColor3 = settings.zoneVisualsMaster and THEME.Accent or THEME.PillIdle
		UI.ZoneMasterVisBtn.TextColor3 = settings.zoneVisualsMaster and THEME.AccentText or THEME.SubText
	end

	if F.syncPickerVisuals then F.syncPickerVisuals() end
	for _, fn in ipairs(UI.toggleRefreshers) do pcall(fn) end
	if F.refreshProfilesUI then F.refreshProfilesUI() end
	if F.refreshPosList then F.refreshPosList() end
	if F.refreshZoneList then F.refreshZoneList() end
end

function F.setActiveTab(tabKey, instant)
	if not UI.pages[tabKey] then return end
	state.activeTab = tabKey
	UI.HeaderSubtitle.Text = CFG.TAB_TITLES[tabKey] or tabKey

	for k, page in pairs(UI.pages) do
		page.Visible = (k == tabKey)
	end
	for k, t in pairs(UI.sidebarTabs) do
		local isAct = (k == tabKey)
		t.label.TextColor3 = isAct and THEME.Text or THEME.SubText
		t.button.BackgroundTransparency = 1
	end

	local targetY = UI.sidebarTabs[tabKey] and UI.sidebarTabs[tabKey].yPos or 0
	if instant or settings.fpsOptimized then
		UI.ActiveTabIndicator.Position = UDim2.new(0, 0, 0, targetY)
	else
		F.tweenProp(UI.ActiveTabIndicator, { Position = UDim2.new(0, 0, 0, targetY) }, 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

function F.setMinimized(minState)
	state.isMinimized = minState
	if minState then
		if settings.fpsOptimized then
			UI.MainScale.Scale = 0
			UI.MainFrame.Visible = false
		else
			local t = F.tweenProp(UI.MainScale, { Scale = 0 }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(t and 0.19 or 0.02, function()
				if state.isMinimized and UI.MainFrame then
					UI.MainFrame.Visible = false
				end
			end)
		end
		if not state.hasShownMinNotify then
			state.hasShownMinNotify = true
			F.notify(
				"other",
				string.format('Hub minimized  •  Press <font color="%s">[%s]</font> to reopen', F.colorToHex(THEME.Accent), settings.toggleGuiKey.Name),
				THEME.Accent,
				3.4
			)
		end
	else
		UI.MainFrame.Visible = true
		if settings.fpsOptimized then
			UI.MainScale.Scale = 1
		else
			UI.MainScale.Scale = 0.88
			F.tweenProp(UI.MainScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
	end
end

UI.MinBtn.MouseButton1Click:Connect(function()
	F.setMinimized(true)
end)

----------------------------------------------------------------
-- MACRO RECORDING (NEW + APPEND TO PRESET), PLAYBACK & LAYERS
----------------------------------------------------------------
function F.updateRecordUI()
	local target = state.recordingTargetMacro
	if state.isRecording then
		if target then
			UI.RecordBtnLabel.Text = state.isPaused and "■  Append (Paused)" or "■  Stop & Append"
		else
			UI.RecordBtnLabel.Text = state.isPaused and "■  Stop (Paused)" or "■  Stop Recording"
		end
		UI.RecordBtn.BackgroundColor3 = THEME.RedDark
		UI.StatusDot.BackgroundColor3 = state.isPaused and THEME.Orange or THEME.Red
		UI.StatusHalo.BackgroundColor3 = state.isPaused and THEME.Orange or THEME.Red
		UI.PauseBtn.Visible = true
		UI.PauseIcon.Visible = not state.isPaused
		UI.PlayIcon.Visible = state.isPaused
		F.tweenProp(UI.RecordBtn, { Size = UDim2.new(1, -40, 1, 0) }, 0.16)
		F.tweenProp(UI.PauseScale, { Scale = 1 }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	else
		UI.RecordBtnLabel.Text = "●  Record Macro"
		UI.RecordBtn.BackgroundColor3 = THEME.Red
		UI.StatusDot.BackgroundColor3 = THEME.SubText
		UI.StatusHalo.BackgroundColor3 = THEME.SubText
		F.tweenProp(UI.RecordBtn, { Size = UDim2.new(1, 0, 1, 0) }, 0.16)
		F.tweenProp(UI.PauseScale, { Scale = 0 }, 0.14)
		task.delay(settings.fpsOptimized and 0 or 0.15, function()
			if not state.isRecording then UI.PauseBtn.Visible = false end
		end)
	end

	local modeStr
	if state.isRecording then
		if target then
			modeStr = (state.isPaused and "Paused append: " or "Appending to ") .. target
		else
			modeStr = state.isPaused and "Paused" or "Recording"
		end
	else
		modeStr = "Idle"
	end
	UI.StatusLabel.Text = string.format("%s  •  %d events buffered", modeStr, #state.pendingEvents)
end

function F.stopRecording()
	if not state.isRecording then return end
	local target = state.recordingTargetMacro
	state.isRecording = false
	state.isPaused = false
	state.recordingTargetMacro = nil
	table.clear(state.recordedHeldKeys)
	table.clear(state.recordedHeldMouse)

	if target and state.profiles[target] then
		local newLayers = F.eventsToActionLayers(state.pendingEvents)
		local p = state.profiles[target]
		p.layers = p.layers or {}
		for _, lay in ipairs(newLayers) do
			p.layers[#p.layers + 1] = lay
		end
		table.clear(state.pendingEvents)
		F.saveProfilesToDisk()
		F.refreshProfilesUI()
		F.notify("macro", string.format("Appended %d layers to %s", #newLayers, target), THEME.GreenBright, 2.0)
		F.debugLog(string.format("Appended %d layers to macro '%s'", #newLayers, target))
	else
		F.debugLog("Stopped recording (" .. tostring(#state.pendingEvents) .. " events)")
		if F.refreshProfilesUI then F.refreshProfilesUI() end
	end
	F.updateRecordUI()
end

function F.startRecording(targetMacroName)
	if state.isRecording then
		F.stopRecording()
	end
	table.clear(state.pendingEvents)
	table.clear(state.recordedHeldKeys)
	table.clear(state.recordedHeldMouse)
	state.recordingTargetMacro = targetMacroName
	state.isRecording = true
	state.isPaused = false
	state.lastEventTime = os.clock()
	if targetMacroName then
		F.debugLog("Recording additional keystrokes for macro: " .. targetMacroName)
		F.notify("macro", "Recording onto '" .. targetMacroName .. "' — stop to append", THEME.Orange, 2.2)
	else
		F.debugLog("Started recording new macro")
	end
	F.updateRecordUI()
	if F.refreshProfilesUI then F.refreshProfilesUI() end
end

function F.toggleRecording()
	if state.isRecording then
		F.stopRecording()
	else
		F.startRecording(nil)
	end
end

UI.RecordBtn.MouseButton1Click:Connect(F.toggleRecording)
UI.PauseBtn.MouseButton1Click:Connect(function()
	if not state.isRecording then return end
	state.isPaused = not state.isPaused
	if not state.isPaused then state.lastEventTime = os.clock() end
	F.updateRecordUI()
end)

UI.BindBtn.MouseButton1Click:Connect(function()
	state.bindingTarget = "newProfileKey"
	UI.BindBtn.Text = "Press key..."
	UI.BindBtn.BackgroundColor3 = THEME.Orange
end)

UI.SaveBtn.MouseButton1Click:Connect(function()
	if state.isRecording then
		local wasAppend = (state.recordingTargetMacro ~= nil)
		F.stopRecording()
		if wasAppend then return end
	end
	local name = string.match(UI.NameBox.Text, "^%s*(.-)%s*$") or ""
	if name == "" then
		local count = 1
		while state.profiles["Macro #" .. tostring(count)] do count += 1 end
		name = "Macro #" .. tostring(count)
	end
	local layers = F.eventsToActionLayers(state.pendingEvents)
	state.profiles[name] = {
		key = state.selectedKey or Enum.KeyCode.F6,
		mode = "loop",
		repeatCount = 3,
		layerDelayMs = 0,
		waitEnabled = false,
		waitMs = 500,
		layers = layers,
		running = false,
		stopAfterCycle = false,
		runId = 0,
		heldKeys = {},
		heldMouse = {}
	}
	UI.NameBox.Text = ""
	table.clear(state.pendingEvents)
	F.updateRecordUI()
	F.saveProfilesToDisk()
	F.refreshProfilesUI()
	F.notify("macro", "Saved macro: " .. name, THEME.GreenBright, 1.8)
	F.debugLog("Saved macro profile: " .. name .. " (" .. tostring(#layers) .. " action layers)")
end)

function F.renameMacroProfile(oldName, newName)
	local clean = string.match(tostring(newName or ""), "^%s*(.-)%s*$") or ""
	if clean == "" or clean == oldName or state.profiles[clean] then return false end
	local data = state.profiles[oldName]
	if not data then return false end

	state.profiles[clean] = data
	state.profiles[oldName] = nil
	if state.expandedMacroName == oldName then state.expandedMacroName = clean end
	if state.recordingTargetMacro == oldName then state.recordingTargetMacro = clean end
	if state.posActiveMacro == oldName then state.posActiveMacro = clean end

	for _, z in ipairs(state.zones) do
		if z.macroName == oldName then z.macroName = clean end
	end
	if state.zoneDraftMacro == oldName then
		state.zoneDraftMacro = clean
		if UI.ZoneMacroLinkBtn then UI.ZoneMacroLinkBtn.Text = "Macro: " .. clean end
	end

	F.saveProfilesToDisk()
	F.saveZonesToDisk()
	F.refreshProfilesUI()
	F.refreshZoneList()
	F.debugLog("Renamed macro: " .. oldName .. " -> " .. clean)
	return true
end

function F.releaseMacroHeldInputs(p)
	if not p then return end
	local vim = F.getVIM()
	if vim then
		if p.heldKeys then
			for kc in pairs(p.heldKeys) do
				pcall(function() vim:SendKeyEvent(false, kc, false, game) end)
				p.heldKeys[kc] = nil
			end
		end
		if p.heldMouse then
			for btn, coords in pairs(p.heldMouse) do
				pcall(function() vim:SendMouseButtonEvent(coords[1], coords[2], btn, false, game, 0) end)
				p.heldMouse[btn] = nil
			end
		end
	end
end

function F.stopMacro(name)
	local p = state.profiles[name]
	if not p then return end
	local wasRunning = p.running
	p.running = false
	p.stopAfterCycle = false
	p.runId += 1
	F.releaseMacroHeldInputs(p)
	if state.posActiveMacro == name then
		F.stopPosWalk("Stopped with macro")
	end
	if wasRunning then
		F.notify("macro", "Stopped macro: " .. name, THEME.Red, 1.8)
	end
	F.refreshProfilesUI()
end

function F.stopAllMacros()
	for name, p in pairs(state.profiles) do
		if p.running then
			p.running = false
			p.stopAfterCycle = false
			p.runId += 1
			F.releaseMacroHeldInputs(p)
		end
	end
	F.stopPosWalk("Stopped all")
	F.notify("other", "Emergency Stop: halted all macros & walks", THEME.Red, 2.0)
	F.refreshProfilesUI()
end

-- Sequential action execution: keys (DOWN/UP), clicks (DOWN/UP), waits, and POS (Walking / Stopped Walking)
function F.executeActionLayer(lay, vim, macroName, profileRef)
	if not lay or lay.enabled == false then return end
	if lay.kind == "wait" then
		local sec = (tonumber(lay.waitMs) or 0) / 1000
		if sec > 0 then task.wait(sec) end
	elseif lay.kind == "key" and lay.keyCode and vim then
		local isDown = (lay.isDown == true)
		pcall(function() vim:SendKeyEvent(isDown, lay.keyCode, false, game) end)
		if profileRef and profileRef.heldKeys then
			if isDown then
				profileRef.heldKeys[lay.keyCode] = true
			else
				profileRef.heldKeys[lay.keyCode] = nil
			end
		end
	elseif lay.kind == "mouse" and vim then
		local isDown = (lay.isDown == true)
		local btn = lay.button or 0
		local x, y = lay.x or 0, lay.y or 0
		pcall(function() vim:SendMouseButtonEvent(x, y, btn, isDown, game, 0) end)
		if profileRef and profileRef.heldMouse then
			if isDown then
				profileRef.heldMouse[btn] = { x, y }
			else
				profileRef.heldMouse[btn] = nil
			end
		end
	elseif lay.kind == "pos" then
		local act = lay.posAction or "start"
		if act == "stop" then
			if state.posWalking then
				F.stopPosWalk("Stopped walking (macro step)")
			end
		elseif lay.posName then
			for _, posP in ipairs(state.posProfiles) do
				if posP.name == lay.posName then
					-- Non-blocking start so keys/waits can run while walking until a "Stopped Walking" step or arrival
					F.walkToPos(posP.pos, posP, nil, macroName)
					break
				end
			end
		end
	end
end

function F.startMacro(name)
	local p = state.profiles[name]
	if not p or p.running then return end
	p.heldKeys = p.heldKeys or {}
	p.heldMouse = p.heldMouse or {}
	p.running = true
	p.stopAfterCycle = false
	p.runId += 1
	local myRun = p.runId
	F.notify("macro", "Running macro: " .. name, THEME.GreenBright, 1.8)
	F.refreshProfilesUI()

	task.spawn(function()
		local vim = F.getVIM()
		local cycles = 0
		while not state.unloaded and p.running and p.runId == myRun do
			cycles += 1
			local extraLayerDelay = math.max(0, (tonumber(p.layerDelayMs) or 0) / 1000)

			-- Execute every layer strictly in top-to-bottom order
			for _, lay in ipairs(p.layers or {}) do
				if state.unloaded or not p.running or p.runId ~= myRun then break end
				F.executeActionLayer(lay, vim, name, p)
				if extraLayerDelay > 0 and lay.kind ~= "wait" and p.running and p.runId == myRun then
					task.wait(extraLayerDelay)
				end
			end

			if p.stopAfterCycle or p.mode == "single" or (p.mode == "amount" and cycles >= math.max(1, tonumber(p.repeatCount) or 1)) then
				break
			end
			local pauseMs = p.waitEnabled and (p.waitMs or 500) or settings.loopDelayMs
			task.wait(math.max(0.01, pauseMs / 1000))
		end
		if p.runId == myRun then
			p.running = false
			p.stopAfterCycle = false
			F.releaseMacroHeldInputs(p)
			if state.posActiveMacro == name then
				F.stopPosWalk("Macro finished")
			end
			F.refreshProfilesUI()
		end
	end)
end

function F.refreshProfilesUI()
	for _, child in ipairs(UI.ProfileScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end

	local names = {}
	for k in pairs(state.profiles) do names[#names + 1] = k end
	table.sort(names)

	if #names == 0 then
		local emp = Instance.new("TextLabel", UI.ProfileScroll)
		emp.Position = UDim2.new(0, 0, 0, 12)
		emp.Size = UDim2.new(1, 0, 0, 40)
		emp.BackgroundTransparency = 1
		emp.Text = "No saved macros yet.\nRecord inputs above and click Save Profile."
		emp.TextColor3 = THEME.SubText
		emp.Font = Enum.Font.Gotham
		emp.TextSize = 11
		UI.ProfileScroll.CanvasSize = UDim2.new(0, 0, 0, 56)
		return
	end

	local y = 0
	for _, name in ipairs(names) do
		local p = state.profiles[name]
		local expanded = (state.expandedMacroName == name)
		local isAmount = (p.mode == "amount")
		local isAppendingHere = (state.isRecording and state.recordingTargetMacro == name)
		local layerCount = #(p.layers or {})
		local cardH = expanded and (108 + math.max(1, layerCount) * 30 + 10) or 46

		local card = Instance.new("Frame", UI.ProfileScroll)
		card.Position = UDim2.new(0, 0, 0, y)
		card.Size = UDim2.new(1, -4, 0, cardH)
		card.BackgroundColor3 = p.running and THEME.RowActive or THEME.Row
		card.BorderSizePixel = 0
		F.addCorner(card, UDim.new(0, 10))

		local rightCtrlW = isAmount and 216 or 184

		local nameBox = Instance.new("TextBox", card)
		nameBox.Position = UDim2.new(0, 10, 0, 6)
		nameBox.Size = UDim2.new(1, -(rightCtrlW + 14), 0, 18)
		nameBox.BackgroundTransparency = 1
		nameBox.Text = name
		nameBox.TextXAlignment = Enum.TextXAlignment.Left
		nameBox.TextColor3 = THEME.Text
		nameBox.Font = Enum.Font.GothamBold
		nameBox.TextSize = 11
		nameBox.ClearTextOnFocus = false
		nameBox.FocusLost:Connect(function()
			if not F.renameMacroProfile(name, nameBox.Text) then nameBox.Text = name end
		end)

		local sub = Instance.new("TextLabel", card)
		sub.Position = UDim2.new(0, 10, 0, 24)
		sub.Size = UDim2.new(1, -(rightCtrlW + 14), 0, 14)
		sub.BackgroundTransparency = 1
		sub.Text = string.format("%d layers  •  %s", layerCount, string.upper(p.mode or "loop"))
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextColor3 = THEME.SubText
		sub.Font = Enum.Font.GothamMedium
		sub.TextSize = 10

		-- FIXED expand / collapse toggle (no Lua `and nil or` bug)
		local expBtn = F.makePillButton(card, expanded and "▲" or "▼", UDim2.new(1, -rightCtrlW, 0, 11), UDim2.new(0, 24, 0, 24), THEME.PillIdle)
		expBtn.TextSize = 10
		expBtn.MouseButton1Click:Connect(function()
			if state.expandedMacroName == name then
				state.expandedMacroName = nil
			else
				state.expandedMacroName = name
			end
			F.refreshProfilesUI()
		end)

		local keyBtn = F.makePillButton(
			card,
			(state.bindingTarget == "profileKey" and state.bindingProfileName == name) and "..." or F.keyLabel(p.key),
			UDim2.new(1, -(rightCtrlW - 28), 0, 11),
			UDim2.new(0, 42, 0, 24),
			(state.bindingTarget == "profileKey" and state.bindingProfileName == name) and THEME.Orange or THEME.PillIdle
		)
		keyBtn.TextSize = 10
		keyBtn.MouseButton1Click:Connect(function()
			state.bindingTarget = "profileKey"
			state.bindingProfileName = name
			F.refreshProfilesUI()
		end)

		local playBtn = F.makePillButton(card, p.running and "Stop" or "Play", UDim2.new(1, -(rightCtrlW - 74), 0, 11), UDim2.new(0, 42, 0, 24), p.running and THEME.Red or THEME.Green)
		playBtn.TextSize = 10
		playBtn.MouseButton1Click:Connect(function()
			if p.running then F.stopMacro(name) else F.startMacro(name) end
		end)

		local modeX = isAmount and -86 or -54
		local modeBtn = F.makePillButton(
			card,
			p.mode == "single" and "1x" or (isAmount and "Amt" or "∞"),
			UDim2.new(1, modeX, 0, 11),
			UDim2.new(0, 28, 0, 24),
			isAmount and THEME.Accent or THEME.PillIdle
		)
		modeBtn.TextSize = 10
		if isAmount then modeBtn.TextColor3 = THEME.AccentText end
		F.attachDelayedTooltip(modeBtn, "Cycles run mode: Infinite Loop (∞), Single Run (1x), or Custom Amount (Amt).")
		modeBtn.MouseButton1Click:Connect(function()
			p.mode = (p.mode == "loop") and "single" or ((p.mode == "single") and "amount" or "loop")
			F.saveProfilesToDisk()
			F.refreshProfilesUI()
		end)

		if isAmount then
			local amtBox = Instance.new("TextBox", card)
			amtBox.Position = UDim2.new(1, -55, 0, 11)
			amtBox.Size = UDim2.new(0, 29, 0, 24)
			amtBox.BackgroundColor3 = THEME.Surface
			amtBox.Text = tostring(p.repeatCount or 3)
			amtBox.PlaceholderText = "3"
			amtBox.TextColor3 = THEME.Text
			amtBox.Font = Enum.Font.GothamBold
			amtBox.TextSize = 10
			amtBox.BorderSizePixel = 0
			F.addCorner(amtBox, UDim.new(1, 0))
			amtBox.FocusLost:Connect(function()
				local v = tonumber(amtBox.Text)
				if v then
					p.repeatCount = math.clamp(math.floor(v), 1, 9999)
					F.saveProfilesToDisk()
				end
				amtBox.Text = tostring(p.repeatCount)
			end)
		end

		local delBtn = F.makePillButton(card, "×", UDim2.new(1, -24, 0, 11), UDim2.new(0, 20, 0, 24), THEME.Red)
		delBtn.TextSize = 12
		delBtn.MouseButton1Click:Connect(function()
			if state.recordingTargetMacro == name then
				state.recordingTargetMacro = nil
				state.isRecording = false
				state.isPaused = false
				table.clear(state.pendingEvents)
				F.updateRecordUI()
			end
			F.stopMacro(name)
			state.profiles[name] = nil
			if state.expandedMacroName == name then state.expandedMacroName = nil end
			F.saveProfilesToDisk()
			F.refreshProfilesUI()
		end)

		if expanded then
			local ly = 48

			-- Row A: + Rec (Append Keystrokes) | + POS Walk | + Wait
			local recMoreBtn = F.makePillButton(
				card,
				isAppendingHere and "■ Stop Rec" or "● + Rec",
				UDim2.new(0, 10, 0, ly),
				UDim2.new(0.32, -8, 0, 22),
				isAppendingHere and THEME.Orange or THEME.Red
			)
			recMoreBtn.TextSize = 10
			F.attachDelayedTooltip(recMoreBtn, "Records additional keystrokes/clicks and appends them to the end of this macro.")
			recMoreBtn.MouseButton1Click:Connect(function()
				if state.isRecording and state.recordingTargetMacro == name then
					F.stopRecording()
				else
					F.startRecording(name)
				end
			end)

			local addPosBtn = F.makePillButton(card, "+ POS Walk", UDim2.new(0.32, 5, 0, ly), UDim2.new(0.34, -8, 0, 22), THEME.Accent)
			addPosBtn.TextSize = 10
			addPosBtn.TextColor3 = THEME.AccentText
			addPosBtn.MouseButton1Click:Connect(function()
				local firstPos = state.posProfiles[1] and state.posProfiles[1].name or nil
				p.layers[#p.layers + 1] = { kind = "pos", enabled = true, posName = firstPos, posAction = "start" }
				F.saveProfilesToDisk()
				F.refreshProfilesUI()
			end)

			local addWaitBtn = F.makePillButton(card, "+ Wait", UDim2.new(0.66, 0, 0, ly), UDim2.new(0.34, -10, 0, 22), THEME.PillIdle)
			addWaitBtn.TextSize = 10
			addWaitBtn.MouseButton1Click:Connect(function()
				p.layers[#p.layers + 1] = { kind = "wait", enabled = true, waitMs = 250 }
				F.saveProfilesToDisk()
				F.refreshProfilesUI()
			end)

			ly += 28

			-- Row B: Delay Between Keys / Layers (ms)
			local delayBar = Instance.new("Frame", card)
			delayBar.Position = UDim2.new(0, 10, 0, ly)
			delayBar.Size = UDim2.new(1, -20, 0, 24)
			delayBar.BackgroundColor3 = THEME.Surface
			delayBar.BorderSizePixel = 0
			F.addCorner(delayBar, UDim.new(0, 7))

			local dLbl = Instance.new("TextLabel", delayBar)
			dLbl.Position = UDim2.new(0, 8, 0, 0)
			dLbl.Size = UDim2.new(1, -86, 1, 0)
			dLbl.BackgroundTransparency = 1
			dLbl.Text = "Delay Between Keys / Layers (ms):"
			dLbl.TextXAlignment = Enum.TextXAlignment.Left
			dLbl.TextColor3 = THEME.SubText
			dLbl.Font = Enum.Font.GothamSemibold
			dLbl.TextSize = 10

			local dBox = Instance.new("TextBox", delayBar)
			dBox.Position = UDim2.new(1, -68, 0.5, -9)
			dBox.Size = UDim2.new(0, 62, 0, 18)
			dBox.BackgroundColor3 = THEME.PillIdle
			dBox.Text = tostring(p.layerDelayMs or 0)
			dBox.PlaceholderText = "0"
			dBox.TextColor3 = THEME.Text
			dBox.Font = Enum.Font.Code
			dBox.TextSize = 10
			dBox.BorderSizePixel = 0
			F.addCorner(dBox, UDim.new(1, 0))
			dBox.FocusLost:Connect(function()
				local v = tonumber(dBox.Text)
				if v then
					p.layerDelayMs = math.clamp(math.floor(v), 0, 60000)
					F.saveProfilesToDisk()
				end
				dBox.Text = tostring(p.layerDelayMs or 0)
			end)

			ly += 30

			-- Individual Sequential Action Layers
			for i, lay in ipairs(p.layers) do
				local lRow = Instance.new("Frame", card)
				lRow.Position = UDim2.new(0, 10, 0, ly)
				lRow.Size = UDim2.new(1, -20, 0, 26)
				lRow.BackgroundColor3 = THEME.Surface
				lRow.BorderSizePixel = 0
				F.addCorner(lRow, UDim.new(0, 7))

				if lay.kind == "pos" then
					local isStop = (lay.posAction == "stop")

					-- Action Toggle: "Walking" (Green) <-> "Stopped Walking" (Red)
					local actBtn = F.makePillButton(
						lRow,
						isStop and "Stopped Walking" or "Walking",
						UDim2.new(0, 4, 0.5, -10),
						UDim2.new(0, isStop and 106 or 66, 0, 20),
						isStop and THEME.Red or THEME.Green
					)
					actBtn.TextSize = 9
					F.attachDelayedTooltip(actBtn, "Click to toggle between Walking (starts moving to Spot) and Stopped Walking (stops walking at this step).")
					actBtn.MouseButton1Click:Connect(function()
						lay.posAction = isStop and "start" or "stop"
						F.saveProfilesToDisk()
						F.refreshProfilesUI()
					end)

					if not isStop then
						local hasRealSpot = (lay.posName ~= nil and lay.posName ~= "")
						local spotBtn = F.makePillButton(
							lRow,
							"Spot: " .. (lay.posName or "None"),
							UDim2.new(0, 74, 0.5, -10),
							UDim2.new(1, -146, 0, 20),
							hasRealSpot and THEME.Accent or THEME.PillIdle
						)
						spotBtn.TextSize = 9
						spotBtn.TextColor3 = hasRealSpot and THEME.AccentText or THEME.SubText
						spotBtn.TextTruncate = Enum.TextTruncate.AtEnd
						spotBtn.MouseButton1Click:Connect(function()
							if #state.posProfiles == 0 then
								lay.posName = nil
							else
								local ci = 0
								for pi, pp in ipairs(state.posProfiles) do if pp.name == lay.posName then ci = pi break end end
								local nxt = state.posProfiles[ci + 1]
								lay.posName = nxt and nxt.name or nil
							end
							F.saveProfilesToDisk()
							F.refreshProfilesUI()
						end)
					else
						local stopHint = Instance.new("TextLabel", lRow)
						stopHint.Position = UDim2.new(0, 114, 0, 0)
						stopHint.Size = UDim2.new(1, -186, 1, 0)
						stopHint.BackgroundTransparency = 1
						stopHint.Text = "Halts active walk"
						stopHint.TextXAlignment = Enum.TextXAlignment.Left
						stopHint.TextColor3 = THEME.SubText
						stopHint.Font = Enum.Font.Code
						stopHint.TextSize = 9
					end
				elseif lay.kind == "wait" then
					local wLbl = Instance.new("TextLabel", lRow)
					wLbl.Position = UDim2.new(0, 8, 0, 0)
					wLbl.Size = UDim2.new(0, 56, 1, 0)
					wLbl.BackgroundTransparency = 1
					wLbl.Text = string.format("%d. Wait", i)
					wLbl.TextXAlignment = Enum.TextXAlignment.Left
					wLbl.TextColor3 = THEME.SubText
					wLbl.Font = Enum.Font.Code
					wLbl.TextSize = 10

					local wBox = Instance.new("TextBox", lRow)
					wBox.Position = UDim2.new(0, 66, 0.5, -9)
					wBox.Size = UDim2.new(0, 54, 0, 18)
					wBox.BackgroundColor3 = THEME.PillIdle
					wBox.Text = tostring(lay.waitMs or 0)
					wBox.TextColor3 = THEME.Text
					wBox.Font = Enum.Font.Code
					wBox.TextSize = 10
					wBox.BorderSizePixel = 0
					F.addCorner(wBox, UDim.new(1, 0))
					wBox.FocusLost:Connect(function()
						local v = tonumber(wBox.Text)
						if v then
							lay.waitMs = math.clamp(math.floor(v), 0, 600000)
							F.saveProfilesToDisk()
						end
						wBox.Text = tostring(lay.waitMs or 0)
					end)

					local msLbl = Instance.new("TextLabel", lRow)
					msLbl.Position = UDim2.new(0, 124, 0, 0)
					msLbl.Size = UDim2.new(0, 24, 1, 0)
					msLbl.BackgroundTransparency = 1
					msLbl.Text = "ms"
					msLbl.TextXAlignment = Enum.TextXAlignment.Left
					msLbl.TextColor3 = THEME.SubText
					msLbl.Font = Enum.Font.Code
					msLbl.TextSize = 10
				else
					local desc = ""
					if lay.kind == "key" then
						desc = string.format("Key %s  %s", lay.keyCode and lay.keyCode.Name or "?", lay.isDown and "DOWN" or "UP")
					elseif lay.kind == "mouse" then
						desc = string.format("Mouse %s  %s", (lay.button == 1) and "RMB" or "LMB", lay.isDown and "DOWN" or "UP")
					end
					local dl = Instance.new("TextLabel", lRow)
					dl.Position = UDim2.new(0, 8, 0, 0)
					dl.Size = UDim2.new(1, -78, 1, 0)
					dl.BackgroundTransparency = 1
					dl.Text = string.format("%d. %s", i, desc)
					dl.TextXAlignment = Enum.TextXAlignment.Left
					dl.TextColor3 = THEME.Text
					dl.Font = Enum.Font.Code
					dl.TextSize = 10
				end

				local upBtn = F.makePillButton(lRow, "▲", UDim2.new(1, -66, 0.5, -9), UDim2.new(0, 18, 0, 18), THEME.PillIdle, true)
				upBtn.TextSize = 9
				upBtn.MouseButton1Click:Connect(function()
					if i > 1 then
						p.layers[i], p.layers[i - 1] = p.layers[i - 1], p.layers[i]
						F.saveProfilesToDisk()
						F.refreshProfilesUI()
					end
				end)

				local dnBtn = F.makePillButton(lRow, "▼", UDim2.new(1, -44, 0.5, -9), UDim2.new(0, 18, 0, 18), THEME.PillIdle, true)
				dnBtn.TextSize = 9
				dnBtn.MouseButton1Click:Connect(function()
					if i < #p.layers then
						p.layers[i], p.layers[i + 1] = p.layers[i + 1], p.layers[i]
						F.saveProfilesToDisk()
						F.refreshProfilesUI()
					end
				end)

				local rmBtn = F.makePillButton(lRow, "×", UDim2.new(1, -22, 0.5, -9), UDim2.new(0, 18, 0, 18), THEME.Red, true)
				rmBtn.TextSize = 11
				rmBtn.MouseButton1Click:Connect(function()
					table.remove(p.layers, i)
					F.saveProfilesToDisk()
					F.refreshProfilesUI()
				end)

				ly += 30
			end
		end

		y += cardH + 8
	end
	UI.ProfileScroll.CanvasSize = UDim2.new(0, 0, 0, y)
end

----------------------------------------------------------------
-- SETTINGS KEYBIND BUTTONS & GLOBAL INPUT LISTENER
----------------------------------------------------------------
UI.SetToggleKeyBtn.MouseButton1Click:Connect(function()
	state.bindingTarget = "toggleGuiKey"
	UI.SetToggleKeyBtn.Text = "Press key..."
	UI.SetToggleKeyBtn.BackgroundColor3 = THEME.Orange
end)
UI.SetRecKeyBtn.MouseButton1Click:Connect(function()
	state.bindingTarget = "recordKey"
	UI.SetRecKeyBtn.Text = "Press key..."
	UI.SetRecKeyBtn.BackgroundColor3 = THEME.Orange
end)
UI.SetStopAllBtn.MouseButton1Click:Connect(function()
	state.bindingTarget = "stopAllKey"
	UI.SetStopAllBtn.Text = "Press key..."
	UI.SetStopAllBtn.BackgroundColor3 = THEME.Orange
end)

F.addConn(S.UIS.InputBegan:Connect(function(input, gp)
	if state.unloaded or not state.authenticated then return end

	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
		local kc = input.KeyCode

		-- FIXED POS profile hotkey capture (Escape properly clears to nil)
		if state.posBindTarget then
			if kc == Enum.KeyCode.Escape then
				state.posBindTarget.key = nil
				F.savePosProfilesToDisk()
			elseif not CFG.POS_BLOCKED_KEYS[kc] then
				state.posBindTarget.key = kc
				F.savePosProfilesToDisk()
			end
			state.posBindTarget = nil
			F.refreshPosList()
			return
		end

		-- FIXED global & macro hotkey capture (Escape cancels cleanly)
		if state.bindingTarget then
			local tgt = state.bindingTarget
			state.bindingTarget = nil
			local isEsc = (kc == Enum.KeyCode.Escape)

			if tgt == "newProfileKey" then
				if not isEsc then state.selectedKey = kc end
				UI.BindBtn.Text = "Key: " .. F.keyLabel(state.selectedKey)
				UI.BindBtn.BackgroundColor3 = THEME.Surface
			elseif tgt == "profileKey" then
				if state.bindingProfileName and state.profiles[state.bindingProfileName] then
					if isEsc then
						state.profiles[state.bindingProfileName].key = Enum.KeyCode.Unknown
					else
						state.profiles[state.bindingProfileName].key = kc
					end
					F.saveProfilesToDisk()
				end
				state.bindingProfileName = nil
				F.refreshProfilesUI()
			elseif tgt == "toggleGuiKey" then
				if not isEsc then
					settings.toggleGuiKey = kc
					F.saveSettingsToDisk()
				end
				UI.SetToggleKeyBtn.Text = settings.toggleGuiKey.Name
				UI.SetToggleKeyBtn.BackgroundColor3 = THEME.PillIdle
			elseif tgt == "recordKey" then
				if not isEsc then
					settings.recordKey = kc
					F.saveSettingsToDisk()
				end
				UI.SetRecKeyBtn.Text = settings.recordKey.Name
				UI.SetRecKeyBtn.BackgroundColor3 = THEME.PillIdle
			elseif tgt == "stopAllKey" then
				if not isEsc then
					settings.stopAllKey = kc
					F.saveSettingsToDisk()
				end
				UI.SetStopAllBtn.Text = settings.stopAllKey.Name
				UI.SetStopAllBtn.BackgroundColor3 = THEME.PillIdle
			elseif tgt == "autoJoinKey" then
				if not isEsc then
					settings.autoJoinKey = kc
					F.saveSettingsToDisk()
				end
				UI.AutoJoinKeyBtn.Text = "Key: " .. F.keyLabel(settings.autoJoinKey)
				UI.AutoJoinKeyBtn.BackgroundColor3 = THEME.PillIdle
			end
			return
		end

		if gp then return end

		if kc == settings.toggleGuiKey then
			F.setMinimized(not state.isMinimized)
			return
		elseif kc == settings.recordKey then
			F.toggleRecording()
			return
		elseif kc == settings.stopAllKey then
			F.stopAllMacros()
			return
		elseif kc == Enum.KeyCode.Backspace and state.posWalking then
			F.stopPosWalk("Stopped (Backspace)", true)
			return
		end

		if state.isRecording and not state.isPaused then
			local now = os.clock()
			state.pendingEvents[#state.pendingEvents + 1] = {
				type = "Key", keyCode = kc, isDown = true, delay = now - state.lastEventTime
			}
			state.lastEventTime = now
			state.recordedHeldKeys[kc] = true
			F.updateRecordUI()
			return
		end

		for _, posP in ipairs(state.posProfiles) do
			if posP.key == kc then
				if state.posWalking and state.posActiveProfile == posP then
					F.stopPosWalk("Stopped", true)
				else
					F.walkToPos(posP.pos, posP, nil, nil)
				end
				return
			end
		end

		for mName, mData in pairs(state.profiles) do
			if mData.key == kc and kc ~= Enum.KeyCode.Unknown then
				if mData.running then F.stopMacro(mName) else F.startMacro(mName) end
				return
			end
		end
	elseif state.isRecording and not state.isPaused and not gp then
		local isL = (input.UserInputType == Enum.UserInputType.MouseButton1 and settings.recordLeftClick)
		local isR = (input.UserInputType == Enum.UserInputType.MouseButton2 and settings.recordRightClick)
		if isL or isR then
			local now = os.clock()
			local btn = isR and 1 or 0
			state.pendingEvents[#state.pendingEvents + 1] = {
				type = "Mouse", button = btn, x = mouse.X, y = mouse.Y, isDown = true, delay = now - state.lastEventTime
			}
			state.lastEventTime = now
			state.recordedHeldMouse[btn] = true
			F.updateRecordUI()
		end
	end
end))

F.addConn(S.UIS.InputEnded:Connect(function(input)
	if state.unloaded or not state.isRecording or state.isPaused then return end
	if input.UserInputType == Enum.UserInputType.Keyboard and state.recordedHeldKeys[input.KeyCode] then
		local now = os.clock()
		state.pendingEvents[#state.pendingEvents + 1] = {
			type = "Key", keyCode = input.KeyCode, isDown = false, delay = now - state.lastEventTime
		}
		state.lastEventTime = now
		state.recordedHeldKeys[input.KeyCode] = nil
		F.updateRecordUI()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and state.recordedHeldMouse[0] then
		local now = os.clock()
		state.pendingEvents[#state.pendingEvents + 1] = {
			type = "Mouse", button = 0, x = mouse.X, y = mouse.Y, isDown = false, delay = now - state.lastEventTime
		}
		state.lastEventTime = now
		state.recordedHeldMouse[0] = nil
		F.updateRecordUI()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 and state.recordedHeldMouse[1] then
		local now = os.clock()
		state.pendingEvents[#state.pendingEvents + 1] = {
			type = "Mouse", button = 1, x = mouse.X, y = mouse.Y, isDown = false, delay = now - state.lastEventTime
		}
		state.lastEventTime = now
		state.recordedHeldMouse[1] = nil
		F.updateRecordUI()
	end
end))

----------------------------------------------------------------
-- MAIN RENDER LOOP (PCALL-SAFE & FPS-THROTTLED), UNLOAD & BOOT
----------------------------------------------------------------
function F.unloadScript()
	if state.unloaded then return end
	state.unloaded = true
	F.stopAllMacros()
	F.releaseAllPosKeys()
	if F.cleanupAutoJoinConns then pcall(F.cleanupAutoJoinConns) end
	if state.zoneVisualFolder and state.zoneVisualFolder.Parent then
		pcall(function() state.zoneVisualFolder:Destroy() end)
	end
	for _, c in ipairs(state.connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(state.connections)
	if UI.ScreenGui and UI.ScreenGui.Parent then
		pcall(function() UI.ScreenGui:Destroy() end)
	end
end

UI.UnloadBtn.MouseButton1Click:Connect(F.unloadScript)
F.addConn(UI.UnloadSignal.Changed:Connect(function(v)
	if v then F.unloadScript() end
end))

local lastSlowTick = 0
F.addConn(S.Run.RenderStepped:Connect(function(dt)
	if state.unloaded then return end

	if settings.glowingBorder and not settings.fpsOptimized and UI.MainFrame.Visible then
		state.borderAngle = (state.borderAngle + (dt * 42)) % 360
		UI.BorderGradient.Rotation = state.borderAngle
		for _, g in ipairs(UI.bloomGradients) do
			g.Rotation = state.borderAngle
		end
	end

	state.fpsAccum += dt
	state.fpsFrames += 1
	local now = os.clock()
	local tickRate = settings.fpsOptimized and 0.25 or 0.1
	if (now - lastSlowTick) >= tickRate then
		lastSlowTick = now
		if state.fpsAccum >= 0.5 then
			state.currentFps = math.floor((state.fpsFrames / state.fpsAccum) + 0.5)
			state.fpsAccum = 0
			state.fpsFrames = 0
		end
		if state.authenticated then
			pcall(function()
				local root = F.getCharParts()
				if UI.PosCoordLbl then
					if root then
						UI.PosCoordLbl.Text = string.format("%.1f, %.1f, %.1f", root.Position.X, root.Position.Y, root.Position.Z)
					else
						UI.PosCoordLbl.Text = "Waiting for character..."
					end
				end
			end)
			pcall(F.stepZones)
			pcall(F.stepAutoJoin)
			if UI.DebugStatsLbl and state.activeTab == "debug" then
				local pCount = 0
				for _ in pairs(state.profiles) do pCount += 1 end
				UI.DebugStatsLbl.Text = string.format("FPS: %d  •  Macros: %d  •  Zones: %d", state.currentFps, pCount, #state.zones)
			end
		end
	end
end))

-- Boot Sequence
F.showPasswordGate(function()
	F.loadProfilesFromDisk()
	F.loadPosProfilesFromDisk()
	F.loadZonesFromDisk()
	F.applyPageLayouts()
	F.applyTheme()
	if F.syncPickerVisuals then F.syncPickerVisuals() end
	F.updateZoneDraftUI()
	F.rebuildZoneVisuals()
	F.updateResizeHandlesVisibility()
	if settings.autoJoinEnabled then F.ensureAutoJoinCache() end
	F.setActiveTab("main", true)
	UI.MainFrame.Visible = true
	if settings.fpsOptimized then
		UI.MainScale.Scale = 1
	else
		UI.MainScale.Scale = 0.9
		F.tweenProp(UI.MainScale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	F.debugLog("Chicken Wing Burger Hub " .. CFG.CURRENT_VERSION .. " loaded.")
end)
