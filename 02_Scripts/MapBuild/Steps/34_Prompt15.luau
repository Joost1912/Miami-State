-- Schritt 34 (Prompt 15): Weltobjekte fuer den System-Umbau.
-- * Juwelier "Miami Gold Jewelers": 6 hochwertige Glasvitrinen (Tag Destructible, DKind "JewelCase") mit einzeln
--   entnehmbaren Schmuckstuecken (Uhren, Ketten, Ringe, Armbaender, Ohrringe; Tag JewelItem, InteractType "JewelTake"),
--   Spots ueber jeder Vitrine. Alte Vitrinen (Prompt 09) -> ServerStorage.Backup_Prompt15.
-- * Miami State Bank: geschlossene Tresortuer (Tag BankVault) mit Sprengpunkt (InteractType "BankPlant"),
--   Tresorraum = alte HeistZone (+ Tag BankVaultZone), Beute: Bargeld, Goldbarren, Schmuckkassetten (Tag BankLoot).
--   Altes Tresor-Panel und die offen stehende Deko-Tuer -> Backup.
-- * Snackautomaten an Bushaltestellen, Tankstellen und der Wache (Tag Destructible, DKind "Vending"):
--   Glasfront, 6 Faecher, Status-Leuchte, Ausgabeschacht, Bedienfeld (InteractType "Vending").
-- * PD-Waffenschrank im Umkleideraum der Wache (InteractType "PoliceArmory").
-- Idempotent: Ordner/Modelle mit Namen "*_P15" werden vor dem Neubau entfernt; Backups werden nur einmal angelegt.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local Crime = require(game:GetService("ReplicatedStorage").MiamiShared.Config.Crime)
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local report = {}

	local backup = ServerStorage:FindFirstChild("Backup_Prompt15") or Instance.new("Folder")
	backup.Name = "Backup_Prompt15"
	backup.Parent = ServerStorage
	local function stash(inst)
		if inst and inst.Parent and not inst:IsDescendantOf(backup) then
			inst:SetAttribute("OrigPath", inst:GetFullName())
			inst.Parent = backup
		end
	end
	local function tag(inst, attrs, tags)
		for k, v in pairs(attrs or {}) do
			inst:SetAttribute(k, v)
		end
		for _, t in ipairs(tags or {}) do
			CollectionService:AddTag(inst, t)
		end
		return inst
	end
	local function light(parent, class, props)
		local l = Instance.new(class)
		for k, v in pairs(props) do
			l[k] = v
		end
		l.Parent = parent
		return l
	end

	local inf = workspace.Map.Refinement.Infill

	-------------------------------------------------------------------------------------------------------------
	-- JUWELIER
	-------------------------------------------------------------------------------------------------------------
	do
		local store = inf:FindFirstChild("Store_MIAMIGOLDJEWELERS")
		local gp, int = store.Gameplay, store.Interior
		local old = gp:FindFirstChild("JewelCases_P15")
		if old then
			old:Destroy()
		end
		-- alte Vitrinen sichern (Gameplay-Glas + Interior-Sockel/Leisten/Steine in der Raummitte)
		for _, c in ipairs(gp:GetChildren()) do
			if c.Name == "JewelCase" then
				stash(c)
			end
		end
		for _, c in ipairs(int:GetChildren()) do
			if (c.Name == "VitrineBase" or c.Name == "VitrineTrim") or (c.Name == "Jewel" and c.Position.Z > -548) then
				stash(c)
			end
		end
		local root = Instance.new("Model")
		root.Name = "JewelCases_P15"
		local FLOOR = 1.0
		local spots = {
			{ -275, -546.5 }, { -268, -546.5 }, { -261, -546.5 },
			{ -275, -539.8 }, { -268, -539.8 }, { -261, -539.8 },
		}
		-- Inhalt je Vitrine (Item-Id, Form)
		local layouts = {
			{ "LootWatch", "LootWatch", "LootRing", "LootBracelet" },
			{ "LootNecklace", "LootEarrings", "LootRing", "LootWatch" },
			{ "LootBracelet", "LootNecklace", "LootRing", "LootEarrings" },
			{ "LootWatch", "LootRing", "LootRing", "LootNecklace" },
			{ "LootNecklace", "LootBracelet", "LootWatch", "LootEarrings" },
			{ "LootRing", "LootEarrings", "LootBracelet", "LootWatch" },
		}
		local GOLD, SILVER = rgb(232, 190, 90), rgb(220, 224, 232)
		local function jewel(parent, id, cf, idx)
			-- Hauptteil (Interaktion) + Details als Kinder; alles ohne Kollision
			local main
			if id == "LootWatch" then
				main = Kit.part(parent, "Watch", Vector3.new(0.42, 0.12, 0.42), cf, idx % 2 == 0 and SILVER or GOLD, M.Metal, { ghost = true, refl = 0.25 })
				main.Shape = Enum.PartType.Cylinder
				main.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
				Kit.part(main, "Face", Vector3.new(0.02, 0.3, 0.3), main.CFrame * CFrame.new(0.06, 0, 0), rgb(20, 24, 34), M.Glass, DECOR).Shape = Enum.PartType.Cylinder
				Kit.part(main, "Strap", Vector3.new(0.22, 0.06, 0.9), cf * CFrame.new(0, -0.05, 0), rgb(40, 30, 24), M.Leather, DECOR)
			elseif id == "LootNecklace" then
				main = Kit.part(parent, "Necklace", Vector3.new(0.9, 0.06, 0.7), cf, GOLD, M.Foil, { ghost = true })
				local pend = Kit.part(main, "Pendant", Vector3.new(0.22, 0.12, 0.22), cf * CFrame.new(0, 0.05, 0.32), rgb(80, 200, 255), M.Glass, DECOR)
				pend.Reflectance = 0.4
				Kit.part(main, "Bust", Vector3.new(0.7, 0.5, 0.5), cf * CFrame.new(0, -0.02, -0.15), rgb(24, 24, 30), M.Fabric, DECOR)
			elseif id == "LootRing" then
				main = Kit.part(parent, "Ring", Vector3.new(0.12, 0.3, 0.3), cf * CFrame.Angles(0, math.rad(90), 0), GOLD, M.Metal, { ghost = true, refl = 0.3 })
				main.Shape = Enum.PartType.Cylinder
				local stone = Kit.part(main, "Stone", Vector3.new(0.12, 0.12, 0.12), cf * CFrame.new(0, 0.17, 0), rgb(240, 250, 255), M.Glass, DECOR)
				stone.Reflectance = 0.6
				Kit.part(main, "Box", Vector3.new(0.45, 0.2, 0.45), cf * CFrame.new(0, -0.12, 0), rgb(30, 20, 40), M.Fabric, DECOR)
			elseif id == "LootBracelet" then
				main = Kit.part(parent, "Bracelet", Vector3.new(0.14, 0.5, 0.5), cf * CFrame.Angles(0, 0, math.rad(90)), SILVER, M.Metal, { ghost = true, refl = 0.3 })
				main.Shape = Enum.PartType.Cylinder
			else -- Ohrringe
				main = Kit.part(parent, "Earrings", Vector3.new(0.5, 0.18, 0.3), cf, rgb(30, 20, 40), M.Fabric, { ghost = true })
				for s = -1, 1, 2 do
					local e = Kit.part(main, "Stud", Vector3.new(0.1, 0.1, 0.1), cf * CFrame.new(s * 0.12, 0.12, 0), rgb(255, 120, 180), M.Glass, DECOR)
					e.Shape = Enum.PartType.Ball
					e.Reflectance = 0.5
				end
			end
			main.CanQuery = true -- ProximityPrompt-Teil
			tag(main, { ItemId = id, InteractType = "JewelTake", InteractText = "Einstecken", ObjectText = id == "LootWatch" and "Luxusuhr" or (id == "LootNecklace" and "Halskette" or (id == "LootRing" and "Ring" or (id == "LootBracelet" and "Armband" or "Ohrringe"))), Range = 5, HoldDuration = Crime.Jeweler.TakeHold }, { "Interactable", "JewelItem" })
			return main
		end
		for i, s in ipairs(spots) do
			local x, z = s[1], s[2]
			local case = Instance.new("Model")
			case.Name = "JewelCase_" .. i
			local base = Kit.part(case, "Base", Vector3.new(4.6, 2.9, 2.3), CFrame.new(x, FLOOR + 1.45, z), rgb(22, 22, 26), M.Marble)
			Kit.part(case, "Plinth", Vector3.new(4.8, 0.25, 2.5), CFrame.new(x, FLOOR + 0.12, z), rgb(14, 14, 16), M.Metal, DECOR)
			Kit.part(case, "TrimTop", Vector3.new(4.75, 0.12, 2.45), CFrame.new(x, FLOOR + 2.96, z), GOLD, M.Metal, { decor = true, refl = 0.2 })
			Kit.part(case, "Velvet", Vector3.new(4.3, 0.08, 2.0), CFrame.new(x, FLOOR + 3.02, z), rgb(70, 14, 28), M.Fabric, DECOR)
			-- Scheibe (Haube)
			local glass = Kit.part(case, "Glass", Vector3.new(4.5, 1.6, 2.2), CFrame.new(x, FLOOR + 3.85, z), rgb(210, 235, 245), M.Glass, { transp = 0.72, refl = 0.15 })
			glass.CastShadow = false
			for _, cx in ipairs({ -2.25, 2.25 }) do
				for _, cz in ipairs({ -1.1, 1.1 }) do
					Kit.part(case, "Post", Vector3.new(0.1, 1.6, 0.1), CFrame.new(x + cx, FLOOR + 3.85, z + cz), GOLD, M.Metal, DECOR)
				end
			end
			Kit.part(case, "CapTrim", Vector3.new(4.6, 0.06, 2.3), CFrame.new(x, FLOOR + 4.68, z), GOLD, M.Metal, DECOR)
			-- Innenlicht
			local led = Kit.part(case, "Led", Vector3.new(4.2, 0.04, 0.1), CFrame.new(x, FLOOR + 4.6, z - 1.0), rgb(255, 246, 225), M.Neon, DECOR)
			light(led, "SurfaceLight", { Face = Enum.NormalId.Bottom, Range = 4, Brightness = 1.2, Angle = 120, Color = rgb(255, 240, 220) })
			-- Schmuck
			local items = Instance.new("Folder")
			items.Name = "Items"
			items.Parent = case
			for k, id in ipairs(layouts[i]) do
				local ox = -1.6 + (k - 1) * 1.07
				jewel(items, id, CFrame.new(x + ox, FLOOR + 3.18, z + ((k % 2 == 0) and 0.25 or -0.25)), k)
			end
			-- Deckenspot
			local spot = Kit.part(case, "CeilingSpot", Vector3.new(0.6, 0.2, 0.6), CFrame.new(x, 13.3, z), rgb(30, 30, 34), M.Metal, DECOR)
			light(spot, "SpotLight", { Face = Enum.NormalId.Bottom, Range = 16, Angle = 40, Brightness = 2.2, Color = rgb(255, 244, 228), Shadows = true })
			case.PrimaryPart = base
			tag(case, { DKind = "JewelCase", MaxHealth = Crime.Jeweler.CaseHealth }, { "Destructible" })
			case.Parent = root
		end
		root.Parent = gp
		-- etwas waermeres, edleres Grundlicht
		local cl = int:FindFirstChild("CeilingLight")
		if cl then
			cl.Color = rgb(255, 238, 214)
			local sl = cl:FindFirstChildOfClass("SurfaceLight")
			if sl then
				sl.Color = rgb(255, 236, 210)
				sl.Brightness = 1.3
			end
		end
		table.insert(report, "Juwelier: 6 Vitrinen, 24 Schmuckstuecke")
	end

	-------------------------------------------------------------------------------------------------------------
	-- BANK
	-------------------------------------------------------------------------------------------------------------
	do
		local store = inf:FindFirstChild("Store_MIAMISTATEBANK")
		local gp, int = store.Gameplay, store.Interior
		for _, n in ipairs({ "BankVault_P15", "BankLoot_P15" }) do
			local o = gp:FindFirstChild(n)
			if o then
				o:Destroy()
			end
		end
		stash(gp:FindFirstChild("VaultPanel"))
		stash(int:FindFirstChild("VaultDoor"))
		stash(int:FindFirstChild("VaultDoorWheel"))
		-- Tresortuer schliesst die Oeffnung in der Tresorwand (x -157.55 .. -152.45, Unterkante Sturz y 8.55)
		local vault = Instance.new("Model")
		vault.Name = "BankVault_P15"
		local door = Instance.new("Model")
		door.Name = "VaultDoor"
		door.Parent = vault
		local STEEL = rgb(120, 126, 136)
		local slab = Kit.part(door, "Slab", Vector3.new(5.1, 7.55, 1.0), CFrame.new(-155, 4.775, -289), STEEL, M.DiamondPlate, { refl = 0.05 })
		local ring = Kit.part(door, "Ring", Vector3.new(0.2, 3.6, 3.6), CFrame.new(-155, 5.2, -288.45) * CFrame.Angles(0, math.rad(90), 0), rgb(160, 166, 176), M.Metal, DECOR)
		ring.Shape = Enum.PartType.Cylinder
		for a = 0, 2 do
			Kit.part(door, "Spoke", Vector3.new(0.18, 3.0, 0.18), CFrame.new(-155, 5.2, -288.3) * CFrame.Angles(0, 0, math.rad(a * 60)), rgb(190, 196, 204), M.Metal, DECOR)
		end
		for _, y in ipairs({ 2.0, 7.6 }) do
			Kit.part(door, "Hinge", Vector3.new(0.5, 0.9, 1.2), CFrame.new(-157.4, y, -288.9), rgb(70, 72, 78), M.Metal, DECOR)
		end
		vault.PrimaryPart = slab
		-- Sprengpunkt an der Tuer (gut sichtbar, auf Hoehe des Schlosses)
		local spot = Kit.part(vault, "BombSpot", Vector3.new(1.0, 1.0, 0.2), CFrame.new(-153.4, 4.2, -288.4), rgb(200, 40, 40), M.SmoothPlastic)
		spot.CanCollide = false
		Kit.part(spot, "Lock", Vector3.new(0.6, 0.6, 0.12), CFrame.new(-153.4, 4.2, -288.3), rgb(30, 30, 34), M.Metal, DECOR)
		tag(spot, { InteractType = "BankPlant", InteractText = "Sprengsatz anbringen", ObjectText = "Tresortuer", Range = 6, HoldDuration = Crime.Bank.PlantHold }, { "Interactable" })
		tag(vault, {}, { "BankVault" })
		vault.Parent = gp
		-- Tresorraum-Zone (alte HeistZone weiterverwenden)
		local zone = gp:FindFirstChild("HeistZone")
		if zone then
			CollectionService:AddTag(zone, "BankVaultZone")
		end
		-- Beute
		local loot = Instance.new("Folder")
		loot.Name = "BankLoot_P15"
		local function lootSpot(p, kind, text)
			tag(p, { LootType = kind, InteractType = "BankLoot", InteractText = text, ObjectText = "Tresor", Range = 6, HoldDuration = Crime.Bank.LootHold }, { "Interactable", "BankLoot" })
		end
		-- Bargeld: vorhandene Geldstapel auf den Wagen
		for _, c in ipairs(int:GetChildren()) do
			if c.Name == "MoneyStacks" then
				lootSpot(c, "Cash", "Bargeld einpacken")
			end
		end
		-- Tisch mit Goldbarren
		Kit.part(loot, "GoldTable", Vector3.new(6, 0.3, 2.4), CFrame.new(-155, 3.0, -293.4), rgb(60, 62, 68), M.Metal)
		for _, lx in ipairs({ -2.7, 2.7 }) do
			for _, lz in ipairs({ -1, 1 }) do
				Kit.part(loot, "Leg", Vector3.new(0.2, 2.0, 0.2), CFrame.new(-155 + lx, 1.95, -293.4 + lz), rgb(40, 40, 44), M.Metal, DECOR)
			end
		end
		for gi, gx in ipairs({ -156.6, -153.4 }) do
			local stack = Kit.part(loot, "GoldStack" .. gi, Vector3.new(1.8, 0.35, 1.0), CFrame.new(gx, 3.33, -293.4), rgb(240, 196, 70), M.Foil, { refl = 0.25 })
			stack.CanCollide = false
			for r = 0, 1 do
				for b = -1, 1 do
					local bar = Kit.part(stack, "Bar", Vector3.new(0.5, 0.25, 0.9), CFrame.new(gx + b * 0.55, 3.62 + r * 0.26, -293.4), rgb(245, 200, 72), M.Foil, DECOR)
					bar.Reflectance = 0.3
				end
			end
			lootSpot(stack, "Gold", "Goldbarren nehmen")
		end
		-- Schmuckkassetten aus den Schliessfaechern
		for ji, jx in ipairs({ -150.5, -159.5 }) do
			Kit.part(loot, "Pedestal", Vector3.new(1.4, 2.6, 1.0), CFrame.new(jx, 2.3, -295.2), rgb(40, 40, 46), M.Metal)
			local box = Kit.part(loot, "JewelBox" .. ji, Vector3.new(1.2, 0.5, 0.8), CFrame.new(jx, 3.85, -295.2), rgb(30, 20, 40), M.Fabric)
			box.CanCollide = false
			Kit.part(box, "Lid", Vector3.new(1.2, 0.08, 0.8), CFrame.new(jx, 4.14, -295.2), rgb(232, 190, 90), M.Metal, DECOR)
			lootSpot(box, "Jewel", "Schmuckkassette nehmen")
		end
		loot.Parent = gp
		table.insert(report, "Bank: Tresortuer, Sprengpunkt, 6 Beutestellen")
	end

	-------------------------------------------------------------------------------------------------------------
	-- SNACKAUTOMATEN
	-------------------------------------------------------------------------------------------------------------
	local vendCount = 0
	do
		local old = workspace.Map:FindFirstChild("Vending_P15")
		if old then
			old:Destroy()
		end
		local root = Instance.new("Folder")
		root.Name = "Vending_P15"
		root.Parent = workspace.Map
		local params = OverlapParams.new()
		params.RespectCanCollide = true
		local rayP = RaycastParams.new()
		rayP.FilterType = Enum.RaycastFilterType.Exclude
		rayP.FilterDescendantsInstances = { root }
		local placed = {}

		local function build(cf, n)
			local m = Instance.new("Model")
			m.Name = "SnackMachine_" .. n
			local BODY = rgb(28, 30, 36)
			local body = Kit.part(m, "Body", Vector3.new(4.2, 7.2, 3.0), cf * CFrame.new(0, 3.6, 0), BODY, M.SmoothPlastic)
			Kit.part(m, "Top", Vector3.new(4.3, 0.9, 3.1), cf * CFrame.new(0, 6.75, 0), rgb(36, 200, 120), M.SmoothPlastic, DECOR)
			local sign = Kit.part(m, "Sign", Vector3.new(3.9, 0.7, 0.05), cf * CFrame.new(0, 6.75, -1.56), rgb(20, 22, 26), M.SmoothPlastic, DECOR)
			local sg = Instance.new("SurfaceGui")
			sg.Face = Enum.NormalId.Front
			sg.CanvasSize = Vector2.new(390, 70)
			sg.LightInfluence = 0
			sg.Parent = sign
			local tl = Instance.new("TextLabel")
			tl.Size = UDim2.fromScale(1, 1)
			tl.BackgroundTransparency = 1
			tl.Font = Enum.Font.GothamBlack
			tl.TextScaled = true
			tl.TextColor3 = rgb(120, 255, 180)
			tl.Text = "SNACKS & DRINKS"
			tl.Parent = sg
			-- Innenraum (hell) + Scheibe
			local back = Kit.part(m, "Inner", Vector3.new(3.0, 4.4, 0.1), cf * CFrame.new(-0.35, 3.9, 0.6), rgb(235, 240, 245), M.SmoothPlastic, DECOR)
			light(back, "SurfaceLight", { Face = Enum.NormalId.Front, Range = 6, Brightness = 0.8, Color = rgb(235, 245, 255) })
			local glass = Kit.part(m, "Glass", Vector3.new(3.0, 4.4, 0.12), cf * CFrame.new(-0.35, 3.9, -1.5), rgb(200, 225, 240), M.Glass, { transp = 0.65, refl = 0.1 })
			glass.CastShadow = false
			-- Faecher: 3 Reihen x 2 Spalten
			local slots = Instance.new("Folder")
			slots.Name = "Slots"
			slots.Parent = m
			local i = 0
			for row = 0, 2 do
				for col = 0, 1 do
					i += 1
					local scf = cf * CFrame.new(-1.1 + col * 1.5, 5.15 - row * 1.4, -0.4)
					local shelf = Kit.part(slots, "Slot" .. i, Vector3.new(1.4, 0.1, 1.6), scf, rgb(150, 156, 166), M.Metal)
					shelf.CanCollide = false
					tag(shelf, { InteractType = "VendingTake", InteractText = "Herausnehmen", ObjectText = "Fach " .. i, Range = 5 }, { "Interactable" })
					local lab = Kit.part(shelf, "Tag", Vector3.new(1.3, 0.22, 0.04), scf * CFrame.new(0, -0.12, -0.82), rgb(18, 18, 22), M.SmoothPlastic, DECOR)
					local g = Instance.new("SurfaceGui")
					g.Face = Enum.NormalId.Front
					g.CanvasSize = Vector2.new(260, 44)
					g.LightInfluence = 0
					g.Parent = lab
					local t = Instance.new("TextLabel")
					t.Size = UDim2.fromScale(1, 1)
					t.BackgroundTransparency = 1
					t.Font = Enum.Font.GothamBold
					t.TextScaled = true
					t.TextColor3 = rgb(255, 230, 120)
					t.Text = "-"
					t.Parent = g
				end
			end
			-- Bedienfeld rechts (Kaufen) + Status-Leuchte
			local panel = Kit.part(m, "Panel", Vector3.new(0.8, 2.4, 0.12), cf * CFrame.new(1.6, 4.4, -1.52), rgb(14, 14, 18), M.SmoothPlastic)
			for k = 0, 3 do
				Kit.part(panel, "Key", Vector3.new(0.5, 0.18, 0.06), cf * CFrame.new(1.6, 3.7 + k * 0.28, -1.6), rgb(90, 96, 110), M.Metal, DECOR)
			end
			Kit.part(panel, "Display", Vector3.new(0.6, 0.35, 0.05), cf * CFrame.new(1.6, 5.2, -1.6), rgb(60, 220, 140), M.Neon, DECOR)
			tag(panel, { InteractType = "Vending", InteractText = "Snack kaufen", ObjectText = "Snackautomat", Range = 7 }, { "Interactable" })
			local status = Kit.part(m, "StatusLight", Vector3.new(0.35, 0.35, 0.1), cf * CFrame.new(1.6, 6.0, -1.55), rgb(60, 230, 110), M.Neon, DECOR)
			light(status, "PointLight", { Range = 7, Brightness = 1.4, Color = rgb(60, 230, 110) })
			-- Ausgabeschacht
			Kit.part(m, "TrayFrame", Vector3.new(3.0, 1.0, 0.15), cf * CFrame.new(-0.35, 1.1, -1.52), rgb(12, 12, 14), M.SmoothPlastic, DECOR)
			Kit.part(m, "Tray", Vector3.new(2.6, 0.1, 0.8), cf * CFrame.new(-0.35, 0.75, -1.1), rgb(50, 52, 58), M.Metal, DECOR)
			m.PrimaryPart = body
			tag(m, { DKind = "Vending", MaxHealth = Crime.Vending.Health }, { "Destructible" })
			m.Parent = root
			return m
		end

		local function ground(pos)
			local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), rayP)
			return hit and hit.Position.Y, hit
		end
		local function free(cf)
			return #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.8, 0), Vector3.new(4.6, 6.6, 3.6), params) == 0
		end
		local function bestFront(pos)
			-- Front zur freiesten Seite, Rueckseite moeglichst nah an einer Wand/Kante
			local best, bestLen = nil, -1
			for a = 0, 3 do
				local dir = CFrame.Angles(0, a * math.pi / 2, 0).LookVector
				local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), dir * 14, rayP)
				local len = hit and hit.Distance or 14
				if len > bestLen then
					best, bestLen = dir, len
				end
			end
			return best
		end
		local function tryAt(center, offsets)
			for _, cand in ipairs(placed) do
				if (Vector3.new(cand.X, 0, cand.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude < 110 then
					return false
				end
			end
			for _, off in ipairs(offsets) do
				local p = center + off
				local y, hit = ground(p)
				if y and hit and hit.Instance and hit.Instance.Name ~= "Water" and math.abs(y - center.Y) < 6 then
					local base = Vector3.new(p.X, y, p.Z)
					local front = bestFront(base)
					local cf = CFrame.lookAt(base, base + front)
					if free(cf) then
						vendCount += 1
						build(cf, vendCount)
						table.insert(placed, base)
						return true
					end
				end
			end
			return false
		end
		local ring = {}
		for _, r in ipairs({ 7, 10 }) do
			for a = 0, 7 do
				local ang = a * math.pi / 4
				table.insert(ring, Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r))
			end
		end
		-- Bushaltestellen
		for _, d in ipairs(workspace.Map:GetDescendants()) do
			if d:IsA("Model") and d.Name == "BusShelter" and vendCount < 12 then
				tryAt(d:GetPivot().Position, ring)
			end
		end
		-- Tankstellen (Shop-Bereich unter/neben dem Dach)
		local farRing = {}
		for _, r in ipairs({ 16, 22, 28 }) do
			for a = 0, 11 do
				local ang = a * math.pi / 6
				table.insert(farRing, Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r))
			end
		end
		for _, d in ipairs(workspace.Map:GetDescendants()) do
			if d:IsA("Model") and d.Name:find("^GasStation") then
				local p = d:GetPivot().Position
				tryAt(Vector3.new(p.X, 1, p.Z), farRing)
			end
		end
		-- Polizeiwache (Lobby neben den Wartebaenken) und Vorplatz Krankenhaus
		tryAt(Vector3.new(-132, 0.8, -31), { Vector3.zero, Vector3.new(-4, 0, 0), Vector3.new(4, 0, 0), Vector3.new(0, 0, -3) })
		tryAt(Vector3.new(-126, 1, -790), farRing)
		table.insert(report, string.format("Snackautomaten: %d", vendCount))
	end

	-------------------------------------------------------------------------------------------------------------
	-- PD-WAFFENSCHRANK
	-------------------------------------------------------------------------------------------------------------
	do
		local ps = workspace.Map.PoliceStation
		local old = ps.Interior:FindFirstChild("PoliceArmory_P15")
		if old then
			old:Destroy()
		end
		local params = OverlapParams.new()
		params.RespectCanCollide = true
		-- an der Spindwand (z -60, Rueckseite an der Wand), rechts neben den Spinden
		local chosen
		for _, x in ipairs({ -186, -182, -190, -178, -270 }) do
			local cf = CFrame.lookAt(Vector3.new(x, 0.8, -60), Vector3.new(x, 0.8, -50))
			if #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 4.8, 0), Vector3.new(7.6, 8.4, 2.6), params) == 0 then
				chosen = cf
				break
			end
		end
		chosen = chosen or CFrame.lookAt(Vector3.new(-186, 0.8, -60), Vector3.new(-186, 0.8, -50))
		local m = Instance.new("Model")
		m.Name = "PoliceArmory_P15"
		local cf = chosen
		local cab = Kit.part(m, "Cabinet", Vector3.new(7.6, 9.0, 2.4), cf * CFrame.new(0, 4.5, 0), rgb(36, 40, 48), M.DiamondPlate)
		Kit.part(m, "Back", Vector3.new(7.0, 7.6, 0.1), cf * CFrame.new(0, 4.6, 0.9), rgb(22, 26, 32), M.SmoothPlastic, DECOR)
		local glass = Kit.part(m, "Door", Vector3.new(7.0, 7.6, 0.12), cf * CFrame.new(0, 4.6, -1.22), rgb(180, 200, 220), M.Glass, { transp = 0.7 })
		glass.CanCollide = true
		Kit.part(m, "Stripe", Vector3.new(7.6, 0.3, 0.05), cf * CFrame.new(0, 8.75, -1.24), rgb(40, 90, 220), M.Neon, DECOR)
		local led = Kit.part(m, "Light", Vector3.new(6.8, 0.08, 0.2), cf * CFrame.new(0, 8.3, -0.6), rgb(240, 245, 255), M.Neon, DECOR)
		light(led, "SurfaceLight", { Face = Enum.NormalId.Bottom, Range = 8, Brightness = 1, Color = rgb(230, 240, 255) })
		-- Halterungen mit Silhouetten: Schlagstoecke, Taser, Dienstpistolen
		for k = -1, 1 do
			Kit.part(m, "Baton", Vector3.new(0.25, 2.4, 0.25), cf * CFrame.new(-2.6 + k * 0.6, 2.8, 0.55), rgb(20, 20, 22), M.SmoothPlastic, DECOR)
			Kit.part(m, "Taser", Vector3.new(0.9, 0.55, 0.22), cf * CFrame.new(0 + k * 1.0, 4.6, 0.6), rgb(240, 210, 40), M.SmoothPlastic, DECOR)
			Kit.part(m, "Pistol", Vector3.new(1.0, 0.5, 0.22), cf * CFrame.new(0 + k * 1.0, 6.4, 0.6), rgb(28, 28, 30), M.Metal, DECOR)
			Kit.part(m, "PistolGrip", Vector3.new(0.3, 0.55, 0.2), cf * CFrame.new(0.3 + k * 1.0, 6.0, 0.6), rgb(28, 28, 30), M.Metal, DECOR)
		end
		for _, y in ipairs({ 3.9, 5.7, 7.4 }) do
			Kit.part(m, "Shelf", Vector3.new(7.0, 0.1, 1.6), cf * CFrame.new(0, y, 0.2), rgb(70, 74, 82), M.Metal, DECOR)
		end
		-- Terminal davor (Interaktion)
		local term = Kit.part(m, "Terminal", Vector3.new(1.4, 1.0, 0.3), cf * CFrame.new(2.6, 4.6, -1.45), rgb(16, 18, 24), M.SmoothPlastic)
		term.CanCollide = false
		Kit.part(term, "Screen", Vector3.new(1.1, 0.7, 0.05), cf * CFrame.new(2.6, 4.6, -1.62), rgb(60, 130, 255), M.Neon, DECOR)
		tag(term, { InteractType = "PoliceArmory", InteractText = "Waffenschrank oeffnen", ObjectText = "Dienstwaffen", Range = 8 }, { "Interactable" })
		local sign = Kit.part(m, "Sign", Vector3.new(5, 0.8, 0.1), cf * CFrame.new(0, 9.6, -1.1), rgb(20, 24, 32), M.SmoothPlastic, DECOR)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(500, 80)
		sg.LightInfluence = 0
		sg.Parent = sign
		local tl = Instance.new("TextLabel")
		tl.Size = UDim2.fromScale(1, 1)
		tl.BackgroundTransparency = 1
		tl.Font = Enum.Font.GothamBlack
		tl.TextScaled = true
		tl.TextColor3 = rgb(230, 236, 246)
		tl.Text = "WAFFENKAMMER"
		tl.Parent = sg
		m.PrimaryPart = cab
		m.Parent = ps.Interior
		table.insert(report, string.format("PD-Waffenschrank bei %d, %d", math.floor(cf.Position.X), math.floor(cf.Position.Z)))
	end

	return table.concat(report, " | ")
end
