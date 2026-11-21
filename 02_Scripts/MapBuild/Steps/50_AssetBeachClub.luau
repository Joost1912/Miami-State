-- Schritt 50: Beachclub aus dem eigenen Creator-Store-Modell am Strand von Coral Key.
-- Er ersetzt den kleinen BeachClub_1, die Ostseite ragt als Steg ueber das Wasser.
-- Strandmoebel im Baufeld werden gesichert. Alte Teile -> ServerStorage.Backup_Assets50.
-- Idempotent: Neubau in workspace.Map.Assets50; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local BEACH = 85821119090283
	local CX, CZ = 2680, -802
	local BOTTOM = -29 -- Hauptdeck liegt damit knapp ueber dem Sand

	local backup = ServerStorage:FindFirstChild("Backup_Assets50") or Instance.new("Folder")
	backup.Name = "Backup_Assets50"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets50")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets50"
	root.Parent = workspace.Map

	local holder = InsertService:LoadAsset(BEACH)
	local model = holder:GetChildren()[1]
	for i, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
			or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Seat") then
			d.Disabled = true
			d.Anchored, d.CanTouch = true, false
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
		end
		if i % 3000 == 0 then
			task.wait()
		end
	end
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = cf
	model.Name = "BeachClub"
	model:PivotTo(CFrame.new(CX, BOTTOM + size.Y / 2, CZ))
	model.Parent = root
	holder:Destroy()

	-- Tiefer liegende Ebenen des Modells (Lounge, Wege) vom Sand freilegen: nur dort, wo direkt darunter ein Modellboden ist
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }
	local carved = 0
	for x = CX - size.X / 2, CX + size.X / 2, 4 do
		for z = CZ - size.Z / 2, CZ + size.Z / 2, 4 do
			local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -70, 0), rp)
			if hit and hit.Position.Y < 0.5 and hit.Position.Y > -25 then
				local top = 8
				workspace.Terrain:FillBlock(CFrame.new(x, (hit.Position.Y + top) / 2, z), Vector3.new(4, top - hit.Position.Y, 4), Enum.Material.Air)
				carved += 1
			end
		end
		task.wait()
	end

	local props = workspace.Map.Districts.CoralKey.Props
	local x0, x1, z0, z1 = CX - size.X / 2 - 2, CX + size.X / 2 + 2, CZ - size.Z / 2 - 2, CZ + size.Z / 2 + 2
	local stashed = 0
	for _, c in ipairs(props:GetChildren()) do
		if (c:IsA("Model") or c:IsA("BasePart")) and c.Name ~= "StreetLight" and #CollectionService:GetTags(c) == 0 then
			local p = c:IsA("Model") and c:GetPivot().Position or c.Position
			if c.Name == "BeachClub_1" or (p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1) then
				c:SetAttribute("OrigPath", c:GetFullName())
				c.Parent = backup
				stashed += 1
			end
		end
	end
	return string.format("Beachclub gebaut (X %d..%d, Z %d..%d), %d Strandobjekte gesichert, %d Sandfelder freigelegt", x0, x1, z0, z1, stashed, carved)
end
