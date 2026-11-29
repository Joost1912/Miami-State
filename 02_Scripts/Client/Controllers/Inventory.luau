-- Inventar als Item-Wheel: TAB (oder I) oeffnet und schliesst ein rundes Auswahlrad im GTA-Prinzip.
-- * Zeigt nur, was der Spieler wirklich bei sich traegt (ctx.Profile.Inventory.Items). Dies ist das einzige Inventar.
-- * Maus zeigt auf ein Feld, Linksklick waehlt aus: Waffe ausruesten/wegstecken, Essen/Trinken/Zeigen benutzen.
--   Rechtsklick legt 1 ab. Mausrad oder Pfeil hoch/runter blaettert, Pfeil links/rechts + Enter geht auch per Tastatur.
-- * Touch: Felder antippen, Tipp in die Mitte schliesst.
-- * Besitz/Benutzung prueft ausschliesslich der Server (Weapon.Equip, Weapon.Holster, Inventory.Use, Inventory.Drop).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local I = {}
local PER_PAGE = 10
local RADIUS = 172
local player = Players.LocalPlayer

local ctxRef, screen, root, ring, fit, pointer, nameLbl, subLbl, hintLbl, pageLbl
local conns = {}
local slots, deco, entries = {}, {}, {}
local page, sel = 1, nil
local baseScale = 1

local ICONS = {
	Phone = "📱", Flashlight = "🔦", Wrench = "🔧", Handcuffs = "⛓", CarKey = "🔑", HouseKey = "🗝",
	Bandage = "🩹", Medkit = "🧰", Defibrillator = "❤", IDCard = "🆔", DriversLicense = "🚗", WeaponLicense = "📜",
	Cookie = "🍪", RushEnergy = "🥫", MarkedCash = "💵", StolenJewelry = "💎", LootWatch = "⌚", LootNecklace = "📿",
	LootRing = "💍", LootBracelet = "💫", LootEarrings = "💎", GoldBar = "💰", BankBomb = "💣", VaultDrill = "🔩", Watch = "⌚", GoldRing = "💍",
	Necklace = "📿", DiamondEarrings = "💎", BaseballBat = "🏏", PoliceBaton = "🥢", PoliceTaser = "⚡", Crowbar = "🔨",
	Hammer = "🔨", Toolbox = "🧰", RepairKit = "🛠", Umbrella = "☂", Sunscreen = "🧴", Batteries = "🔋", CinemaTicket = "🎟",
	VIPPass = "🎫", GymPass = "🏋", Basketball = "🏀", Surfboard = "🏄", Sunglasses = "🕶", Book = "📕", Flowers = "💐", Toy = "🧸",
}
local CAT_ICON = { Weapons = "🔫", Ammo = "📦", Food = "🍪", Medical = "🩹", Documents = "📄", Loot = "💰", Valuables = "💍", Tools = "🔧", Keys = "🔑", Gear = "🎒", Leisure = "🎟", Misc = "📦" }
local ORDER = { Weapons = 1, Food = 2, Medical = 3, Ammo = 4, Tools = 5, Loot = 6, Valuables = 7, Gear = 8, Keys = 9, Documents = 10, Leisure = 11, Misc = 12 }

local function iconOf(id, def)
	if id == "__hands" then
		return "✊"
	end
	if ICONS[id] then
		return ICONS[id]
	end
	if def.Weapon and def.Weapon.Class == "Melee" then
		return "🏏"
	end
	return CAT_ICON[def.Category] or "📦"
end

local function items()
	return ctxRef.Profile and ctxRef.Profile.Inventory and ctxRef.Profile.Inventory.Items or {}
end

