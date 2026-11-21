-- Schritt 49: Krankenhaus aus dem eigenen Creator-Store-Modell in voller Groesse am bisherigen Standort.
-- Der im Modell enthaltene Parkplatz entfaellt, das Hochhaus daneben bleibt. Eingang zeigt nach Sueden (+Z).
-- Lichter werden auf ein Achtel reduziert (ohne Schatten). Fremde Namen im Modell werden ersetzt.
-- Terminals, Betten, Respawn und Rettungswagen-Plaetze ziehen um. Alte Teile -> ServerStorage.Backup_Assets49.
-- Idempotent: Neubau in workspace.Map.Assets49; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local HOSPITAL = 9507800083
	local CX, CZ = -190, -800
	local BOTTOM = -0.7
	local ROT = CFrame.Angles(0, math.rad(90), 0) -- Eingang (-X im Modell) zeigt nach +Z

	local site = workspace.Map.Hospital
	local building, interior, gameplay = site.Building, site.Interior, site.Gameplay
	local backup = ServerStorage:FindFirstChild("Backup_Assets49") or Instance.new("Folder")
	backup.Name = "Backup_Assets49"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets49")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets49"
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

	local holder = InsertService:LoadAsset(HOSPITAL)
	local model = holder:GetChildren()[1]
	local cf0, size = model:GetBoundingBox()
	model.WorldPivot = cf0
	model:PivotTo(CFrame.new())

	local TEXT = { burnwoods = "MIAMI STATE", stryker = "MIAMI MEDICAL", emergancy = "EMERGENCY", truma = "TRAUMA" }
	local nLight, beds = 0, {}
	for i, d in ipairs(holder:GetDescendants()) do
		if d.Parent then
			if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
				or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
				d:Destroy()
			elseif d:IsA("Light") then
				nLight += 1
				if nLight % 8 == 0 then
					d.Shadows = false
				else
					d:Destroy()
				end
			elseif d:IsA("BasePart") then
				local p = d.Position
				if p.X < -106 or p.X > 90 or math.abs(p.Z) > 84 or d.Size.X > 250 then
					d:Destroy() -- Parkplatz, Randsteine und Laternen des Modells
				else
					d.Anchored, d.CanTouch = true, false
					if d:IsA("Seat") then
						d.Disabled = true
					end
					if d.Name == "Mattress" then
						table.insert(beds, p)
					end
				end
			elseif d:IsA("TextLabel") then
				local low = d.Text:lower()
				for k, v in pairs(TEXT) do
					if low:find(k, 1, true) then
						d.Text = (k == "emergancy" or k == "truma") and d.Text:gsub("EMERGANCY", "EMERGENCY"):gsub("TRUMA", "TRAUMA") or v
						break
					end
				end
			end
		end
		if i % 3000 == 0 then
			task.wait()
		end
	end
	-- Teile mit archiviertem Roblox-Asset erzeugen sonst Konsolenfehler
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") and (d.MeshId:find("455874143") or d.TextureID:find("455874143")) then
			d:Destroy()
		end
	end
	-- Tueren des Modells sind Kulisse: begehbar machen
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Door" or d.Name == "DoorHandle" or d:FindFirstAncestor("Door")) then
			d.CanCollide = false
		end
	end
	local pivot = CFrame.new(CX, BOTTOM + size.Y / 2, CZ) * ROT
	model.Name = "MiamiGeneral"
	model:PivotTo(pivot)
	model.Parent = root
	holder:Destroy()
	task.wait()

	-- Altbau sichern -----------------------------------------------------------------------------------------------
	local KEEP = { Floor = true, GarageFloor = true }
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

	-- Spielpunkte ---------------------------------------------------------------------------------------------------
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }
	local function world(lx, lz)
		return Vector3.new(CX + lz, 0, CZ - lx)
	end
	local function floorAt(p)
		local hit = workspace:Raycast(Vector3.new(p.X, BOTTOM + 9, p.Z), Vector3.new(0, -12, 0), rp)
		return hit and hit.Position.Y or 1
	end
	local SLOTS = {
		EMSDuty = { -20, 10, Vector3.zAxis },
		EMSEquipment = { -14, 10, Vector3.zAxis },
		EMSDispatch = { -8, 10, Vector3.zAxis },
		EMSGarage = { -2, 10, Vector3.zAxis },
	}
	local placed = 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsA("BasePart") and i:IsDescendantOf(site) then
			local s = SLOTS[i:GetAttribute("InteractType")]
			if s then
				local p = world(s[1], s[2])
				i.CFrame = CFrame.lookAlong(Vector3.new(p.X, floorAt(p) + i.Size.Y / 2, p.Z), s[3])
				placed += 1
			end
		end
	end
	local nBed = 0
	for _, b in ipairs(CollectionService:GetTagged("HospitalBed")) do
		if #beds > 0 then
			nBed += 1
			local w = pivot:PointToWorldSpace(beds[(nBed - 1) % #beds + 1])
			b.Position = Vector3.new(w.X, w.Y + 0.5, w.Z)
		end
	end
	local respawn = gameplay:FindFirstChild("HospitalRespawn")
	if respawn then
		local p = world(-17, 28)
		respawn.Position = Vector3.new(p.X, floorAt(p) + 0.5, p.Z)
	end
	for n, x in pairs({ EMSGarageSpawn_1 = -205, EMSGarageSpawn_2 = -175 }) do
		local s = gameplay:FindFirstChild(n)
		if s then
			s.Position = Vector3.new(x, s.Position.Y, -676)
		end
	end
	local park = gameplay:FindFirstChild("EMSGaragePark")
	if park then
		park.Position = Vector3.new(-140, park.Position.Y, -676)
	end
	return string.format("Krankenhaus gebaut: %d Terminals, %d Betten (%d Matratzen), %d alte Objekte gesichert", placed, nBed, #beds, stashed)
end
