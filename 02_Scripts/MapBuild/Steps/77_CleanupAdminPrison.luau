-- Schritt 77: Vantage-Admin statt altem Admin-Menue, Essens-/Kleidungs-/Friseurlaeden raus, Gefaengnisinsel raus.
-- Die Haftzellen ziehen in einen abgeschlossenen Zellentrakt ausserhalb der Stadt. Alles Entfernte liegt in ServerStorage.Backup_Update7.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local StarterPlayer = game:GetService("StarterPlayer")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local map = workspace.Map
	local out = {}

	local backup = ServerStorage:FindFirstChild("Backup_Update7") or Instance.new("Folder")
	backup.Name = "Backup_Update7"
	backup.Parent = ServerStorage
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

	-- Admin -------------------------------------------------------------------------------------------------------------
	for _, m in ipairs({
		ServerScriptService.MiamiServer.Services:FindFirstChild("AdminService"),
		ReplicatedStorage.MiamiShared.Config:FindFirstChild("Admin"),
		StarterPlayer.StarterPlayerScripts.MainClient.Controllers:FindFirstChild("Admin"),
	}) do
		if m then
			m.Name = "Old_" .. m.Name
			m.Parent = backup
		end
	end
	local q = ServerStorage:FindFirstChild("Quarantine")
	local v = q and q:FindFirstChild("VantageAdmin")
	if v and not ServerScriptService:FindFirstChild("Vantage") then
		v.Name = "Vantage"
		v.Parent = ServerScriptService
	end
	table.insert(out, "Vantage: " .. tostring(ServerScriptService:FindFirstChild("Vantage") ~= nil))

	-- Laeden ------------------------------------------------------------------------------------------------------------
	local NAMES = {}
	for _, n in ipairs({ "FRESHWAY MARKET", "PALM BOUTIQUE", "URBAN THREADS", "SNEAKER STATION", "SUNSET BARBERS", "BARBER CO", "HAIR STUDIO", "OPTICIAN", "OPTICAL VISION", "CORNER MARKET", "THRIFT SHOP" }) do
		NAMES[n] = true
	end
	local SHOPIDS = { Supermarket = 1, Clothing = 1, Sneakers = 1, Barber = 1, Optician = 1, Market = 1 }
	local removed = 0
	for _, e in ipairs(CollectionService:GetTagged("StoreEntrance")) do
		if e:IsDescendantOf(map) and NAMES[e:GetAttribute("StoreName") or ""] then
			stash(e)
			removed += 1
		end
	end
	local signs = 0
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("TextLabel") and NAMES[string.upper(d.Text)] then
			local part = d:FindFirstAncestorWhichIsA("BasePart")
			if part and part:IsDescendantOf(map) then
				-- nur echte Schilder entfernen, nie eine Hauswand mit aufgesetztem Text
				if part.Name == "StoreSign" or math.min(part.Size.X, part.Size.Y, part.Size.Z) < 0.6 then
					stash(part)
				else
					local g = d:FindFirstAncestorWhichIsA("SurfaceGui")
					if g then
						stash(g)
					end
				end
				signs += 1
			end
		end
	end
	local regs = 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(map) and i:GetAttribute("InteractType") == "Shop" and SHOPIDS[i:GetAttribute("ShopId") or ""] then
			stash(i)
			regs += 1
		end
	end
	table.insert(out, string.format("Laeden: %d Eingaenge, %d Schilder, %d Kassen", removed, signs, regs))

	-- Gefaengnis --------------------------------------------------------------------------------------------------------
	local site = map.Sites:FindFirstChild("Gefaengnis")
	local jail = map:FindFirstChild("Zellentrakt")
	if jail then
		jail:Destroy()
	end
	jail = Instance.new("Folder")
	jail.Name = "Zellentrakt"
	local O = Vector3.new(7000, 60, 0)
	local function box(name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(jail, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new(O + Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), color, mat or M.Concrete, o)
	end
	local W, CW, H = 8, 11, 12 -- acht Zellen je Seite
	local LEN = W * CW
	box("Floor", -2, LEN + 2, -1, 0, -20, 20, rgb(120, 122, 126), M.Concrete)
	box("Ceiling", -2, LEN + 2, H, H + 1, -20, 20, rgb(190, 192, 194), M.Concrete)
	box("WallA", -2, LEN + 2, 0, H, -20, -19, rgb(170, 172, 176))
	box("WallB", -2, LEN + 2, 0, H, 19, 20, rgb(170, 172, 176))
	box("WallC", -2, -1, 0, H, -20, 20, rgb(170, 172, 176))
	box("WallD", LEN + 1, LEN + 2, 0, H, -20, 20, rgb(170, 172, 176))
	box("Corridor", -1, LEN + 1, 0, 0.04, -5, 5, rgb(82, 86, 92), M.SmoothPlastic, DECOR)
	for x = 6, LEN, 18 do
		local l = box("Lamp", x - 3, x + 3, H - 0.1, H, -0.5, 0.5, rgb(255, 248, 232), M.Neon, DECOR)
		local s = Instance.new("SurfaceLight")
		s.Face = Enum.NormalId.Bottom
		s.Range, s.Brightness, s.Angle, s.Shadows = 22, 1.4, 130, false
		s.Parent = l
	end
	local cells = {}
	if site then
		for _, c in ipairs(CollectionService:GetTagged("JailCell")) do
			if c:IsDescendantOf(site) then
				table.insert(cells, c)
			end
		end
	else
		for _, c in ipairs(CollectionService:GetTagged("JailCell")) do
			if c:IsDescendantOf(map) then
				table.insert(cells, c)
			end
		end
	end
	table.sort(cells, function(a, b)
		return (a:GetAttribute("Cell") or 0) < (b:GetAttribute("Cell") or 0)
	end)
	for i = 0, W do
		local x = i * CW
		for _, s in ipairs({ -1, 1 }) do
			local z0, z1 = math.min(s * 5.5, s * 19), math.max(s * 5.5, s * 19)
			box("CellWall", x - 0.4, x + 0.4, 0, H, z0, z1, rgb(196, 198, 200))
		end
	end
	for i = 0, W - 1 do
		for _, s in ipairs({ -1, 1 }) do
			for bx = i * CW + 1, (i + 1) * CW - 0.5, 0.9 do
				box("CellBar", bx - 0.08, bx + 0.08, 0, H, s * 5.5 - 0.08, s * 5.5 + 0.08, rgb(46, 48, 54), M.Metal)
			end
			box("CellRail", i * CW, (i + 1) * CW, 6, 6.3, s * 5.5 - 0.15, s * 5.5 + 0.15, rgb(46, 48, 54), M.Metal)
			local cz = s * 12.5
			box("Bunk", i * CW + 1, i * CW + 7, 0, 2, s > 0 and 16 or -18.6, s > 0 and 18.6 or -16, rgb(60, 72, 96), M.Fabric)
			local idx = i * 2 + (s == 1 and 1 or 2)
			local c = cells[idx]
			if c then
				c.CFrame = CFrame.new(O + Vector3.new(i * CW + CW / 2, 0.1, cz))
				c.Transparency = 1
				c.CanCollide = false
				c.Parent = jail
			end
		end
		task.wait()
	end
	jail.Parent = map
	local release
	for _, r in ipairs(CollectionService:GetTagged("JailRelease")) do
		if r:IsDescendantOf(map) then
			release = r
		end
	end
	if release then
		release.CFrame = CFrame.new(-34, 1.0, -36)
		release.Transparency = 1
		release.CanCollide = false
		release.Parent = jail
	end
	if site then
		stash(site)
	end
	table.insert(out, string.format("Zellentrakt: %d Zellen", #cells))

	-- Kartendaten -------------------------------------------------------------------------------------------------------
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	if Data.Nodes and Data.Edges then
		local remap, nodes = {}, {}
		for i, n in ipairs(Data.Nodes) do
			local z = n[2] or n.Z
			if z and z >= -862 then
				table.insert(nodes, n)
				remap[i] = #nodes
			end
		end
		local edges = {}
		for _, e in ipairs(Data.Edges) do
			local a, b = remap[e[1]], remap[e[2]]
			if a and b then
				local c = table.clone(e)
				c[1], c[2] = a, b
				table.insert(edges, c)
			end
		end
		table.insert(out, string.format("Knoten %d -> %d", #Data.Nodes, #nodes))
		Data.Nodes, Data.Edges = nodes, edges
	end
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	return table.concat(out, " | ")
end
