-- LoginService (Prompt 16): kontrollierter Spieleinstieg.
-- * Bis "Spiel betreten" steht der Charakter verankert in einer eigenen Kabine der Charakter-Lobby (hoch ueber der Stadt).
--   Attribut InLobby = true, Steuerung/HUD sind clientseitig gesperrt, Server-Aktionen ausser Login sind blockiert (Main).
-- * Enter: Profil muss geladen + Charakter erstellt sein -> Aussehen anlegen -> letzte gueltige Position oder Startpunkt.
-- * Letzte Position: alle 15 s gemerkt (nur am Boden, nicht in Wohnung/Haft/Lobby), alle 60 s still ins Profil,
--   beim Verlassen vor dem letzten Speichern (DataService.BeforeRelease).
-- * Pruefung beim Laden: im Kartengebiet, Boden darunter, kein Ueberschneiden mit Wanden -> sonst Ausweichpunkt / Startpunkt.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local MapData = require(Shared.Config.MapData)

local LoginService = {}
local S
local entered = {} -- [player] = true
local pods = {} -- [index] = player
local lastPos = {} -- [player] = { X, Y, Z, T }
local lastEnter = setmetatable({}, { __mode = "k" })
LoginService.LobbyOrigin = Vector3.new(0, 1500, 0)
local POD_SPACING = 80
local MAX_PODS = 40

-- Ladebildschirm-Kamerafahrt: Waehrend des Ladens wird die Stadt um diesen Punkt (Bayfront Downtown / Bucht) gestreamt,
-- der Client fliegt dort mit der Kamera herum (ReplicatedFirst.MiamiLoading). Danach wieder normales Streaming.
local CINEMA_CENTER = Vector3.new(900, 0, -300)
ReplicatedStorage:SetAttribute("LoadingCinema", CINEMA_CENTER)
local focusParts = {}

local function cinemaFocus(player)
	local folder = workspace:FindFirstChild("LoadingFocus") or Instance.new("Folder")
	folder.Name = "LoadingFocus"
	folder.Parent = workspace
	local p = Instance.new("Part")
	p.Name = "Focus_" .. player.UserId
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = CINEMA_CENTER + Vector3.new(0, 60, 0)
	p.Parent = folder
	focusParts[player] = p
	player.ReplicationFocus = p
	-- Skyline gezielt vorladen (mehrere Punkte entlang der Flugbahn), dann darf der Client losfliegen
	task.spawn(function()
		for _, dz in ipairs({ 0, -500, 500 }) do
			if focusParts[player] ~= p then
				return
			end
			pcall(function()
				player:RequestStreamAroundAsync(CINEMA_CENTER + Vector3.new(-350, 120, dz), 20)
			end)
		end
		if focusParts[player] == p then
			player:SetAttribute("CinemaReady", true)
		end
	end)
	task.delay(90, function()
		LoginService.EndCinema(player)
	end)
end

-- normales Streaming (um den Charakter) wiederherstellen
function LoginService.EndCinema(player)
	local p = focusParts[player]
	if p then
		focusParts[player] = nil
		if player.Parent and player.ReplicationFocus == p then
			player.ReplicationFocus = nil
		end
		p:Destroy()
	end
end

function LoginService.Init(services)
	S = services
end

function LoginService.IsEntered(player)
	return entered[player] == true
end

local function podIndex(player)
	for i, p in pairs(pods) do
		if p == player then
			return i
		end
	end
	for i = 1, MAX_PODS do
		if not pods[i] or not pods[i].Parent then
			pods[i] = player
			return i
		end
	end
	return MAX_PODS
end

function LoginService.PodCFrame(i)
	return CFrame.new(LoginService.LobbyOrigin + Vector3.new((i - 1) * POD_SPACING, 0, 0))
end

local function freePod(player)
	for i, p in pairs(pods) do
		if p == player then
			pods[i] = nil
		end
	end
end

-- Charakter in die Lobby-Kabine stellen (verankert)
local function toLobby(player, char)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root or entered[player] or not char.Parent then
		return
	end
	local i = podIndex(player)
	player:SetAttribute("LobbyPod", i)
	player:SetAttribute("InLobby", true)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hip = hum and (hum.HipHeight + root.Size.Y / 2) or 3
	-- Blick zur Kamera (Kamera steht vor der Kabine bei -Z)
	char:PivotTo(LoginService.PodCFrame(i) * CFrame.new(0, 1 + hip, 0) * CFrame.Angles(0, math.rad(180), 0))
	root.Anchored = true
