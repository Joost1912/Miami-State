-- DestructionService (Prompt 15): einheitliches Schlag- und Zerstoerungssystem (Taste F).
-- * Zerstoerbare Objekte: Model mit Tag "Destructible", Attribut DKind ("JewelCase" | "Vending" | ...), MaxHealth,
--   Kind-Teil "Glass" (die Scheibe). Der Service verwaltet Health/State ("Intact" | "Broken") - fuer alle sichtbar.
-- * Schlag: Request "Melee.Strike" { Target = Model | nil }. Server prueft Abstand (Crime.Melee.Reach), Blickrichtung,
--   Takt (Crime.Melee.Cooldown), Zustand des Spielers und des Objekts; Schaden 1 bzw. Schlagwaffe (WeaponDamage).
-- * Treffer: Risse in der Scheibe, Aufprall-Sound. Zerstoert: Scheibe weg, Scherben am Boden, Glas-Sound.
-- * Arten registrieren Logik: DestructionService.RegisterKind(kind, { CanStrike, OnHit, OnBroken })
--   und setzen das Objekt spaeter mit DestructionService.Repair(model) zurueck (z.B. nach Ablauf der Sperrzeit).
-- * Schlagbewegung: der Server bewegt den rechten Arm des Spielers (Motor6D) -> fuer alle Spieler sichtbar.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)

local DestructionService = {}
local S
local kinds = {}
local lastStrike = setmetatable({}, { __mode = "k" })
local swinging = setmetatable({}, { __mode = "k" })
local rng = Random.new()

function DestructionService.Init(services)
	S = services
end

function DestructionService.RegisterKind(kind, handlers)
	kinds[kind] = handlers
end

local function glassOf(model)
	return model:FindFirstChild("Glass", true)
end

local function sound(parent, id, volume, speed)
	if not id or not parent then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.8
	s.PlaybackSpeed = speed or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 7
	s.RollOffMaxDistance = 75
	s.Parent = parent
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end
DestructionService.PlaySound = sound

-- Objekt vorbereiten (beim Start und fuer neu gebaute Objekte)
local function setup(model)
	if not model:IsA("Model") or model:GetAttribute("DSetup") then
		return
	end
	model:SetAttribute("DSetup", true)
	local maxH = model:GetAttribute("MaxHealth") or 3
	model:SetAttribute("Health", maxH)
	model:SetAttribute("State", "Intact")
	local g = glassOf(model)
	if g then
		g:SetAttribute("OrigTransp", g.Transparency)
	end
end

-- Risse auf der Scheibe (je Treffer)
local function addCracks(model, glass, count)
	local fx = model:FindFirstChild("DamageFX") or Instance.new("Folder")
	fx.Name = "DamageFX"
	fx.Parent = model
	local size = glass.Size
	-- die duennste Achse ist die Flaechennormale
	local axis = (size.X <= size.Y and size.X <= size.Z) and "X" or ((size.Y <= size.Z) and "Y" or "Z")
	for _ = 1, count do
		local c = Instance.new("Part")
		c.Name = "Crack"
		c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
		c.Material = Enum.Material.Neon
		c.Color = Color3.fromRGB(235, 245, 255)
		c.Transparency = 0.35
		local len = rng:NextNumber(0.6, 1.8)
		local u, v = rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.4, 0.4)
		local off, rot
		if axis == "X" then
			c.Size = Vector3.new(size.X + 0.04, 0.05, len)
			off = Vector3.new(0, u * size.Y, v * size.Z)
			rot = CFrame.Angles(rng:NextNumber(0, math.pi), 0, 0)
		elseif axis == "Y" then
			c.Size = Vector3.new(len, size.Y + 0.04, 0.05)
			off = Vector3.new(u * size.X, 0, v * size.Z)
			rot = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		else
			c.Size = Vector3.new(len, 0.05, size.Z + 0.04)
			off = Vector3.new(u * size.X, v * size.Y, 0)
			rot = CFrame.Angles(0, 0, rng:NextNumber(0, math.pi))
		end
		c.CFrame = glass.CFrame * CFrame.new(off) * rot
		c.Parent = fx
	end
