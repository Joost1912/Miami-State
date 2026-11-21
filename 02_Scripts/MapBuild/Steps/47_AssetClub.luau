-- Schritt 47: Der Nightclub aus dem eigenen Creator-Store-Modell wird der neue Innenraum des ECLIPSE.
-- Die Fassade und Aussentuer bleiben. Eingang, Bar, Tanzflaeche und VIP-Tueren (mit Besitzer-/Eintritts-Logik)
-- ziehen in das neue Modell. Der alte Innenraum bleibt unberuehrt stehen, ist aber nicht mehr verlinkt.
-- Urspruengliche Positionen stehen im Attribut OrigPos der versetzten Teile. Idempotent: Neubau in workspace.Map.Assets47.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local CLUB = 117477529081268
	local CENTER = Vector3.new(6200, 620, 340)

	local oldClub
	for _, d in ipairs(workspace.Map:GetDescendants()) do
		if d.Name == "Club_ECLIPSE" and d.Parent and d.Parent.Name == "Interiors" then
			oldClub = d
			break
		end
	end
	assert(oldClub, "ECLIPSE-Innenraum nicht gefunden")

	local root = workspace.Map:FindFirstChild("Assets47")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets47"
	root.Parent = workspace.Map

	local holder = InsertService:LoadAsset(CLUB)
	local model = holder:GetChildren()[1]
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
			or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Seat") then
			d.Disabled = true
			d.Anchored, d.CanTouch = true, false
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
		end
	end
	local cf = model:GetBoundingBox()
	model.WorldPivot = cf
	model.Name = "ClubEclipseInterior"
	model:PivotTo(CFrame.new(CENTER))
	model.Parent = root
	holder:Destroy()

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }
	local _, size = model:GetBoundingBox()
	local bottom = CENTER.Y - size.Y / 2
	local function floorAt(lx, lz)
		local hit = workspace:Raycast(Vector3.new(CENTER.X + lx, bottom + 9, CENTER.Z + lz), Vector3.new(0, -12, 0), rp)
		return hit and hit.Position.Y or bottom + 2.7
	end

	local SPOTS = {
		DoorInteract = { 38, -50, -Vector3.xAxis },
		DanceInteract = { -15, -44, Vector3.zAxis },
		BarInteract = { 3, -4.5, Vector3.zAxis },
		VIPEnter = { -40, 10, -Vector3.zAxis },
		VIPExit = { -72, 30, Vector3.xAxis },
	}
	local moved = 0
	for _, p in ipairs(oldClub:GetDescendants()) do
		local s = p:IsA("BasePart") and CollectionService:HasTag(p, "Interactable") and SPOTS[p.Name]
		if s then
			if not p:GetAttribute("OrigPos") then
				p:SetAttribute("OrigPos", p.Position)
			end
			local y = floorAt(s[1], s[2]) + p.Size.Y / 2
			p.CFrame = CFrame.lookAlong(Vector3.new(CENTER.X + s[1], y, CENTER.Z + s[2]), s[3])
			p.Transparency = 1
			p.CanCollide = false
			moved += 1
		end
	end
	-- Grundlicht: das Modell ist fuer eine dunklere Beleuchtung gebaut, Wege und Sitzbereiche sollen erkennbar bleiben
	for i, l in ipairs({ { -15, -44, 215, 150 }, { 3, -8, 255, 190 }, { -55, -10, 170, 230 }, { 30, -50, 170, 230 }, { -30, -75, 215, 150 }, { -68, 26, 255, 190 } }) do
		local holderPart = Instance.new("Part")
		holderPart.Name = "ClubFill" .. i
		holderPart.Size = Vector3.one
		holderPart.Transparency = 1
		holderPart.Anchored, holderPart.CanCollide, holderPart.CanQuery, holderPart.CanTouch = true, false, false, false
		holderPart.Position = Vector3.new(CENTER.X + l[1], floorAt(l[1], l[2]) + 12, CENTER.Z + l[2])
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(l[3], l[4], 255)
		light.Brightness = 1.4
		light.Range = 45
		light.Shadows = false
		light.Parent = holderPart
		holderPart.Parent = model
	end
	return string.format("ECLIPSE-Innenraum gebaut, %d Interaktionen versetzt", moved)
end
