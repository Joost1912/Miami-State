-- Schritt 79: Gepruefte Store-Modelle fuer Bank und Juwelier: runde Tresortuer, Goldbarren, Geldbuendel, Geldautomat,
-- Ringe, Ketten und Uhren. Alle Skripte werden entfernt. Die Beute-Teile mit Tags bleiben und tragen die Modelle als Kinder.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local map = workspace.Map
	local q = ServerStorage.Quarantine
	local backup = ServerStorage.Backup_Update7
	local FLOOR = 1.5

	local STRIP = { "LuaSourceContainer", "Sound", "ProximityPrompt", "ClickDetector", "Camera", "JointInstance", "WeldConstraint", "Humanoid", "Tool", "Attachment", "TouchTransmitter", "StringValue" }
	local function scrub(root)
		for _, d in ipairs(root:GetDescendants()) do
			for _, k in ipairs(STRIP) do
				if d:IsA(k) then
					d:Destroy()
					break
				end
			end
		end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch, d.CanCollide, d.CanQuery, d.CastShadow = true, false, false, false, false
			end
		end
	end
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
	-- Modell aus Einzelteilen auf Groesse bringen und mittig setzen
	local function fit(model, size, cf)
		local _, s = model:GetBoundingBox()
		model:ScaleTo(model:GetScale() * size / math.max(s.X, s.Y, s.Z))
		local c = model:GetBoundingBox()
		model:PivotTo(cf * c:ToObjectSpace(model:GetPivot()))
	end
	local function asModel(parts)
		local m = Instance.new("Model")
		m.Name = "Visual"
		for _, p in ipairs(parts) do
			p.Parent = m
		end
		return m
	end
	local function handleModel(name)
		local src = q[name]:FindFirstChild("Handle"):Clone()
		for _, c in ipairs(src:GetChildren()) do
			if not c:IsA("DataModelMesh") then
				c:Destroy()
			end
		end
		return asModel({ src })
	end
	local function ringModel()
		local c = q.Ring_A:Clone()
		scrub(c)
		c.Name = "Visual"
		return c
	end
	local function watchModel()
		local c = q.Watch_A:Clone()
		local center
		for _, d in ipairs(c:GetDescendants()) do
			if d.Name == "Face" and d:IsA("BasePart") then
				center = d.Position
				break
			end
		end
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and ((d.Position - center).Magnitude > 1.25 or d.Transparency > 0.9 or d.Name == "MainPart") then
				d:Destroy()
			end
		end
		scrub(c)
		c.Name = "Visual"
		return c
	end

	---------------------------------------------------------------------------------------------------------------------
	-- Juwelier
	---------------------------------------------------------------------------------------------------------------------
	local jewels = 0
	for _, it in ipairs(CollectionService:GetTagged("JewelItem")) do
		if it:IsDescendantOf(map) then
			for _, c in ipairs(it:GetChildren()) do
				if c:IsA("BasePart") or c:IsA("Model") then
					c:Destroy()
				end
			end
			it.Transparency = 1
			local id, v, size = it:GetAttribute("ItemId"), nil, 1.5
			if id == "LootRing" then
				v, size = ringModel(), 1.25
			elseif id == "LootEarrings" then
				v, size = ringModel(), 0.9
			elseif id == "LootNecklace" then
				v, size = handleModel("Necklace_C"), 1.9
			elseif id == "LootBracelet" then
				v, size = handleModel("Necklace_B"), 1.5
			elseif id == "LootWatch" then
				v, size = watchModel(), 1.7
			end
			if v then
				scrub(v)
				if id == "LootBracelet" then
					for _, d in ipairs(v:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Color = rgb(226, 190, 96)
						end
					end
				end
				v.Parent = it
				fit(v, size, CFrame.new(it.Position + Vector3.new(0, 0.05, 0)))
				jewels += 1
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------------
	-- Bank
	---------------------------------------------------------------------------------------------------------------------
	local store = map.Sites.Bank.Store_MIAMISTATEBANK
	local BF = CFrame.new(218, 0, -200) * CFrame.Angles(0, math.pi / 2, 0)
	local gp = store.Gameplay
	local room = store.VaultRoom
	for _, c in ipairs(room:GetChildren()) do
		if c.Name == "VaultWall" or c.Name == "VaultLintel" or c.Name == "VaultSign" or c.Name == "VaultPanelLed" then
			stash(c)
		end
	end
	local oldF = store:FindFirstChild("VaultFront")
	if oldF then
		oldF:Destroy()
	end
	local front = Instance.new("Model")
	front.Name = "VaultFront"
	local function box(name, x0, x1, y0, y1, z0, z1, color, mat)
		return Kit.part(front, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), BF * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.Metal)
	end
	local HOLE, TOPY, Z = 5.7, 13.2, 22
	local WALL, STEEL = rgb(226, 226, 222), rgb(116, 120, 126)
	box("VaultWall", -15.4, -HOLE - 0.7, FLOOR, 14.1, Z - 0.6, Z + 0.6, WALL, M.SmoothPlastic)
	box("VaultWall", HOLE + 0.7, 15.4, FLOOR, 14.1, Z - 0.6, Z + 0.6, WALL, M.SmoothPlastic)
	box("VaultLintel", -HOLE - 0.7, HOLE + 0.7, TOPY + 0.5, 14.1, Z - 0.6, Z + 0.6, WALL, M.SmoothPlastic)
	box("VaultFrame", -HOLE - 0.7, -HOLE, FLOOR, TOPY + 0.5, Z - 0.9, Z + 0.9, STEEL)
	box("VaultFrame", HOLE, HOLE + 0.7, FLOOR, TOPY + 0.5, Z - 0.9, Z + 0.9, STEEL)
	box("VaultFrame", -HOLE - 0.7, HOLE + 0.7, TOPY, TOPY + 0.5, Z - 0.9, Z + 0.9, STEEL)
	box("VaultSill", -HOLE, HOLE, FLOOR, FLOOR + 0.12, Z - 0.9, Z + 0.9, STEEL, M.DiamondPlate)
	front.Parent = store
	local sign = store.BankBuilding:FindFirstChild("TresorSign")
	if sign then
		sign.Size = Vector3.new(11, 1.3, 0.2)
		sign.CFrame = BF * CFrame.new(0, 14.75, 21.2)
	end

	-- Runde Tresortuer
	local vault = gp.BankVault_P15
	local door = vault.VaultDoor
	door:ClearAllChildren()
	local src = q.Vault_A:Clone()
	for _, d in ipairs(src:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	local disc, rest = nil, {}
	for _, d in ipairs(src:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(rest, d)
			if d:IsA("UnionOperation") and (not disc or d.Size.Magnitude > disc.Size.Magnitude) then
				disc = d
			end
		end
	end
	local axis = disc.CFrame.XVector
	local sum = Vector3.zero
	for _, d in ipairs(rest) do
		sum += d.Position
	end
	if (sum / #rest - disc.Position):Dot(axis) < 0 then
		axis = -axis
	end
	local up = disc.CFrame.YVector
	local A = CFrame.fromMatrix(disc.Position, axis, up, axis:Cross(up))
	local want = BF:VectorToWorldSpace(Vector3.new(0, 0, -1))
	local center = BF * CFrame.new(0, FLOOR + 5.85, Z + 0.1)
	local B = CFrame.fromMatrix(center.Position, want, Vector3.yAxis, want:Cross(Vector3.yAxis))
	local T = B * A:Inverse()
	for _, d in ipairs(rest) do
		d.CFrame = T * d.CFrame
	end
	local holder = Instance.new("Model")
	for _, d in ipairs(rest) do
		d.Anchored, d.CanTouch = true, false
		d.CanCollide = d == disc
		d.Parent = holder
	end
	holder:ScaleTo(11.3 / 15.3)
	-- die runde Scheibe sitzt exakt mittig in der Oeffnung
	holder:PivotTo(holder:GetPivot() + (center.Position - disc.Position))
	for _, d in ipairs(holder:GetChildren()) do
		d.Parent = door
	end
	src:Destroy()
	holder:Destroy()
	-- Stahlplatte hinter der Scheibe: schliesst die Ecken der Oeffnung und sorgt fuer die Kollision
	local slab = Instance.new("Part")
	slab.Name = "Slab"
	slab.Size = Vector3.new(HOLE * 2 - 0.1, TOPY - FLOOR - 0.1, 0.5)
	slab.CFrame = BF * CFrame.new(0, (FLOOR + TOPY) / 2, Z + 0.75)
	slab.Anchored, slab.CanCollide, slab.CanTouch = true, true, false
	slab.Color, slab.Material = rgb(70, 74, 80), M.Metal
	slab.Parent = door
	door.WorldPivot = BF * CFrame.new(0, (FLOOR + TOPY) / 2, Z)
	door:SetAttribute("HalfWidth", HOLE)
	local bomb = vault:FindFirstChild("BombSpot")
	if bomb then
		bomb.CFrame = BF * CFrame.new(3.4, 5.2, Z - 1.5) * CFrame.Angles(0, math.pi, 0)
		bomb.Transparency = 1
		bomb:SetAttribute("Range", 8)
	end

	-- Beute mit echten Modellen
	local function dress(p, name, size, n, stepX, stepZ)
		for _, c in ipairs(p:GetChildren()) do
			if c:IsA("BasePart") or c:IsA("Model") then
				c:Destroy()
			end
		end
		p.Transparency = 1
		local base = p.Position
		for i = 1, n do
			local m = q[name]:Clone()
			scrub(m)
			m.Name = "Stack"
			m.Parent = p
			local row, layer = (i - 1) % 3, math.floor((i - 1) / 3)
			local off = Vector3.new((row - 1) * stepX, -p.Size.Y / 2 + size * 0.2 + layer * size * 0.32, stepZ * (layer % 2))
			fit(m, size, BF * CFrame.new(BF:PointToObjectSpace(base + Vector3.new(0, off.Y, 0)) + Vector3.new(off.X, 0, off.Z)))
		end
	end
	local loot = 0
	for _, p in ipairs(CollectionService:GetTagged("BankLoot")) do
		if p:IsDescendantOf(store) then
			local kind = p:GetAttribute("LootType")
			if kind == "Gold" then
				dress(p, "GoldBar_M", 2.6, 5, 1.7, 0)
				loot += 1
			elseif kind == "Cash" then
				dress(p, "Cash_M", 2.4, 6, 1.4, 0)
				loot += 1
			end
		end
	end

	-- Geldautomat
	local atm = gp.ATM
	for _, c in ipairs(atm:GetChildren()) do
		if c:IsA("Model") then
			c:Destroy()
		end
	end
	atm.Transparency = 1
	local am = q.ATM_M:Clone()
	scrub(am)
	local screen, base = am:FindFirstChild("Screen", true), am:FindFirstChild("Base", true)
	local fd = (screen.Position - base.Position) * Vector3.new(1, 0, 1)
	if fd.Magnitude < 0.05 then
		fd = screen.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	fd = fd.Unit
	local ac = am:GetBoundingBox()
	local targetDir = BF:VectorToWorldSpace(Vector3.new(0, 0, -1))
	local yaw = math.atan2(targetDir.X, targetDir.Z) - math.atan2(fd.X, fd.Z)
	local _, as = am:GetBoundingBox()
	am:PivotTo(CFrame.new(BF:PointToWorldSpace(Vector3.new(44, FLOOR + as.Y / 2, -41.6))) * CFrame.Angles(0, yaw, 0) * CFrame.new(ac.Position):ToObjectSpace(am:GetPivot()))
	am.Name = "ATMModel"
	am.Parent = atm
	return string.format("Juwelier: %d Stuecke mit Modellen. Bank: Tresortuer, %d Beutestapel, Geldautomat", jewels, loot)
end
