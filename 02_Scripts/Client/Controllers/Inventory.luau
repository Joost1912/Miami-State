-- Inventar (Update 4): modernes GTA-/FiveM-Inventar, geoeffnet mit TAB (oder I). Ersetzt altes Fenster und Item-Wheel.
-- * Zeigt NUR, was der Spieler wirklich bei sich traegt (ctx.Profile.Inventory.Items) - keine leeren Fuellplaetze.
-- * Links "WAFFEN": Feld "Haende" + jede mitgefuehrte Waffe. Klick = sofort ausruesten bzw. wegstecken.
--   Die ausgeruestete Waffe ist hervorgehoben. Nachladen direkt darunter.
-- * Rechts "GEGENSTAENDE": Raster mit Symbol + Anzahl. Linksklick = benutzen (essen/trinken/zeigen), Rechtsklick = 1 ablegen.
-- * Besitz/Benutzung prueft ausschliesslich der Server (Weapon.Equip, Inventory.Use, Inventory.Drop).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local I = {}
local ctxRef, screen, group, weaponList, grid, infoName, infoDesc, infoHint, cashLbl, slotLbl, reloadBtn
local conn, attrConn, keyConn
local weaponOrder = {} -- [index] = itemId | "__hands"
local player = Players.LocalPlayer

local ICONS = {
	Phone = "📱", Flashlight = "🔦", Wrench = "🔧", Handcuffs = "⛓", CarKey = "🔑", HouseKey = "🗝",
	Bandage = "🩹", Medkit = "🧰", Defibrillator = "❤", IDCard = "🆔", DriversLicense = "🚗", WeaponLicense = "📜",
	Cookie = "🍪", RushEnergy = "🥫", MarkedCash = "💵", StolenJewelry = "💎", LootWatch = "⌚", LootNecklace = "📿",
	LootRing = "💍", LootBracelet = "💫", LootEarrings = "💎", GoldBar = "💰", BankBomb = "💣", Watch = "⌚", GoldRing = "💍",
	Necklace = "📿", DiamondEarrings = "💎", BaseballBat = "🏏", PoliceBaton = "🥢", PoliceTaser = "⚡", Crowbar = "🔨",
	Hammer = "🔨", Toolbox = "🧰", RepairKit = "🛠", Umbrella = "☂", Sunscreen = "🧴", Batteries = "🔋", CinemaTicket = "🎟",
	VIPPass = "🎫", GymPass = "🏋", Basketball = "🏀", Surfboard = "🏄", Sunglasses = "🕶", Book = "📕", Flowers = "💐", Toy = "🧸",
}
local CAT_ICON = { Weapons = "🔫", Ammo = "📦", Food = "🍪", Medical = "🩹", Documents = "📄", Loot = "💰", Valuables = "💍", Tools = "🔧", Keys = "🔑", Gear = "🎒", Leisure = "🎟", Misc = "📦" }
local ORDER = { Food = 1, Medical = 2, Ammo = 3, Tools = 4, Loot = 5, Valuables = 6, Gear = 7, Keys = 8, Documents = 9, Leisure = 10, Misc = 11 }

local function iconOf(id, def)
	if ICONS[id] then
		return ICONS[id]
	end
	if def.Weapon and def.Weapon.Class == "Melee" then
		return "🏏"
	end
	return CAT_ICON[def.Category] or "📦"
end

local function verbOf(id, def)
	if def.Use and not def.Restricted then
		if def.Category == "Food" then
			return (def.Stamina and not def.HealPct) and "Trinken" or "Essen"
		end
		if def.Use == "ShowID" then
			return "Zeigen"
		end
		return "Benutzen"
	end
	if id == "BankBomb" then
		return "An der Tresortuer anbringen"
	end
	if def.Category == "Loot" or def.Category == "Valuables" then
		return "Beim Hehler verkaufen"
	end
	if def.Category == "Ammo" then
		return "Ueber die Waffe nachladen"
	end
	return nil
end

local function inv()
	return ctxRef.Profile and ctxRef.Profile.Inventory and ctxRef.Profile.Inventory.Items or {}
end

local function setInfo(name, desc, hint)
	if infoName then
		infoName.Text = name or ""
		infoDesc.Text = desc or ""
		infoHint.Text = hint or ""
	end
end

local function equipSlot(idx)
	local id = weaponOrder[idx]
	if not id then
		return
	end
	if id == "__hands" or player:GetAttribute("EquippedWeapon") == id then
		ctxRef.Request("Weapon.Holster", {}, true)
	else
		ctxRef.Request("Weapon.Equip", { ItemId = id })
	end
end

local render