-- Text fuer die Mitte und die Aktion beim Auswaehlen (ohne Aktion: Gegenstand bleibt nur im Inventar)
local function actionOf(id, def)
	if id == "__hands" then
		return "Waffe wegstecken", function()
			ctxRef.Request("Weapon.Holster", {}, true)
		end
	end
	if def.Weapon then
		if player:GetAttribute("EquippedWeapon") == id then
			return "Wegstecken", function()
				ctxRef.Request("Weapon.Holster", {}, true)
			end
		end
		return "Ausruesten", function()
			ctxRef.Request("Weapon.Equip", { ItemId = id })
		end
	end
	if def.Use and not def.Restricted then
		local verb = "Benutzen"
		if def.Category == "Food" then
			verb = (def.Stamina and not def.HealPct) and "Trinken" or "Essen"
		elseif def.Use == "ShowID" then
			verb = "Zeigen"
		end
		return verb, function()
			ctxRef.Request("Inventory.Use", { ItemId = id })
		end
	end
	if id == "VaultDrill" then
		return "An der Tresortuer ansetzen (G halten)", nil
	end
	if id == "Crowbar" then
		return "Am Geldautomaten ansetzen (G halten)", nil
	end
	if id == "BankBomb" then
		return "An der Haustuer der Villa anbringen (nachts)", nil
	end
	if def.Category == "Loot" or def.Category == "Valuables" then
		return "Beim Hehler verkaufen", nil
	end
	if def.Category == "Ammo" then
		return "Ueber die Waffe nachladen", nil
	end
	return "Nicht direkt nutzbar", nil
end

local function collect()
	local list = {}
	local Defs = ctxRef.Config.Items.Defs
	for id, n in pairs(items()) do
		local def = Defs[id]
		if def and n > 0 then
			table.insert(list, { Id = id, Def = def, Count = n })
		end
	end
	local function rank(e)
		return e.Def.Weapon and 0 or (ORDER[e.Def.Category] or 99)
	end
	table.sort(list, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return a.Def.Name < b.Def.Name
	end)
	table.insert(list, 1, { Id = "__hands", Def = { Name = "Haende", Category = "Misc" }, Count = 0 })
	return list
end

local function pages()
	return math.max(1, math.ceil(#entries / PER_PAGE))
end

local function isEquipped(e)
	local eq = player:GetAttribute("EquippedWeapon")
	if e.Id == "__hands" then
		return eq == nil
	end
	return eq == e.Id
end

local function detail(e, verb)
	local parts = {}
	if e.Count > 1 then
		table.insert(parts, "x" .. e.Count)
	end
	if isEquipped(e) then
		table.insert(parts, "AUSGERUESTET")
	end
	local w = e.Def.Weapon
	if w and w.Ammo then
		local loaded = ctxRef.Profile.Weapons and ctxRef.Profile.Weapons.Loaded[e.Id] or 0
		table.insert(parts, string.format("%d/%d  ·  Reserve %d", loaded, w.Mag or 0, items()[w.Ammo] or 0))
	end
	table.insert(parts, verb)
	return table.concat(parts, "  ·  ")
end

local function highlight(i)
	local T = ctxRef.UI.Theme
	sel = i
	for k, s in ipairs(slots) do
		local on = k == i
		TweenService:Create(s.Button, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
			Size = on and UDim2.fromOffset(88, 88) or UDim2.fromOffset(72, 72),
			BackgroundTransparency = on and 0.05 or 0.35,
			BackgroundColor3 = on and Color3.fromRGB(32, 58, 70) or Color3.fromRGB(14, 16, 22),
		}):Play()
		s.Stroke.Color = on and T.Accent or (isEquipped(s.Entry) and T.Success or Color3.new(1, 1, 1))
		s.Stroke.Transparency = (on or isEquipped(s.Entry)) and 0 or 0.85
		s.Stroke.Thickness = on and 2.5 or 1.5
	end
	local s = slots[i]
	if s then
		local verb, fn = actionOf(s.Entry.Id, s.Entry.Def)
		nameLbl.Text = s.Entry.Def.Name
		subLbl.Text = detail(s.Entry, verb)
		hintLbl.Text = (fn and "Linksklick: auswaehlen" or "") .. ((s.Entry.Id ~= "__hands") and ((fn and "  ·  " or "") .. "Rechtsklick: 1 ablegen") or "")
		pointer.Visible = true
		TweenService:Create(pointer, TweenInfo.new(0.1), { Rotation = math.deg(s.Angle) + 90 }):Play()
	else
		nameLbl.Text, subLbl.Text, hintLbl.Text = "", "", ""
		pointer.Visible = false
	end
end

local function build()
	if not ring then
		return
	end
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local keepId = slots[sel or 0] and slots[sel or 0].Entry.Id
	for _, s in ipairs(slots) do
		s.Button:Destroy()
	end
	for _, d in ipairs(deco) do
		d:Destroy()
	end
	table.clear(slots)
	table.clear(deco)
	entries = collect()
	page = math.clamp(page, 1, pages())
	local first = (page - 1) * PER_PAGE + 1
	local n = math.min(PER_PAGE, #entries - first + 1)
	local step = 2 * math.pi / math.max(n, 1)
	local newSel = 1
	for k = 1, n do
		local e = entries[first + k - 1]
		local ang = -math.pi / 2 + (k - 1) * step
		if n > 1 then
			local mid = ang + step / 2
			local line = UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Rotation = math.deg(mid) + 90,
				Position = UDim2.new(0.5, math.cos(mid) * 180, 0.5, math.sin(mid) * 180), Size = UDim2.fromOffset(1, 104),
				BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.86, ZIndex = 2, Parent = ring,
			})
			table.insert(deco, line)
		end
		local b = UI.new("TextButton", {
			AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Text = "",
			Position = UDim2.new(0.5, math.cos(ang) * RADIUS, 0.5, math.sin(ang) * RADIUS), Size = UDim2.fromOffset(72, 72),
			BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.35, ZIndex = 3, Parent = ring,
		})
		UI.corner(b, 44)
		local st = UI.stroke(b, Color3.new(1, 1, 1), 1.5, 0.85)
		UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.58, 0.58), Font = T.FontBold, TextScaled = true, Text = iconOf(e.Id, e.Def), TextColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = b })
		if e.Count > 1 then
			local c = UI.new("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(34, 18), BackgroundColor3 = T.Accent, Font = T.FontBlack, TextSize = 11, TextColor3 = T.Bg, Text = "x" .. e.Count, ZIndex = 5, Parent = b })
			UI.corner(c, 9)
		end
		if isEquipped(e) then
			local dot = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = T.Success, ZIndex = 5, Parent = b })
			UI.corner(dot, 4)
		end
		local idx = k
		b.MouseEnter:Connect(function()
			highlight(idx)
		end)
		b.MouseButton1Click:Connect(function()
			I.Confirm(idx)
		end)
		b.MouseButton2Click:Connect(function()
			I.DropOne(idx)
		end)
		table.insert(slots, { Button = b, Entry = e, Angle = ang, Stroke = st })
		if e.Id == keepId then
			newSel = k
		end
	end
	pageLbl.Visible = pages() > 1
	pageLbl.Text = string.format("Seite %d / %d  ·  Mausrad", page, pages())
	highlight(newSel)
