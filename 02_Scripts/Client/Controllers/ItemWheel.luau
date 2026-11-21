-- Item-Wheel (Update 3): TAB oeffnet/schliesst ein rundes Schnellauswahl-Rad mit allen Gegenstaenden des Spielers.
-- * Datenquelle ist ausschliesslich das bestehende Inventar (ctx.Profile.Inventory.Items + Config.Items) -
--   keine eigene Gegenstandsliste. Jede Profilaenderung (Push "Profile") baut das offene Rad sofort neu auf.
-- * Auswahl: Maus zeigt auf ein Feld (Winkel), Linksklick bestaetigt. Tastatur: Pfeile links/rechts + Enter,
--   Mausrad/Q/E blaettern (mehr als 10 Gegenstaende). Touch: Felder antippen; Knopf unten rechts oeffnet das Rad.
-- * Aktionen ueber die bestehenden Server-Aktionen: Waffen -> Weapon.Equip, nutzbare Dinge -> Inventory.Use,
--   "Haende" -> Weapon.Holster. Beute/Schmuck/Gold bleiben im Inventar (Hinweis: Hehler).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local W = {}
local ctxRef, gui, root, ring, nameLbl, subLbl, pageLbl
local slots = {} -- { Button, Entry }
local entries = {}
local page, sel = 1, nil
local PER_PAGE = 10
local player = Players.LocalPlayer
local isOpen = false

local ICONS = {
	Phone = "📱", Flashlight = "🔦", Wrench = "🔧", Handcuffs = "⛓", CarKey = "🔑", HouseKey = "🗝",
	Bandage = "🩹", Medkit = "🧰", Defibrillator = "❤", WaterBottle = "💧", Snack = "🍿", Coffee = "☕",
	IDCard = "🆔", DriversLicense = "🚗", WeaponLicense = "📜", Soda = "🥤", EnergyDrink = "⚡", Sandwich = "🥪",
	Chips = "🥔", Fruit = "🍎", Cookie = "🍪", CandyBar = "🍫", Pretzel = "🥨", RushEnergy = "🥫", IcedCoffee = "🧋",
	Burger = "🍔", Fries = "🍟", Milkshake = "🥤", Pancakes = "🥞", Pizza = "🍕", Sushi = "🍣", Tacos = "🌮",
	MarkedCash = "💵", StolenJewelry = "💎", LootWatch = "⌚", LootNecklace = "📿", LootRing = "💍", LootBracelet = "💫",
	LootEarrings = "💎", GoldBar = "💰", BankBomb = "💣", Watch = "⌚", GoldRing = "💍", Necklace = "📿", DiamondEarrings = "💎",
	BaseballBat = "🏏", PoliceBaton = "🥢", PoliceTaser = "⚡", Crowbar = "🔨", Hammer = "🔨", Toolbox = "🧰", RepairKit = "🛠",
	Umbrella = "☂", Sunscreen = "🧴", Batteries = "🔋",
}
local CAT_ICON = { Weapons = "🔫", Ammo = "📦", Food = "🍽", Medical = "🩹", Documents = "📄", Loot = "💰", Valuables = "💍", Tools = "🔧", Keys = "🔑", Gear = "🎒", Leisure = "🎟", Misc = "📦" }
local ORDER = { Weapons = 1, Food = 2, Medical = 3, Tools = 4, Loot = 5, Valuables = 6, Ammo = 7, Gear = 8, Keys = 9, Documents = 10, Leisure = 11, Misc = 12 }

local function iconOf(id, def)
	if ICONS[id] then
		return ICONS[id]
	end
	if def.Weapon and def.Weapon.Class == "Melee" then
		return "🏏"
	end
	return CAT_ICON[def.Category] or "📦"
end

-- Was passiert beim Auswaehlen? (Text fuer die Mitte + Aktion)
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
	if def.Use then
		local verb = (def.Category == "Food") and ((def.Stamina or id:find("Drink") or id == "Soda" or id == "WaterBottle" or id == "Coffee" or id == "Milkshake" or id == "IcedCoffee") and "Trinken" or "Essen") or "Benutzen"
		return verb, function()
			ctxRef.Request("Inventory.Use", { ItemId = id })
		end
	end
	if id == "BankBomb" then
		return "An der Tresortuer anbringen", nil
	end
	if def.Category == "Loot" or def.Category == "Valuables" then
		return "Beim Hehler verkaufen", nil
	end
	if def.Category == "Ammo" then
		return "Laden ueber die Waffe (R)", nil
	end
	return "Nicht direkt nutzbar", nil
end