local function weaponCard(idx, id, def)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local equipped = (id == "__hands" and player:GetAttribute("EquippedWeapon") == nil) or (id ~= "__hands" and player:GetAttribute("EquippedWeapon") == id)
	local card = UI.new("TextButton", { LayoutOrder = idx, AutoButtonColor = false, Text = "", Size = UDim2.new(1, -6, 0, 58), BackgroundColor3 = equipped and Color3.fromRGB(26, 52, 62) or Color3.fromRGB(16, 18, 26), BackgroundTransparency = equipped and 0.05 or 0.25, Parent = weaponList })
	UI.corner(card, 10)
	local st = UI.stroke(card, equipped and T.Accent or Color3.new(1, 1, 1), equipped and 2 or 1, equipped and 0 or 0.88)
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(40, 40), Font = T.FontBold, TextScaled = true, Text = id == "__hands" and "✊" or iconOf(id, def), TextColor3 = Color3.new(1, 1, 1), Parent = card })
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(58, 9), Size = UDim2.new(1, -110, 0, 20), Font = T.FontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = T.Text, Text = id == "__hands" and "Haende" or def.Name, Parent = card })
	local sub
	if id == "__hands" then
		sub = "Waffe wegstecken"
	elseif def.Weapon.Ammo then
		local loaded = (ctxRef.Profile.Weapons and ctxRef.Profile.Weapons.Loaded[id]) or 0
		sub = string.format("Magazin %d/%d  ·  Reserve %d", loaded, def.Weapon.Mag or 0, inv()[def.Weapon.Ammo] or 0)
	else
		sub = "Nahkampf / Werkzeug"
	end
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(58, 30), Size = UDim2.new(1, -110, 0, 16), Font = T.Font, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = equipped and T.Accent or T.Muted, Text = equipped and ("AUSGERUESTET  ·  " .. sub) or sub, Parent = card })
	card.MouseEnter:Connect(function()
		if not equipped then
			st.Transparency = 0.6
		end
		setInfo(id == "__hands" and "Haende" or def.Name, id == "__hands" and "Mit leeren Haenden laufen." or (def.Desc or ""), equipped and (id == "__hands" and "" or "Klick: wegstecken") or "Klick: ausruesten")
	end)
	card.MouseLeave:Connect(function()
		if not equipped then
			st.Transparency = 0.88
		end
	end)
	card.MouseButton1Click:Connect(function()
		equipSlot(idx)
	end)
end

local function itemCell(id, def, count)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local cell = UI.new("TextButton", { Name = string.format("%02d_%s", ORDER[def.Category] or 99, def.Name), AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(16, 18, 26), BackgroundTransparency = 0.25, Parent = grid })
	UI.corner(cell, 10)
	local st = UI.stroke(cell, Color3.new(1, 1, 1), 1, 0.88)
	UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(42, 42), Font = T.FontBold, TextScaled = true, Text = iconOf(id, def), TextColor3 = Color3.new(1, 1, 1), Parent = cell })
	UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -8, 0, 26), Font = T.FontBold, TextSize = 10, TextWrapped = true, TextColor3 = T.Text, Text = def.Name, Parent = cell })
	if count > 1 then
		local c = UI.new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(30, 16), BackgroundColor3 = T.Accent, Font = T.FontBlack, TextSize = 10, TextColor3 = T.Bg, Text = "x" .. count, Parent = cell })
		UI.corner(c, 8)
	end
	local verb = verbOf(id, def)
	cell.MouseEnter:Connect(function()
		st.Transparency = 0.4
		st.Color = T.Accent
		setInfo(def.Name .. (count > 1 and ("  ·  x" .. count) or ""), def.Desc or "", ((def.Use and not def.Restricted) and ("Linksklick: " .. verb .. "  ·  ") or (verb and (verb .. "  ·  ") or "")) .. "Rechtsklick: 1 ablegen")
	end)
	cell.MouseLeave:Connect(function()
		st.Transparency = 0.88
		st.Color = Color3.new(1, 1, 1)
	end)
	cell.MouseButton1Click:Connect(function()
		if def.Use and not def.Restricted then
			ctxRef.Request("Inventory.Use", { ItemId = id })
		elseif verb then
			ctxRef.UI.toast(def.Name .. ": " .. verb, "info")
		end
	end)
	cell.MouseButton2Click:Connect(function()
		ctxRef.Request("Inventory.Drop", { ItemId = id, Count = 1 })
	end)
end

