-- JobService: Fraktionen, Dienstgrade, Dienststatus und Berechtigungen.
-- * Zivile Rollen sind frei waehlbar; Polizei/Feuerwehr/EMS werden von Admins oder Fuehrungskraeften
--   mit "Faction.ManageRanks" (nur innerhalb der eigenen Fraktion, nur unterhalb des eigenen Rangs) vergeben.
-- * Spieler koennen eigene Berechtigungen nie direkt setzen - alles laeuft ueber diese Pruefungen.
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Factions = require(Shared.Config.Factions)

local JobService = {}
local DataService, S

-- Zusaetzliche Admin-UserIds (Projektinhaber ist automatisch Admin)
JobService.Admins = {}

local function isFaction(id)
	return typeof(id) == "string" and table.find(Factions.Order, id) ~= nil
end

function JobService.IsAdmin(player)
	if JobService._forceNonAdmin then
		return false -- nur fuer Sicherheitstests in Studio
	end
	if RunService:IsStudio() then
		return true -- Studio-Tests
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return table.find(JobService.Admins, player.UserId) ~= nil
end

function JobService.Get(player)
	local d = DataService.Get(player)
	if not d then
		return nil
	end
	local f = Factions[d.Job.Faction] or Factions.Civilian
	local rank = f.Ranks[d.Job.Rank] or f.Ranks[1]
	return d.Job.Faction, d.Job.Rank, rank, f
end

function JobService.HasPermission(player, perm)
	local d = DataService.Get(player)
	if not d then
		return false
	end
	local f = Factions[d.Job.Faction]
	if not f then
		return false
	end
	if table.find(f.Permissions, perm) then
		return true
	end
	for minRank, perms in pairs(f.RankPermissions) do
		if d.Job.Rank >= minRank and table.find(perms, perm) then
			return true
		end
	end
	return false
end

function JobService.IsInFaction(player, factionId, requireDuty)
	local d = DataService.Get(player)
	if not d or d.Job.Faction ~= factionId then
		return false
	end
	return not requireDuty or d.Job.OnDuty
end

local function applyTeam(player)
	local d = DataService.Get(player)
	if not d then
		return
	end
	local team = Teams:FindFirstChild(d.Job.Faction)
	if team then
		player.Team = team
	end
end

-- Zivile Rolle frei waehlen
function JobService.SelectCivilianRole(player, rankIndex)
	if typeof(rankIndex) ~= "number" or rankIndex % 1 ~= 0 or not Factions.Civilian.Ranks[rankIndex] then
		return false, "Ungueltige Rolle"
	end
	local ok, err = DataService.Mutate(player, "SelectCivilian", function(d)
		if d.Job.Faction ~= "Civilian" then
			return false, "Verlasse zuerst deine Fraktion"
		end
		d.Job.Rank = rankIndex
	end)
	return ok, ok and ("Neue Rolle: " .. Factions.Civilian.Ranks[rankIndex].Name) or err
end