local function collect()
	local list = {}
	local Items = ctxRef.Config.Items
	local inv = ctxRef.Profile and ctxRef.Profile.Inventory and ctxRef.Profile.Inventory.Items or {}
	for id, n in pairs(inv) do
		local def = Items.Defs[id]
		if def and n > 0 then
			table.insert(list, { Id = id, Def = def, Count = n })
		end
	end
	table.sort(list, function(a, b)
		local oa, ob = ORDER[a.Def.Category] or 99, ORDER[b.Def.Category] or 99
		if oa ~= ob then
			return oa < ob
		end
		return a.Def.Name < b.Def.Name
	end)
	-- "Haende" immer zuerst
	table.insert(list, 1, { Id = "__hands", Def = { Name = "Haende", Category = "Misc" }, Count = 0 })
	return list
end

local function pages()
	return math.max(1, math.ceil(#entries / PER_PAGE))
end

local function highlight(i)
	local T = ctxRef.UI.Theme
	sel = i
	for k, s in ipairs(slots) do
		local on = k == i
		TweenService:Create(s.Button, TweenInfo.new(0.12), {
			Size = on and UDim2.fromOffset(86, 86) or UDim2.fromOffset(72, 72),
			BackgroundTransparency = on and 0.05 or 0.35,
			BackgroundColor3 = on and Color3.fromRGB(40, 46, 60) or Color3.fromRGB(14, 16, 22),
		}):Play()
		s.Stroke.Color = on and T.Accent or Color3.fromRGB(255, 255, 255)
		s.Stroke.Transparency = on and 0 or 0.85
	end
	local s = slots[i]
	if s then
		local e = s.Entry
		nameLbl.Text = e.Id == "__hands" and "Haende" or e.Def.Name
		local verb = actionOf(e.Id, e.Def)
		local equipped = player:GetAttribute("EquippedWeapon") == e.Id
		subLbl.Text = (e.Count > 1 and ("x" .. e.Count .. "  ·  ") or "") .. (equipped and "AUSGERUESTET  ·  " or "") .. verb
	else
		nameLbl.Text, subLbl.Text = "", ""
	end
end

local function build()
	if not ring then
		return
	end
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	for _, s in ipairs(slots) do
		s.Button:Destroy()
	end
	table.clear(slots)
	entries = collect()
	page = math.clamp(page, 1, pages())
	local first = (page - 1) * PER_PAGE + 1
	local n = math.min(PER_PAGE, #entries - first + 1)
	local R = 172
	for k = 1, n do
		local e = entries[first + k - 1]
		local ang = -math.pi / 2 + (k - 1) * (2 * math.pi / math.max(n, 1))
		local b = UI.new("TextButton", {
			AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Text = "",
			Position = UDim2.new(0.5, math.cos(ang) * R, 0.5, math.sin(ang) * R), Size = UDim2.fromOffset(72, 72),
			BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.35, ZIndex = 3, Parent = ring,
		})
		UI.corner(b, 36)
		local st = UI.stroke(b, Color3.new(1, 1, 1), 1.5, 0.85)
		UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = T.FontBold, TextScaled = true, Text = e.Id == "__hands" and "✊" or iconOf(e.Id, e.Def), TextColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = b }, {
			UI.new("UIPadding", { PaddingTop = UDim.new(0.2, 0), PaddingBottom = UDim.new(0.2, 0), PaddingLeft = UDim.new(0.2, 0), PaddingRight = UDim.new(0.2, 0) }),
		})
		if e.Count > 1 then
			local c = UI.new("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(34, 18), BackgroundColor3 = T.Accent, Font = T.FontBlack, TextSize = 11, TextColor3 = T.Bg, Text = "x" .. e.Count, ZIndex = 5, Parent = b })
			UI.corner(c, 9)
		end
		if player:GetAttribute("EquippedWeapon") == e.Id then
			local dot = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = T.Success, ZIndex = 5, Parent = b })
			UI.corner(dot, 4)
		end
		local idx = k
		b.MouseEnter:Connect(function()
			highlight(idx)
		end)
		b.MouseButton1Click:Connect(function()
			W.Confirm(idx)
		end)
		table.insert(slots, { Button = b, Entry = e, Angle = ang, Stroke = st })
	end
	pageLbl.Visible = pages() > 1
	pageLbl.Text = string.format("Seite %d / %d  ·  Mausrad / Q / E", page, pages())
	highlight(math.clamp(sel or 1, 1, math.max(1, #slots)))
end

function W.Confirm(i)
	local s = slots[i or sel or 0]
	if not s then
		return
	end
	local _, fn = actionOf(s.Entry.Id, s.Entry.Def)
	W.Close()
	if fn then
		fn()
	else
		local hint = actionOf(s.Entry.Id, s.Entry.Def)
		ctxRef.UI.toast(s.Entry.Def.Name .. ": " .. hint, "info")
	end
end

function W.Close()
	if not isOpen then
		return
	end
	isOpen = false
	if gui then
		local sc = root:FindFirstChildOfClass("UIScale")
		TweenService:Create(sc, TweenInfo.new(0.12), { Scale = 0.9 }):Play()
		TweenService:Create(root, TweenInfo.new(0.12), { GroupTransparency = 1 }):Play()
		task.delay(0.13, function()
			if not isOpen and gui then
				gui.Enabled = false
			end
		end)
	end
end

function W.Open()
	if isOpen or not ctxRef.Entered or ctxRef.OpenMenu then
		return
	end
	isOpen = true
	gui.Enabled = true
	sel = 1
	page = 1
	build()
	local sc = root:FindFirstChildOfClass("UIScale")
	sc.Scale = 0.88
	root.GroupTransparency = 1
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(root, TweenInfo.new(0.15), { GroupTransparency = 0 }):Play()
end

function W.IsOpen()
	return isOpen
end

function W.Start(ctx)
	ctxRef = ctx
	local UI, T = ctx.UI, ctx.UI.Theme
	-- TAB gehoert jetzt dem Item-Wheel (Roblox-Spielerliste aus; Spieler stehen im Handy/Interaktionsmenue)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	gui = UI.screen("MiamiItemWheel", 30)
	gui.Enabled = false
	local dim = UI.new("TextButton", { AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, Parent = gui })
	dim.MouseButton1Click:Connect(W.Close)
	root = UI.new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 480), BackgroundTransparency = 1, Parent = gui })
	UI.new("UIScale", { Parent = root })
	ring = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(470, 470), BackgroundColor3 = Color3.fromRGB(10, 12, 18), BackgroundTransparency = 0.35, Parent = root })
	UI.corner(ring, 235)
	UI.stroke(ring, Color3.new(1, 1, 1), 1, 0.88)
	local inner = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(250, 250), BackgroundColor3 = Color3.fromRGB(18, 21, 30), BackgroundTransparency = 0.3, Parent = ring })
	UI.corner(inner, 125)
	UI.stroke(inner, Color3.new(1, 1, 1), 1, 0.9)
	nameLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -12), Size = UDim2.fromOffset(220, 30), BackgroundTransparency = 1, Font = T.FontBlack, TextSize = 20, TextColor3 = T.Text, TextWrapped = true, Text = "", Parent = inner })
	subLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 18), Size = UDim2.fromOffset(210, 34), BackgroundTransparency = 1, Font = T.FontBold, TextSize = 12, TextColor3 = T.Muted, TextWrapped = true, Text = "", Parent = inner })
	pageLbl = UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 52), Size = UDim2.fromOffset(210, 16), BackgroundTransparency = 1, Font = T.Font, TextSize = 10, TextColor3 = T.Muted, Text = "", Parent = inner })
	-- kleiner Bildschirm (Handy): Rad verkleinern
	local function refit()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local k = math.clamp(math.min(vp.X, vp.Y) / 560, 0.6, 1)
		root.Size = UDim2.fromOffset(480 * k, 480 * k)
		ring.Size = UDim2.fromOffset(470, 470)
		local sc = ring:FindFirstChild("FitScale") or UI.new("UIScale", { Name = "FitScale", Parent = ring })
		sc.Scale = k
	end
	refit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.Tab then
			if isOpen then
				W.Close()
			else
				W.Open()
			end
			return
		end
		if not isOpen then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			W.Close()
		elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
			highlight(((sel or 1) % math.max(1, #slots)) + 1)
		elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
			highlight(((sel or 1) - 2) % math.max(1, #slots) + 1)
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			W.Confirm(sel)
		elseif input.KeyCode == Enum.KeyCode.E then
			page = page % pages() + 1
			build()
		elseif input.KeyCode == Enum.KeyCode.Q then
			page = (page - 2) % pages() + 1
			build()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not processed and sel then
			W.Confirm(sel)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not isOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and pages() > 1 then
			page = (input.Position.Z > 0) and ((page - 2) % pages() + 1) or (page % pages() + 1)
			build()
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and #slots > 0 then
			-- Winkelauswahl: naechstes Feld in Mausrichtung
			local m = UserInputService:GetMouseLocation() - Vector2.new(0, game:GetService("GuiService"):GetGuiInset().Y)
			local c = ring.AbsolutePosition + ring.AbsoluteSize / 2
			local d = m - c
			if d.Magnitude < 40 then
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
	end)
	-- Live-Aktualisierung bei Inventaraenderungen
	ctx.ProfileChanged:Connect(function()
		if isOpen then
			build()
		end
	end)
	player:GetAttributeChangedSignal("EquippedWeapon"):Connect(function()
		if isOpen then
			build()
		end
	end)
	-- Touch-Geraete: Knopf zum Oeffnen
	if UserInputService.TouchEnabled then
		local hud = UI.screen("MiamiItemWheelButton", 6)
		local b = UI.new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -190), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.25, Font = T.FontBold, TextSize = 26, Text = "🎒", TextColor3 = Color3.new(1, 1, 1), Parent = hud })
		UI.corner(b, 28)
		UI.stroke(b, Color3.new(1, 1, 1), 1, 0.8)
		b.MouseButton1Click:Connect(function()
			if isOpen then
				W.Close()
			else
				W.Open()
			end
		end)
	end
end

return W
