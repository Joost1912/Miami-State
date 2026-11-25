-- Schritt 87: Keine Tankstellen-Shops mehr. Zapfsaeulen, Dach und Waschanlage bleiben (Tanken bezahlt man an der Saeule),
-- das Ladengebaeude mit Kuehlschraenken und Regalen wird durch ein kleines Kassenhaeuschen und Gruen ersetzt.
-- Lebensmittel-Deko in anderen Gebaeuden wird ebenfalls entfernt. Alles Entfernte liegt in ServerStorage.Backup_Update9.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local backup = ServerStorage:FindFirstChild("Backup_Update9") or Instance.new("Folder")
	backup.Name = "Backup_Update9"
	backup.Parent = ServerStorage
	local rng = Random.new(8700)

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

	local report = {}
	local SHOPPY = { Fridge = 1, Shelves = 1, Shelf = 1, ["Cardboard Box"] = 1, Chair = 1, ["electric box"] = 1 }
	for _, siteName in ipairs({ "Tankstelle2", "Tankstelle3" }) do
		local site = map.Sites:FindFirstChild(siteName)
		if site then
			local store, plain
			for _, c in ipairs(site:GetChildren()) do
				if c.Name:match("^Gas_") then
					store = c
				elseif c.Name:match("^GasStation_") then
					plain = c
				end
			end
			-- Ladenflaeche aus der Lage der Einrichtung bestimmen
			local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
			for _, k in ipairs(store and store:GetChildren() or {}) do
				if SHOPPY[k.Name] then
					local p = k:IsA("BasePart") and k.Position or (k:IsA("Model") and k:GetPivot().Position)
					if p then
						mn, mx = mn:Min(p), mx:Max(p)
					end
				end
			end
			local removed = 0
			if mn.X < 1e8 then
				local x0, x1, z0, z1 = mn.X - 9, mx.X + 9, mn.Z - 9, mx.Z + 9
				local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
				local bin = Instance.new("Folder")
				bin.Name = siteName .. "_Shop"
				bin.Parent = backup
				for _, k in ipairs(store:GetChildren()) do
					local p
					if k:IsA("BasePart") then
						p = k.Position
					elseif k:IsA("Model") then
						p = k:GetPivot().Position
					end
					if p and p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1 and p.Y < 40 then
						stash(k)
						k.Parent = bin
						removed += 1
					end
				end
				-- Kassenhaeuschen fuer die Tankstelle, rundherum Gruen
				local booth = Instance.new("Model")
				booth.Name = "PayBooth"
				local function P(name, size, cf, color, mat, o)
					return Kit.part(booth, name, size, cf, color, mat or M.SmoothPlastic, o)
				end
				local bx, bz = cx, cz
				P("BoothBase", Vector3.new(14, 0.4, 10), CFrame.new(bx, G + 0.2, bz), rgb(200, 198, 192), M.Concrete)
				P("Booth", Vector3.new(10, 9, 7), CFrame.new(bx, G + 4.9, bz), rgb(236, 236, 232), M.SmoothPlastic)
				P("BoothRoof", Vector3.new(13, 0.8, 10), CFrame.new(bx, G + 9.8, bz), rgb(40, 48, 58), M.Metal)
				local w = P("BoothWindow", Vector3.new(7, 4, 0.2), CFrame.new(bx, G + 5.4, bz - 3.55), rgb(120, 180, 205), M.Glass, DECOR)
				w.Transparency = 0.4
				P("BoothStripe", Vector3.new(10.1, 0.8, 7.1), CFrame.new(bx, G + 8.2, bz), siteName == "Tankstelle2" and rgb(0, 150, 190) or rgb(240, 150, 30), M.SmoothPlastic, DECOR)
				local sign = P("BoothSign", Vector3.new(8, 1.6, 0.15), CFrame.lookAlong(Vector3.new(bx, G + 11, bz - 3.6), -Vector3.zAxis), rgb(24, 28, 34), M.SmoothPlastic, DECOR)
				local g = Instance.new("SurfaceGui")
				g.Face = Enum.NormalId.Front
				g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				g.PixelsPerStud = 30
				g.Parent = sign
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(0.94, 0.8)
				t.Position = UDim2.fromScale(0.03, 0.1)
				t.Font = Enum.Font.GothamBold
				t.TextScaled = true
				t.TextColor3 = Color3.new(1, 1, 1)
				t.Text = "KASSE"
				t.Parent = g
				local lx0, lx1, lz0, lz1 = x0 + 1, x1 - 1, z0 + 1, z1 - 1
				for _, e in ipairs({ { lx0, bx - 9, lz0, lz1 }, { bx + 9, lx1, lz0, lz1 }, { bx - 9, bx + 9, bz + 7, lz1 } }) do
					if e[2] - e[1] > 3 and e[4] - e[3] > 3 then
						P("LotCurb", Vector3.new(e[2] - e[1] + 0.8, 0.45, e[4] - e[3] + 0.8), CFrame.new((e[1] + e[2]) / 2, G + 0.22, (e[3] + e[4]) / 2), rgb(176, 174, 168), M.Concrete)
						P("LotGrass", Vector3.new(e[2] - e[1], 0.08, e[4] - e[3]), CFrame.new((e[1] + e[2]) / 2, G + 0.48, (e[3] + e[4]) / 2), rgb(84, 136, 72), M.Grass, DECOR)
						for _ = 1, math.max(1, math.floor((e[2] - e[1]) * (e[4] - e[3]) / 260)) do
							Kit.palm(booth, Vector3.new(rng:NextNumber(e[1] + 2, e[2] - 2), G + 0.5, rng:NextNumber(e[3] + 2, e[4] - 2)), rng:NextNumber(18, 25), rng:NextInteger(1, 999))
						end
					end
				end
				booth.Parent = site
			end
			-- Ladenschild, Einkaufswagen, Laden-Marker
			for _, k in ipairs(plain and plain:GetDescendants() or {}) do
				if k:IsA("TextLabel") and string.find(string.upper(k.Text), "MART", 1, true) then
					local part = k:FindFirstAncestorWhichIsA("BasePart")
					if part and part.Parent then
						stash(part)
					end
				end
			end
			for _, k in ipairs(plain and plain:GetChildren() or {}) do
				if k.Name == "CartCorral" or k.Name == "ShopEntrance" then
					stash(k)
				end
			end
			table.insert(report, siteName .. ": " .. removed .. " Ladenteile entfernt")
		end
	end
	for _, e in ipairs(CollectionService:GetTagged("ShopEntrance")) do
		if e:IsDescendantOf(map) then
			stash(e)
		end
	end
	-- Lebensmittel-Deko (z. B. Einkaufszettel) in anderen Gebaeuden
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = string.lower(d.Text)
			if t:find("pizza") or t:find("broccoli") or t:find("cereal") or t:find("oats") then
				d.Text = ""
			end
		end
	end
	return table.concat(report, " | ")
end
