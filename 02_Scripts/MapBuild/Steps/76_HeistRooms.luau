-- Schritt 76: Raubzuege ausgebaut. Juwelier: dunkler Holzboden, LED-Linien, Vitrinen-Inseln, Personalbereich mit Wertschrank.
-- Bank: grosser Tresorraum als Anbau mit Gitterkaefig, Schliessfachwand und Beutetischen.
-- Alle Beute-Objekte bleiben dieselben Instanzen mit Tags. Ersetzte Teile liegen in ServerStorage.Backup_Update6.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local map = workspace.Map
	local backup = ServerStorage.Backup_Update6
	local FLOOR, CEIL = 1.5, 15.5

	local function stash(inst)
		for _, d in ipairs({ inst, unpack(inst:GetDescendants()) }) do
			local tags = CollectionService:GetTags(d)
			if #tags > 0 then
				d:SetAttribute("OrigTags", table.concat(tags, ","))
				for _, t in ipairs(tags) do
					CollectionService:RemoveTag(d, t)
				end
			end
		end
		inst.Parent = backup
	end

	local function kit(frame, parent)
		local B = {}
		function B.box(name, x0, x1, y0, y1, z0, z1, color, mat, o)
			return Kit.part(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
		end
		function B.text(name, x, y, z, w, h, text, bg, fg, font, yaw)
			local p = Kit.part(parent, name, Vector3.new(w, h, 0.2), frame * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0), bg or Color3.new(), M.SmoothPlastic, DECOR)
			if not bg then
				p.Transparency = 1
			end
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 30
			g.MaxDistance = 160
			g.LightInfluence = 0.2
			g.Parent = p
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.94, 0.8)
			t.Position = UDim2.fromScale(0.03, 0.1)
			t.Font = font or Enum.Font.GothamBlack
			t.TextScaled = true
			t.TextColor3 = fg
			t.Text = text
			t.Parent = g
			return p
		end
		function B.led(x0, x1, z0, z1, top)
			local p = B.box("LedLine", x0, x1, (top or CEIL) - 0.1, top or CEIL, z0, z1, rgb(255, 248, 236), M.Neon, DECOR)
			return p
		end
		function B.lamp(x, z, range, top)
			local p = B.box("LampPanel", x - 1, x + 1, (top or CEIL) - 0.06, top or CEIL, z - 1, z + 1, rgb(255, 248, 236), M.Neon, DECOR)
			local l = Instance.new("SurfaceLight")
			l.Face = Enum.NormalId.Bottom
			l.Range, l.Brightness, l.Angle, l.Color, l.Shadows = range or 26, 1.4, 130, rgb(255, 244, 228), false
			l.Parent = p
		end
		function B.plant(x, z, big)
			local k = big and 1.6 or 1
			B.box("Planter", x - 1.6 * k, x + 1.6 * k, FLOOR, FLOOR + 2.2 * k, z - 1.6 * k, z + 1.6 * k, rgb(36, 38, 44), M.Concrete)
			-- runder Buchs aus mehreren Kugeln
			for i, e in ipairs({ { 0, 3.6, 0, 3.4 }, { 0.9, 3.0, 0.5, 2.5 }, { -0.9, 3.1, 0.4, 2.5 }, { 0.1, 3.0, -1, 2.5 }, { 0, 4.8, 0.1, 2.2 } }) do
				local ball = Kit.part(parent, "Shrub", Vector3.one * e[4] * k, frame * CFrame.new(x + e[1] * k, FLOOR + e[2] * k, z + e[3] * k), i % 2 == 0 and rgb(52, 112, 66) or rgb(40, 94, 56), M.Grass, DECOR)
				ball.Shape = Enum.PartType.Ball
			end
		end
		return B
	end

	local function placeItem(item, cf, k)
		-- beim erneuten Ausfuehren nicht noch einmal vergroessern
		if item:GetAttribute("Scaled") then
			k = 1
		end
		item:SetAttribute("Scaled", true)
		local rel = {}
		for _, d in ipairs(item:GetDescendants()) do
			if d:IsA("BasePart") then
				rel[d] = item.CFrame:ToObjectSpace(d.CFrame)
			end
		end
		item.Size *= k
		item.CFrame = cf
		for d, r in pairs(rel) do
			d.Size *= k
			d.CFrame = cf * (r - r.Position) + cf:VectorToWorldSpace(r.Position * k)
		end
		item:SetAttribute("Range", 7)
		item:SetAttribute("InteractText", "Aufheben")
	end

	---------------------------------------------------------------------------------------------------------------------
	-- JUWELIER
	---------------------------------------------------------------------------------------------------------------------
	local jw = map.Sites.Juwelier.Store_MIAMIGOLDJEWELERS
	local JF = CFrame.new(544, 0, 57)
	local gp = jw.Gameplay
	local old = jw:FindFirstChild("JewelerInterior")
	if old then
		old:Destroy()
	end
	local jm = Instance.new("Model")
	jm.Name = "JewelerInterior"
	local j = kit(JF, jm)
	local building = jw.JewelerBuilding
	local DROP = { Carpet = 1, WallCase = 1, WallCaseGlass = 1, WallCaseShelf = 1, CeilingPanel = 1, Planter = 0, Shrub = 1, InnerBack = 1, FloorMarble = 1 }
	for _, c in ipairs(building:GetChildren()) do
		if DROP[c.Name] == 1 then
			c:Destroy()
		elseif c.Name == "Planter" and JF:PointToObjectSpace(c.Position).Z > -24 then
			c:Destroy()
		end
	end
	local WOOD, WHITE, NAVY, GOLD = rgb(128, 90, 64), rgb(236, 236, 232), rgb(18, 34, 62), rgb(214, 174, 92)
	local JW, ZF, ZB = 60, -25, 25
	j.box("WoodFloor", -JW, JW, FLOOR - 0.1, FLOOR + 0.02, ZF, ZB, WOOD, M.WoodPlanks, DECOR)
	j.box("InnerBack", -JW, JW, FLOOR, CEIL, ZB - 0.2, ZB, WHITE, M.SmoothPlastic, DECOR)
	-- Markenwand hinten mittig
	j.box("LogoWall", -15, 15, FLOOR, CEIL, ZB - 0.45, ZB - 0.2, NAVY, M.SmoothPlastic, DECOR)
	j.box("LogoTrim", -15.3, -15, FLOOR, CEIL, ZB - 0.5, ZB - 0.2, GOLD, M.Metal, DECOR)
	j.box("LogoTrim", 15, 15.3, FLOOR, CEIL, ZB - 0.5, ZB - 0.2, GOLD, M.Metal, DECOR)
	j.text("LogoName", 0, 9.5, ZB - 0.6, 22, 3.6, "MIAMI GOLD", nil, GOLD)
	j.text("LogoSub", 0, 6.8, ZB - 0.6, 14, 1.2, "FINE JEWELRY  ·  SINCE 1986", nil, rgb(226, 214, 186), Enum.Font.GothamMedium)
	-- Holzpaneele und Bilder
	for _, x in ipairs({ -48, -30, 22 }) do
		j.box("WoodPanel", x - 5, x + 5, FLOOR, CEIL, ZB - 0.4, ZB - 0.2, rgb(92, 58, 40), M.Wood, DECOR)
		j.box("GreenPanel", x - 3.4, x + 3.4, 5, 13, ZB - 0.55, ZB - 0.4, rgb(40, 86, 56), M.Grass, DECOR)
	end
	-- LED-Linien an der Decke
	for _, z in ipairs({ -14, 0, 14 }) do
		j.led(-54, 28, z - 0.12, z + 0.12)
	end
	for _, x in ipairs({ -40, -14, 12 }) do
		j.led(x - 0.12, x + 0.12, -22, 22)
	end
	for _, x in ipairs({ -40, -14, 12, 42 }) do
		j.lamp(x, -8, 28)
		j.lamp(x, 12, 24)
	end

	-- Vitrinen neu: Insel in U-Form, je drei Stuecke -------------------------------------------------------------------
	local cases = gp.JewelCases_P15
	local items = {}
	for _, c in ipairs(cases:GetDescendants()) do
		if c:IsA("BasePart") and CollectionService:HasTag(c, "JewelItem") then
			table.insert(items, c)
		end
	end
	local rank = { LootNecklace = 1, LootBracelet = 2, LootEarrings = 3, LootWatch = 4, LootRing = 5 }
	table.sort(items, function(a, b)
		return (rank[a:GetAttribute("ItemId")] or 9) < (rank[b:GetAttribute("ItemId")] or 9)
	end)
	local holder = Instance.new("Folder")
	holder.Name = "ItemHold"
	holder.Parent = gp
	for _, it in ipairs(items) do
		it.Parent = holder
	end
	for _, c in ipairs(cases:GetChildren()) do
		c:Destroy()
	end
	local function buildCase(idx, cf, w, d, hp, n)
		local m = Instance.new("Model")
		m.Name = "JewelCase_" .. idx
		local function p(name, size, off, color, mat, deco)
			return Kit.part(m, name, size, cf * CFrame.new(off), color, mat, deco and DECOR or nil)
		end
		local base = p("Base", Vector3.new(w, 3.1, d), Vector3.new(0, 1.85, 0), rgb(232, 232, 228), M.SmoothPlastic)
		p("Kick", Vector3.new(w + 0.1, 1.5, d + 0.1), Vector3.new(0, 1.05, 0), rgb(40, 42, 48), M.SmoothPlastic, true)
		p("TrimTop", Vector3.new(w + 0.1, 0.1, d + 0.1), Vector3.new(0, 3.42, 0), GOLD, M.Metal, true)
		p("Velvet", Vector3.new(w - 0.5, 0.06, d - 0.5), Vector3.new(0, 3.5, 0), NAVY, M.Fabric, true)
		local glass = p("Glass", Vector3.new(w - 0.1, 1.6, d - 0.1), Vector3.new(0, 4.3, 0), rgb(206, 232, 240), M.Glass)
		glass.Transparency = 0.72
		glass.CanCollide = true
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				p("Post", Vector3.new(0.1, 1.6, 0.1), Vector3.new(sx * (w / 2 - 0.08), 4.3, sz * (d / 2 - 0.08)), GOLD, M.Metal, true)
			end
		end
		local led = p("Led", Vector3.new(w - 0.6, 0.04, 0.08), Vector3.new(0, 5.06, 0), rgb(255, 246, 226), M.Neon, true)
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Range, sl.Brightness, sl.Shadows = 5, 0.7, false
		sl.Parent = led
		local f = Instance.new("Folder")
		f.Name = "Items"
		f.Parent = m
		for i = 1, n do
			local it = table.remove(items, 1)
			if it then
				local x = (i - (n + 1) / 2) * (w / n)
				p("Stand", Vector3.new(1.3, 0.3, 1.3), Vector3.new(x, 3.68, 0), rgb(236, 226, 204), M.SmoothPlastic, true)
				placeItem(it, cf * CFrame.new(x, 4.25, 0), 1.6)
				it.Parent = f
			end
		end
		m.PrimaryPart = base
		m:SetAttribute("MaxHealth", hp)
		m:SetAttribute("DKind", "JewelCase")
		m.Parent = cases
		CollectionService:AddTag(m, "Destructible")
		return m
	end
	-- Wertschrank bekommt die wertvollsten Stuecke
	local SAFE = JF * CFrame.new(46, FLOOR - 0.8, 22.4) * CFrame.Angles(0, math.pi, 0)
	local safe = Instance.new("Model")
	safe.Name = "JewelCase_Safe"
	local function sp(name, size, off, color, mat, deco)
		return Kit.part(safe, name, size, SAFE * CFrame.new(off), color, mat, deco and DECOR or nil)
	end
	local sBase = sp("Base", Vector3.new(12, 1, 3.4), Vector3.new(0, 1.3, 0), rgb(48, 52, 58), M.Metal)
	sp("Back", Vector3.new(12, 10, 0.4), Vector3.new(0, 6, 1.5), rgb(48, 52, 58), M.Metal)
	sp("Top", Vector3.new(12, 0.6, 3.4), Vector3.new(0, 11.2, 0), rgb(48, 52, 58), M.Metal)
	for _, s in ipairs({ -1, 1 }) do
		sp("Side", Vector3.new(0.4, 10, 3.4), Vector3.new(s * 5.8, 6, 0), rgb(48, 52, 58), M.Metal)
	end
	sp("Shelf", Vector3.new(11.2, 0.15, 3), Vector3.new(0, 5.6, 0.1), GOLD, M.Metal, true)
	local sGlass = sp("Glass", Vector3.new(11.2, 9.6, 0.25), Vector3.new(0, 6.1, -1.55), rgb(180, 214, 226), M.Glass)
	sGlass.Transparency = 0.55
	sGlass.CanCollide = true
	local sf = Instance.new("Folder")
	sf.Name = "Items"
	sf.Parent = safe
	for i = 1, 3 do
		local it = table.remove(items, 1)
		if it then
			placeItem(it, SAFE * CFrame.new((i - 2) * 3.4, 6.3, 0), 1.9)
			it.Parent = sf
		end
	end
	safe.PrimaryPart = sBase
	safe:SetAttribute("MaxHealth", 8)
	safe:SetAttribute("DKind", "JewelCase")
	safe.Parent = cases
	CollectionService:AddTag(safe, "Destructible")

	local R90 = CFrame.Angles(0, math.pi / 2, 0)
	local layout = {
		{ -25, -7, R90 }, { -25, 8, R90 }, { 25, -7, R90 }, { 25, 8, R90 },
		{ -9, 15 }, { 9, 15 }, { -45, 2, R90 },
	}
	for i, e in ipairs(layout) do
		buildCase(i, JF * CFrame.new(e[1], FLOOR - 0.8, e[2]) * (e[3] or CFrame.new()), 14, 4.6, 4, 3)
	end
	holder:Destroy()
	-- Mittelinsel mit Pflanze, Sitzgruppe
	j.box("CenterIsland", -5, 5, FLOOR, FLOOR + 2.2, -1, 7, rgb(232, 232, 228), M.SmoothPlastic)
	j.box("CenterTop", -5.2, 5.2, FLOOR + 2.2, FLOOR + 2.4, -1.2, 7.2, rgb(40, 42, 48), M.Marble)
	j.box("IslandPot", -1.4, 1.4, FLOOR + 2.4, FLOOR + 3.4, 1.6, 4.4, rgb(214, 174, 92), M.Metal, DECOR)
	for _, e in ipairs({ { 0, 6.6, 3, 2.4 }, { 0.8, 6.2, 3.4, 1.7 }, { -0.8, 6.2, 2.7, 1.7 } }) do
		local ball = Kit.part(jm, "Shrub", Vector3.one * e[4], JF * CFrame.new(e[1], e[2], e[3]), rgb(46, 104, 62), M.Grass, DECOR)
		ball.Shape = Enum.PartType.Ball
	end
	j.plant(-55, -20)
	j.plant(-55, 20)
	j.plant(-16, -20)
	j.plant(16, -20)
	j.box("LoungeRug", -56, -36, FLOOR + 0.02, FLOOR + 0.05, -22, -10, rgb(30, 42, 66), M.Fabric, DECOR)
	j.box("LoungeTable", -49, -43, FLOOR, FLOOR + 1.6, -18.5, -14.5, rgb(36, 38, 44), M.Marble)
	j.box("LoungeSofa", -55, -37, FLOOR, FLOOR + 2.2, -22, -19.6, rgb(120, 124, 132), M.Fabric)

	-- Personalbereich rechts hinten
	local DOOR0, DOOR1 = 38, 44
	j.box("StaffWallZ", 30, DOOR0, FLOOR, CEIL, 7.7, 8.3, WHITE)
	j.box("StaffWallZ", DOOR1, JW, FLOOR, CEIL, 7.7, 8.3, WHITE)
	j.box("StaffHead", DOOR0, DOOR1, 10.2, CEIL, 7.7, 8.3, WHITE)
	j.box("StaffWallX", 29.7, 30.3, FLOOR, CEIL, 7.7, ZB, WHITE)
	for _, x in ipairs({ DOOR0, DOOR1 }) do
		j.box("DoorFrame", x - 0.3, x + 0.3, FLOOR, 10.4, 7.5, 8.5, rgb(32, 34, 40), M.Metal, DECOR)
	end
	j.box("DoorFrame", DOOR0 - 0.3, DOOR1 + 0.3, 10.2, 10.6, 7.5, 8.5, rgb(32, 34, 40), M.Metal, DECOR)
	j.text("StaffSign", (DOOR0 + DOOR1) / 2, 12.2, 7.55, 11, 1.6, "NUR PERSONAL", rgb(76, 80, 88), Color3.new(1, 1, 1))
	j.box("StaffFloor", 30.3, JW, FLOOR + 0.02, FLOOR + 0.05, 8.3, ZB, rgb(150, 152, 156), M.Slate, DECOR)
	j.box("OfficeDesk", 32, 40, FLOOR, FLOOR + 3, 11, 15, rgb(232, 232, 228))
	j.box("OfficeScreen", 34.5, 37.5, FLOOR + 3, FLOOR + 5, 13.6, 13.8, rgb(26, 30, 36), M.SmoothPlastic, DECOR)
	j.box("Shelf", 54, JW, FLOOR, 11, 10, 18, rgb(92, 58, 40), M.Wood)
	j.text("SafeSign", 46, 13.6, 20.2, 9, 1.2, "WERTSCHRANK", rgb(76, 80, 88), Color3.new(1, 1, 1))
	j.lamp(45, 15, 18)
	jm.Parent = jw
	-- Alte Tresor-Attrappe in den Personalraum
	local vault = gp:FindFirstChild("JewelerVault")
	if vault then
		vault.CFrame = JF * CFrame.new(33.5, 4.3, 24.5)
	end
	local keep = jw:FindFirstChild("Service")
	local wheel = keep and keep:FindFirstChild("VaultWheel")
	if wheel then
		wheel.CFrame = JF * CFrame.new(33.5, 4.4, 24.1) * wheel.CFrame.Rotation
	end

	---------------------------------------------------------------------------------------------------------------------
	-- BANK: Tresor-Anbau
	---------------------------------------------------------------------------------------------------------------------
	local store = map.Sites.Bank.Store_MIAMISTATEBANK
	local BF = CFrame.new(218, 0, -200) * CFrame.Angles(0, math.pi / 2, 0)
	local bb = store.BankBuilding
	for _, n in ipairs({ "VaultSideL", "VaultSideR", "VaultBack", "VaultCeiling", "VaultLightPanel", "WallBack" }) do
		for _, c in ipairs(bb:GetChildren()) do
			if c.Name == n then
				c:Destroy()
			end
		end
	end
	local oldA = store:FindFirstChild("VaultAnnex")
	if oldA then
		oldA:Destroy()
	end
	local vm = Instance.new("Model")
	vm.Name = "VaultAnnex"
	local v = kit(BF, vm)
	local STONE, STEEL, DARK = rgb(214, 208, 196), rgb(92, 96, 102), rgb(46, 48, 54)
	local HW, Z0, Z1, TOP = 22, 22.6, 66, 14.1
	-- Rueckwand des Hauptgebaeudes mit Anbau-Oeffnung
	v.box("WallBack", -56, -HW - 1, FLOOR, 34, 34, 35, STONE, M.Concrete)
	v.box("WallBack", HW + 1, 56, FLOOR, 34, 34, 35, STONE, M.Concrete)
	v.box("WallBackUpper", -HW - 1, HW + 1, CEIL, 34, 34, 35, STONE, M.Concrete)
	-- Huelle
	v.box("AnnexBase", -HW - 2, HW + 2, 0.2, FLOOR, 34, Z1 + 2, rgb(176, 172, 164), M.Slate)
	v.box("Floor", -HW, HW, FLOOR, FLOOR + 0.05, Z0, Z1, rgb(120, 122, 126), M.DiamondPlate, DECOR)
	v.box("SideL", -HW - 1, -HW, FLOOR, CEIL + 1, Z0, Z1 + 1, DARK, M.Concrete)
	v.box("SideR", HW, HW + 1, FLOOR, CEIL + 1, Z0, Z1 + 1, DARK, M.Concrete)
	v.box("Back", -HW - 1, HW + 1, FLOOR, CEIL + 1, Z1, Z1 + 1, DARK, M.Concrete)
	v.box("Ceiling", -HW, HW, TOP, TOP + 0.3, Z0, Z1, rgb(150, 152, 156), M.Metal)
	v.box("AnnexRoof", -HW - 2, HW + 2, CEIL + 1, CEIL + 1.8, 35, Z1 + 2, STONE, M.Concrete)
	v.box("OuterL", -HW - 2, -HW - 1, FLOOR, CEIL + 1, 35, Z1 + 2, STONE, M.Concrete)
	v.box("OuterR", HW + 1, HW + 2, FLOOR, CEIL + 1, 35, Z1 + 2, STONE, M.Concrete)
	v.box("OuterB", -HW - 2, HW + 2, FLOOR, CEIL + 1, Z1 + 1, Z1 + 2, STONE, M.Concrete)
	-- Licht
	for _, z in ipairs({ 30, 54 }) do
		v.led(-14, 14, z - 0.2, z + 0.2, TOP)
		v.lamp(0, z + 2, 34, TOP)
	end
	v.box("StatusLed", -3, 3, 12.6, 12.9, Z0 + 0.05, Z0 + 0.15, rgb(70, 255, 120), M.Neon, DECOR)
	-- Schliessfachwaende
	local function lockers(x0, x1, z, face)
		local cols = math.floor((x1 - x0) / 2.4)
		for c = 0, cols - 1 do
			for r = 0, 4 do
				local x = x0 + (c + 0.5) * (x1 - x0) / cols
				local y = FLOOR + 1.3 + r * 2.35
				v.box("Locker", x - 1.08, x + 1.08, y - 1.06, y + 1.06, z - 0.06, z + 0.06, rgb(142, 146, 152), M.Metal, DECOR)
				v.box("LockerKnob", x + 0.6, x + 0.82, y - 0.12, y + 0.12, z - face * 0.14 - 0.05, z - face * 0.14 + 0.05, rgb(214, 174, 92), M.Metal, DECOR)
			end
		end
	end
	lockers(-HW + 0.3, HW - 0.3, Z1 - 0.2, 1)
	task.wait()
	-- Gitter
	local CZ, GW = 42, 4.5
	local BAR = rgb(34, 36, 40)
	for x = -HW + 0.8, HW - 0.5, 1.7 do
		if math.abs(x) > GW + 0.3 then
			v.box("CageBar", x - 0.16, x + 0.16, FLOOR, TOP, CZ - 0.16, CZ + 0.16, BAR, M.Metal)
		end
	end
	for _, y in ipairs({ FLOOR + 0.4, 6.8, 12.2, TOP - 0.2 }) do
		v.box("CageRail", -HW, -GW, y - 0.22, y + 0.22, CZ - 0.25, CZ + 0.25, BAR, M.Metal)
		v.box("CageRail", GW, HW, y - 0.22, y + 0.22, CZ - 0.25, CZ + 0.25, BAR, M.Metal)
	end
	v.box("CageHead", -GW, GW, 11, TOP, CZ - 0.25, CZ + 0.25, BAR, M.Metal)
	for _, s in ipairs({ -1, 1 }) do
		v.box("GatePost", s * GW - 0.3, s * GW + 0.3, FLOOR, TOP, CZ - 0.3, CZ + 0.3, BAR, M.Metal)
	end
	-- Gittertuer (eigenes Modell, Scharnier links)
	local gate = Instance.new("Model")
	gate.Name = "BankCageGate"
	local GH0, GH1 = FLOOR + 0.1, 10.9
	local gc = BF * CFrame.new(0, (GH0 + GH1) / 2, CZ)
	local gw = 2 * GW - 0.7
	local function gp2(name, size, off, color, mat)
		return Kit.part(gate, name, size, gc * CFrame.new(off), color or BAR, mat or M.Metal)
	end
	local frameP = gp2("GateFrame", Vector3.new(gw, 0.4, 0.3), Vector3.new(0, (GH1 - GH0) / 2 - 0.2, 0))
	gp2("GateFrame", Vector3.new(gw, 0.4, 0.3), Vector3.new(0, -(GH1 - GH0) / 2 + 0.2, 0))
	gp2("GateFrame", Vector3.new(gw, 0.3, 0.3), Vector3.new(0, 0, 0))
	for _, s in ipairs({ -1, 1 }) do
		gp2("GateFrame", Vector3.new(0.35, GH1 - GH0, 0.3), Vector3.new(s * (gw / 2 - 0.17), 0, 0))
	end
	for x = -gw / 2 + 0.9, gw / 2 - 0.6, 0.9 do
		gp2("GateBar", Vector3.new(0.14, GH1 - GH0, 0.14), Vector3.new(x, 0, 0))
	end
	local lock = gp2("CageLock", Vector3.new(0.9, 1.1, 0.5), Vector3.new(gw / 2 - 0.6, -0.6, -0.1), rgb(214, 174, 92), M.Metal)
	lock:SetAttribute("InteractType", "BankGate")
	lock:SetAttribute("InteractText", "Gitter aufbrechen")
	lock:SetAttribute("ObjectText", "Tresorkaefig")
	lock:SetAttribute("HoldDuration", 5)
	lock:SetAttribute("Range", 7)
	gate.PrimaryPart = frameP
	gate.WorldPivot = gc
	gate:SetAttribute("HalfWidth", gw / 2)
	gate.Parent = vm
	CollectionService:AddTag(gate, "BankCageGate")
	CollectionService:AddTag(lock, "Interactable")

	-- Beutetische ------------------------------------------------------------------------------------------------------
	local TABLE_TOP = FLOOR + 3.2
	local function tableAt(x, z, w, d)
		v.box("LootTable", x - w / 2, x + w / 2, FLOOR, TABLE_TOP - 0.3, z - d / 2, z + d / 2, rgb(226, 226, 222), M.SmoothPlastic)
		v.box("LootTableTop", x - w / 2 - 0.15, x + w / 2 + 0.15, TABLE_TOP - 0.3, TABLE_TOP, z - d / 2 - 0.15, z + d / 2 + 0.15, rgb(38, 40, 46), M.SmoothPlastic)
	end
	local gpB = store.Gameplay
	local vault = gpB.BankVault_P15
	local lootF = gpB.BankLoot_P15
	local room = store:FindFirstChild("VaultRoom")
	for _, n in ipairs({ "DepositBoxes", "BoxRow", "MoneyCart" }) do
		for _, c in ipairs(room:GetChildren()) do
			if c.Name == n then
				c:Destroy()
			end
		end
	end
	for _, n in ipairs({ "GoldTable", "Leg", "Pedestal" }) do
		for _, c in ipairs(lootF:GetChildren()) do
			if c.Name == n then
				c:Destroy()
			end
		end
	end
	for _, c in ipairs(lootF:GetChildren()) do
		if c.Name:match("^ExtraCash") then
			c:Destroy()
		end
	end
	local function setSpot(p, x, z, behind, dy)
		for _, c in ipairs(p:GetChildren()) do
			if c:IsA("BasePart") then
				c:Destroy()
			end
		end
		p.CFrame = BF * CFrame.new(x, TABLE_TOP + p.Size.Y / 2 + (dy or 0), z)
		p:SetAttribute("Range", 7)
		p:SetAttribute("BehindGate", behind or nil)
	end
	local function stackOn(p, n, color)
		for i = 1, n do
			local b = p:Clone()
			for _, t in ipairs(CollectionService:GetTags(b)) do
				CollectionService:RemoveTag(b, t)
			end
			for k in pairs(b:GetAttributes()) do
				b:SetAttribute(k, nil)
			end
			b.Name = "Stack"
			b.Color = color or b.Color
			b.CanCollide, b.CanQuery = false, false
			b.CFrame = p.CFrame * CFrame.new(((i % 2) - 0.5) * p.Size.X * 0.55, p.Size.Y * (1 + math.floor((i - 1) / 2)), 0)
			b.Parent = p
		end
	end
	local spots = {}
	for _, n in ipairs({ "MoneyStacks" }) do
		for _, c in ipairs(room:GetChildren()) do
			if c.Name == n then
				table.insert(spots, c)
			end
		end
	end
	tableAt(-15, 32, 9, 4.5)
	tableAt(15, 32, 9, 4.5)
	setSpot(spots[1], -15, 32, false)
	setSpot(spots[2], 15, 32, false)
	stackOn(spots[1], 3)
	stackOn(spots[2], 3)
	tableAt(-13, 52, 12, 5)
	tableAt(13, 52, 12, 5)
	tableAt(0, 60, 14, 4)
	local g1, g2, j1, j2 = lootF.GoldStack1, lootF.GoldStack2, lootF.JewelBox1, lootF.JewelBox2
	setSpot(g1, -15.5, 52, true)
	setSpot(g2, 13, 52, true)
	setSpot(j1, -9.5, 52, true)
	setSpot(j2, 17.5, 52, true)
	stackOn(g1, 4)
	stackOn(g2, 4)
	-- zwei weitere Bargeldstapel hinter dem Gitter
	for i, x in ipairs({ -4, 4 }) do
		local c = spots[1]:Clone()
		c:ClearAllChildren()
		c.Name = "ExtraCash" .. i
		c.Parent = lootF
		setSpot(c, x, 60, true)
		stackOn(c, 3)
		CollectionService:AddTag(c, "BankLoot")
		CollectionService:AddTag(c, "Interactable")
	end
	-- Zone und Tuerdrehpunkt
	local zone = gpB.HeistZone
	zone.Size = Vector3.new(2 * HW, 12.6, Z1 - Z0)
	zone.CFrame = BF * CFrame.new(0, 7.8, (Z0 + Z1) / 2)
	local door = vault.VaultDoor
	door.WorldPivot = door.Slab.CFrame
	vm.Parent = store

	-- Alarmlampen mit rotem Licht
	for _, l in ipairs(CollectionService:GetTagged("HeistAlarmLight")) do
		if l:IsDescendantOf(map) and not l:FindFirstChildOfClass("PointLight") then
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Enabled = rgb(255, 40, 40), 28, 2, false, false
			pl.Parent = l
		end
	end
	local alarmVault = 0
	for _, l in ipairs(gpB:GetChildren()) do
		if l.Name == "AlarmLight" and BF:PointToObjectSpace(l.Position).Z > 20 then
			l.CFrame = BF * CFrame.new(0, TOP - 0.3, 36)
			alarmVault += 1
		end
	end
	local nJ, nB = 0, 0
	for _, x in ipairs(CollectionService:GetTagged("JewelItem")) do
		if x:IsDescendantOf(workspace) then
			nJ += 1
		end
	end
	for _, x in ipairs(CollectionService:GetTagged("BankLoot")) do
		if x:IsDescendantOf(workspace) then
			nB += 1
		end
	end
	return string.format("Juwelier: %d Schmuckstuecke, %d Vitrinen. Bank: %d Beutepunkte, %d Tresorlampe", nJ, #cases:GetChildren(), nB, alarmVault)
end