end

local function closeMenu()
	I.Close()
	if ctxRef then
		ctxRef.Closed("Inventory")
	end
end

function I.Confirm(i)
	local s = slots[i or sel or 0]
	if not s then
		return
	end
	local verb, fn = actionOf(s.Entry.Id, s.Entry.Def)
	if not fn then
		-- nicht direkt nutzbar: Rad bleibt offen, die Mitte erklaert den Gegenstand
		highlight(i or sel)
		subLbl.Text = verb
		return
	end
	closeMenu()
	fn()
end

function I.DropOne(i)
	local s = slots[i or sel or 0]
	if s and s.Entry.Id ~= "__hands" then
		ctxRef.Request("Inventory.Drop", { ItemId = s.Entry.Id, Count = 1 })
	end
end

local function turnPage(delta)
	if pages() > 1 then
		page = (page - 1 + delta) % pages() + 1
		sel = nil
		build()
	end
end

local function angleSelect(pos)
	if #slots == 0 or not ring then
		return
	end
	local c = ring.AbsolutePosition + ring.AbsoluteSize / 2
	local d = pos - c
	if d.Magnitude < 42 * baseScale then
		return
	end
	local a = math.atan2(d.Y, d.X)
	local best, bd
	for k, s in ipairs(slots) do
		local diff = math.abs(math.atan2(math.sin(a - s.Angle), math.cos(a - s.Angle)))
		if not bd or diff < bd then
			best, bd = k, diff
		end
	end
	if best and best ~= sel then
		highlight(best)
	end
end

local function mousePos()
	return UserInputService:GetMouseLocation() - Vector2.new(0, GuiService:GetGuiInset().Y)
end

function I.Close()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	if screen then
		local s, r, f = screen, root, fit
		screen, root, ring, fit, pointer = nil, nil, nil, nil, nil
		table.clear(slots)
		table.clear(deco)
		TweenService:Create(f, TweenInfo.new(0.12), { Scale = baseScale * 0.9 }):Play()
		TweenService:Create(r, TweenInfo.new(0.12), { GroupTransparency = 1 }):Play()
		task.delay(0.13, function()
			s:Destroy()
		end)
	end
end

function I.IsOpen()
	return screen ~= nil
