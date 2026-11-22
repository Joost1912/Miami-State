-- Schritt 70: Fahrbahnmarkierungen komplett neu und einheitlich, amerikanische Ampelmasten (Modell aus ServerStorage.CityAssets).
-- Pro Kreuzungsarm: Zebrastreifen, Haltelinie auf der rechten Fahrbahnseite, danach Doppellinie bzw. Mittelinsel.
-- Die alten Markierungen werden ersetzt, die Ampeln behalten Position und Fahrtrichtung. Neubau: workspace.Map.RoadMarkings.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local WHITE, YELLOW, CURB = rgb(236, 236, 230), rgb(232, 182, 48), rgb(150, 150, 146)
	local map = workspace.Map
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local Y = 0.215

	for _, c in ipairs(map.Roads:GetChildren()) do
		if c.Name == "Marking" or c.Name == "StopLine" or c.Name == "Crosswalk" or c.Name == "Median" or c.Name == "MedianGrass" then
			c:Destroy()
		end
	end
	local sb = map:FindFirstChild("SouthBeach")
	if sb then
		for _, c in ipairs(sb:GetChildren()) do
			if c.Name == "Dash" then
				c:Destroy()
			end
		end
	end
	local old = map:FindFirstChild("RoadMarkings")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "RoadMarkings"
	local function mark(name, x0, x1, z0, z1, color)
		Kit.part(root, name, Vector3.new(x1 - x0, 0.03, z1 - z0), CFrame.new((x0 + x1) / 2, Y, (z0 + z1) / 2), color or WHITE, M.SmoothPlastic, DECOR)
	end

	local CW0, CW1, STOP, LINES = 9, 16, 18.6, 21
	-- Ein Strassenstueck zwischen zwei Kreuzungen. along(s, u): s entlang, u quer -> x, z
	local function segment(vertical, c, a, b, half, blvd)
		local function rect(name, s0, s1, u0, u1, color)
			if vertical then
				mark(name, c + u0, c + u1, s0, s1, color)
			else
				mark(name, s0, s1, c + u0, c + u1, color)
			end
		end
		-- Zebrastreifen an beiden Enden
		local n = math.floor((2 * half - 2) / 4.4)
		local step = (2 * half - 2) / n
		for i = 0, n - 1 do
			local u = -half + 1 + (i + 0.5) * step
			rect("Crosswalk", a + CW0, a + CW1, u - 1.15, u + 1.15)
			rect("Crosswalk", b - CW1, b - CW0, u - 1.15, u + 1.15)
		end
		-- Haltelinien: Rechtsverkehr
		if vertical then
			rect("StopLine", b - STOP - 0.6, b - STOP + 0.6, -half + 0.8, -0.4) -- faehrt nach +Z auf die Kreuzung bei b
			rect("StopLine", a + STOP - 0.6, a + STOP + 0.6, 0.4, half - 0.8) -- faehrt nach -Z auf die Kreuzung bei a
		else
			rect("StopLine", b - STOP - 0.6, b - STOP + 0.6, 0.4, half - 0.8) -- faehrt nach +X
			rect("StopLine", a + STOP - 0.6, a + STOP + 0.6, -half + 0.8, -0.4) -- faehrt nach -X
		end
		local s0, s1 = a + LINES, b - LINES
		if s1 - s0 < 10 then
			return
		end
		-- Randlinien
		rect("EdgeLine", s0, s1, -half + 0.9, -half + 1.2)
		rect("EdgeLine", s0, s1, half - 1.2, half - 0.9)
		if blvd then
			local function solid(name, sA, sB, u0, u1, color, mat, top, h)
				local cx, cz, sx, sz
				if vertical then
					cx, cz, sx, sz = c + (u0 + u1) / 2, (sA + sB) / 2, u1 - u0, sB - sA
				else
					cx, cz, sx, sz = (sA + sB) / 2, c + (u0 + u1) / 2, sB - sA, u1 - u0
				end
				Kit.part(root, name, Vector3.new(sx, h, sz), CFrame.new(cx, top - h / 2, cz), color, mat)
			end
			solid("Median", s0 + 2, s1 - 2, -2.5, 2.5, CURB, M.Concrete, 0.8, 0.7)
			solid("MedianGrass", s0 + 3, s1 - 3, -1.9, 1.9, rgb(82, 132, 70), M.Grass, 0.84, 0.1)
			for s = s0 + 4, s1 - 12, 20 do
				for _, u in ipairs({ -half / 2 - 1.2, half / 2 + 1.2 }) do
					rect("LaneDash", s, s + 9, u - 0.17, u + 0.17)
				end
			end
		else
			-- amerikanische doppelte Mittellinie
			rect("CenterLine", s0, s1, -0.55, -0.2, YELLOW)
			rect("CenterLine", s0, s1, 0.2, 0.55, YELLOW)
		end
	end

	local XS, ZS, HX, HZ = Data.XS, Data.ZS, Data.HX, Data.HZ
	for ix = 1, 7 do
		for r = 1, 6 do
			if not (ix == 2 and r == 5) then
				segment(true, XS[ix], ZS[r] + HZ[r], ZS[r + 1] - HZ[r + 1], HX[ix], ix == 5)
			end
		end
		task.wait()
	end
	for iz = 1, 7 do
		for c = 1, 6 do
			segment(false, ZS[iz], XS[c] + HX[c], XS[c + 1] - HX[c + 1], HZ[iz], iz == 4)
		end
		task.wait()
	end
	-- South Beach
	local BX, BZ, BHZ = { 1440, 1700, 1960 }, { -360, -180, 0, 180, 360 }, { 13, 13, 20, 13, 13 }
	for _, x in ipairs(BX) do
		for r = 1, 4 do
			segment(true, x, BZ[r] + BHZ[r], BZ[r + 1] - BHZ[r + 1], 15, false)
		end
	end
	for iz, z in ipairs(BZ) do
		for c = 1, 2 do
			segment(false, z, BX[c] + 15, BX[c + 1] - 15, BHZ[iz], false)
		end
	end
	root.Parent = map

	-- Ampelmast vorbereiten: Fuss im Ursprung, Ausleger nach -X, Signal blickt nach +Z --------------------------------
	local tpl = ServerStorage.CityAssets.Props.SignalMast:Clone()
	tpl:ScaleTo(0.8)
	local head = tpl:FindFirstChild("Traffic Signal", true)
	local l1, l2, l3 = tpl:FindFirstChild("Light1", true), tpl:FindFirstChild("Light2", true), tpl:FindFirstChild("Light3", true)
	local base
	for _, p in ipairs(tpl:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "Traffic signal pole" then
			local c, s = p.Position, math.max(p.Size.X, p.Size.Y, p.Size.Z) / 2
			if not base or c.Y - s < base.Y then
				base = Vector3.new(c.X, c.Y - s, c.Z)
			end
		end
	end
	local arm = (head.Position - base) * Vector3.new(1, 0, 1)
	local yaw = math.atan2(-1, 0) - math.atan2(arm.X, arm.Z)
	local T = CFrame.Angles(0, yaw, 0) * CFrame.new(-base)
	for _, p in ipairs(tpl:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CFrame = T * p.CFrame
		end
	end
	local face = (l1.Position - head.Position)
	if face.Z < 0 then
		local hc = head.Position
		local flip = CFrame.new(hc) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-hc)
		for _, p in ipairs(tpl:GetDescendants()) do
			if p:IsA("BasePart") and (p.Position - hc).Magnitude < 3.2 then
				p.CFrame = flip * p.CFrame
			end
		end
	end
	local lamps = { l1, l2, l3 }
	table.sort(lamps, function(a, b)
		return a.Position.Y > b.Position.Y
	end)
	for i, l in ipairs(lamps) do
		l.Name = ({ "Red", "Yellow", "Green" })[i]
		l.Color = ({ rgb(255, 44, 40), rgb(255, 196, 40), rgb(60, 255, 120) })[i]
		l.Material = M.Neon
		l.Transparency = 0.85
		l.Parent = tpl
	end
	-- leeres gruenes Schild des Modells entfernen (Strassennamen stehen an eigenen Masten)
	for _, p in ipairs(tpl:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "Part" and p.BrickColor.Name == "Bright green" then
			p:Destroy()
		end
	end
	tpl.WorldPivot = CFrame.new()
	for _, p in ipairs(tpl:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = p.Name == "Traffic signal pole" and p.Position.Y < 8
			p.CanQuery, p.CastShadow = p.CanCollide, false
		end
	end

	local YAW = { S = 0, N = 180, E = 90, W = -90 }
	local replaced = 0
	for _, m in ipairs(CollectionService:GetTagged("TrafficSignal")) do
		if m:IsDescendantOf(map) then
			local pole = m:FindFirstChild("Pole") or m:FindFirstChild("Traffic signal pole", true)
			local ap = m:GetAttribute("Approach")
			if pole and YAW[ap] then
				local n = tpl:Clone()
				n.Name = m.Name
				n:SetAttribute("Approach", ap)
				local bp = m:GetAttribute("BaseX") and Vector3.new(m:GetAttribute("BaseX"), 0.8, m:GetAttribute("BaseZ")) or Vector3.new(pole.Position.X, 0.8, pole.Position.Z)
				n:SetAttribute("BaseX", bp.X)
				n:SetAttribute("BaseZ", bp.Z)
				n:PivotTo(CFrame.new(bp) * CFrame.Angles(0, math.rad(YAW[ap]), 0))
				CollectionService:AddTag(n, "TrafficSignal")
				n.Parent = m.Parent
				m:Destroy()
				replaced += 1
			end
		end
	end
	tpl:Destroy()
	return string.format("%d Markierungsteile, %d Ampeln ersetzt", #root:GetChildren(), replaced)
end
