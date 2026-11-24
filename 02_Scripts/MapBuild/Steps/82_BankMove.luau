-- Schritt 82: Die Bank zieht vom PD weg in den Block Grove Financial (Suedwesten). Sie liegt damit rund 600 Studs vom PD entfernt,
-- hat zwei Fluchtrichtungen und ist weit vom Juwelier entfernt. Geld und Gold werden einzelne Objekte mit eigener Interaktion.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local q = ServerStorage.Quarantine
	local backup = ServerStorage:FindFirstChild("Backup_Update8") or Instance.new("Folder")
	backup.Name = "Backup_Update8"
	backup.Parent = ServerStorage
	local OLD = CFrame.new(218, 0, -200) * CFrame.Angles(0, math.pi / 2, 0)
	local NEW = CFrame.new(-340, 0, 352)
	local FLOOR = 1.5

	local function stash(inst)
		local all = inst:GetDescendants()
		table.insert(all, inst)
		for _, d in ipairs(all) do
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
	local function posOf(c)
		if c:IsA("BasePart") then
			return c.Position
		elseif c:IsA("Model") then
			return c:GetPivot().Position
		end
	end

	local site = map.Sites.Bank
	local store = site.Store_MIAMISTATEBANK
	-- Baufeld im neuen Block freimachen (Gebaeude an den Ecken und Spielpunkte bleiben)
	if not site:GetAttribute("Moved") then
		local X0, X1, Z0, Z1 = -462, -218, 297, 545
		for _, n in ipairs({ "CityGreen", "Harbor" }) do
			for _, c in ipairs(map[n]:GetChildren()) do
				local p = posOf(c)
				if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(c)
				end
			end
		end
		for _, c in ipairs(map.StreetProps:GetChildren()) do
			if c.Name == "Palm" then
				local p = posOf(c)
				if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(c)
				end
			end
		end
		for _, c in ipairs(map.Blocks:GetChildren()) do
			if c:IsA("BasePart") and (c.Name == "Driveway" or c.Name == "DriveRamp") and math.abs(c.Position.X + 340) < 16 and c.Position.Z > 285 and c.Position.Z < 360 then
				stash(c)
			end
		end
		-- ganze Bank starr versetzen
		local T = NEW * OLD:Inverse()
		for _, d in ipairs(site:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CFrame = T * d.CFrame
			end
		end
		for _, d in ipairs(site:GetDescendants()) do
			if d:IsA("Model") and not d.PrimaryPart then
				d.WorldPivot = T * d.WorldPivot
			end
		end
		site:SetAttribute("Moved", true)
		local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
		for i = #Data.GreenMap, 1, -1 do
			local g = Data.GreenMap[i]
			if g[1] > X0 and g[1] < X1 and g[2] > Z0 and g[2] < Z1 then
				table.remove(Data.GreenMap, i)
			end
		end
		ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	end

	-- Beute: jedes Geldbuendel und jeder Goldbarren ist ein eigenes Objekt --------------------------------------------
	local gp = store.Gameplay
	local lootF = gp.BankLoot_P15
	local room = store:FindFirstChild("VaultRoom")
	for _, parent in ipairs({ lootF, room }) do
		for _, c in ipairs(parent:GetChildren()) do
			if c.Name:match("^GoldStack") or c.Name == "MoneyStacks" or c.Name:match("^ExtraCash") or c.Name:match("^Geld_") or c.Name:match("^Gold_") then
				for _, t in ipairs(CollectionService:GetTags(c)) do
					CollectionService:RemoveTag(c, t)
				end
				c:Destroy()
			end
		end
	end
	local TOP = FLOOR + 3.2
	local function visual(name, size, cf)
		local m = q[name]:Clone()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
				d:Destroy()
			end
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, true
			end
		end
		m.Name = "Visual"
		local _, s = m:GetBoundingBox()
		m:ScaleTo(m:GetScale() * size / math.max(s.X, s.Y, s.Z))
		local c, s2 = m:GetBoundingBox()
		m:PivotTo(cf * CFrame.new(0, s2.Y / 2, 0) * c:ToObjectSpace(m:GetPivot()))
		return m
	end
	local nCash, nGold = 0, 0
	local function item(kind, lx, lz, behind, yaw)
		local isGold = kind == "Gold"
		if isGold then
			nGold += 1
		else
			nCash += 1
		end
		local base = NEW * CFrame.new(lx, TOP + 0.02, lz) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		local p = Instance.new("Part")
		p.Name = (isGold and "Gold_" .. nGold) or ("Geld_" .. nCash)
		p.Size = isGold and Vector3.new(1.3, 0.9, 2.5) or Vector3.new(1.3, 0.6, 2.3)
		p.CFrame = base * CFrame.new(0, p.Size.Y / 2, 0)
		p.Anchored, p.CanCollide, p.CanTouch = true, false, false
		p.Transparency = 1
		p:SetAttribute("LootType", kind)
		p:SetAttribute("InteractType", "BankLoot")
		p:SetAttribute("InteractText", isGold and "Goldbarren aufheben" or "Geldbündel aufheben")
		p:SetAttribute("ObjectText", "Tresor")
		p:SetAttribute("HoldDuration", 0.8)
		p:SetAttribute("Range", 5)
		if behind then
			p:SetAttribute("BehindGate", true)
		end
		visual(isGold and "GoldBar_M" or "Cash_M", isGold and 2.5 or 2.3, base).Parent = p
		p.Parent = lootF
		CollectionService:AddTag(p, "BankLoot")
		CollectionService:AddTag(p, "Interactable")
	end
	-- Vor dem Gitter: je Tisch vier Buendel
	for _, sx in ipairs({ -15, 15 }) do
		for _, o in ipairs({ { -2.4, -1 }, { 2.4, -1 }, { -2.4, 1.1 }, { 2.4, 1.1 } }) do
			item("Cash", sx + o[1], 32 + o[2], false, 90)
		end
	end
	-- Hinter dem Gitter: Gold links und rechts, Bargeld am Rueckwandtisch
	for _, x in ipairs({ -17.6, -14.6, -11.6, 11.6, 14.6, 17.6 }) do
		item("Gold", x, 52, true, 0)
	end
	for i = 0, 5 do
		item("Cash", -5.5 + i * 2.2, 60, true, 0)
	end
	for _, e in ipairs({ { "JewelBox1", -8.6 }, { "JewelBox2", 8.6 } }) do
		local b = lootF:FindFirstChild(e[1])
		if b then
			b.CFrame = NEW * CFrame.new(e[2], TOP + b.Size.Y / 2 + 0.02, 52)
			b:SetAttribute("Range", 5)
			b:SetAttribute("HoldDuration", 0.8)
			b:SetAttribute("InteractText", "Schmuckkassette aufheben")
			b:SetAttribute("BehindGate", true)
		end
	end
	return string.format("Bank versetzt nach %s. %d Geldbuendel, %d Goldbarren einzeln", tostring(NEW.Position), nCash, nGold)
end
