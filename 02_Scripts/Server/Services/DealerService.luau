-- DealerService (Prompt 15): illegale Strassenhaendler mit wechselnden Standorten.
-- * Kandidaten: Hinterhoefe der Ladenzeilen (Muellcontainer der Stadtueberarbeitung) + Crime.Dealers.ExtraSpots.
-- * Crime.Dealers.Active Dealer gleichzeitig; jeder wechselt nach RotateSeconds an einen anderen Ort (Mindestabstand).
-- * Interaktion mit F ("Dealer ansprechen") oeffnet das Shop-Menue mit dem Katalog Shops.Catalogs.Dealer
--   (Kauf ueber ShopService: Serverpreis, nur Bargeld, nicht im Dienst, Ortspruefung).
-- * Kartenmarker nur fuer Spieler in der Naehe (MapPingService, Crime.Dealers.ShowRadius).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)

local DealerService = {}
local S
local CFG = Crime.Dealers
local folder
local spots = {}
local active = {} -- [index] = { Model, Spot }
local rng = Random.new()

function DealerService.Init(services)
	S = services
end

local DARK = Color3.fromRGB(26, 26, 30)

local function buildDealer(cf, n)
	local m = Instance.new("Model")
	m.Name = "Dealer_" .. n
	local ok, npc = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		local skins = { Color3.fromRGB(230, 180, 140), Color3.fromRGB(180, 120, 80), Color3.fromRGB(110, 70, 45) }
		local skin = skins[rng:NextInteger(1, #skins)]
		desc.HeadColor = skin
		desc.LeftArmColor, desc.RightArmColor = DARK, DARK
		desc.TorsoColor = Color3.fromRGB(40, 40, 46)
		desc.LeftLegColor, desc.RightLegColor = Color3.fromRGB(30, 34, 44), Color3.fromRGB(30, 34, 44)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and npc then
		for _, p in ipairs(npc:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true
			elseif p:IsA("Script") or p:IsA("LocalScript") then
				p:Destroy()
			end
		end
		local h = npc:FindFirstChildOfClass("Humanoid")
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		-- Kapuze (einfaches Teil) und Rucksack
		local head = npc:FindFirstChild("Head")
		if head then
			local hood = Instance.new("Part")
			hood.Name = "Hood"
			hood.Anchored, hood.CanCollide, hood.CanQuery = true, false, false
			hood.Size = Vector3.new(1.6, 1.4, 1.5)
			hood.Color = DARK
			hood.Material = Enum.Material.Fabric
			hood.CFrame = head.CFrame * CFrame.new(0, 0.15, 0.12)
			hood.Parent = npc
		end
		npc.Name = "Body"
		npc:PivotTo(cf * CFrame.new(0, 2.9, 0))
		npc.Parent = m
	end
	-- Kiste neben dem Dealer (Interaktionspunkt mit F)
	local crate = Instance.new("Part")
	crate.Name = "Stash"
	crate.Anchored = true
	crate.Size = Vector3.new(2.4, 1.6, 1.8)
	crate.Color = Color3.fromRGB(70, 56, 40)
	crate.Material = Enum.Material.WoodPlanks
	crate.CFrame = cf * CFrame.new(2.4, 0.8, 0.6)
	crate.Parent = m
	crate:SetAttribute("InteractType", "Shop")
	crate:SetAttribute("ShopId", CFG.Catalog)
	crate:SetAttribute("InteractText", "Dealer ansprechen")
	crate:SetAttribute("ObjectText", "Strassenhaendler")
	crate:SetAttribute("Range", 9)
	crate:SetAttribute("PromptKey", "F")
	m.PrimaryPart = crate
	m:SetAttribute("Dealer", true)
	m.Parent = folder
	CollectionService:AddTag(crate, "Interactable")
	return m
end

local function collectSpots()
	spots = {}
	local refine = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Refinement")
	if refine then
		local params = OverlapParams.new()
		params.RespectCanCollide = true
		for _, d in ipairs(refine:GetDescendants()) do
			if d:IsA("Model") and d.Name == "Dumpster" then
				-- freien Platz neben dem Container suchen (Dealer + Kiste brauchen ca. 6 x 4 Studs)
				local base = d:GetPivot()
				for _, off in ipairs({ Vector3.new(6, 0, 0), Vector3.new(-6, 0, 0), Vector3.new(0, 0, 5), Vector3.new(0, 0, -5) }) do
					local cf = base * CFrame.new(off)
					if #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.2, 0), Vector3.new(6, 5.5, 4), params) == 0 then
						table.insert(spots, CFrame.new(cf.Position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
						break
					end
				end
			end
		end
	end
	for _, v in ipairs(CFG.ExtraSpots or {}) do
		table.insert(spots, CFrame.new(v))
	end
end

local function freeSpot(exceptIndex)
	for _ = 1, 40 do
		local cf = spots[rng:NextInteger(1, #spots)]
		local okDist = true
		for i, a in pairs(active) do
			if i ~= exceptIndex and a.Spot and (a.Spot.Position - cf.Position).Magnitude < CFG.MinSpotDistance then
				okDist = false
			end
		end
		if okDist then
			return cf
		end
	end
	return spots[rng:NextInteger(1, #spots)]
end

local function place(i)
	local a = active[i]
	if a and a.Model then
		a.Model:Destroy()
	end
	local cf = freeSpot(i)
	active[i] = { Spot = cf, Model = buildDealer(cf, i), Until = os.time() + rng:NextInteger(CFG.RotateSeconds[1], CFG.RotateSeconds[2]) }
end

function DealerService.Positions()
	local list = {}
	for i, a in pairs(active) do
		if a.Spot then
			table.insert(list, { Kind = "Dealer", Id = tostring(i), X = a.Spot.Position.X, Z = a.Spot.Position.Z, Name = "Strassenhaendler" })
		end
	end
	return list
end

-- Der Dealer nimmt auch Beute an (Abrechnung bleibt in CrimeService.Fence)
function DealerService.IsNear(player, range)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return false
	end
	for _, a in pairs(active) do
		if a.Model and a.Model.PrimaryPart and (a.Model.PrimaryPart.Position - r.Position).Magnitude <= range then
			return true
		end
	end
	return false
end

-- fuer Tests: Dealer direkt neben einen Spieler setzen
function DealerService._near(player)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return
	end
	local a = active[1]
	if a and a.Model then
		a.Model:Destroy()
	end
	local cf = CFrame.new(r.Position + r.CFrame.LookVector * 8 - Vector3.new(0, 2.9, 0))
	active[1] = { Spot = cf, Model = buildDealer(cf, 1), Until = os.time() + 1200 }
	return cf.Position
end

function DealerService.Start()
	folder = workspace:FindFirstChild("Dealers") or Instance.new("Folder")
	folder.Name = "Dealers"
	folder:ClearAllChildren()
	folder.Parent = workspace
	collectSpots()
	if #spots == 0 then
		warn("[Dealer] keine Standorte gefunden")
		return
	end
	for i = 1, CFG.Active do
		place(i)
	end
	S.MapPingService.Source("Dealer", DealerService.Positions, CFG.ShowRadius)
	task.spawn(function()
		while true do
			task.wait(20)
			for i, a in pairs(active) do
				if os.time() >= (a.Until or 0) then
					place(i)
				end
			end
		end
	end)
end

return DealerService
