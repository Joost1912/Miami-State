-- Schritt 48: Staatsgefaengnis auf einer eigenen Insel in der Bucht noerdlich von Sawgrass, mit Bruecke zum Festland.
-- Aus dem Modell entfallen Skripte, Spawnpunkte, Schadens- und Trefferzonen sowie alle Bedienhinweise.
-- Die Haftlogik bleibt in JusticeService: die Marker (Tag JailCell) liegen jetzt im Zellenblock, die Entlassung am Tor.
-- Die alten Zellen in der Wache bleiben als Gewahrsam stehen, ihr Tag steht im Attribut OrigTag.
-- Idempotent: Neubau in workspace.Map.Assets48.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local PRISON = 13820453861
	local CX, CZ = -1390, -2600
	local GROUND = 2 -- Hoehe des Gefaengnisgelaendes
	local GROUND_REL = 53 -- Gelaende relativ zur Modellunterkante
	local ROT = CFrame.Angles(0, math.rad(-90), 0) -- Tor (+X im Modell) zeigt zum Festland (+Z)
	local GATE_X = CX - 110

	local root = workspace.Map:FindFirstChild("Assets48")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets48"
	root.Parent = workspace.Map

	local holder = InsertService:LoadAsset(PRISON)
	local model = holder:GetChildren()[1]
	local cf0 = model:GetBoundingBox()
	model.WorldPivot = cf0
	model:PivotTo(CFrame.new())
	local _, size = model:GetBoundingBox()

	local cellSpots = {}
	local REMOVE = { damagePart = true, hitbox = true, spawnbrick = true, Cells = true, NegativePart = true }
	for i, d in ipairs(holder:GetDescendants()) do
		if d.Parent then
			if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
				or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
				d:Destroy()
			elseif d:IsA("SpawnLocation") then
				if d.Name == "Cells" then
					table.insert(cellSpots, d.Position)
				end
				if d.Transparency >= 0.95 then
					d:Destroy()
				else
					local p = Instance.new("Part")
					p.Name = "SpawnFloor"
					p.Size, p.CFrame, p.Color, p.Material = d.Size, d.CFrame, d.Color, d.Material
					p.Anchored, p.CanCollide, p.CanTouch = true, d.CanCollide, false
					p.Parent = d.Parent
					d:Destroy()
				end
			elseif d:IsA("BasePart") and REMOVE[d.Name] then
				if d.Name == "Cells" then
					table.insert(cellSpots, d.Position)
				end
				d:Destroy()
			elseif d:IsA("Seat") then
				d.Disabled = true
				d.Anchored, d.CanTouch = true, false
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanTouch = true, false
			elseif d:IsA("TextLabel") then
				local t = d.Text:lower()
				if t:find("press %[") or t:find("coming soon") or t == "nope" or t:find("goes into") then
					d.Text = ""
				end
			end
		end
		if i % 3000 == 0 then
			task.wait()
		end
	end

	local bottom = GROUND - GROUND_REL
	local pivot = CFrame.new(CX, bottom + size.Y / 2, CZ) * ROT
	model.Name = "StatePrison"
	model:PivotTo(pivot)
	model.Parent = root
	holder:Destroy()
	task.wait()

	-- Zellenmarker -------------------------------------------------------------------------------------------------
	for _, c in ipairs(CollectionService:GetTagged("JailCell")) do
		c:SetAttribute("OrigTag", "JailCell")
		CollectionService:RemoveTag(c, "JailCell")
	end
	local markers = Instance.new("Folder")
	markers.Name = "PrisonCells"
	markers.Parent = root
	table.sort(cellSpots, function(a, b)
		return a.Z == b.Z and a.X < b.X or a.Z < b.Z
	end)
	for i, s in ipairs(cellSpots) do
		local w = pivot:PointToWorldSpace(s)
		local p = Instance.new("Part")
		p.Name = "PrisonCell_" .. i
		p.Size = Vector3.new(2, 0.2, 2)
		p.Transparency = 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		-- Der Server setzt Haeftlinge 1 Stud ueber den Marker: Marker liegt daher 2.2 ueber dem Hallenboden
		p.CFrame = CFrame.new(w.X, 4.6 + 2.2, w.Z)
		p:SetAttribute("Cell", i)
		CollectionService:AddTag(p, "JailCell")
		p.Parent = markers
	end
	-- Einziger Ausgang des Zellenblocks: verschlossenes Gitter
	local gate = Instance.new("Model")
	gate.Name = "CellBlockGate"
	local blocker = Instance.new("Part")
	blocker.Name = "GateBlocker"
	blocker.Size = Vector3.new(1, 18, 26)
	blocker.CFrame = CFrame.new(-1314, 4.6 + 9, -2672)
	blocker.Transparency = 1
	blocker.Anchored, blocker.CanCollide, blocker.CanTouch = true, true, false
	blocker.Parent = gate
	for z = -2684, -2660, 1.2 do
		local bar = Instance.new("Part")
		bar.Name = "GateBar"
		bar.Size = Vector3.new(0.3, 18, 0.3)
		bar.CFrame = CFrame.new(-1314, 4.6 + 9, z)
		bar.Color = Color3.fromRGB(70, 74, 80)
		bar.Material = Enum.Material.Metal
		bar.Anchored, bar.CanCollide, bar.CanQuery, bar.CanTouch, bar.CastShadow = true, false, false, false, false
		bar.Parent = gate
	end
	gate.Parent = root

	-- Bruecke vom Festland zum Tor -----------------------------------------------------------------------------------
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { root }
	rp.IgnoreWater = false
	local endZ, endY = -2040, 1
	for z = -2190, -1960, 4 do
		local hit = workspace:Raycast(Vector3.new(GATE_X, 60, z), Vector3.new(0, -90, 0), rp)
		if hit and hit.Instance ~= workspace.Terrain then
			endZ, endY = z + 4, hit.Position.Y
			break
		end
	end
	local startZ = CZ + size.X / 2 - 4
	local a, b = Vector3.new(GATE_X, GROUND - 0.5, startZ), Vector3.new(GATE_X, endY - 0.5, endZ)
	local length = (b - a).Magnitude
	local deckCF = CFrame.lookAt((a + b) / 2, b)
	local function piece(name, s, cf, color, mat)
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.CFrame, p.Color, p.Material = s, cf, color, mat
		p.Anchored, p.CanTouch = true, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = root
		return p
	end
	piece("BridgeDeck", Vector3.new(34, 1, length), deckCF, Color3.fromRGB(62, 64, 70), Enum.Material.Asphalt)
	for _, side in ipairs({ -1, 1 }) do
		piece("BridgeCurb", Vector3.new(2, 1.2, length), deckCF * CFrame.new(side * 16, 1, 0), Color3.fromRGB(190, 190, 186), Enum.Material.Concrete)
		piece("BridgeRail", Vector3.new(0.6, 3, length), deckCF * CFrame.new(side * 16.7, 2.9, 0), Color3.fromRGB(120, 124, 130), Enum.Material.Metal)
	end
	for t = 0.2, 0.81, 0.3 do
		local p = a:Lerp(b, t)
		for _, side in ipairs({ -1, 1 }) do
			piece("BridgePier", Vector3.new(5, 34, 5), CFrame.new(p.X + side * 13, p.Y - 17.5, p.Z), Color3.fromRGB(150, 150, 148), Enum.Material.Concrete)
		end
	end

	local release = CollectionService:GetTagged("JailRelease")[1]
	if release then
		if not release:GetAttribute("OrigPos") then
			release:SetAttribute("OrigPos", release.Position)
		end
		release.Position = Vector3.new(GATE_X, GROUND + 1.5, startZ + 14)
	end
	return string.format("Gefaengnis gebaut, %d Zellenplaetze, Bruecke %d Studs (Z %d bis %d)", #cellSpots, length, startZ, endZ)
end