end

local function shatter(model, glass)
	glass.Transparency = 1
	glass.CanCollide = false
	glass.CanQuery = false
	local fx = model:FindFirstChild("DamageFX") or Instance.new("Folder")
	fx.Name = "DamageFX"
	fx.Parent = model
	for _, c in ipairs(fx:GetChildren()) do
		if c.Name == "Crack" then
			c:Destroy()
		end
	end
	-- Scherben am Boden unter der Scheibe
	local base = glass.Position
	local floorY = base.Y - glass.Size.Y / 2
	local ray = workspace:Raycast(base, Vector3.new(0, -12, 0))
	if ray then
		floorY = ray.Position.Y
	end
	for _ = 1, 8 do
		local s = Instance.new("WedgePart")
		s.Name = "Shard"
		s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = true, false, false, false, false
		s.Material = Enum.Material.Glass
		s.Color = Color3.fromRGB(200, 230, 240)
		s.Transparency = 0.35
		s.Size = Vector3.new(0.08, rng:NextNumber(0.2, 0.6), rng:NextNumber(0.3, 0.8))
		s.CFrame = CFrame.new(base.X + rng:NextNumber(-1.6, 1.6), floorY + 0.05, base.Z + rng:NextNumber(-1.6, 1.6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.rad(90))
		s.Parent = fx
	end
end

-- Zuruecksetzen: Scheibe ganz, Risse/Scherben weg, volle Haltbarkeit
function DestructionService.Repair(model)
	local g = glassOf(model)
	if g then
		g.Transparency = g:GetAttribute("OrigTransp") or 0.6
		g.CanCollide = true
		g.CanQuery = true
	end
	local fx = model:FindFirstChild("DamageFX")
	if fx then
		fx:Destroy()
	end
	model:SetAttribute("Health", model:GetAttribute("MaxHealth") or 3)
	model:SetAttribute("State", "Intact")
end

-- Schlagbewegung (Server -> fuer alle sichtbar): rechter Arm nach vorn und zurueck
-- Roblox-eigene Schlag-Animation (Standard "toolslash" des R15-Animate-Skripts) - funktioniert auch mit dem neuen
-- Avatar-Rig (AnimationConstraint statt Motor6D). Abspielen ueber den Animator auf dem Server repliziert zu allen.
local SLASH_R15 = "rbxassetid://522635514"
local tracks = setmetatable({}, { __mode = "k" })
local function swing(player)
	local char = player.Character
	if not char or swinging[char] then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and hum.RigType == Enum.HumanoidRigType.R15 then
		swinging[char] = true
		local ok = pcall(function()
			local tr = tracks[animator]
			if not tr then
				local a = Instance.new("Animation")
				a.AnimationId = SLASH_R15
				tr = animator:LoadAnimation(a)
				tr.Priority = Enum.AnimationPriority.Action
				tracks[animator] = tr
			end
			tr:Play(0.05, 1, 1.6)
		end)
		task.wait(0.3)
		swinging[char] = nil
		if ok then
			return
		end
	end
	local shoulder = (char:FindFirstChild("RightUpperArm") and char.RightUpperArm:FindFirstChild("RightShoulder"))
		or (char:FindFirstChild("Torso") and char.Torso:FindFirstChild("Right Shoulder"))
	if not shoulder or not shoulder:IsA("Motor6D") then
		return
	end
	swinging[char] = true
	local base = shoulder.C0
	local r15 = shoulder.Name == "RightShoulder"
	local forward = r15 and base * CFrame.Angles(math.rad(95), 0, math.rad(-10)) or base * CFrame.Angles(0, 0, math.rad(90))
	local t1 = TweenService:Create(shoulder, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C0 = forward })
	t1:Play()
	t1.Completed:Wait()
	local t2 = TweenService:Create(shoulder, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { C0 = base })
	t2:Play()
	t2.Completed:Wait()
	swinging[char] = nil