end

-- Positionspruefung ---------------------------------------------------------------------------------------------------
local function excludeList()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, n in ipairs({ "Vehicles", "ApartmentInstances", "CharacterLobby", "ActiveFires" }) do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

-- Liefert eine sichere Stand-CFrame an/nahe pos oder nil
function LoginService.SafeSpawnAt(pos)
	local B = MapData.Bounds
	if typeof(pos) ~= "Vector3" or pos ~= pos or pos.X < B.X0 or pos.X > B.X1 or pos.Z < B.Z0 or pos.Z > B.Z1 or pos.Y < -20 or pos.Y > 600 then
		return nil
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = excludeList()
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = rp.FilterDescendantsInstances
	for _, off in ipairs({ Vector3.zero, Vector3.new(5, 0, 0), Vector3.new(-5, 0, 0), Vector3.new(0, 0, 5), Vector3.new(0, 0, -5), Vector3.new(8, 0, 8), Vector3.new(-8, 0, -8) }) do
		local p = pos + off
		local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -30, 0), rp)
		if hit and hit.Material ~= Enum.Material.Water and (not hit.Instance:IsA("BasePart") or hit.Instance.CanCollide or hit.Instance:IsA("Terrain")) then
			local stand = hit.Position + Vector3.new(0, 3.2, 0)
			local blocked = false
			for _, part in ipairs(workspace:GetPartBoundsInBox(CFrame.new(stand + Vector3.new(0, 0.6, 0)), Vector3.new(2.6, 4.6, 2.6), op)) do
				if part.CanCollide and part.Transparency < 1 then
					blocked = true
					break
				end
			end
			if not blocked then
				return CFrame.new(stand)
			end
		end
	end
	return nil
end

local function startSpawn()
	local sl = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("SpawnPoints") and workspace.Map.SpawnPoints:FindFirstChild("SpawnLocation")
	local base = sl and sl.Position or Vector3.new(286, 1, 126)
	return LoginService.SafeSpawnAt(base + Vector3.new(0, 2, 0)) or CFrame.new(base + Vector3.new(0, 4, 0))
end
LoginService.StartSpawn = startSpawn

-- Einstieg ------------------------------------------------------------------------------------------------------------
function LoginService.Enter(player)
	if entered[player] then
		return false, "Du bist bereits in der Stadt"
	end
	if lastEnter[player] and os.clock() - lastEnter[player] < 2 then
		return false, "Bitte kurz warten"
	end
	lastEnter[player] = os.clock()
	local d = S.DataService.Get(player)
	if not d then
		return false, "Profil wird noch geladen"
	end
	if not d.Character.Created then
		return false, "Erstelle zuerst deinen Charakter"
	end
	local char = player.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then
		player:LoadCharacter()
		char = player.Character or player.CharacterAdded:Wait()
		char:WaitForChild("HumanoidRootPart", 10)
	end
	-- Ziel: letzte gueltige Position, sonst Startpunkt
	local target, where
	local lp = d.Character.LastPosition
	if typeof(lp) == "table" and typeof(lp.X) == "number" then
		target = LoginService.SafeSpawnAt(Vector3.new(lp.X, lp.Y, lp.Z))
		where = target and "last" or "fallback"
	end
	if not target then
		target = startSpawn()
		where = where or "start"
	end
	entered[player] = true
	LoginService.EndCinema(player)
	freePod(player)
	local root = char:FindFirstChild("HumanoidRootPart")
	-- Blickrichtung der gespeicherten Position beibehalten (Yaw), sonst Norden
	local yaw = (typeof(lp) == "table" and typeof(lp.R) == "number") and lp.R or 0
	char:PivotTo(target * CFrame.Angles(0, yaw, 0))
	if root then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
	end
	player:SetAttribute("InLobby", nil)
	player:SetAttribute("LobbyPod", nil)
	player:SetAttribute("Entered", true)
	lastPos[player] = nil
	task.spawn(S.CharacterService.ApplySaved, player)
	if S.JusticeService.OnEnter then
		task.delay(0.5, S.JusticeService.OnEnter, player)
	end
	S.Push(player, "Entered", { Where = where })
	S.Log("Login", player, nil, string.format("Spiel betreten (%s) %s", where, d.Character.Id or ""))
	local msg = (where == "last") and "Willkommen zurueck, %s!" or (where == "fallback" and "Willkommen zurueck, %s! (sicherer Startpunkt - letzte Position war nicht erreichbar)" or "Willkommen in Miami State, %s!")
	return true, string.format(msg, d.Character.FirstName)