end

function I.Open(ctx)
	ctxRef = ctx
	I.Close()
	local UI, T = ctx.UI, ctx.UI.Theme
	screen = UI.screen("MiamiInventory", 30)
	local dim = UI.new("TextButton", { AutoButtonColor = false, Modal = true, Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, Parent = screen })
	root = UI.new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 480), BackgroundTransparency = 1, GroupTransparency = 1, Parent = screen })
	fit = UI.new("UIScale", { Parent = root })
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	baseScale = math.clamp(math.min(vp.X, vp.Y) / 560, 0.6, 1.15)
	fit.Scale = baseScale * 0.88
	ring = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(470, 470), BackgroundColor3 = Color3.fromRGB(10, 12, 18), BackgroundTransparency = 0.3, Parent = root })
	UI.corner(ring, 235)
	UI.stroke(ring, Color3.new(1, 1, 1), 1, 0.86)
	local inner = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(250, 250), BackgroundColor3 = Color3.fromRGB(18, 21, 30), BackgroundTransparency = 0.2, ZIndex = 2, Parent = ring })
	UI.corner(inner, 125)
	UI.stroke(inner, Color3.new(1, 1, 1), 1, 0.88)
	-- Zeiger am inneren Kreis zeigt in Richtung der Auswahl
	pointer = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(262, 262), BackgroundTransparency = 1, ZIndex = 3, Parent = ring })
	local tip = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(34, 4), BorderSizePixel = 0, BackgroundColor3 = T.Accent, ZIndex = 3, Parent = pointer })
	UI.corner(tip, 2)
	UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(200, 16), BackgroundTransparency = 1, Font = T.FontBold, TextSize = 11, TextColor3 = T.Muted, Text = "INVENTAR", ZIndex = 3, Parent = inner })
	nameLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -22), Size = UDim2.fromOffset(216, 44), BackgroundTransparency = 1, Font = T.FontBlack, TextSize = 20, TextColor3 = T.Text, TextWrapped = true, Text = "", ZIndex = 3, Parent = inner })
	subLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 20), Size = UDim2.fromOffset(212, 36), BackgroundTransparency = 1, Font = T.FontBold, TextSize = 12, TextColor3 = T.Accent, TextWrapped = true, Text = "", ZIndex = 3, Parent = inner })
	hintLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 54), Size = UDim2.fromOffset(204, 28), BackgroundTransparency = 1, Font = T.Font, TextSize = 10, TextColor3 = T.Muted, TextWrapped = true, Text = "", ZIndex = 3, Parent = inner })
	pageLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(180, 14), BackgroundTransparency = 1, Font = T.Font, TextSize = 10, TextColor3 = T.Muted, Text = "", ZIndex = 3, Parent = inner })

	page, sel = 1, nil
	build()
	-- beim Oeffnen steht die Auswahl auf dem, was gerade in der Hand ist
	for k, s in ipairs(slots) do
		if isEquipped(s.Entry) then
			highlight(k)
			break
		end
	end
	TweenService:Create(fit, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = baseScale }):Play()
	TweenService:Create(root, TweenInfo.new(0.15), { GroupTransparency = 0 }):Play()

	table.insert(conns, dim.MouseButton1Click:Connect(function()
		local c = ring.AbsolutePosition + ring.AbsoluteSize / 2
		if (mousePos() - c).Magnitude < 42 * baseScale then
			closeMenu()
		else
			I.Confirm(sel)
		end
	end))
	table.insert(conns, dim.MouseButton2Click:Connect(function()
		I.DropOne(sel)
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			turnPage(input.Position.Z > 0 and -1 or 1)
		elseif input.UserInputType == Enum.UserInputType.MouseMovement then
			angleSelect(mousePos())
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Escape then
			closeMenu()
		elseif key == Enum.KeyCode.Right and #slots > 0 then
			highlight(((sel or 1) % #slots) + 1)
		elseif key == Enum.KeyCode.Left and #slots > 0 then
			highlight(((sel or 1) - 2) % #slots + 1)
		elseif key == Enum.KeyCode.Up then
			turnPage(-1)
		elseif key == Enum.KeyCode.Down then
			turnPage(1)
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			I.Confirm(sel)
		end
	end))
	table.insert(conns, ctx.ProfileChanged:Connect(build))
	table.insert(conns, player:GetAttributeChangedSignal("EquippedWeapon"):Connect(build))
end

return I
