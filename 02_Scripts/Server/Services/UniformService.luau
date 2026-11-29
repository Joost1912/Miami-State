-- UniformService: Dienstkleidung aus Parts (ohne fremde Assets) fuer Polizei, Feuerwehr und Rettungsdienst.
-- Speichert das Aussehen vor dem Dienst und stellt es beim Dienstende wieder her.
-- spec = { Prefix = "FD_", Torso = Color3, Legs = Color3, Parts = { {Name, Attachment, Size, Color, Material, Offset}, ... } }
local Players = game:GetService("Players")

local UniformService = {}
local savedLook = {} -- [Player] = HumanoidDescription

function UniformService.Init() end

local function accessory(prefix, def)
	local acc = Instance.new("Accessory")
	acc.Name = prefix .. def[1]
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.Size = def[3]
	h.Color = def[4]
	h.Material = Enum.Material[def[5]] or Enum.Material.SmoothPlastic
	h.CanCollide = false
	h.CanQuery = false
	h.CanTouch = false
	h.Massless = true
	h.Parent = acc
	local a = Instance.new("Attachment")
	a.Name = def[2]
	a.CFrame = def[6] or CFrame.new()
	a.Parent = h
	return acc
end

function UniformService.Apply(player, spec)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if not savedLook[player] then
		local ok, desc = pcall(function()
			return hum:GetAppliedDescription()
		end)
		if ok then
			savedLook[player] = desc:Clone()
		end
	end
	local ok, desc = pcall(function()
		return hum:GetAppliedDescription()
	end)
	if not ok then
		return
	end
	desc.Shirt, desc.Pants, desc.GraphicTShirt = 0, 0, 0
	-- alle Accessoires ausser Haaren entfernen
	pcall(function()
		local keep = {}
		for _, a in ipairs(desc:GetAccessories(true)) do
			if a.AccessoryType == Enum.AccessoryType.Hair then
				table.insert(keep, a)
			end
		end
		desc:SetAccessories(keep, true)
	end)
	if spec.Shirt then
		-- Stoff-Hemd: Koerper in Hautfarbe (kurze Aermel zeigen sonst eingefaerbte Arme)
		local skin = desc.HeadColor
		desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor = skin, skin, skin
	else
		desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor = spec.Torso, spec.Torso, spec.Torso
	end
	if not spec.Pants then
		desc.LeftLegColor, desc.RightLegColor = spec.Legs, spec.Legs
	end
	pcall(function()
		hum:ApplyDescription(desc)
	end)
	-- Stoff-Kleidung (Creator-Store-Vorlagen, nur Bild-IDs, keine fremden Skripte): Shirt/Pants als eigene Objekte
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Shirt") or c:IsA("Pants") or c:IsA("ShirtGraphic") then
			c:Destroy()
		end
	end
	if spec.Shirt then
		local s = Instance.new("Shirt")
		s.Name = spec.Prefix .. "Shirt"
		s.ShirtTemplate = "rbxassetid://" .. spec.Shirt
		s.Parent = char
	end
	if spec.Pants then
		local p = Instance.new("Pants")
		p.Name = spec.Prefix .. "Pants"
		p.PantsTemplate = "rbxassetid://" .. spec.Pants
		p.Parent = char
	end
	for _, def in ipairs(spec.Parts) do
		local a = accessory(spec.Prefix, def)
		local old = char:FindFirstChild(a.Name)
		if old then
			old:Destroy()
		end
		hum:AddAccessory(a)
	end
end

-- Uniform der gewaehlten Abteilung (Factions.Shifts[f].Departments[].Uniform, Attribut "Department" am Spieler).
-- Rueckgabe nil = keine Uniform (Zivilfahndung: nur die Teile aus KeepPlain bleiben, z. B. Dienstmarke).
local Factions = require(game:GetService("ReplicatedStorage"):WaitForChild("MiamiShared").Config.Factions)
function UniformService.ForDepartment(base, factionId, player)
	local sh = Factions.Shifts and Factions.Shifts[factionId]
	local deptId = player:GetAttribute("Department")
	local u
	for _, dep in ipairs(sh and sh.Departments or {}) do
		if dep.Id == deptId then
			u = dep.Uniform
		end
	end
	if not u then
		return base
	end
	if u.Plain then
		return nil
	end
	local spec = { Prefix = base.Prefix, Torso = u.Torso or base.Torso, Legs = u.Legs or base.Legs, Shirt = u.Shirt or base.Shirt, Pants = u.Pants or base.Pants, Parts = {} }
	local drop = {}
	for _, n in ipairs(u.Drop or {}) do
		drop[n] = true
	end
	for _, p in ipairs(base.Parts) do
		local copy = table.clone(p)
		if drop[copy[1]] then
			continue
		end
		if u.CapColor and (copy[1] == "Cap") then
			copy[4] = u.CapColor
		end
		table.insert(spec.Parts, copy)
	end
	for _, p in ipairs(u.Add or {}) do
		table.insert(spec.Parts, p)
	end
	return spec
end

-- Zivilfahndung: nur eine Dienstmarke am Guertel (eigene Kleidung bleibt)
function UniformService.ApplyBadgeOnly(player, prefix, color)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local a = accessory(prefix, { "PlainBadge", "WaistFrontAttachment", Vector3.new(0.4, 0.45, 0.08), color, "Foil", CFrame.new(-0.4, 0.1, 0.05) })
	local old = char:FindFirstChild(a.Name)
	if old then
		old:Destroy()
	end
	hum:AddAccessory(a)
end

function UniformService.Remove(player, prefix)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Accessory") and c.Name:sub(1, #prefix) == prefix then
				c:Destroy()
			end
		end
	end
	if hum and savedLook[player] then
		pcall(function()
			hum:ApplyDescription(savedLook[player])
		end)
	end
	savedLook[player] = nil
end

-- Neuer Charakter (Respawn): gespeichertes Aussehen verwerfen, Uniform wird neu angelegt
function UniformService.Forget(player)
	savedLook[player] = nil
end

function UniformService.Start()
	Players.PlayerRemoving:Connect(function(player)
		savedLook[player] = nil
	end)
end

return UniformService
