-- Schritt 71: Port Meridian neu als umzaeunter Industriehafen mit den eigenen Container-Modellen: geordnete Containerbloecke,
-- Rangierspuren, Zaeune, kontrollierte Tore, Flutlicht, Warnschilder. Die Tankstelle am Hafen zieht nach South Beach,
-- an ihrem Platz entsteht eine Logistikhalle. Kai, Kraene, Schiff, Depot-Terminals und Marina bleiben. Neubau: Map.PortTerminal.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local rng = Random.new(7100)
	local map = workspace.Map
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local assets = ServerStorage.CityAssets
	local templates = assets.Containers:GetChildren()
	local backup = ServerStorage.Backup_Rework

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
	local harbor = map.Harbor
	local REMOVE = { Stack = 1, QuayStack = 1, QuayLane = 1, QuayGate = 1, YardCrane = 1 }
	for _, c in ipairs(harbor:GetChildren()) do
		if REMOVE[c.Name] then
			c:Destroy()
		end
	end
	local old = map:FindFirstChild("PortTerminal")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "PortTerminal"
	local function P(name, size, cf, color, mat, o)
		return Kit.part(root, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function flat(name, x0, x1, z0, z1, top, h, color, mat, o)
		return P(name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end

	-- Tankstelle nach South Beach ----------------------------------------------------------------------------------------
	local function translate(inst, d)
		if inst:IsA("Model") then
			inst:PivotTo(inst:GetPivot() + d)
		elseif inst:IsA("BasePart") then
			inst.CFrame += d
			for _, c in ipairs(inst:GetChildren()) do
				if c:IsA("BasePart") or c:IsA("Model") or c:IsA("Folder") then
					translate(c, d)
				end
			end
		else
			for _, c in ipairs(inst:GetChildren()) do
				translate(c, d)
			end
		end
	end
	local gas = map.Sites:FindFirstChild("Tankstelle2")
	local sb = map.SouthBeach
	if gas and not gas:GetAttribute("MovedBeach") then
		for _, c in ipairs(sb:GetChildren()) do
			local p = c:IsA("BasePart") and c.Position or (c:IsA("Model") and c:GetPivot().Position)
			if p and p.X > 1458 and p.X < 1682 and p.Z > 196 and p.Z < 344 and (c.Name == "ParkLawn" or c.Name == "ParkPath" or c.Name == "Palm") then
				c:Destroy()
			end
		end
		for i = #Data.GreenMap, 1, -1 do
			local g = Data.GreenMap[i]
			if g[1] > 1458 and g[1] < 1682 and g[2] > 196 and g[2] < 344 then
				table.remove(Data.GreenMap, i)
			end
		end
		translate(gas, Vector3.new(1266, 0, -430))
		gas:SetAttribute("MovedBeach", true)
		for _, f in ipairs({ map.Blocks, map.Roads }) do
			for _, c in ipairs(f:GetChildren()) do
				if c:IsA("BasePart") and math.abs(c.Position.X - 305) < 2 and c.Position.Z > 770 and c.Position.Z < 830 and (c.Name == "Driveway" or c.Name == "DriveRamp") then
					stash(c)
				end
			end
		end
		for i = #Data.Lots, 1, -1 do
			local l = Data.Lots[i]
			if math.abs(l[1] - 305) < 2 and l[2] > 770 and l[2] < 830 then
				table.remove(Data.Lots, i)
			end
		end
		for _, n in ipairs({ "CityGreen" }) do
			for _, c in ipairs(map[n]:GetChildren()) do
				local p = c:IsA("BasePart") and c.Position or (c:IsA("Model") and c:GetPivot().Position)
				if p and p.X > 170 and p.X < 440 and p.Z > 590 and p.Z < 815 then
					c:Destroy()
				end
			end
		end
		for i = #Data.GreenMap, 1, -1 do
			local g = Data.GreenMap[i]
			if g[1] > 170 and g[1] < 440 and g[2] > 590 and g[2] < 815 then
				table.remove(Data.GreenMap, i)
			end
		end
		table.insert(Data.Buildings, { 304, 680, 210, 110, 0, 34 })
	end
	-- Zufahrten der Tankstelle auf der Insel
	for _, e in ipairs({ { 347, 1 }, { 193, -1 } }) do
		local z, out = e[1], e[2]
		flat("GasDrive", 1553, 1587, math.min(z, z - out * 22), math.max(z, z - out * 22), G + 0.05, 0.2, rgb(70, 72, 78), M.Asphalt)
		local h = G + 0.04 - 0.2
		local c = Vector3.new(1570, 0.2 + h / 2, z + out * 2)
		Kit.wedge(root, "GasRamp", Vector3.new(34, h, 4), CFrame.lookAt(c, c + Vector3.new(0, 0, out)), rgb(54, 56, 62), M.Asphalt)
	end
	Kit.warehouse(root, "LogisticsHall", Vector3.new(304, G, 680), 210, 110, 34, { rot = 0 })
	flat("HallApron", 170, 438, 736, 815, G + 0.05, 0.2, rgb(92, 94, 98), M.Concrete)
	for x = 186, 420, 16 do
		P("TruckBay", Vector3.new(0.4, 0.03, 34), CFrame.new(x, G + 0.07, 790), rgb(236, 236, 230), M.SmoothPlastic, DECOR)
	end
	local c = Vector3.new(304, 0.2 + (G - 0.16) / 2, 827)
	flat("HallDrive", 288, 320, 812, 825, G + 0.06, 0.2, rgb(70, 72, 78), M.Asphalt)
	Kit.wedge(root, "HallRamp", Vector3.new(32, G - 0.16, 4), CFrame.lookAt(c, c + Vector3.zAxis), rgb(54, 56, 62), M.Asphalt)

	-- Container ------------------------------------------------------------------------------------------------------
	local count = 0
	local last
	local function container(x, y, z, rot)
		local t
		repeat
			t = templates[rng:NextInteger(1, #templates)]
		until t ~= last or #templates < 2
		last = t
		local n = t:Clone()
		n.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, rot, 0)
		n.CanCollide = true
		n.Parent = root
		count += 1
	end
	local function stackBlock(x0, z0, nx, nz, maxT)
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local edge = i == 0 or i == nx - 1 or j == 0 or j == nz - 1
				local tiers = math.clamp(rng:NextInteger(1, maxT) - (edge and rng:NextInteger(0, 1) or 0), 1, maxT)
				for t = 1, tiers do
					container(x0 + (i + 0.5) * 27, G + 5.05 + (t - 1) * 10, z0 + (j + 0.5) * 11, math.pi / 2)
				end
			end
		end
		task.wait()
	end
	-- Lagerflaechen in den Depot-Bloecken
	local markers = {}
	for _, tag in ipairs({ "Interactable", "VehicleParkSpot", "WorkVehiclePad", "TruckDrop", "ConstructionPoint", "ParkedCar", "GarageEntrance", "LottStation" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) then
				local p = x:IsA("BasePart") and x.Position or (x:IsA("Model") and x:GetPivot().Position)
				if p and p.Y < 300 and p.Z > 560 then
					table.insert(markers, p)
				end
			end
		end
	end
	local function clear(x0, x1, z0, z1)
		for _, p in ipairs(markers) do
			if p.X > x0 - 9 and p.X < x1 + 9 and p.Z > z0 - 9 and p.Z < z1 + 9 then
				return false
			end
		end
		return true
	end
	local yards = HttpService:JSONDecode(ServerStorage:GetAttribute("HarborYards") or "[]")
	for _, y in ipairs(yards) do
		local doorZ = y.Z - y.D / 2 - 4
		local z0 = doorZ + 34
		local cols = 3
		local bw = cols * 27
		for x = y.X - y.W / 2 + 6, y.X + y.W / 2 - bw - 4, bw + 18 do
			if clear(x, x + bw, z0, z0 + 33) and not (x < y.X + 28 and x + bw > y.X - 28 and z0 < doorZ + 32) then
				stackBlock(x, z0, cols, 3, 3)
			end
		end
	end
	-- Kai: fuenf Bloecke mit Querachsen fuer Lkw
	for b = 0, 4 do
		stackBlock(-1040 + b * 219, 904, 7, 4, 4)
	end
	flat("QuayLane", -1058, 322, 873, 899, G + 0.03, 0.1, rgb(66, 68, 74), M.Asphalt, DECOR)
	for x = -1050, 310, 16 do
		P("LaneDash", Vector3.new(8, 0.03, 0.35), CFrame.new(x, G + 0.09, 886), rgb(236, 190, 60), M.SmoothPlastic, DECOR)
	end
	for x = 70, 310, 15 do
		P("TruckBay", Vector3.new(0.4, 0.03, 40), CFrame.new(x, G + 0.05, 925), rgb(236, 236, 230), M.SmoothPlastic, DECOR)
	end

	-- Zaeune ----------------------------------------------------------------------------------------------------------
	local panelT = assets.Props.FencePanel
	local FH = 11.7
	local function fence(x0, z0, x1, z1)
		local a, b = Vector3.new(x0, G + FH / 2, z0), Vector3.new(x1, G + FH / 2, z1)
		local len = (b - a).Magnitude
		if len < 3 then
			return
		end
		local dir = (b - a).Unit
		local f = panelT:Clone()
		f.Name = "SecurityFence"
		f.Size = Vector3.new(len, FH, f.Size.Z)
		f.CFrame = CFrame.fromMatrix((a + b) / 2, dir, Vector3.yAxis, dir:Cross(Vector3.yAxis))
		f.Anchored, f.CanCollide, f.CanTouch, f.CastShadow = true, true, false, false
		f.Parent = root
		local n = math.max(1, math.floor(len / 22))
		for i = 0, n do
			local p = a + dir * (len * i / n)
			P("FencePost", Vector3.new(0.5, FH + 1.4, 0.5), CFrame.new(p.X, G + (FH + 1.4) / 2, p.Z), rgb(120, 124, 130), M.Metal, DECOR)
		end
		P("FenceRail", Vector3.new(len, 0.2, 0.2), CFrame.fromMatrix(Vector3.new((x0 + x1) / 2, G + FH + 0.5, (z0 + z1) / 2), dir, Vector3.yAxis, dir:Cross(Vector3.yAxis)), rgb(120, 124, 130), M.Metal, DECOR)
	end
	local function sign(x, z, faceZ, title, sub, color)
		P("SignPost", Vector3.new(0.4, 8, 0.4), CFrame.new(x, G + 4, z), rgb(120, 124, 130), M.Metal, DECOR)
		local s = P("WarningSign", Vector3.new(8, 4.4, 0.15), CFrame.lookAlong(Vector3.new(x, G + 7, z), Vector3.new(0, 0, faceZ)), Color3.new(1, 1, 1), M.SmoothPlastic, DECOR)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 34
		g.MaxDistance = 110
		g.LightInfluence = 0.5
		g.Parent = s
		local h = Instance.new("TextLabel")
		h.Size = UDim2.fromScale(1, 0.42)
		h.BorderSizePixel = 0
		h.BackgroundColor3 = color
		h.Font = Enum.Font.GothamBlack
		h.TextScaled = true
		h.TextColor3 = Color3.new(1, 1, 1)
		h.Text = title
		h.Parent = g
		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromScale(0.04, 0.47)
		t.Size = UDim2.fromScale(0.92, 0.48)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = rgb(24, 26, 30)
		t.Text = sub
		t.Parent = g
	end
	local RED, ORANGE = rgb(196, 34, 40), rgb(226, 120, 24)
	local function gate(x, z, half)
		for _, s in ipairs({ -1, 1 }) do
			P("GatePost", Vector3.new(2, 15, 2), CFrame.new(x + s * half, G + 7.5, z), rgb(236, 190, 60), M.Metal)
		end
		P("GateBeam", Vector3.new(half * 2 + 2, 1.6, 1.6), CFrame.new(x, G + 15.4, z), rgb(236, 190, 60), M.Metal)
		local t = P("GateName", Vector3.new(half * 1.6, 2.6, 0.2), CFrame.lookAlong(Vector3.new(x, G + 15.4, z - 0.95), -Vector3.zAxis), rgb(24, 40, 60), M.SmoothPlastic, DECOR)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.MaxDistance = 220
		g.LightInfluence = 0.3
		g.Parent = t
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Text = "PORT MERIDIAN TERMINAL"
		l.Parent = g
		-- Waerterhaus und geoeffnete Schranke
		local bx = x + half + 7
		P("GuardBooth", Vector3.new(9, 9, 9), CFrame.new(bx, G + 4.5, z + 1), rgb(228, 230, 230), M.Concrete)
		P("GuardRoof", Vector3.new(11, 0.7, 11), CFrame.new(bx, G + 9.3, z + 1), rgb(60, 68, 78), M.Metal)
		P("GuardWindow", Vector3.new(6.5, 3.6, 0.2), CFrame.new(bx, G + 5.6, z - 3.55), rgb(70, 108, 126), M.Glass, DECOR)
		P("BarrierBase", Vector3.new(1.6, 3.6, 1.6), CFrame.new(x + half - 2, G + 1.8, z - 2), rgb(236, 190, 60), M.Metal)
		for i = 0, 3 do
			P("BarrierArm", Vector3.new(0.45, 3.4, 0.3), CFrame.new(x + half - 2, G + 5.5 + i * 3.4, z - 2), i % 2 == 0 and RED or Color3.new(1, 1, 1), M.SmoothPlastic, DECOR)
		end
		sign(x - half - 6, z - 2, -1, "RESTRICTED AREA", "Authorized personnel only", RED)
		sign(x + half + 16, z - 2, -1, "CAUTION", "Heavy trucks turning", ORANGE)
	end
	-- Kai-Zaun mit drei Toren an der Hafenstrasse
	local QZ, GW = 871, 18
	local gates = { -640, -330, 30 }
	local cur = -1064
	for _, g in ipairs(gates) do
		fence(cur, QZ, g - GW, QZ)
		gate(g, QZ, GW)
		cur = g + GW + 12
	end
	fence(cur, QZ, 329, QZ)
	fence(-1064, QZ, -1064, 998)
	fence(329, QZ, 329, 998)
	-- Depot-Bloecke einzaeunen; Zufahrt von der Hafenstrasse
	local XS, ZS, HX, HZ = Data.XS, Data.ZS, Data.HX, Data.HZ
	for c = 1, 4 do
		local x0, x1 = XS[c] + HX[c] + 12, XS[c + 1] - HX[c + 1] - 12
		local z0, z1 = ZS[6] + HZ[6] + 12, ZS[7] - HZ[7] - 12
		local gx = (x0 + x1) / 2
		fence(x0, z0, x1, z0)
		fence(x0, z0, x0, z1)
		fence(x1, z0, x1, z1)
		fence(x0, z1, gx - GW, z1)
		gate(gx, z1, GW)
		fence(gx + GW + 12, z1, x1, z1)
	end
	-- Flutlichtmasten
	local function mast(x, z)
		P("MastPole", Vector3.new(1.2, 46, 1.2), CFrame.new(x, G + 23, z), rgb(130, 134, 140), M.Metal)
		P("MastFrame", Vector3.new(11, 0.6, 2), CFrame.new(x, G + 46, z), rgb(70, 74, 80), M.Metal, DECOR)
		local l = P("Lamp", Vector3.new(9.5, 0.5, 1.6), CFrame.new(x, G + 45.5, z), rgb(255, 240, 210), M.SmoothPlastic, DECOR)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Enabled = 60, 1.6, rgb(255, 240, 214), false, false
		pl.Parent = l
		CollectionService:AddTag(l, "StreetLamp")
	end
	for x = -1000, 300, 165 do
		mast(x, 899)
	end
	for _, y in ipairs(yards) do
		mast(y.X - y.W / 2 + 4, y.Z + 42)
		mast(y.X + y.W / 2 - 4, y.Z + 42)
	end
	root.Parent = map
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	return string.format("Hafen neu: %d Container, Tankstelle nach South Beach versetzt", count)
end
