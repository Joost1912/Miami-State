-- Schritt 36 (Update 3): feste LOTT-E-Scooter-Stationen.
-- * 7 Stationen an den bisherigen Roller-Standorten (Downtown, Rathaus, Einkaufsmeile, Bayside, Strandpromenade,
--   Entertainment, Sawgrass Park). Je Station: Stellflaeche, Stellplatz-Markierungen, Ladesaeule je Platz,
--   Stationssaeule mit Schild + Terminal (Interaktion "LottStation", Taste F), Nachtlicht (Tag StreetLamp).
-- * Alle 22 vorhandenen Roller werden ordentlich auf die Stellplaetze verteilt (Attribute Station/Dock).
-- Idempotent: workspace.Map.LottStations wird neu gebaut; Roller werden nur umgesetzt, nicht neu erzeugt.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local MINT = rgb(0, 214, 160)

	local scooters = workspace:FindFirstChild("LottScooters")
	if not scooters then
		return "workspace.LottScooters fehlt"
	end
	local old = workspace.Map:FindFirstChild("LottStations")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "LottStations"
	root.Parent = workspace.Map

	local byId = {}
	for _, m in ipairs(scooters:GetChildren()) do
		if m:GetAttribute("ScooterId") then
			byId[m:GetAttribute("ScooterId")] = m
		end
	end
	local DEF = {
		{ Id = "S1", Name = "Downtown  ·  Bank", Anchor = "LOTT-1001", Docks = 4 },
		{ Id = "S2", Name = "Rathausplatz", Anchor = "LOTT-1006", Docks = 3 },
		{ Id = "S3", Name = "Einkaufsmeile", Anchor = "LOTT-1019", Docks = 3 },
		{ Id = "S4", Name = "Bayside", Anchor = "LOTT-1004", Docks = 3 },
		{ Id = "S5", Name = "Strandpromenade", Anchor = "LOTT-1013", Docks = 3 },
		{ Id = "S6", Name = "Entertainment", Anchor = "LOTT-1018", Docks = 3 },
		{ Id = "S7", Name = "Sawgrass Park", Anchor = "LOTT-1009", Docks = 3 },
	}
	local GAP = 2.8

	local rayP = RaycastParams.new()
	rayP.FilterType = Enum.RaycastFilterType.Exclude
	rayP.FilterDescendantsInstances = { scooters, root }
	local function ground(pos)
		local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), rayP)
		return hit and hit.Position.Y or pos.Y
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { scooters, root }
	overlap.RespectCanCollide = true

	local report = {}
	local docks = {} -- Liste aller Stellplaetze { Station, Index, CF }
	for _, s in ipairs(DEF) do
		local anchor = byId[s.Anchor]
		if anchor then
			local ch = anchor:FindFirstChild("Chassis")
			local look = ch.CFrame.LookVector
			look = Vector3.new(look.X, 0, look.Z).Unit
			local g0 = ground(ch.Position)
			local hOff = ch.Position.Y - g0 -- Hoehe des Chassis ueber dem Boden
			local base = CFrame.lookAt(Vector3.new(ch.Position.X, g0, ch.Position.Z), Vector3.new(ch.Position.X, g0, ch.Position.Z) + look)
			-- Platz suchen: Reihe nach rechts, links oder leicht versetzt
			local width = s.Docks * GAP + 2.4
			local chosen
			for _, shift in ipairs({ 0, -width + GAP + 2.4, 1.5, -1.5, -3 }) do
				for _, fwd in ipairs({ 0, 1.2, -1.2 }) do
					local c = base * CFrame.new(shift + (width - GAP) / 2 - 1.2, 0, fwd)
					if #workspace:GetPartBoundsInBox(c * CFrame.new(0, 2.6, 0), Vector3.new(width, 4, 4.6), overlap) == 0 then
						chosen = c
						break
					end
				end
				if chosen then
					break
				end
			end
			chosen = chosen or (base * CFrame.new((width - GAP) / 2 - 1.2, 0, 0))
			local st = Instance.new("Model")
			st.Name = "LottStation_" .. s.Id
			-- Stellflaeche
			local gy = ground(chosen.Position)
			local c0 = CFrame.new(chosen.Position.X, gy, chosen.Position.Z) * (chosen - chosen.Position)
			Kit.part(st, "Pad", Vector3.new(width, 0.08, 5), c0 * CFrame.new(0, 0.04, 0), rgb(150, 156, 162), M.Concrete, DECOR)
			Kit.part(st, "PadEdge", Vector3.new(width, 0.09, 0.15), c0 * CFrame.new(0, 0.045, 2.45), MINT, M.SmoothPlastic, DECOR)
			-- Stationssaeule am linken Ende
			local poleCF = c0 * CFrame.new(-width / 2 + 0.7, 0, 0.6)
			Kit.part(st, "Pole", Vector3.new(0.35, 7.2, 0.35), poleCF * CFrame.new(0, 3.6, 0), rgb(40, 44, 50), M.Metal)
			local sign = Kit.part(st, "Sign", Vector3.new(0.2, 2.2, 1.8), poleCF * CFrame.new(0, 6.6, 0), rgb(24, 28, 34), M.SmoothPlastic, DECOR)
			for _, face in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right }) do
				local g = Instance.new("SurfaceGui")
				g.Face = face
				g.CanvasSize = Vector2.new(180, 220)
				g.LightInfluence = 0.2
				g.Parent = sign
				local t = Instance.new("TextLabel")
				t.Size = UDim2.fromScale(1, 0.55)
				t.BackgroundTransparency = 1
				t.Font = Enum.Font.GothamBlack
				t.TextScaled = true
				t.TextColor3 = MINT
				t.Text = "LOTT"
				t.Parent = g
				local t2 = Instance.new("TextLabel")
				t2.Position = UDim2.fromScale(0.05, 0.6)
				t2.Size = UDim2.fromScale(0.9, 0.3)
				t2.BackgroundTransparency = 1
				t2.Font = Enum.Font.GothamBold
				t2.TextScaled = true
				t2.TextColor3 = rgb(230, 236, 240)
				t2.Text = "E-SCOOTER STATION"
				t2.Parent = g
			end
			local lamp = Kit.part(st, "Lamp", Vector3.new(0.3, 0.12, 1.4), poleCF * CFrame.new(0, 7.7, 0), rgb(220, 255, 240), M.SmoothPlastic, DECOR)
			local pl = Instance.new("PointLight")
			pl.Range = 10
			pl.Brightness = 0.9
			pl.Color = rgb(190, 255, 230)
			pl.Enabled = false
			pl.Parent = lamp
			CollectionService:AddTag(lamp, "StreetLamp")
			-- Terminal (Interaktion)
			local term = Kit.part(st, "Terminal", Vector3.new(0.9, 1.6, 0.45), poleCF * CFrame.new(0, 3.4, -0.35), rgb(28, 32, 38), M.SmoothPlastic)
			Kit.part(term, "Screen", Vector3.new(0.7, 0.8, 0.05), poleCF * CFrame.new(0, 3.6, -0.6), MINT, M.Neon, DECOR)
			term:SetAttribute("InteractType", "LottStation")
			term:SetAttribute("InteractText", "Roller ausleihen / abgeben")
			term:SetAttribute("ObjectText", "LOTT  ·  " .. s.Name)
			term:SetAttribute("Range", 9)
			term:SetAttribute("PromptKey", "F")
			CollectionService:AddTag(term, "Interactable")
			-- Stellplaetze
			local dockFolder = Instance.new("Folder")
			dockFolder.Name = "Docks"
			dockFolder.Parent = st
			for i = 1, s.Docks do
				local x = -width / 2 + 2.4 + (i - 1) * GAP
				local dcf = c0 * CFrame.new(x, 0, 0)
				local dy = ground(dcf.Position)
				-- Markierung (drei Linien) + Ladesaeule vorn
				for _, sx in ipairs({ -1.25, 1.25 }) do
					Kit.part(st, "Mark", Vector3.new(0.12, 0.1, 4.4), dcf * CFrame.new(sx, 0.05, 0), MINT, M.SmoothPlastic, DECOR)
				end
				Kit.part(st, "Mark", Vector3.new(2.6, 0.1, 0.12), dcf * CFrame.new(0, 0.05, -2.2), MINT, M.SmoothPlastic, DECOR)
				local post = Kit.part(st, "Charger", Vector3.new(0.45, 2.4, 0.35), dcf * CFrame.new(0.9, 1.2, -2.45), rgb(235, 238, 240), M.SmoothPlastic)
				Kit.part(post, "ChargerLed", Vector3.new(0.3, 0.12, 0.05), dcf * CFrame.new(0.9, 2.1, -2.27), MINT, M.Neon, DECOR)
				local d = Kit.part(dockFolder, "Dock" .. i, Vector3.new(1, 0.2, 3.6), CFrame.new(dcf.X, dy + hOff, dcf.Z) * (dcf - dcf.Position), MINT, M.SmoothPlastic, DECOR)
				d.Transparency = 1
				d:SetAttribute("Index", i)
				table.insert(docks, { Station = s.Id, Index = i, CF = d.CFrame })
			end
			st:SetAttribute("StationId", s.Id)
			st:SetAttribute("StationName", s.Name)
			st:SetAttribute("DockCount", s.Docks)
			CollectionService:AddTag(st, "LottStation")
			st.Parent = root
			table.insert(report, s.Id)
		end
	end
	-- Roller verteilen: Anker-Roller bleibt an seiner Station, die anderen fuellen freie Plaetze
	local ids = {}
	for id in pairs(byId) do
		table.insert(ids, id)
	end
	table.sort(ids)
	local used = {}
	local placed = 0
	for _, d in ipairs(docks) do
		local id = table.remove(ids, 1)
		if not id then
			break
		end
		local m = byId[id]
		m:PivotTo(d.CF)
		local ch = m:FindFirstChild("Chassis")
		if ch then
			ch.Anchored = true
		end
		m:SetAttribute("Station", d.Station)
		m:SetAttribute("Dock", d.Index)
		used[id] = true
		placed += 1
	end
	return string.format("%d Stationen (%s), %d Stellplaetze, %d Roller eingeparkt, %d ohne Platz", #report, table.concat(report, ","), #docks, placed, #ids)
end
