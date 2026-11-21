-- AdminService (Update 3): Admin-Werkzeuge NUR fuer Config.Admin.AdminUserIds (echte Roblox-UserId).
-- * Einziger Einstieg: Request "Admin.Do" { Cmd, Target?, ... } -> jede Aktion prueft zuerst serverseitig IsAdmin.
-- * Der Client erfaehrt seinen Admin-Status nur per privatem Push "AdminReady" (normale Spieler bekommen nichts).
-- * Geld/Gegenstaende ueber die bestehenden Systeme (EconomyService, InventoryService, WantedService ...), Protokoll per S.Log.
-- * Fly/No-Clip laufen clientseitig (Physik gehoert dem Client), werden aber nur nach Freigabe durch den Server angeboten;
--   das Attribut "AdminFly" setzt ausschliesslich der Server.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Admin = require(Shared.Config.Admin)
local Items = require(Shared.Config.Items)
local Crime = require(Shared.Config.Crime)

local AdminService = {}
local S
local lastCmd = setmetatable({}, { __mode = "k" })

function AdminService.Init(services)
	S = services
end

function AdminService.IsAdmin(player)
	return typeof(player) == "Instance" and player:IsA("Player") and Admin.IsAdminId(player.UserId)
end

local function int(v, lo, hi)
	v = tonumber(v)
	if not v or v ~= v then
		return nil
	end
	v = math.floor(v)
	if v < lo or v > hi then
		return nil
	end
	return v
end

local function targetOf(admin, p)
	if p.Target == nil or p.Target == admin.UserId then
		return admin
	end
	local t = typeof(p.Target) == "number" and Players:GetPlayerByUserId(p.Target)
	return (t and S.DataService.Get(t)) and t or nil
end

local function root(p)
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end