end

-- Daten fuer die Charakterauswahl
function LoginService.Info(player)
	LoginService.EndCinema(player) -- Ladebildschirm ist vorbei
	local d = S.DataService.Get(player)
	if not d then
		return false, "Profil wird noch geladen"
	end
	local Factions = require(Shared.Config.Factions)
	local f = Factions[d.Job.Faction] or Factions.Civilian
	local rank = f.Ranks[d.Job.Rank] or f.Ranks[1]
	local lp = d.Character.LastPosition
	local session = player:GetAttribute("SessionStart") and (os.time() - player:GetAttribute("SessionStart")) or 0
	local chars = {}
	if d.Character.Created then
		table.insert(chars, {
			Slot = d.Character.Slot or 1, Id = d.Character.Id, Name = d.Character.FirstName .. " " .. d.Character.LastName,
			Gender = d.Character.Gender, BirthYear = d.Character.BirthYear, Cash = d.Money.Cash, Bank = d.Money.Bank,
			Job = rank.Name .. (d.Job.Faction ~= "Civilian" and (" - " .. f.Name) or ""), WorkJob = d.Work and d.Work.Job or "",
			PlayTime = (d.Stats.PlayTime or 0) + session, Vehicles = #d.Vehicles.Owned, Properties = #d.Properties.Owned,
			Location = (typeof(lp) == "table" and typeof(lp.X) == "number") and MapData.DistrictAt(lp.X, lp.Z) or "Startpunkt (City Hall)",
			Created = d.Character.CreatedAt, LegacyLook = d.Character.Appearance.V ~= 2,
		})
	end
	return true, nil, { Characters = chars, Slots = d.Account.Slots or 1, Entered = entered[player] == true }
end

-- Positionsverfolgung ---------------------------------------------------------------------------------------------------
local function sample(player)
	if not entered[player] or player:GetAttribute("InApartment") or player:GetAttribute("Jailed") or player:GetAttribute("InLobby") then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 or root.Position.Y < -30 then
		return
	end
	if hum.FloorMaterial == Enum.Material.Air and not hum.SeatPart then
		return -- springt/faellt
	end
	if S.CrimeService and S.CrimeService.InVault(player) then
		return -- nicht im verschliessbaren Tresorraum einloggen
	end
	local p = root.Position
	local _, ry = root.CFrame:ToOrientation()
	lastPos[player] = { X = math.floor(p.X * 10) / 10, Y = math.floor(p.Y * 10) / 10, Z = math.floor(p.Z * 10) / 10, R = math.floor(ry * 100) / 100, T = os.time() }
end

local function flush(player)
	local lp = lastPos[player]
	if lp then
		S.DataService.MutateSilent(player, function(d)
			d.Character.LastPosition = lp
		end)
	end
end

function LoginService.Start()
	local function hook(player)
		cinemaFocus(player)
		player.CharacterAdded:Connect(function(char)
			if not entered[player] then
				task.defer(toLobby, player, char)
			end
		end)
		if player.Character and not entered[player] then
			task.defer(toLobby, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		freePod(p)
		LoginService.EndCinema(p)
		entered[p], lastPos[p] = nil, nil
	end)
	-- letzte Position vor dem letzten Speichern sichern
	table.insert(S.DataService.BeforeRelease, function(p)
		sample(p)
		flush(p)
	end)
	task.spawn(function()
		local n = 0
		while true do
			task.wait(15)
			n += 1
			for _, p in ipairs(Players:GetPlayers()) do
				pcall(sample, p)
				if n % 4 == 0 then
					pcall(flush, p)
				end
			end
		end
	end)
end

return LoginService