render = function()
	if not screen then
		return
	end
	local UI = ctxRef.UI
	local Items = ctxRef.Config.Items
	for _, c in ipairs(weaponList:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in ipairs(grid:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	-- Waffen (nur tatsaechlich mitgefuehrte)
	local weapons = {}
	local items = {}
	local used = 0
	for id, n in pairs(inv()) do
		local def = Items.Defs[id]
		if def and n > 0 then
			used += 1
			if def.Weapon then
				table.insert(weapons, { Id = id, Def = def })
			else
				table.insert(items, { Id = id, Def = def, Count = n })
			end
		end
	end
	table.sort(weapons, function(a, b)
		return a.Def.Name < b.Def.Name
	end)
	table.clear(weaponOrder)
	weaponOrder[1] = "__hands"
	weaponCard(1, "__hands", nil)
	for i, w in ipairs(weapons) do
		weaponOrder[i + 1] = w.Id
		weaponCard(i + 1, w.Id, w.Def)
	end
	for _, it in ipairs(items) do
		itemCell(it.Id, it.Def, it.Count)
	end
	if #items == 0 then
		UI.label(grid, "Keine Gegenstaende dabei.", 12, { TextColor3 = ctxRef.UI.Theme.Muted, Size = UDim2.fromOffset(200, 20) })
	end
	local eq = player:GetAttribute("EquippedWeapon")
	local edef = eq and Items.Defs[eq]
	reloadBtn.Visible = edef ~= nil and edef.Weapon ~= nil and edef.Weapon.Ammo ~= nil
	cashLbl.Text = "Bargeld " .. ctxRef.Format.money(ctxRef.Profile and ctxRef.Profile.Money.Cash or 0)
	slotLbl.Text = string.format("%d / %d Plaetze", used, Items.MaxSlots)
end

function I.Close()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if attrConn then
		attrConn:Disconnect()
		attrConn = nil
	end
	if keyConn then
		keyConn:Disconnect()
		keyConn = nil
	end
	if screen then
		local s = screen
		screen = nil
		TweenService:Create(group, TweenInfo.new(0.12), { GroupTransparency = 1 }):Play()
		task.delay(0.13, function()
			s:Destroy()
		end)
	end
end

function I.Open(ctx)
	ctxRef = ctx
	I.Close()
	local UI, T = ctx.UI, ctx.UI.Theme
	screen = UI.screen("MiamiInventory", 20)
	local dim = UI.new("TextButton", { AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Parent = screen })
	dim.MouseButton1Click:Connect(function()
		I.Close()
		ctx.Closed("Inventory")
	end)
	group = UI.new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(860, 500), BackgroundColor3 = Color3.fromRGB(10, 12, 18), BackgroundTransparency = 0.18, GroupTransparency = 1, Active = true, Parent = screen })
	UI.corner(group, 16)
	UI.stroke(group, Color3.new(1, 1, 1), 1, 0.85)
	local fit = UI.new("UIScale", { Parent = group })
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	fit.Scale = math.clamp(math.min((vp.X - 24) / 860, (vp.Y - 24) / 500), 0.5, 1.15)
	-- Kopf
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 14), Size = UDim2.fromOffset(300, 26), Font = T.FontBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Text, Text = "INVENTAR", Parent = group })
	cashLbl = UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 14), Size = UDim2.fromOffset(300, 26), Font = T.FontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Success, Text = "", Parent = group })
	UI.new("Frame", { BorderSizePixel = 0, Position = UDim2.fromOffset(22, 46), Size = UDim2.new(1, -44, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, Parent = group })
	-- Waffen
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 56), Size = UDim2.fromOffset(280, 16), Font = T.FontBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Muted, Text = "WAFFEN  ·  Klick = ausruesten / wegstecken", Parent = group })
	weaponList = UI.scroll(group, { Position = UDim2.fromOffset(22, 76), Size = UDim2.fromOffset(300, 314) })
	UI.list(weaponList, 6)
	reloadBtn = UI.button(group, "NACHLADEN", "secondary", { Position = UDim2.fromOffset(22, 396), Size = UDim2.fromOffset(294, 32), TextSize = 12 })
	reloadBtn.MouseButton1Click:Connect(function()
		ctx.Request("Weapon.Load", {})
	end)
	UI.new("Frame", { BorderSizePixel = 0, Position = UDim2.fromOffset(334, 56), Size = UDim2.new(0, 1, 0, 372), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, Parent = group })
	-- Gegenstaende
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(348, 56), Size = UDim2.fromOffset(300, 16), Font = T.FontBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Muted, Text = "GEGENSTAENDE", Parent = group })
	slotLbl = UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 56), Size = UDim2.fromOffset(200, 16), Font = T.Font, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Muted, Text = "", Parent = group })
	grid = UI.scroll(group, { Position = UDim2.fromOffset(348, 76), Size = UDim2.new(1, -370, 0, 352) })
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(92, 92), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.Name, Parent = grid })
	-- Info-Leiste
	local info = UI.new("Frame", { Position = UDim2.new(0, 22, 1, -62), Size = UDim2.new(1, -44, 0, 48), BackgroundColor3 = Color3.fromRGB(18, 21, 30), BackgroundTransparency = 0.3, Parent = group })
	UI.corner(info, 10)
	infoName = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 5), Size = UDim2.new(0.45, -12, 0, 20), Font = T.FontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Text, Text = "", Parent = info })
	infoDesc = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25), Size = UDim2.new(0.6, -12, 0, 18), Font = T.Font, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = T.Muted, Text = "", Parent = info })
	infoHint = UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.4, 0, 1, 0), Font = T.FontBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Accent, Text = "", Parent = info })
	setInfo("", "Fahre mit der Maus ueber einen Gegenstand.", "TAB: schliessen")
	render()
	TweenService:Create(group, TweenInfo.new(0.16), { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.5) }):Play()
	conn = ctx.ProfileChanged:Connect(function()
		render()
	end)
	attrConn = player:GetAttributeChangedSignal("EquippedWeapon"):Connect(render)
end

return I