-- Schichten (Factions.Shifts) -------------------------------------------------------------------------------
-- Gespeicherter Rang je Fraktion (bleibt nach Schichtende erhalten)
function JobService.ShiftRank(d, factionId)
	local sh = Factions.Shifts[factionId]
	local fd = d.FactionData[factionId]
	local r = fd and fd.Rank or 0
	return math.clamp(math.max(r, sh and sh.StartRank or 1), 1, #Factions[factionId].Ranks)
end

local function departmentOf(factionId, deptId)
	local sh = Factions.Shifts[factionId]
	for _, dep in ipairs(sh and sh.Departments or {}) do
		if dep.Id == deptId then
			return dep
		end
	end
	return nil
end
JobService.DepartmentOf = departmentOf

-- Daten fuer das Schichtfenster am Empfang
function JobService.ShiftInfo(player, factionId)
	local d = DataService.Get(player)
	local sh = Factions.Shifts[factionId]
	if not d or not sh then
		return nil
	end
	local f = Factions[factionId]
	local rank = JobService.ShiftRank(d, factionId)
	local onShift = d.Job.Faction == factionId and d.Job.OnDuty
	if onShift then
		rank = d.Job.Rank
	end
	local fd = d.FactionData[factionId] or {}
	local since = player:GetAttribute("DutySince")
	local hours = ((fd.DutySeconds or 0) + (onShift and since and (os.time() - since) or 0)) / 3600
	-- naechste automatische Befoerderung
	local nextRank, nextHours
	for r, h in pairs(sh.AutoPromote or {}) do
		if r > rank and (not nextRank or r < nextRank) then
			nextRank, nextHours = r, h
		end
	end
	local deps = {}
	for _, dep in ipairs(sh.Departments) do
		table.insert(deps, { Id = dep.Id, Name = dep.Name, Icon = dep.Icon, Color = dep.Color, Desc = dep.Desc, MinRank = dep.MinRank,
			MinRankName = f.Ranks[dep.MinRank].Name, Unlocked = rank >= dep.MinRank, Plain = dep.Uniform and dep.Uniform.Plain or false })
	end
	return {
		Faction = factionId, Name = f.Name, Short = f.Short, Color = f.Color, Desk = sh.Desk,
		Rank = rank, RankName = f.Ranks[rank].Name, Salary = f.Ranks[rank].Salary,
		Hours = math.floor(hours * 10) / 10, NextRank = nextRank and f.Ranks[nextRank].Name, NextHours = nextHours,
		OnShift = onShift, Department = onShift and player:GetAttribute("Department") or nil,
		OtherShift = (d.Job.Faction ~= "Civilian" and d.Job.Faction ~= factionId and d.Job.OnDuty) and Factions[d.Job.Faction].Name or nil,
		Departments = deps,
	}
end

-- am Empfang dieser Fraktion? (Tag "Interactable", InteractType "ShiftDesk", Attribut Faction)
local function atDesk(player, factionId)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return false
	end
	for _, inst in ipairs(game:GetService("CollectionService"):GetTagged("Interactable")) do
		local t = inst:GetAttribute("InteractType")
		if ((t == "ShiftDesk" and inst:GetAttribute("Faction") == factionId) or t == Factions[factionId].DutyLocation) and inst:IsDescendantOf(workspace) then
			local p = S.InteractionService.RootOf(inst)
			if p and (p.Position - r.Position).Magnitude <= 16 then
				return true
			end
		end
	end
	return false
end

-- Schicht beginnen: Fraktion + gespeicherter Rang, sofort im Dienst (Uniform/Ausruestung ueber "Duty"-Listener)
function JobService.StartShift(player, factionId, deptId)
	local sh = typeof(factionId) == "string" and Factions.Shifts[factionId]
	if not sh then
		return false, "Unbekannte Schicht"
	end
	local dep = departmentOf(factionId, deptId)
	if not dep then
		return false, "Unbekannte Abteilung"
	end
	local d = DataService.Get(player)
	if not d then
		return false, "Profil nicht geladen"
	end
	if not atDesk(player, factionId) then
		return false, "Schichtbeginn nur am Empfang (" .. sh.Desk .. ")"
	end
	if d.Job.Faction ~= "Civilian" and d.Job.OnDuty then
		return false, "Beende zuerst deine Schicht bei " .. Factions[d.Job.Faction].Name
	end
	if player:GetAttribute("Cuffed") or player:GetAttribute("Jailed") or player:GetAttribute("Injury") == "Unconscious" then
		return false, "Nicht moeglich"
	end
	if S.WantedService and S.WantedService.Level(player) > 0 then
		return false, "Mit offener Fahndung nimmt dich niemand in den Dienst"
	end
	local rank = JobService.ShiftRank(d, factionId)
	if rank < dep.MinRank then
		return false, dep.Name .. " erst ab Rang " .. Factions[factionId].Ranks[dep.MinRank].Name
	end
	-- ziviler Beruf (Taxi usw.) laeuft nicht parallel
	if player:GetAttribute("OnShift") and S.WorkService then
		pcall(S.WorkService.EndShift, player)
	end
	if d.Job.Faction == "Civilian" then
		player:SetAttribute("PrevCivRank", d.Job.Rank)
	end
	player:SetAttribute("Department", dep.Id)
	local ok, err = DataService.Mutate(player, "Duty", function(data)
		data.FactionData[factionId] = data.FactionData[factionId] or { Badge = 0, Callsign = "", DutySeconds = 0 }
		data.FactionData[factionId].Rank = rank
		data.Job = { Faction = factionId, Rank = rank, OnDuty = true }
	end)
	if not ok then
		player:SetAttribute("Department", nil)
		return false, err
	end
	player:SetAttribute("DutySince", os.time())
	applyTeam(player)
	return true, string.format("Schicht begonnen: %s (%s)", dep.Name, Factions[factionId].Ranks[rank].Name)
end

-- automatische Befoerderung nach Dienststunden (nur bis zum hoechsten Rang in AutoPromote)
local function autoPromote(player, factionId)
	local sh = Factions.Shifts[factionId]
	local d = DataService.Get(player)
	if not sh or not d or not d.FactionData[factionId] then
		return nil
	end
	local fd = d.FactionData[factionId]
	local hours = (fd.DutySeconds or 0) / 3600
	local best = JobService.ShiftRank(d, factionId)
	for r, h in pairs(sh.AutoPromote or {}) do
		if hours >= h and r > best then
			best = r
		end
	end
	if best > (fd.Rank or 0) then
		DataService.Mutate(player, "Promote", function(data)
			data.FactionData[factionId].Rank = best
		end)
		return Factions[factionId].Ranks[best].Name
	end
	return nil
end

-- Schicht beenden (ueberall moeglich): Dienstzeit verbuchen, Rang sichern, wieder Zivilist
function JobService.EndShift(player)
	local d = DataService.Get(player)
	if not d or d.Job.Faction == "Civilian" then
		return false, "Du hast keine Schicht"
	end
	local factionId = d.Job.Faction
	JobService.EndDuty(player)
	local civ = player:GetAttribute("PrevCivRank")
	local ok, err = DataService.Mutate(player, "Resign", function(data)
		data.FactionData[factionId] = data.FactionData[factionId] or { Badge = 0, Callsign = "", DutySeconds = 0 }
		data.FactionData[factionId].Rank = math.max(data.FactionData[factionId].Rank or 0, data.Job.Rank)
		data.Job = { Faction = "Civilian", Rank = (Factions.Civilian.Ranks[civ or 0] and civ) or 1, OnDuty = false }
	end)
	player:SetAttribute("Department", nil)
	player:SetAttribute("PrevCivRank", nil)
	applyTeam(player)
	if not ok then
		return false, err
	end
	local promoted = autoPromote(player, factionId)
	if promoted and S.Push then
		S.Push(player, "Notify", { Text = "Befoerdert: " .. promoted .. " (" .. Factions[factionId].Short .. ")", Kind = "success" })
	end
	return true, "Schicht beendet - Rang und Dienstzeit sind gespeichert"
end

-- Fraktion verlassen = Schicht beenden (Rang bleibt gespeichert)
function JobService.Resign(player)
	return JobService.EndShift(player)
end

-- Fraktion/Rang setzen (actor = ausfuehrender Spieler)
function JobService.SetJob(actor, target, factionId, rankIndex)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or not target.Parent then
		return false, "Spieler nicht gefunden"
	end
	if not isFaction(factionId) then
		return false, "Unbekannte Fraktion"
	end
	local f = Factions[factionId]
	if typeof(rankIndex) ~= "number" or rankIndex % 1 ~= 0 or not f.Ranks[rankIndex] then
		return false, "Unbekannter Dienstgrad"
	end
	local td = DataService.Get(target)
	if not td then
		return false, "Profil nicht geladen"
	end
	local stored = Factions.Shifts[factionId] and JobService.ShiftRank(td, factionId) or (td.Job.Faction == factionId and td.Job.Rank or 0)
	if not JobService.IsAdmin(actor) then
		local aFaction, aRank = JobService.Get(actor)
		if aFaction ~= factionId or actor == target then
			return false, "Keine Berechtigung"
		end
		-- Schichtsystem: Rang (auch ausserhalb der Schicht gespeichert) aendern braucht Faction.ManageRanks
		if not JobService.HasPermission(actor, "Faction.ManageRanks") then
			return false, "Keine Berechtigung (Faction.ManageRanks)"
		end
		if rankIndex >= aRank or stored >= aRank then
			return false, "Nur Raenge unterhalb deines eigenen"
		end
	end
	local ok, err
	if Factions.Shifts[factionId] then
		-- gespeicherten Rang setzen; laeuft gerade eine Schicht in dieser Fraktion, gilt er sofort
		ok, err = DataService.Mutate(target, "SetJob", function(d)
			d.FactionData[factionId] = d.FactionData[factionId] or { Badge = 0, Callsign = "", DutySeconds = 0 }
			d.FactionData[factionId].Rank = rankIndex
			if d.Job.Faction == factionId then
				d.Job.Rank = rankIndex
			end
		end)
	else
		if td.Job.Faction ~= "Civilian" and td.Job.Faction ~= factionId then
			JobService.EndShift(target)
		end
		ok, err = DataService.Mutate(target, "SetJob", function(d)
			d.Job.Faction = factionId
			d.Job.Rank = rankIndex
			d.Job.OnDuty = false
		end)
	end
	applyTeam(target)
	print(string.format("[Jobs] %s setzt %s auf %s/%s", actor.Name, target.Name, factionId, f.Ranks[rankIndex].Name))
	return ok, ok and string.format("%s ist jetzt %s (%s)", target.Name, f.Ranks[rankIndex].Name, f.Short) or err
end

-- Dienstzeit verbuchen (Attribut DutySince wird beim Dienstantritt gesetzt)
function JobService.EndDuty(player)
	local since = player:GetAttribute("DutySince")
	local d = DataService.Get(player)
	if not d or not d.Job.OnDuty then
		return
	end
	DataService.Mutate(player, "Duty", function(data)
		data.Job.OnDuty = false
		if since and data.FactionData[data.Job.Faction] then
			data.FactionData[data.Job.Faction].DutySeconds += math.max(0, os.time() - since)
		end
	end)
	player:SetAttribute("DutySince", nil)
end

function JobService.SetDuty(player, on)
	if typeof(on) ~= "boolean" then
		return false, "Ungueltig"
	end
	local d = DataService.Get(player)
	if not d then
		return false, "Profil nicht geladen"
	end
	-- Schichtsystem: Dienstende = Schicht beenden (ueberall), Dienstbeginn nur am Empfang mit Abteilungswahl
	if not on then
		if d.Job.Faction == "Civilian" then
			return false, "Du hast keine Schicht"
		end
		return JobService.EndShift(player)
	end
	if d.Job.Faction ~= "Civilian" and d.Job.OnDuty then
		return false, "Du bist bereits im Dienst"
	end
	return false, "Schicht am Empfang der Wache beginnen (Abteilung waehlen)"
end

-- Entlassung (Faction.Fire, nur niedrigere Raenge der eigenen Fraktion)
function JobService.Dismiss(actor, target)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or not target.Parent or actor == target then
		return false, "Ungueltiges Ziel"
	end
	local aF, aR = JobService.Get(actor)
	local tF, tR = JobService.Get(target)
	if tF == "Civilian" then
		return false, "Spieler gehoert keiner Fraktion an"
	end
	if not JobService.IsAdmin(actor) and (aF ~= tF or not JobService.HasPermission(actor, "Faction.Fire") or tR >= aR) then
		return false, "Keine Berechtigung"
	end
	JobService.EndDuty(target)
	local ok, err = DataService.Mutate(target, "Dismiss", function(d)
		-- Schicht endet, gespeicherter Rang faellt auf den Einstiegsrang zurueck
		if d.FactionData[tF] then
			d.FactionData[tF].Rank = 0
		end
		d.Job = { Faction = "Civilian", Rank = 1, OnDuty = false }
	end)
	target:SetAttribute("Department", nil)
	applyTeam(target)
	print(string.format("[Jobs] %s entlaesst %s aus %s", actor.Name, target.Name, tF))
	return ok, ok and (target.Name .. " wurde entlassen") or err
end

function JobService.Init(services)
	S = services
	DataService = services.DataService
end

function JobService.Start()
	for i, id in ipairs(Factions.Order) do
		local team = Teams:FindFirstChild(id) or Instance.new("Team")
		team.Name = id
		team.TeamColor = BrickColor.new(Factions[id].Color)
		team.AutoAssignable = (id == "Civilian")
		team.Parent = Teams
		local _ = i
	end
	DataService.ProfileLoaded:Connect(function(player)
		-- Schichtsystem: niemand startet im Dienst. Alte Fraktionszugehoerigkeit -> gespeicherter Rang, dann Zivilist.
		local d = DataService.Get(player)
		if d and d.Job.Faction ~= "Civilian" and Factions.Shifts[d.Job.Faction] then
			local f, r = d.Job.Faction, d.Job.Rank
			DataService.Mutate(player, "ShiftMigrate", function(data)
				data.FactionData[f] = data.FactionData[f] or { Badge = 0, Callsign = "", DutySeconds = 0 }
				data.FactionData[f].Rank = math.max(data.FactionData[f].Rank or 0, r)
				data.Job = { Faction = "Civilian", Rank = 1, OnDuty = false }
			end)
		end
		applyTeam(player)
	end)
end

return JobService