local function groundAt(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then
			table.insert(ex, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
	return hit and hit.Position.Y or 2
end

local function teleport(p, pos)
	local r = root(p)
	if not r then
		return false
	end
	local h = p.Character:FindFirstChildOfClass("Humanoid")
	if h and h.SeatPart then
		h.Sit = false
		task.wait(0.1)
	end
	p.Character:PivotTo(CFrame.new(pos + Vector3.new(0, 3.5, 0)))
	return true
end

-- Liste fuer das Menue (Spieler, Gegenstaende, Orte, Fahrzeuge, verfuegbare Tests)
function AdminService.Catalog(admin)
	local players = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = S.DataService.Get(p)
		table.insert(players, {
			UserId = p.UserId, Name = p.Name,
			RP = d and d.Character and (d.Character.FirstName .. " " .. d.Character.LastName) or "",
			Stars = d and d.Record.WantedLevel or 0, Cash = d and d.Money.Cash or 0, Bank = d and d.Money.Bank or 0,
			Faction = d and d.Job.Faction or "", Injury = p:GetAttribute("Injury"),
		})
	end
	local items = {}
	for id, def in pairs(Items.Defs) do
		table.insert(items, { Id = id, Name = def.Name, Category = def.Category, Weapon = def.Weapon ~= nil, Illegal = def.Illegal == true })
	end
	table.sort(items, function(a, b)
		return a.Name < b.Name
	end)
	local vehicles = {}
	for _, m in ipairs(require(Shared.Config.Vehicles).Models) do
		table.insert(vehicles, { Id = m.Id, Name = m.Name })
	end
	local locs = {}
	for i, l in ipairs(Admin.Locations) do
		table.insert(locs, { Index = i, Name = l.Name })
	end
	return { Players = players, Items = items, Vehicles = vehicles, Locations = locs, FlySpeeds = Admin.FlySpeeds, Fog = Lighting:GetAttribute("FogForce"), Clock = Lighting.ClockTime }
end

local CMDS = {}

-- A. Spielerfunktionen ------------------------------------------------------------------------------------------
CMDS.GiveMoney = function(admin, t, p)
	local amount = int(p.Amount, 1, Admin.MaxMoney)
	local acc = p.Account
	if not amount then
		return false, "Betrag ungueltig"
	end
	if acc == "Black" then
		S.DataService.Mutate(t, "Admin", function(d)
			d.Crime.BlackMoney = (d.Crime.BlackMoney or 0) + amount
		end)
		S.WantedService.PushState(t)
		return true, string.format("%s: +$%d Schwarzgeld", t.Name, amount)
	end
	if acc ~= "Cash" and acc ~= "Bank" then
		return false, "Konto ungueltig"
	end
	local ok = S.EconomyService.Credit(t, acc, amount, "Admin")
	return ok ~= false, string.format("%s: +$%d %s", t.Name, amount, acc == "Cash" and "Bargeld" or "Konto")
end

CMDS.GiveItem = function(admin, t, p)
	local id = p.ItemId
	local n = int(p.Count, 1, Admin.MaxItems)
	if typeof(id) ~= "string" or not Items.Defs[id] then
		return false, "Unbekannter Gegenstand"
	end
	if not n then
		return false, "Menge ungueltig"
	end
	local can, err = S.InventoryService.CanAdd(S.DataService.Get(t), id, n)
	if not can then
		return false, err or "Kein Platz"
	end
	local ok = S.InventoryService.Add(t, id, n, "Admin")
	if ok and Items.Defs[id].Weapon and Items.Defs[id].Weapon.Mag and p.Loaded then
		S.DataService.Mutate(t, "Admin", function(d)
			d.Weapons.Loaded[id] = Items.Defs[id].Weapon.Mag
		end)
	end
	return ok == true, ok and string.format("%s: %dx %s", t.Name, n, Items.Defs[id].Name) or "Fehlgeschlagen"
end

CMDS.Heal = function(admin, t)
	if t:GetAttribute("Injury") == "Unconscious" and S.MedicalService.AdminRevive then
		S.MedicalService.AdminRevive(t)
		return true, t.Name .. " wiederbelebt"
	end
	local h = t.Character and t.Character:FindFirstChildOfClass("Humanoid")
	if not h then
		return false, "Kein Charakter"
	end
	S.MedicalService.Heal(t, h.MaxHealth, h.MaxHealth)
	return true, t.Name .. " geheilt"
end

CMDS.Revive = function(admin, t)
	if not S.MedicalService.AdminRevive then
		return false, "Nicht unterstuetzt"
	end
	S.MedicalService.AdminRevive(t)
	return true, t.Name .. " wiederbelebt"
end

CMDS.Stamina = function(admin, t)
	S.Push(t, "Stamina", { Refill = 1 })
	return true, t.Name .. ": Ausdauer aufgefuellt"
end

CMDS.Stars = function(admin, t, p)
	local delta = int(p.Delta, -Admin.MaxStars, Admin.MaxStars)
	if not delta then
		return false, "Ungueltig"
	end
	local lvl = math.clamp(S.WantedService.Level(t) + delta, 0, Crime.MaxWantedLevel)
	if lvl == 0 then
		S.WantedService.Clear(t, admin)
	else
		S.WantedService.Set(t, lvl, "Admin", admin)
	end
	return true, string.format("%s: %d Stern(e)", t.Name, lvl)
end

CMDS.GoTo = function(admin, t)
	local r = root(t)
	if not r or t == admin then
		return false, "Nicht moeglich"
	end
	teleport(admin, r.Position + r.CFrame.LookVector * 4)
	return true, "Zu " .. t.Name .. " teleportiert"
end

CMDS.Bring = function(admin, t)
	local r = root(admin)
	if not r or t == admin then
		return false, "Nicht moeglich"
	end
	teleport(t, r.Position + r.CFrame.LookVector * 4)
	return true, t.Name .. " geholt"
end

-- B. Eigene Funktionen -------------------------------------------------------------------------------------------
CMDS.Location = function(admin, _, p)
	local l = Admin.Locations[int(p.Index, 1, #Admin.Locations) or 0]
	if not l then
		return false, "Unbekannter Ort"
	end
	teleport(admin, Vector3.new(l.X, groundAt(l.X, l.Z), l.Z))
	return true, "Teleport: " .. l.Name
end

CMDS.TeleportXZ = function(admin, _, p)
	local x, z = tonumber(p.X), tonumber(p.Z)
	if not x or not z or math.abs(x) > 20000 or math.abs(z) > 20000 then
		return false, "Ungueltige Koordinaten"
	end
	teleport(admin, Vector3.new(x, groundAt(x, z), z))
	return true, string.format("Teleport %d / %d", x, z)
end

CMDS.Fly = function(admin, _, p)
	admin:SetAttribute("AdminFly", p.On == true)
	return true, p.On and "Fly-Modus an" or "Fly-Modus aus"
end

-- C. Testfunktionen -----------------------------------------------------------------------------------------------
CMDS.ResetJeweler = function()
	for _, c in ipairs(game:GetService("CollectionService"):GetTagged("Destructible")) do
		if c:GetAttribute("DKind") == "JewelCase" then
			S.CrimeService.ResetCase(c)
		end
	end
	return true, "Juwelier-Vitrinen zurueckgesetzt"
end
CMDS.ResetBank = function()
	S.CrimeService._resetAll()
	return true, "Bank + Juwelier zurueckgesetzt"
end
CMDS.ResetVending = function()
	local n = 0
	for _, m in ipairs(game:GetService("CollectionService"):GetTagged("Destructible")) do
		if m:GetAttribute("DKind") == "Vending" then
			S.VendingService.Reset(m)
			n += 1
		end
	end
	return true, n .. " Automaten zurueckgesetzt"
end
CMDS.TestAlert = function(admin)
	local r = root(admin)
	S.CrimeService.Alert("AdminTest" .. os.clock(), "VendingRobbery", "TEST: Admin-Meldung", r and r.Position or Vector3.zero, "Testmeldung aus dem Admin-Menue", 0)
	return true, "PD-Testmeldung gesendet"
end
CMDS.TestInjury = function(admin)
	S.MedicalService.Damage(admin, 85, "Admin-Test")
	return true, "Du bist verletzt (Medic-Test)"
end
CMDS.Fog = function(_, _, p)
	local lvl = tonumber(p.Level)
	if lvl == nil then
		Lighting:SetAttribute("FogForce", nil)
		return true, "Nebel: automatisch"
	end
	Lighting:SetAttribute("FogForce", math.clamp(lvl, 0, 1))
	return true, string.format("Nebel erzwungen: %d %%", math.floor(lvl * 100))
end
CMDS.Time = function(_, _, p)
	local h = tonumber(p.Hour)
	if not h or h < 0 or h >= 24 then
		return false, "Uhrzeit ungueltig"
	end
	Lighting.ClockTime = h
	return true, string.format("Uhrzeit %02d:00", math.floor(h))
end
CMDS.Vehicle = function(admin, _, p)
	local r = root(admin)
	if not r or typeof(p.Model) ~= "string" then
		return false, "Ungueltig"
	end
	local old = S.VehicleService.GetOwned(admin, "Admin")
	if old then
		S.VehicleService.Despawn(old)
	end
	local cf = CFrame.new(r.Position + r.CFrame.LookVector * 10) * (r.CFrame - r.CFrame.Position)
	local m, err = S.VehicleService.Spawn(admin, p.Model, cf, "Admin")
	return m ~= nil, m and ("Fahrzeug gespawnt: " .. p.Model) or err
end
CMDS.Dealer = function(admin)
	return true, "Dealer bei " .. tostring(S.DealerService._near(admin))
end
CMDS.ClearCrime = function(admin, t)
	S.WantedService.Clear(t, admin)
	return true, t.Name .. ": Fahndung beendet"
end

-- Request "Admin.Do"
function AdminService.Do(player, p)
	if not AdminService.IsAdmin(player) then
		S.Log("AdminDenied", player, nil, typeof(p) == "table" and tostring(p.Cmd) or "?")
		return false, "Keine Berechtigung"
	end
	if typeof(p) ~= "table" or typeof(p.Cmd) ~= "string" then
		return false, "Ungueltig"
	end
	if p.Cmd == "Catalog" then
		return true, nil, AdminService.Catalog(player)
	end
	local fn = CMDS[p.Cmd]
	if not fn then
		return false, "Unbekannter Befehl"
	end
	if lastCmd[player] and os.clock() - lastCmd[player] < 0.25 then
		return false, "Zu schnell"
	end
	lastCmd[player] = os.clock()
	local t = targetOf(player, p)
	if not t then
		return false, "Spieler nicht gefunden"
	end
	local ok, msg = fn(player, t, p)
	S.Log("Admin", player, t ~= player and t or nil, p.Cmd .. " " .. tostring(msg))
	return ok, msg
end

function AdminService.Start()
	local function announce(p)
		if AdminService.IsAdmin(p) then
			task.delay(3, function()
				if p.Parent then
					S.Push(p, "AdminReady", { Key = Admin.MenuKey.Name, FlyKey = Admin.FlyKey.Name })
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(announce)
	for _, p in ipairs(Players:GetPlayers()) do
		announce(p)
	end
	-- Fly-Freigabe faellt beim Verlassen/Respawn nicht auf andere Spieler: Attribut gehoert dem jeweiligen Spieler
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			if p:GetAttribute("AdminFly") and not AdminService.IsAdmin(p) then
				p:SetAttribute("AdminFly", nil)
			end
		end)
	end)
end

return AdminService
