-- Schritt 43: Tankstellen mit dem eigenen Creator-Store-Modell.
-- Laden + Dach kommen aus dem Modell. Zapfsaeulen (Tag FuelPump), Inseln, Preisschilder, Waschanlage und Forecourt bleiben.
-- Der Laden-Marker (ShopEntrance) wandert vor die neue Ladenfront. Alte Teile -> ServerStorage.Backup_Gas43.
-- Idempotent: Modelle liegen in workspace.Map.Assets43; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local ServerStorage = game:GetService("ServerStorage")
	local GAS = 17842118212
	local CANOPY_REL = 22 -- Dachmitte relativ zur Modellmitte (lokal X)

	local backup = ServerStorage:FindFirstChild("Backup_Gas43") or Instance.new("Folder")
	backup.Name = "Backup_Gas43"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets43")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets43"
	root.Parent = workspace.Map

	local holder = InsertService:LoadAsset(GAS)
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Camera") or d:IsA("Seat") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
	local template = holder:GetChildren()[1]
	local tcf, tsize = template:GetBoundingBox()
	template.WorldPivot = tcf
	template.Parent = nil
	holder:Destroy()

	local SITES = {
		{ Name = "GasStation_SunshineFuel", Pump = Vector3.new(-1620, 0, -1095), Yaw = -90, Scale = 1, Floor = 0.45,
			Stash = { "Canopy", "CanopyStripe", "Pillar", "Body", "Roof", "Ribbon" } },
		{ Name = "GasStation_BayFuel_Causeway", Pump = Vector3.new(-2160, 0, -91), Yaw = 90, Scale = 1, Floor = 1,
			Stash = { "Canopy", "CanopyFascia", "CanopyLights", "Pillar", "Shop", "ShopFascia", "ShopGlass", "StallLine", "Cart", "CartHandle", "Rail", "IceBox" } },
		{ Name = "GasStation_SunshineFuel_Sawgrass", Pump = Vector3.new(-2167, 0, -891), Yaw = 90, Scale = 1.45, Floor = 1,
			Stash = { "Canopy", "CanopyFascia", "CanopyLights", "Pillar", "Shop", "ShopFascia", "ShopGlass", "StallLine", "Cart", "CartHandle", "Rail", "IceBox" } },
	}
	local function find(n)
		for _, d in ipairs(workspace.Map:GetDescendants()) do
			if d:IsA("Model") and d.Name == n then
				return d
			end
		end
	end
	local moved, built = 0, 0
	for _, s in ipairs(SITES) do
		local site = find(s.Name)
		if site then
			local names = {}
			for _, n in ipairs(s.Stash) do
				names[n] = true
			end
			for _, c in ipairs(site:GetChildren()) do
				if names[c.Name] then
					c:SetAttribute("OrigPath", c:GetFullName())
					c.Parent = backup
					moved += 1
				end
			end
			local rot = CFrame.Angles(0, math.rad(s.Yaw), 0)
			local center = s.Pump - rot:VectorToWorldSpace(Vector3.new(CANOPY_REL * s.Scale, 0, 0))
			local m = template:Clone()
			m.Name = "Gas_" .. s.Name
			m:ScaleTo(s.Scale)
			m:PivotTo(CFrame.new(center.X, s.Floor + tsize.Y * s.Scale / 2, center.Z) * rot)
			m.Parent = root
			local marker = site:FindFirstChild("ShopEntrance")
			if marker then
				local front = CFrame.new(center.X, marker.Position.Y, center.Z) * rot * CFrame.new(3 * s.Scale, 0, 0)
				marker.CFrame = CFrame.new(front.Position)
			end
			-- vorhandene Markenschilder an die neue Fassade setzen, "OPEN" entfaellt
			local centerY = s.Floor + tsize.Y * s.Scale / 2
			for _, c in ipairs(site:GetChildren()) do
				if c.Name == "Sign" and c:IsA("BasePart") then
					local label = c:FindFirstChildWhichIsA("TextLabel", true)
					local text = label and label.Text or ""
					if text == "OPEN" then
						c:SetAttribute("OrigPath", c:GetFullName())
						c.Parent = backup
						moved += 1
					elseif c.Size.X >= 40 and text:find("MART") then
						local p = CFrame.new(center.X, centerY, center.Z) * rot * CFrame.new(-7 * s.Scale, 4.4 * s.Scale, 0)
						c.CFrame = CFrame.new(p.Position) * rot * CFrame.Angles(0, math.rad(-90), 0)
					elseif c.Size.X >= 40 and text:find("FUEL") then
						local p = CFrame.new(center.X, centerY, center.Z) * rot * CFrame.new(42.9 * s.Scale, 8.5 * s.Scale, 0)
						c.CFrame = CFrame.new(p.Position) * rot * CFrame.Angles(0, math.rad(-90), 0)
					end
				end
			end
			built += 1
			task.wait()
		end
	end
	return string.format("%d Tankstellen gebaut, %d alte Teile gesichert", built, moved)
end