end

local function blocked(player)
	if player:GetAttribute("Cuffed") or player:GetAttribute("Jailed") or player:GetAttribute("Injury") == "Unconscious" or player:GetAttribute("Carried") then
		return "Nicht moeglich"
	end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return "Nicht moeglich"
	end
	if h.SeatPart then
		return "Nicht im Fahrzeug"
	end
	return nil
end

local function damageOf(player)
	local id = S.WeaponService and S.WeaponService.Equipped(player)
	return (id and Crime.Melee.WeaponDamage[id]) or Crime.Melee.BareDamage
end

-- Request "Melee.Strike"
function DestructionService.Strike(player, target)
	local now = os.clock()
	if lastStrike[player] and now - lastStrike[player] < Crime.Melee.Cooldown then
		return false, nil -- zu schnell: still ignorieren (Spam)
	end
	local why = blocked(player)
	if why then
		return false, why
	end
	lastStrike[player] = now
	task.spawn(swing, player)
	if target == nil then
		return true, nil, { Hit = false }
	end
	if typeof(target) ~= "Instance" or not target:IsA("Model") or not CollectionService:HasTag(target, "Destructible") or not target:IsDescendantOf(workspace) then
		return true, nil, { Hit = false }
	end
	setup(target)
	local glass = glassOf(target)
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	if not glass or not root then
		return true, nil, { Hit = false }
	end
	-- Abstand zur naechsten Stelle der Scheibe + grobe Blickrichtung
	local rel = glass.CFrame:PointToObjectSpace(root.Position)
	local half = glass.Size / 2
	local closest = glass.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z)))
	local flat = Vector3.new(closest.X - root.Position.X, 0, closest.Z - root.Position.Z)
	if flat.Magnitude > Crime.Melee.Reach then
		return false, "Zu weit entfernt"
	end
	if flat.Magnitude > 1.5 and root.CFrame.LookVector:Dot(flat.Unit) < 0.15 then
		return true, nil, { Hit = false }
	end
	if target:GetAttribute("State") ~= "Intact" then
		return true, nil, { Hit = false, State = target:GetAttribute("State") }
	end
	local kind = kinds[target:GetAttribute("DKind")]
	if kind and kind.CanStrike then
		local ok, msg = kind.CanStrike(player, target)
		if not ok then
			return false, msg
		end
	end
	local hp = (target:GetAttribute("Health") or 3) - damageOf(player)
	target:SetAttribute("Health", math.max(0, hp))
	target:SetAttribute("LastHitBy", player.UserId)
	sound(glass, Crime.Sounds.Punch, Crime.Sounds.Volume.Punch, rng:NextNumber(0.92, 1.06))
	if kind and kind.OnHit then
		task.spawn(kind.OnHit, player, target)
	end
	if hp > 0 then
		addCracks(target, glass, 3)
		return true, nil, { Hit = true, Health = hp, Max = target:GetAttribute("MaxHealth") }
	end
	target:SetAttribute("State", "Broken")
	shatter(target, glass)
	sound(glass, Crime.Sounds.Glass, Crime.Sounds.Volume.Glass, 1)
	if S.Log then
		S.Log("Destroy", player, nil, tostring(target:GetAttribute("DKind")) .. " " .. target:GetFullName():sub(-40))
	end
	if kind and kind.OnBroken then
		task.spawn(kind.OnBroken, player, target)
	end
	return true, nil, { Hit = true, Broken = true }
end

function DestructionService.Start()
	for _, m in ipairs(CollectionService:GetTagged("Destructible")) do
		setup(m)
	end
	CollectionService:GetInstanceAddedSignal("Destructible"):Connect(setup)
end

return DestructionService
