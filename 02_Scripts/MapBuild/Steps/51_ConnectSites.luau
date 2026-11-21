-- Schritt 51: Neue Gebaeude sauber ans Strassennetz anbinden.
-- Jede Zufahrt besteht aus Rampe auf der Fahrbahn (Bordstein-Absenkung) und Asphaltband ueber Gehweg und Grundstueck.
-- Nichts Bestehendes wird veraendert. Idempotent: alles liegt in workspace.Map.SiteAccess.
return function(Kit)
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local ASPHALT, CURB, LINE, WOOD = rgb(58, 60, 66), rgb(196, 196, 190), rgb(235, 235, 230), rgb(150, 112, 78)
	local ROAD_Y, TOP = 0.2, 0.92

	local root = workspace.Map:FindFirstChild("SiteAccess")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "SiteAccess"

	local function deck(x0, x1, z0, z1, top, color, mat, name)
		local h = 0.5
		return Kit.part(root, name or "AccessDeck", Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, (top or TOP) - h / 2, (z0 + z1) / 2), color or ASPHALT, mat or M.Asphalt)
	end
	-- Bordstein-Absenkung: Schraege faellt zur Fahrbahn hin ab
	local function ramp(x, z, toLot, width)
		local h = TOP - ROAD_Y
		local c = Vector3.new(x, ROAD_Y + h / 2, z) - toLot * 2
		return Kit.wedge(root, "AccessRamp", Vector3.new(width, h, 4), CFrame.lookAt(c, c - toLot), ASPHALT, M.Asphalt)
	end
	local X, Z = Vector3.xAxis, Vector3.zAxis

	-- Einkaufszeile: Einfahrt von der Nordstrasse um den Gebaeudeflügel in den Parkplatz
	deck(-2830, -2808, -965, -896)
	ramp(-2819, -965, Z, 22)
	local up = Vector3.new(-2819, 1.26, -893)
	Kit.wedge(root, "AccessRamp", Vector3.new(22, 0.7, 6), CFrame.lookAt(up, up - Z), ASPHALT, M.Asphalt)

	-- Autohaus: Einfahrt von der Ostseite auf den Kundenparkplatz
	deck(-2452, -2424, 858, 882)
	ramp(-2424, 870, -X, 24)

	-- Polizei: Haupteinfahrt von Sueden bis zum Eingang, Wirtschaftshof von Osten
	deck(-124, -98, -2, 174)
	ramp(-111, 174, -Z, 26)
	deck(-6, 45, -73, -47)
	ramp(45, -60, -X, 26)
	for z = 24, 150, 14 do
		for _, x in ipairs({ -136, -86 }) do
			Kit.part(root, "ParkLine", Vector3.new(24, 0.05, 0.4), CFrame.new(x, 0.64, z), LINE, M.SmoothPlastic, { decor = true })
		end
	end

	-- Feuerwache: breite Ausfahrt vom Vorplatz direkt auf die Strasse
	deck(-124, -61, 547, 565)
	ramp(-92.5, 565, -Z, 63)

	-- Krankenhaus: Rettungszufahrt von der Suedstrasse auf den Vorplatz
	deck(-195, -145, -642, -625)
	ramp(-170, -625, Z, 50)

	-- Beachclub: Holzsteg von der Strandpromenade zum Club
	local WIDTH = 16
	local a0, a1 = Vector3.new(2570, 1.85, -802), Vector3.new(2613, 4.65, -802)
	local start = Vector3.new(2555, 1.35, -802)
	Kit.wedge(root, "BeachRamp", Vector3.new(WIDTH, 1.5, 6), CFrame.lookAt(start, start - X), WOOD, M.WoodPlanks)
	deck(2558, 2570, -810, -794, 2.1, WOOD, M.WoodPlanks, "BeachPath")
	local slope = CFrame.lookAt((a0 + a1) / 2, a1)
	Kit.part(root, "BeachPath", Vector3.new(WIDTH, 0.5, (a1 - a0).Magnitude), slope, WOOD, M.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		Kit.part(root, "BeachPathEdge", Vector3.new(0.8, 0.8, (a1 - a0).Magnitude), slope * CFrame.new(s * (WIDTH / 2 - 0.4), 0.6, 0), CURB, M.Concrete, { decor = true })
	end
	root.Parent = workspace.Map
	return string.format("%d Teile fuer Zufahrten gebaut", #root:GetChildren())
end
