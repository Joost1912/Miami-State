-- Schritt 72: Die selbst gebaute Bruecke wird durch das gepruefte Brueckenmodell "Road bridge" (CityAssets.Props.BridgeSpan2,
-- ohne Skripte) ersetzt. Das Modell wird auf Laenge und Strassenbreite angepasst und flacher gestellt, damit Autos sie gut
-- befahren. Pfeiler aus den Teilen des Modells stehen in regelmaessigen Abstaenden im Wasser, dazu Laternen und glatte Anschluesse.
return function(Kit)
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local map = workspace.Map
	local sb = map.SouthBeach
	local DROP = { BridgeDeck = 1, BridgeBelly = 1, BridgeCurb = 1, BridgeRail = 1, BridgeLight = 1, LaneLine = 1, CenterLine = 1, BridgePier = 1, PierCap = 1, Pylon = 1, PylonBeam = 1, PylonNeon = 1, Cable = 1 }
	for _, c in ipairs(sb:GetChildren()) do
		if DROP[c.Name] then
			c:Destroy()
		elseif c.Name == "StreetLight" and c:IsA("Model") then
			local p = c:GetPivot().Position
			if p.X > 860 and p.X < 1410 and math.abs(p.Z) < 30 then
				c:Destroy()
			end
		end
	end
	local old = map:FindFirstChild("MainBridge")
	if old then
		old:Destroy()
	end

	local tpl = ServerStorage.CityAssets.Props.BridgeSpan2:Clone()
	local cf, size = tpl:GetBoundingBox()
	local X0, X1, W = 792, 1430, 48
	local kx, ky, kz = (X1 - X0) / size.X, 0.62, W / size.Z
	local function scaled(v)
		return Vector3.new(v.X * kx, v.Y * ky, v.Z * kz)
	end
	local shaft, cap
	local pillars = {}
	local place, roads, rest = {}, {}, {}
	for _, p in ipairs(tpl:GetDescendants()) do
		if p:IsA("BasePart") then
			if p.Name == "Part" and p.Material == Enum.Material.Plastic then
				table.insert(pillars, p)
				if p.Size.X > 10 then
					shaft = p
				elseif p.Size.Y > 15 then
					cap = p
				end
			elseif p.Name == "Road" then
				local L = cf:ToObjectSpace(p.CFrame)
				local ax, az = scaled(L.XVector), scaled(L.ZVector)
				local nx, nz = ax.Unit, az.Unit
				local ny = nz:Cross(nx).Unit
				if ny:Dot(L.YVector) < 0 then
					ny = -ny
				end
				local new = CFrame.fromMatrix(scaled(L.Position), nx, ny, nz)
				local sz = Vector3.new(p.Size.X * ax.Magnitude, p.Size.Y, p.Size.Z * az.Magnitude)
				table.insert(roads, { L = L, New = new, F = ax.Magnitude, HalfX = p.Size.X / 2, Top = p.Size.Y / 2, Size = sz })
				table.insert(place, { p, new, sz })
			else
				table.insert(rest, p)
			end
		end
	end
	-- Markierungen und Bordsteine behalten ihren Abstand zur Fahrbahn
	for _, p in ipairs(rest) do
		local L = cf:ToObjectSpace(p.CFrame)
		for _, r in ipairs(roads) do
			local q = r.L:PointToObjectSpace(L.Position)
			if math.abs(q.X) <= r.HalfX + 1 and math.abs(q.Y) < 3 then
				local rot = r.New.Rotation * r.L.Rotation:ToObjectSpace(L.Rotation)
				local new = r.New * CFrame.new(q.X * r.F, q.Y, q.Z * kz) * r.New.Rotation:ToObjectSpace(rot)
				table.insert(place, { p, new, Vector3.new(p.Size.X * r.F, p.Size.Y, p.Size.Z * kz) })
				break
			end
		end
	end
	-- Betonleitwand: haelt Fahrzeuge auf der Bruecke
	for _, r in ipairs(roads) do
		for _, s in ipairs({ -1, 1 }) do
			local q = Instance.new("Part")
			q.Name = "GuardWall"
			q.Size = Vector3.new(r.Size.X + 1, 3.4, 1.2)
			q.Color, q.Material = rgb(206, 206, 202), Enum.Material.Concrete
			q.Anchored, q.CanTouch = true, false
			q.Parent = tpl
			table.insert(place, { q, r.New * CFrame.new(0, r.Top + 1.7, s * (W / 2 - 0.6)), q.Size })
		end
	end
	local base = CFrame.new((X0 + X1) / 2, 0, 0)
	for _, e in ipairs(place) do
		e[1].Size = e[3]
		e[1].CFrame = base * e[2]
		e[1].Anchored, e[1].CanTouch = true, false
	end
	shaft.Parent, cap.Parent = nil, nil
	for _, p in ipairs(pillars) do
		if p ~= shaft and p ~= cap then
			p:Destroy()
		end
	end
	tpl.Name = "MainBridge"
	tpl.WorldPivot = CFrame.new((X0 + X1) / 2, 1, 0)
	tpl.Parent = map

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { tpl }
	-- Fahrbahnende exakt auf Strassenhoehe
	local endHit = workspace:Raycast(Vector3.new(X0 + 2, 90, 8), Vector3.new(0, -180, 0), rp)
	local dy = 0.86 - endHit.Position.Y
	for _, e in ipairs(place) do
		e[1].CFrame += Vector3.new(0, dy, 0)
	end

	local asphalt = rgb(54, 56, 62)
	for _, e in ipairs({ { X0 - 4, -1 }, { X1 + 4, 1 } }) do
		local c = Vector3.new(e[1], (0.2 + 0.86) / 2, 0)
		Kit.wedge(tpl, "BridgeJoin", Vector3.new(W, 0.66, 8), CFrame.lookAt(c, c + Vector3.new(e[2], 0, 0)), asphalt, Enum.Material.Asphalt)
	end

	-- Pfeiler im Wasser
	local UP = CFrame.Angles(0, 0, math.rad(90))
	local piers = 0
	for x = 960, 1270, 62 do
		local hit = workspace:Raycast(Vector3.new(x, 90, 0), Vector3.new(0, -180, 0), rp)
		if hit then
			local top = hit.Position.Y - 1.8
			local bottom = -14
			for _, s in ipairs({ -13, 13 }) do
				local q = shaft:Clone()
				q.Size = Vector3.new(top - bottom, 6.5, 6.5)
				q.CFrame = CFrame.new(x, (top + bottom) / 2, s) * UP
				q.Parent = tpl
				for _, y in ipairs({ top - 0.4, 0.3 }) do
					local d = cap:Clone()
					d.Size = Vector3.new(0.8, 10, 10)
					d.CFrame = CFrame.new(x, y, s) * UP
					d.Parent = tpl
				end
				piers += 1
			end
			local beam = shaft:Clone()
			beam.Shape = Enum.PartType.Block
			beam.Size = Vector3.new(6, 1.6, W - 6)
			beam.CFrame = CFrame.new(x, top - 0.2, 0)
			beam.Parent = tpl
		end
	end

	-- Laternen
	local lampT
	for _, c in ipairs(map.StreetProps:GetChildren()) do
		if c.Name == "StreetLight" and c:GetAttribute("Upright") then
			lampT = c
			break
		end
	end
	local head = lampT:FindFirstChild("Lamp", true).Position - lampT:GetPivot().Position
	local armYaw = math.atan2(head.X, head.Z)
	local lamps = 0
	for x = X0 + 50, X1 - 40, 72 do
		for _, s in ipairs({ -1, 1 }) do
			local z = s * (W / 2 - 2.6)
			local hit = workspace:Raycast(Vector3.new(x, 90, z), Vector3.new(0, -180, 0), rp)
			if hit then
				local m = lampT:Clone()
				m:PivotTo(CFrame.new(x, hit.Position.Y, z) * CFrame.Angles(0, math.atan2(0, -s) - armYaw, 0) * lampT:GetPivot().Rotation)
				m.Parent = tpl
				lamps += 1
			end
		end
	end
	shaft:Destroy()
	cap:Destroy()
	local profile = {}
	for x = X0 + 2, X1 - 2, 79 do
		local h = workspace:Raycast(Vector3.new(x, 90, 8), Vector3.new(0, -180, 0), rp)
		profile[#profile + 1] = h and string.format("%d:%.1f", x, h.Position.Y) or (x .. ":-")
	end
	return string.format("Bruecke eingebaut: %d Pfeiler, %d Laternen. Profil %s", piers, lamps, table.concat(profile, " "))
end
