-- Schritt 75: Bank und Juwelier als grosse eigene Gebaeude. Die Spiel-Objekte (Tresor, Beute, Alarm, Zonen, Kasse, Vitrinen)
-- bleiben dieselben Instanzen mit ihren Tags und werden nur versetzt. Alte Huellen liegen in ServerStorage.Backup_Update6.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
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
	local function moveAll(inst, T)
		for _, d in ipairs({ inst, unpack(inst:GetDescendants()) }) do
			if d:IsA("BasePart") then
				d.CFrame = T * d.CFrame
			end
		end
		if inst:IsA("Model") then
			inst.WorldPivot = T * inst.WorldPivot
		end
	end
	local function clearArea(x0, x1, z0, z1)
		for _, n in ipairs({ "CityGreen", "StreetProps" }) do
			for _, c in ipairs(map[n]:GetChildren()) do
				local p = c:IsA("BasePart") and c.Position or (c:IsA("Model") and c:GetPivot().Position)
				if p and p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1 and #CollectionService:GetTags(c) == 0 and c.Name ~= "Signals" then
					stash(c)
				end
			end
		end
	end

	-- Baukasten in einem lokalen Rahmen
	local function kit(frame, parent)
		local B = {}
		function B.box(name, x0, x1, y0, y1, z0, z1, color, mat, o)
			return Kit.part(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
		end
		function B.text(name, x, y, z, w, h, text, bg, fg, faceBack, font)
			-- Vorderseite des Teils zeigt lokal nach -Z, also zur Strasse bzw. in den Flur
			local p = Kit.part(parent, name, Vector3.new(w, h, 0.2), frame * CFrame.new(x, y, z), bg or Color3.new(), M.SmoothPlastic, DECOR)
			if not bg then
				p.Transparency = 1
			end
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 26
			g.MaxDistance = 300
			g.LightInfluence = 0.2
			g.Parent = p
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.96, 0.84)
			t.Position = UDim2.fromScale(0.02, 0.08)
			t.Font = font or Enum.Font.GothamBlack
			t.TextScaled = true
			t.TextColor3 = fg
			t.Text = text
			t.Parent = g
			return p
		end
		function B.light(x, z, range)
			local p = B.box("CeilingPanel", x - 5, x + 5, CEIL - 0.12, CEIL, z - 1.2, z + 1.2, rgb(255, 250, 238), M.Neon, DECOR)
			local l = Instance.new("SurfaceLight")
			l.Face = Enum.NormalId.Bottom
			l.Range, l.Brightness, l.Angle, l.Color, l.Shadows = range or 26, 1.5, 120, rgb(255, 246, 230), false
			l.Parent = p
		end
		function B.plant(x, z)
			B.box("Planter", x - 1.5, x + 1.5, FLOOR, FLOOR + 2.4, z - 1.5, z + 1.5, rgb(120, 120, 118), M.Concrete)
			local b = Kit.part(parent, "Shrub", Vector3.new(3.2, 5.6, 3.2), frame * CFrame.new(x, FLOOR + 5, z), rgb(44, 92, 52), M.Grass, DECOR)
			b.Shape = Enum.PartType.Ball
		end
		return B
	end

	---------------------------------------------------------------------------------------------------------------------
	-- BANK: Front zum Boulevard (lokal -Z = Welt -X), 110 x 74 Studs, zwei Geschosse Optik
	---------------------------------------------------------------------------------------------------------------------
	local store = map.Sites.Bank.Store_MIAMISTATEBANK
	local doneBank = store:GetAttribute("Rebuilt")
	local BF = CFrame.new(218, 0, -200) * CFrame.Angles(0, math.pi / 2, 0)
	if not doneBank then
		clearArea(166, 262, -262, -138)
		local T = BF * CFrame.new(0, 0, 22) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-200, 0, 230)
		local VAULT = { VaultWall = 1, VaultLintel = 1, VaultSign = 1, VaultPanelLed = 1, DepositBoxes = 1, BoxRow = 1, MoneyStacks = 1, MoneyCart = 1 }
		local keep = {}
		for _, c in ipairs(store.Interior:GetChildren()) do
			if VAULT[c.Name] then
				table.insert(keep, c)
			end
		end
		local vaultFolder = Instance.new("Model")
		vaultFolder.Name = "VaultRoom"
		for _, c in ipairs(keep) do
			moveAll(c, T)
			c.Parent = vaultFolder
		end
		local gp = store.Gameplay
		moveAll(gp.BankVault_P15, T)
		moveAll(gp.BankLoot_P15, T)
		moveAll(gp.HeistZone, T)
		local alarms = {}
		for _, c in ipairs(gp:GetChildren()) do
			if c.Name == "AlarmLight" then
				table.insert(alarms, c)
			end
		end
		table.sort(alarms, function(a, b)
			return a.Position.Z < b.Position.Z
		end)
		alarms[1].CFrame = T * alarms[1].CFrame -- im Tresor
		alarms[2].CFrame = BF * CFrame.new(-24, CEIL - 0.3, -20)
		alarms[3].CFrame = BF * CFrame.new(24, CEIL - 0.3, -20)
		gp.ATM.CFrame = BF * CFrame.new(44, 4.6, -41.4)
		for _, n in ipairs({ "Shell", "Interior", "Cornice", "Awning", "Sign" }) do
			local x = store:FindFirstChild(n)
			if x then
				x.Name = "Bank_" .. n
				stash(x)
			end
		end
		vaultFolder.Parent = store
		store.StoreEntrance.CFrame = BF * CFrame.new(0, 2.1, -46)
		store.MapPOI.CFrame = BF * CFrame.new(0, 2.1, -48)
		store.Dumpster:PivotTo(BF * CFrame.new(44, 3.7, 40))
		local fs = map.Sites.Bank:FindFirstChild("FireSpot_Dumpster")
		if fs then
			fs.CFrame = BF * CFrame.new(44, 2.1, 40)
		end
		store:SetAttribute("Rebuilt", true)
	end
	local oldShell = store:FindFirstChild("BankBuilding")
	if oldShell then
		oldShell:Destroy()
	end
	local bm = Instance.new("Model")
	bm.Name = "BankBuilding"
	local b = kit(BF, bm)
	local STONE, DARK, WHITE, MARBLE, GOLD = rgb(214, 208, 196), rgb(34, 40, 48), rgb(238, 238, 234), rgb(226, 224, 218), rgb(206, 166, 84)
	local GLASS = rgb(92, 138, 156)
	local W, ZF, ZB = 55, -40, 34
	-- Sockel, Vorplatz, Stufen
	b.box("Base", -W - 2, W + 2, 0.2, FLOOR, ZF - 8, ZB + 2, rgb(176, 172, 164), M.Slate)
	b.box("Step", -W - 2, W + 2, 0.2, 1.15, ZF - 10.5, ZF - 8, rgb(190, 186, 178), M.Slate)
	b.box("FloorMarble", -W, W, FLOOR - 0.1, FLOOR + 0.02, ZF, 6, MARBLE, M.Marble, DECOR)
	b.box("FloorCorridor", -W, W, FLOOR - 0.1, FLOOR + 0.02, 6, ZB, rgb(186, 186, 182), M.Slate, DECOR)
	for _, z in ipairs({ 8, 20 }) do
		b.box("CorridorStripe", -W, W, FLOOR + 0.02, FLOOR + 0.05, z - 0.8, z + 0.8, rgb(70, 72, 78), M.SmoothPlastic, DECOR)
	end
	b.box("LobbyRunner", -5, 5, FLOOR + 0.02, FLOOR + 0.05, ZF, -10, rgb(28, 62, 110), M.Fabric, DECOR)
	b.box("LobbyBand", -30, 30, FLOOR + 0.02, FLOOR + 0.05, -29, -27, rgb(150, 124, 70), M.SmoothPlastic, DECOR)
	-- Aussenwaende
	b.box("WallL", -W - 1, -W, FLOOR, 34, ZF, ZB, STONE, M.Concrete)
	b.box("WallR", W, W + 1, FLOOR, 34, ZF, ZB, STONE, M.Concrete)
	b.box("WallBack", -W - 1, W + 1, FLOOR, 34, ZB, ZB + 1, STONE, M.Concrete)
	b.box("Ceiling", -W, W, CEIL, CEIL + 0.6, ZF, ZB, WHITE, M.SmoothPlastic)
	b.box("UpperFront", -W - 1, W + 1, CEIL, 34, ZF - 1, ZF, STONE, M.Concrete)
	b.box("Roof", -W - 1, W + 1, 33.4, 34, ZF - 1, ZB + 1, rgb(92, 94, 98), M.Concrete)
	b.box("Cornice", -W - 2, W + 2, 34, 35.4, ZF - 2, ZB + 2, rgb(238, 232, 220), M.Concrete)
	b.box("BandGold", -W - 1, W + 1, CEIL + 0.4, CEIL + 1, ZF - 1.2, ZF - 1, GOLD, M.Metal, DECOR)
	-- Glasfront mit Eingang und Geldautomaten-Nische
	local function glass(x0, x1)
		b.box("FrontGlass", x0, x1, FLOOR + 1, CEIL, ZF - 0.5, ZF - 0.3, GLASS, M.Glass).Transparency = 0.45
		b.box("FrontSill", x0, x1, FLOOR, FLOOR + 1, ZF - 0.7, ZF, DARK, M.Metal)
		for x = x0, x1 + 0.1, (x1 - x0) / math.max(1, math.floor((x1 - x0) / 8)) do
			b.box("Mullion", x - 0.3, x + 0.3, FLOOR, CEIL, ZF - 0.8, ZF - 0.1, DARK, M.Metal)
		end
	end
	glass(-W, -7)
	glass(7, 36)
	glass(52, W)
	b.box("AtmWall", 36, 52, FLOOR, CEIL, ZF - 0.7, ZF, rgb(74, 78, 84), M.Slate)
	b.box("AtmPanel", 39, 49, FLOOR + 1, 11, ZF - 0.85, ZF - 0.7, rgb(30, 34, 40), M.Metal, DECOR)
	b.text("AtmSign", 44, 12.6, ZF - 0.95, 12, 2, "GELDAUTOMAT", rgb(28, 62, 110), Color3.new(1, 1, 1), true)
	for _, s in ipairs({ -1, 1 }) do
		b.box("Portal", s * 7 - 1, s * 7 + 1, FLOOR, CEIL + 1, ZF - 3, ZF + 0.4, DARK, M.Metal)
	end
	b.box("Canopy", -11, 11, CEIL - 1.6, CEIL - 0.7, ZF - 8, ZF, DARK, M.Metal)
	b.box("CanopyLight", -9, 9, CEIL - 1.7, CEIL - 1.6, ZF - 7, ZF - 1, rgb(255, 240, 210), M.Neon, DECOR)
	-- Fenster Obergeschoss und Schriftzug
	for x = -W + 5, W - 8, 11 do
		if x < -30 or x > 22 then
			b.box("UpperWindow", x, x + 7.5, 20, 30, ZF - 1.12, ZF - 1, rgb(50, 74, 96), M.Glass, DECOR)
		end
	end
	b.text("BankName", 0, 25, ZF - 1.2, 50, 7.5, "MIAMI STATE BANK", rgb(20, 34, 58), rgb(244, 214, 140), true)
	-- Schalterhalle
	for _, s in ipairs({ -1, 1 }) do
		local a, c = s == 1 and 8 or -W, s == 1 and W or -8
		b.box("TellerCounter", a, c, FLOOR, FLOOR + 3.6, -12, -9, rgb(70, 54, 40), M.Wood)
		b.box("TellerTop", a, c, FLOOR + 3.6, FLOOR + 3.9, -12.3, -8.7, rgb(226, 222, 212), M.Marble)
		b.box("TellerGlass", a, c, FLOOR + 3.9, FLOOR + 9, -10.6, -10.4, rgb(170, 210, 224), M.Glass).Transparency = 0.6
		b.box("StaffFloor", a, c, FLOOR + 0.02, FLOOR + 0.05, -9, 6, rgb(92, 76, 60), M.WoodPlanks, DECOR)
		b.box("Partition", s * 8 - 0.3, s * 8 + 0.3, FLOOR, CEIL, -9, 1, WHITE, M.SmoothPlastic)
		for i = 0, 3 do
			local x = s * (15 + i * 12)
			b.box("TellerScreen", x - 1.4, x + 1.4, FLOOR + 4, FLOOR + 6, -9.4, -9.2, rgb(26, 30, 36), M.SmoothPlastic, DECOR)
			b.box("TellerChair", x - 1, x + 1, FLOOR, FLOOR + 2.4, -6.5, -4.5, rgb(30, 34, 40), M.Fabric)
			b.text("TellerNumber", x, FLOOR + 10.4, -10.5, 3, 1.2, "SCHALTER " .. (s == 1 and i + 1 or i + 5), rgb(28, 62, 110), Color3.new(1, 1, 1), true, Enum.Font.GothamBold)
		end
		for i = 0, 1 do
			local x = s * (18 + i * 18)
			b.box("Bench", x - 4.5, x + 4.5, FLOOR, FLOOR + 1.8, -30, -27.5, rgb(40, 46, 56), M.Fabric)
		end
		b.plant(s * 50, -35)
		b.plant(s * 12, -13.5)
	end
	-- Trennwand zum Flur mit Durchgang
	b.box("BackWallL", -W, -5, FLOOR, CEIL, 5.6, 6.2, WHITE, M.SmoothPlastic)
	b.box("BackWallR", 5, W, FLOOR, CEIL, 5.6, 6.2, WHITE, M.SmoothPlastic)
	b.box("DoorHead", -5, 5, 11, CEIL, 5.6, 6.2, WHITE, M.SmoothPlastic)
	for _, s in ipairs({ -1, 1 }) do
		b.box("DoorFrame", s * 5 - 0.35, s * 5 + 0.35, FLOOR, 11.2, 5.4, 6.4, DARK, M.Metal, DECOR)
	end
	b.box("DoorFrameTop", -5.3, 5.3, 10.9, 11.3, 5.4, 6.4, DARK, M.Metal, DECOR)
	-- Flurwand mit Tresor, Bueros
	b.box("CorridorWallL", -W, -15.3, FLOOR, CEIL, 22, 22.6, WHITE, M.SmoothPlastic)
	b.box("CorridorWallR", 15.3, W, FLOOR, CEIL, 22, 22.6, WHITE, M.SmoothPlastic)
	b.box("VaultHead", -15.4, 15.4, 14.05, CEIL, 21.4, 22.6, WHITE, M.SmoothPlastic)
	b.box("VaultSideL", -16, -15.2, FLOOR, CEIL, 22, ZB, rgb(120, 124, 130), M.Metal)
	b.box("VaultSideR", 15.2, 16, FLOOR, CEIL, 22, ZB, rgb(120, 124, 130), M.Metal)
	b.box("VaultBack", -16, 16, FLOOR, CEIL, 31, ZB, rgb(120, 124, 130), M.Metal)
	b.box("VaultCeiling", -16, 16, 14.05, 14.3, 22, 31, rgb(196, 198, 200), M.Metal, DECOR)
	b.text("TresorSign", 0, 12.7, 21.25, 13, 2.2, "TRESOR", rgb(66, 70, 76), Color3.new(1, 1, 1), true)
	for _, x in ipairs({ -36, 36 }) do
		b.box("OfficeDoor", x - 2.6, x + 2.6, FLOOR, 9.6, 21.85, 22.05, rgb(70, 54, 40), M.Wood, DECOR)
		b.box("OfficeHandle", x + 1.6, x + 2.1, 5, 5.3, 21.72, 21.85, rgb(200, 200, 204), M.Metal, DECOR)
		b.text("OfficeSign", x, 11, 21.8, 7, 1.1, x < 0 and "FILIALLEITUNG" or "KREDITBERATUNG", rgb(28, 62, 110), Color3.new(1, 1, 1), true, Enum.Font.GothamBold)
	end
	for _, x in ipairs({ -48, -24, 24, 48 }) do
		b.box("WallPicture", x - 3.5, x + 3.5, 6, 12, 21.8, 22, rgb(40, 92, 150), M.SmoothPlastic, DECOR)
	end
	b.plant(-52, 9.5)
	b.plant(52, 9.5)
	-- Licht
	for _, x in ipairs({ -36, -12, 12, 36 }) do
		b.light(x, -26, 30)
		b.light(x, 14, 22)
	end
	b.box("VaultLightPanel", -6, 6, 13.9, 14.05, 25.8, 27.2, rgb(255, 250, 238), M.Neon, DECOR)
	-- Poller am Vorplatz
	for x = -46, 46, 11.5 do
		if math.abs(x) > 12 then
			b.box("Bollard", x - 0.5, x + 0.5, FLOOR, FLOOR + 3, ZF - 8.8, ZF - 7.8, DARK, M.Metal)
		end
	end
	bm.Parent = store

	---------------------------------------------------------------------------------------------------------------------
	-- JUWELIER: 120 x 50 Studs an der Hauptstrasse, Front -Z
	---------------------------------------------------------------------------------------------------------------------
	local jw = map.Sites.Juwelier.Store_MIAMIGOLDJEWELERS
	local JF = CFrame.new(544, 0, 57)
	if not jw:GetAttribute("Rebuilt") then
		local c211 = map.Buildings:FindFirstChild("Commercial_211")
		if c211 then
			stash(c211)
		end
		clearArea(482, 606, 26, 86)
		local gp = jw.Gameplay
		-- Vitrinen weiter auseinander in den grossen Raum
		for _, c in ipairs(gp.JewelCases_P15:GetChildren()) do
			if c:IsA("Model") then
				local p = c:GetPivot().Position
				local nx = 544 + (p.X - 508) * 3.4
				local nz = p.Z < 48 and 51 or 65
				moveAll(c, CFrame.new(nx - p.X, 0, nz - p.Z))
			end
		end
		local shift = CFrame.new(64, 0, 0)
		for _, n in ipairs({ "NPCReplacement", "Register", "JewelerAlarm" }) do
			moveAll(gp[n], shift)
		end
		local KEEP = { Counter = 1, CounterTop = 1, RegisterScreen = 1, AlarmLed = 1 }
		local keep = Instance.new("Model")
		keep.Name = "Service"
		for _, c in ipairs(jw.Interior:GetChildren()) do
			if KEEP[c.Name] then
				moveAll(c, shift)
				c.Parent = keep
			elseif c.Name == "VaultWheel" then
				moveAll(c, CFrame.new(34, 0, 25.5))
				c.Parent = keep
			end
		end
		moveAll(gp.JewelerVault, CFrame.new(34, 0, 25.5))
		local i = 0
		for _, c in ipairs(gp:GetChildren()) do
			if c.Name == "AlarmLight" then
				i += 1
				c.CFrame = JF * CFrame.new(i == 1 and -30 or 30, CEIL - 0.3, 0)
			end
		end
		gp.HeistZone.Size = Vector3.new(112, 12.6, 42)
		gp.HeistZone.CFrame = CFrame.new(544, 7.8, 57)
		for _, n in ipairs({ "Shell", "Interior", "Cornice", "Awning", "Sign" }) do
			local x = jw:FindFirstChild(n)
			if x then
				x.Name = "Jeweler_" .. n
				stash(x)
			end
		end
		keep.Parent = jw
		jw.StoreEntrance.CFrame = JF * CFrame.new(-8, 2.1, -29)
		jw.MapPOI.CFrame = JF * CFrame.new(0, 2.1, -30)
		jw.Dumpster:PivotTo(CFrame.new(596, 3.7, 90))
		local fs = map.Sites.Juwelier:FindFirstChild("FireSpot_Dumpster")
		if fs then
			fs.CFrame = CFrame.new(596, 2.1, 90)
		end
		jw:SetAttribute("Rebuilt", true)
	end
	local oldJ = jw:FindFirstChild("JewelerBuilding")
	if oldJ then
		oldJ:Destroy()
	end
	local jm = Instance.new("Model")
	jm.Name = "JewelerBuilding"
	local j = kit(JF, jm)
	local LIME, CHAR, BRASS = rgb(226, 216, 196), rgb(30, 30, 34), rgb(204, 164, 86)
	local JW, JZF, JZB = 60, -25, 25
	j.box("Base", -JW - 1, JW + 1, 0.2, FLOOR, JZF - 5, JZB + 1, rgb(170, 166, 158), M.Slate)
	j.box("Step", -JW - 1, JW + 1, 0.2, 1.15, JZF - 6.6, JZF - 5, rgb(186, 182, 174), M.Slate)
	j.box("FloorMarble", -JW, JW, FLOOR - 0.1, FLOOR + 0.02, JZF, JZB, rgb(236, 232, 224), M.Marble, DECOR)
	j.box("Carpet", -46, 46, FLOOR + 0.02, FLOOR + 0.05, -8, 15, rgb(84, 26, 40), M.Fabric, DECOR)
	j.box("WallL", -JW - 1, -JW, FLOOR, 27, JZF, JZB, LIME, M.Limestone)
	j.box("WallR", JW, JW + 1, FLOOR, 27, JZF, JZB, LIME, M.Limestone)
	j.box("WallBack", -JW - 1, JW + 1, FLOOR, 27, JZB, JZB + 1, LIME, M.Limestone)
	j.box("InnerBack", -JW, JW, FLOOR, CEIL, JZB - 0.2, JZB, rgb(48, 34, 38), M.Wood, DECOR)
	j.box("Ceiling", -JW, JW, CEIL, CEIL + 0.5, JZF, JZB, rgb(244, 240, 232))
	j.box("Upper", -JW - 1, JW + 1, CEIL, 27, JZF - 1, JZF, LIME, M.Limestone)
	j.box("Roof", -JW - 1, JW + 1, 26.5, 27, JZF - 1, JZB + 1, rgb(92, 94, 98), M.Concrete)
	j.box("Cornice", -JW - 2, JW + 2, 27, 28.4, JZF - 2, JZB + 2, rgb(240, 234, 222), M.Limestone)
	j.box("BrassBand", -JW - 1, JW + 1, CEIL + 0.3, CEIL + 0.7, JZF - 1.2, JZF - 1, BRASS, M.Metal, DECOR)
	j.text("JewelerName", 0, 21.2, JZF - 1.2, 62, 6.4, "MIAMI GOLD JEWELERS", CHAR, rgb(240, 204, 120), true)
	local function bay(x0, x1)
		j.box("BayGlass", x0, x1, FLOOR + 1.5, CEIL, JZF - 0.5, JZF - 0.3, rgb(120, 160, 170), M.Glass).Transparency = 0.5
		j.box("BaySill", x0, x1, FLOOR, FLOOR + 1.5, JZF - 0.8, JZF, rgb(160, 150, 134), M.Limestone)
		j.box("ShutterBox", x0, x1, CEIL - 2, CEIL, JZF - 1.2, JZF - 0.4, rgb(70, 72, 76), M.Metal, DECOR)
		for y = CEIL - 2.5, CEIL - 5.5, -0.5 do
			j.box("ShutterSlat", x0 + 0.1, x1 - 0.1, y - 0.18, y + 0.18, JZF - 0.95, JZF - 0.65, rgb(112, 116, 120), M.Metal, DECOR)
		end
		for x = x0 + 1, x1 - 0.5, 1.6 do
			j.box("GrilleBar", x - 0.05, x + 0.05, FLOOR + 1.5, CEIL - 5.5, JZF - 0.85, JZF - 0.75, rgb(70, 72, 76), M.Metal, DECOR)
		end
	end
	local piers = { -JW, -36, -14, 14, 36, JW - 2 }
	bay(-JW + 2, -38)
	bay(-34, -16)
	bay(16, 34)
	bay(38, JW - 2)
	for _, x in ipairs(piers) do
		j.box("Pier", x, x + 2, FLOOR, CEIL, JZF - 1, JZF, LIME, M.Limestone)
	end
	-- Eingang
	j.box("Portal", -14, -12, FLOOR, CEIL, JZF - 2, JZF, CHAR, M.Metal)
	j.box("Portal", 12, 14, FLOOR, CEIL, JZF - 2, JZF, CHAR, M.Metal)
	j.box("EntryHead", -14, 14, 11.5, CEIL, JZF - 1, JZF, CHAR, M.Metal)
	j.text("HoursSign", 18.5, 8, JZF - 0.95, 6, 4.4, "MO-SA\n10 - 20 UHR", rgb(26, 26, 30), rgb(240, 204, 120), true, Enum.Font.GothamBold)
	-- Pflanzkuebel und Poller
	for _, x in ipairs({ -52, -26, 26, 52 }) do
		j.box("Planter", x - 2.2, x + 2.2, FLOOR, FLOOR + 2.4, JZF - 4, JZF - 1.6, rgb(120, 120, 118), M.Concrete)
		local h = Kit.part(jm, "Hedge", Vector3.new(4, 2.6, 2), JF * CFrame.new(x, FLOOR + 3.5, JZF - 2.8), rgb(46, 96, 54), M.Grass, DECOR)
		h.Shape = Enum.PartType.Block
	end
	for x = -56, 56, 8 do
		if math.abs(x) > 15 then
			j.box("Bollard", x - 0.4, x + 0.4, FLOOR, FLOOR + 2.6, JZF - 5, JZF - 4.2, CHAR, M.Metal)
		end
	end
	-- Innen: Wandvitrinen, Beratung, Licht
	for x = -52, 40, 18.4 do
		if math.abs(x + 1) > 8 then
			j.box("WallCase", x - 7, x + 7, FLOOR, 10, JZB - 2.4, JZB - 0.2, rgb(30, 24, 26), M.Wood)
			j.box("WallCaseGlass", x - 6.6, x + 6.6, FLOOR + 3, 9.6, JZB - 2.5, JZB - 2.4, rgb(200, 226, 234), M.Glass, DECOR).Transparency = 0.6
			j.box("WallCaseShelf", x - 6.4, x + 6.4, FLOOR + 5.4, FLOOR + 5.55, JZB - 2.3, JZB - 0.4, BRASS, M.Metal, DECOR)
		end
	end
	for _, x in ipairs({ -40, -16, 8, 32 }) do
		j.light(x, 0, 24)
		j.light(x, 16, 20)
	end
	j.plant(-55, -20)
	j.box("AlarmPillar", 41.5, 44, FLOOR, CEIL, -20, -18.3, LIME, M.Limestone)
	jm.Parent = jw

	-- Kartendaten
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	for i = #Data.GreenMap, 1, -1 do
		local g = Data.GreenMap[i]
		if (g[1] > 166 and g[1] < 262 and g[2] > -262 and g[2] < -138) or (g[1] > 482 and g[1] < 606 and g[2] > 26 and g[2] < 86) then
			table.remove(Data.GreenMap, i)
		end
	end
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	return string.format("Bank %d Teile, Juwelier %d Teile", #bm:GetChildren(), #jm:GetChildren())
end
