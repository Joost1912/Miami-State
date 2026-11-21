-- Schritt 46: Feuerwache aus dem eigenen Creator-Store-Modell am bisherigen Standort.
-- * Hallentore zeigen nach Sueden (+Z), Einsatzfahrzeuge starten auf dem Vorplatz, weil die Tore Kulisse sind.
-- * Dienst-, Ausruestungs-, Leitstellen- und Garagen-Terminal stehen im Foyer neben den Hallentoren.
-- Alte Teile -> ServerStorage.Backup_Assets46 (Attribut OrigPath, OrigTags).
-- Idempotent: Neubau in workspace.Map.Assets46; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local FIRE = 9605178381
	local CX, CZ = -126, 470
	local BOTTOM, FLOOR = 0.25, 0.36
	local ROT = CFrame.Angles(0, math.rad(180), 0)

	local station = workspace.Map.FireStation
	local building, interior, gameplay = station.Building, station.Interior, station.Gameplay
	local backup = ServerStorage:FindFirstChild("Backup_Assets46") or Instance.new("Folder")
	backup.Name = "Backup_Assets46"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets46")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets46"
	root.Parent = workspace.Map

	local stashed = 0
	local function stash(inst)
		inst:SetAttribute("OrigPath", inst:GetFullName())
		local tags = CollectionService:GetTags(inst)
		if #tags > 0 then
			inst:SetAttribute("OrigTags", table.concat(tags, ","))
			for _, t in ipairs(tags) do
				CollectionService:RemoveTag(inst, t)
			end
		end
		inst.Parent = backup
		stashed += 1
	end

	local holder = InsertService:LoadAsset(FIRE)
	local model
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Model") then
			model = c
			break
		end
	end
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
			or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Seat") then
			d.Disabled = true
			d.Anchored, d.CanTouch = true, false
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Door" or d:FindFirstAncestor("Door")) then
			d.CanCollide = false
		elseif d:IsA("TextLabel") and d.Text:lower():find("templegate") then
			d.Text = "MIAMI STATE FIRE"
		end
	end
	-- Computermaeuse nutzen ein archiviertes Roblox-Asset und erzeugen sonst Konsolenfehler
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") and (d.MeshId:find("511713586") or d.TextureID:find("511713586")) then
			d:Destroy()
		end
	end
	-- Innentueren erkennt man hier nur am Griff: das duenne Tuerblatt beim Griff wird begehbar
	local all = model:GetDescendants()
	for _, handle in ipairs(all) do
		if handle.Name == "Door handle" and handle:IsA("BasePart") then
			for _, p in ipairs(all) do
				if p:IsA("BasePart") and p.Size.Y >= 5.5 and p.Size.Y <= 10.5 then
					local thin, wide = math.min(p.Size.X, p.Size.Z), math.max(p.Size.X, p.Size.Z)
					if thin <= 1 and wide >= 2.5 and wide <= 8 and (p.Position - handle.Position).Magnitude <= wide / 2 + 3 then
						p.CanCollide = false
					end
				end
			end
			handle.CanCollide = false
		end
	end
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = cf
	model.Name = "FireHQ"
	model:PivotTo(CFrame.new(CX, BOTTOM + size.Y / 2, CZ) * ROT)
	model.Parent = root
	holder:Destroy()

	local KEEP = { Floor = true, BayFloor = true }
	for _, f in ipairs({ building, interior }) do
		for _, c in ipairs(f:GetChildren()) do
			if not KEEP[c.Name] and not CollectionService:HasTag(c, "Interactable") then
				stash(c)
			end
		end
	end
	for _, c in ipairs(gameplay:GetChildren()) do
		if c:IsA("Model") and CollectionService:HasTag(c, "Interactable") then
			stash(c)
		end
	end

	local function world(lx, lz)
		return Vector3.new(CX - lx, FLOOR, CZ - lz)
	end
	-- Die Halle hat im Modell keinen Durchgang: alle Terminals stehen im frei zugaenglichen Foyer neben den Toren
	local SLOTS = {
		FireDuty = { -151.5, 485, Vector3.xAxis },
		FireEquipment = { -151.5, 489.5, Vector3.xAxis },
		FireDispatch = { -151.5, 494, Vector3.xAxis },
		FireGarage = { -137.5, 489.5, -Vector3.xAxis },
	}
	local placed = 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsA("BasePart") and i:IsDescendantOf(station) then
			local s = SLOTS[i:GetAttribute("InteractType")]
			if s then
				i.CFrame = CFrame.lookAlong(Vector3.new(s[1], FLOOR + i.Size.Y / 2, s[2]), s[3])
				placed += 1
			end
		end
	end
	for n, lx in pairs({ FireGarageSpawn_1 = -60, FireGarageSpawn_2 = -30, FireGarageSpawn_3 = 0 }) do
		local s = gameplay:FindFirstChild(n)
		if s then
			local p = world(lx, -48)
			s.Position = Vector3.new(p.X, s.Position.Y, p.Z)
		end
	end
	local park = gameplay:FindFirstChild("FireGaragePark")
	if park then
		local p = world(-30, -36)
		park.Position = Vector3.new(p.X, park.Position.Y, p.Z)
	end
	return string.format("Feuerwache gebaut, %d Terminals versetzt, %d alte Objekte gesichert", placed, stashed)
end
