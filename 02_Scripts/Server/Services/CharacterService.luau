-- CharacterService: Charaktererstellung, Aussehen, Vorschau, Friseur (Prompt 16).
-- * Ueber Spielerkoepfen wird KEIN Text angezeigt (Prompt 08). Name/Beruf nur in Menues.
-- * Namen: Vor- und Nachname getrennt, 2-16 Buchstaben, keine Zahlen, Roblox-Textfilter (serverseitig).
-- * Aussehen V2 (Config.Appearance): leere HumanoidDescription + Hautton/Koerper/Kleidungsfarben, Haare/Bart/Augenbrauen
--   aus Teilen (Accessoires "AP_*"), Kleidungs-Accessoires "CL_*" (ClothingService). Keine fremden Assets.
-- * Aussehen V0 (Standard fuer neue Charaktere): unveraenderter Roblox-Avatar des Spielers (Outfit, Haut, Haare).
--   Bei der Erstellung wird KEIN Aussehen/Outfit gewaehlt.
-- * Aussehen V1 (alte Charaktere): Roblox-Avatar + Hautton/Groesse/Statur - bleibt unveraendert, bis der Spieler beim
--   Friseur umstellt (dann V2, Hautton wird uebernommen).
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Appearance = require(Shared.Config.Appearance)
local Clothing = require(Shared.Config.Clothing)

local CharacterService = {}
local S, DataService

-- Alte Hauttoene (V1, Index ist so gespeichert) - nicht veraendern
CharacterService.SkinTones = {
	Color3.fromRGB(255, 224, 196), Color3.fromRGB(241, 194, 160), Color3.fromRGB(224, 172, 128), Color3.fromRGB(198, 142, 98),
	Color3.fromRGB(160, 110, 74), Color3.fromRGB(124, 84, 56), Color3.fromRGB(94, 62, 42), Color3.fromRGB(66, 44, 30),
}
local LEGACY_TO_V2_SKIN = { 2, 3, 5, 6, 8, 9, 11, 12 }
local HEIGHTS = { 0.94, 1.0, 1.06 }
local BUILDS = { 0.92, 1.0, 1.1 }
local GENDERS = { m = true, w = true, d = true }
local AP = "AP_"
local lastPreview = setmetatable({}, { __mode = "k" })
local lastBarber = setmetatable({}, { __mode = "k" })

-- Namen ------------------------------------------------------------------------------------------------------
local function cleanName(s)
	if typeof(s) ~= "string" then
		return nil
	end
	s = s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	if #s < 2 or #s > 16 then
		return nil
	end
	-- nur Buchstaben (keine Zahlen/Sonderzeichen), Bindestrich/Apostroph/Leerzeichen dazwischen erlaubt
	if not s:match("^%a[%a%-' ]*%a$") then
		return nil
	end
	return s:sub(1, 1):upper() .. s:sub(2)
end
CharacterService.CleanName = cleanName

local function filtered(text, userId)
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return result
end

-- Keine Kopfanzeigen ------------------------------------------------------------------------------------------
local guarded = setmetatable({}, { __mode = "k" })
local function hideOverhead(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.NameDisplayDistance = 0
		hum.HealthDisplayDistance = 0
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.DisplayName = ""
	end
	if not char or guarded[char] then
		return
	end
	guarded[char] = true
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
	char.DescendantAdded:Connect(function(d)
		if d:IsA("BillboardGui") then
			task.defer(function()
				if d.Parent then
					d:Destroy()
				end
			end)
		end
	end)
end
CharacterService.HideOverhead = hideOverhead

function CharacterService.UpdateTag(player)
	hideOverhead(player.Character)
end

-- Aussehen pruefen ----------------------------------------------------------------------------------------------
local function idx(v, max)
	return typeof(v) == "number" and v == v and v % 1 == 0 and v >= 1 and v <= max
end

-- Liefert eine bereinigte Kopie oder nil, Grund
function CharacterService.ValidateLook(l)
	if typeof(l) ~= "table" then
		return nil, "Ungueltiges Aussehen"
	end
	local out = { V = 2 }
	if not idx(l.Skin, #Appearance.SkinTones) then
		return nil, "Ungueltiger Hautton"
	end
	if not idx(l.Height, #Appearance.Heights) or not idx(l.Build, 3) then
		return nil, "Ungueltige Groesse/Statur"
	end
	if typeof(l.Body) ~= "string" or not Appearance.Find(Appearance.BodyTypes, l.Body) then
		return nil, "Ungueltiges Koerpermodell"
	end
	if typeof(l.Hair) ~= "string" or not Appearance.Find(Appearance.HairStyles, l.Hair) then
		return nil, "Ungueltige Frisur"
	end
	if not idx(l.HairColor, #Appearance.HairColors) then
		return nil, "Ungueltige Haarfarbe"
	end
	if typeof(l.Brows) ~= "string" or not Appearance.Find(Appearance.Brows, l.Brows) then
		return nil, "Ungueltige Augenbrauen"
	end
	if typeof(l.Beard) ~= "string" or not Appearance.Find(Appearance.Beards, l.Beard) then
		return nil, "Ungueltiger Bart"
	end
	out.Skin, out.Height, out.Build, out.Body = l.Skin, l.Height, l.Build, l.Body
	out.Hair, out.HairColor, out.Brows, out.Beard = l.Hair, l.HairColor, l.Brows, l.Beard
	return out
end

-- Start-Outfit pruefen: nur Teile aus Appearance.StarterItems (kostenlos bei der Erstellung)
function CharacterService.ValidateStarterOutfit(o)
	if typeof(o) ~= "table" then
		return nil, "Ungueltiges Outfit"
	end
	local out = {}
	for slot, list in pairs(Appearance.StarterItems) do
		local id = o[slot]
		if id ~= nil and id ~= false then
			if typeof(id) ~= "string" or not table.find(list, id) then
				return nil, "Ungueltiges Kleidungsstueck"
			end
			out[slot] = id
		end
	end
	if not out.Top or not out.Bottom or not out.Shoes then
		return nil, "Oberteil, Hose und Schuhe waehlen"
	end
	for slot in pairs(o) do
		if not Appearance.StarterItems[slot] then
			return nil, "Ungueltiger Bereich"
		end
	end
	return out
end

-- Teile-Accessoires (Haare / Gesicht) -------------------------------------------------------------------------------
-- Griff unsichtbar in der Kopfmitte, sichtbare Teile relativ zur Kopfmitte angeschweisst.
local function headAccessory(char, name, parts)
	local head = char:FindFirstChild("Head")
	local att = head and head:FindFirstChild("HairAttachment")
	if not head or not att or #parts == 0 then
		return nil
	end
	local acc = Instance.new("Accessory")
	acc.Name = AP .. name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	handle.CFrame = head.CFrame
	local a = Instance.new("Attachment")
	a.Name = "HairAttachment"
	a.CFrame = att.CFrame -- Griff sitzt exakt in der Kopfmitte
	a.Parent = handle
	handle.Parent = acc
	for i, p in ipairs(parts) do
		local part = Instance.new("Part")
		part.Name = p.Name or ("P" .. i)
		part.Size = p.Size
		part.Color = p.Color
		part.Material = p.Material or Enum.Material.SmoothPlastic
		part.Transparency = p.Transparency or 0
		if p.Shape then
			part.Shape = p.Shape
		end
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CFrame = head.CFrame * p.Offset
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = handle, part
		w.Parent = part
		part.Parent = acc
	end
	return acc
end

local function hairParts(style, color, h)
	local x, y, z = h.X, h.Y, h.Z
	local P = {}
	local function add(size, offset, shape)
		table.insert(P, { Size = size, Offset = offset, Color = color, Shape = shape })
	end
	local function shortBase()
		add(Vector3.new(x * 1.08, y * 0.22, z * 1.08), CFrame.new(0, y * 0.5, 0))
		add(Vector3.new(x * 1.08, y * 0.55, z * 0.14), CFrame.new(0, y * 0.2, z * 0.5))
		add(Vector3.new(x * 0.07, y * 0.35, z * 0.92), CFrame.new(-x * 0.52, y * 0.28, z * 0.03))
		add(Vector3.new(x * 0.07, y * 0.35, z * 0.92), CFrame.new(x * 0.52, y * 0.28, z * 0.03))
	end
	if style == "Bald" then
		return P
	elseif style == "Buzz" then
		add(Vector3.new(x * 1.03, y * 0.12, z * 1.03), CFrame.new(0, y * 0.47, 0))
		add(Vector3.new(x * 1.03, y * 0.45, z * 0.08), CFrame.new(0, y * 0.22, z * 0.49))
	elseif style == "Short" then
		shortBase()
	elseif style == "SidePart" then
		shortBase()
		add(Vector3.new(x * 0.75, y * 0.16, z * 0.32), CFrame.new(-x * 0.12, y * 0.52, -z * 0.42) * CFrame.Angles(0, 0, math.rad(-8)))
	elseif style == "Curly" then
		for _, o in ipairs({ { 0, 0.5, 0 }, { -0.3, 0.45, -0.25 }, { 0.3, 0.45, -0.25 }, { -0.32, 0.45, 0.25 }, { 0.32, 0.45, 0.25 }, { 0, 0.42, 0.42 }, { -0.4, 0.2, 0.35 }, { 0.4, 0.2, 0.35 } }) do
			add(Vector3.new(x * 0.48, x * 0.48, x * 0.48), CFrame.new(x * o[1], y * o[2], z * o[3]), Enum.PartType.Ball)
		end
	elseif style == "Afro" then
		add(Vector3.new(x * 1.55, x * 1.45, x * 1.55), CFrame.new(0, y * 0.55, z * 0.12), Enum.PartType.Ball)
	elseif style == "Long" or style == "LongCurly" then
		shortBase()
		add(Vector3.new(x * 1.1, y * 1.35, z * 0.18), CFrame.new(0, -y * 0.08, z * 0.52))
		if style == "Long" then
			add(Vector3.new(x * 0.1, y * 1.0, z * 0.55), CFrame.new(-x * 0.56, y * 0.0, z * 0.18))
			add(Vector3.new(x * 0.1, y * 1.0, z * 0.55), CFrame.new(x * 0.56, y * 0.0, z * 0.18))
		else
			for _, s in ipairs({ -1, 1 }) do
				for k = 0, 2 do
					add(Vector3.new(x * 0.34, x * 0.34, x * 0.34), CFrame.new(s * x * 0.55, y * (0.15 - k * 0.32), z * 0.2), Enum.PartType.Ball)
				end
			end
			for k = -1, 1 do
				add(Vector3.new(x * 0.4, x * 0.4, x * 0.4), CFrame.new(k * x * 0.35, -y * 0.7, z * 0.55), Enum.PartType.Ball)
			end
		end
	elseif style == "Ponytail" then
		shortBase()
		add(Vector3.new(y * 0.95, x * 0.28, x * 0.28), CFrame.new(0, -y * 0.05, z * 0.72) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(-15), 0, 0), Enum.PartType.Cylinder)
		add(Vector3.new(x * 0.22, y * 0.12, x * 0.22), CFrame.new(0, y * 0.38, z * 0.62))
	elseif style == "Bun" then
		shortBase()
		add(Vector3.new(x * 0.55, x * 0.55, x * 0.55), CFrame.new(0, y * 0.68, z * 0.3), Enum.PartType.Ball)
	end
	return P
end

local function faceParts(look, h)
	local x, y, z = h.X, h.Y, h.Z
	local hc = Appearance.HairColors[look.HairColor].Color
	local brow = hc:Lerp(Color3.new(0, 0, 0), 0.25)
	local P = {}
	local b = look.Brows
	if b ~= "None" then
		local th = (b == "Thin" and 0.035) or (b == "Thick" and 0.075) or 0.055
		for _, s in ipairs({ -1, 1 }) do
			table.insert(P, { Name = "Brow", Size = Vector3.new(x * 0.14, y * th, 0.05), Offset = CFrame.new(s * x * 0.2, y * 0.2, -z * 0.5 - 0.02) * CFrame.Angles(0, 0, math.rad(-s * 8)), Color = brow })
		end
	end
	local bd = look.Beard
	if bd == "Stubble" then
		table.insert(P, { Name = "Stubble", Size = Vector3.new(x * 0.8, y * 0.3, 0.04), Offset = CFrame.new(0, -y * 0.3, -z * 0.5 - 0.01), Color = hc, Transparency = 0.6 })
	elseif bd == "Mustache" or bd == "Full" then
		table.insert(P, { Name = "Mustache", Size = Vector3.new(x * 0.34, y * 0.07, 0.07), Offset = CFrame.new(0, -y * 0.1, -z * 0.5 - 0.03), Color = hc })
	end
	if bd == "Goatee" then
		table.insert(P, { Name = "Goatee", Size = Vector3.new(x * 0.2, y * 0.2, 0.09), Offset = CFrame.new(0, -y * 0.4, -z * 0.5 - 0.02), Color = hc })
	elseif bd == "Full" then
		table.insert(P, { Name = "Beard", Size = Vector3.new(x * 0.92, y * 0.42, z * 0.3), Offset = CFrame.new(0, -y * 0.33, -z * 0.38), Color = hc })
	end
	return P
end

local function clearAP(char)
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Accessory") and c.Name:sub(1, #AP) == AP then
			c:Destroy()
		end
	end
end

-- Aussehen V2 vollstaendig anlegen. look/outfit optional (Vorschau), sonst aus dem Profil.
function CharacterService.ApplyLook(player, look, outfit)
	local d = DataService.Get(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not d or not hum then
		return false
	end
	look = look or d.Character.Appearance
	outfit = outfit or d.Wardrobe.Current
	if look.V ~= 2 then
		return false
	end
	local body = Appearance.Find(Appearance.BodyTypes, look.Body) or Appearance.BodyTypes[1]
	local skin = Appearance.SkinTones[look.Skin] or Appearance.SkinTones[3]
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor, desc.TorsoColor = skin, skin
	desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = skin, skin, skin, skin
	local hs = (Appearance.Heights[look.Height] or Appearance.Heights[2]).Scale
	local build = BUILDS[look.Build] or 1
	desc.HeightScale = hs
	desc.WidthScale = body.Width * build
	desc.DepthScale = body.Depth * build
	desc.HeadScale = 1
	desc.ProportionScale = body.Proportion
	desc.BodyTypeScale = body.BodyType
	local top, bottom = Clothing.Defs[outfit.Top or ""], Clothing.Defs[outfit.Bottom or ""]
	local onDuty = d.Job.OnDuty and (d.Job.Faction == "Police" or d.Job.Faction == "Fire" or d.Job.Faction == "EMS")
	if top and not onDuty then
		desc.TorsoColor = top.Color
		desc.LeftArmColor = top.Sleeves and top.Color or skin
		desc.RightArmColor = top.Sleeves and top.Color or skin
	end
	if bottom and not onDuty then
		desc.LeftLegColor, desc.RightLegColor = bottom.Color, bottom.Color
	end
	local ok = pcall(function()
		hum:ApplyDescription(desc)
	end)
	if not ok or not char.Parent then
		return false
	end
	clearAP(char)
	local head = char:FindFirstChild("Head")
	if head then
		local hsz = head.Size
		local hair = headAccessory(char, "Hair", hairParts(look.Hair, Appearance.HairColors[look.HairColor].Color, hsz))
		if hair then
			hum:AddAccessory(hair)
		end
		local face = headAccessory(char, "Face", faceParts(look, hsz))
		if face then
			hum:AddAccessory(face)
		end
	end
	if S.ClothingService and S.ClothingService.WearAccessories then
		S.ClothingService.WearAccessories(player, outfit)
	end
	hideOverhead(char)
	return true
end

-- V1 (alte Charaktere): Roblox-Avatar + Hautton/Masse
local function applyLegacy(player)
	local d = DataService.Get(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not d or not hum or not d.Character.Created then
		return
	end
	local a = d.Character.Appearance
	if (a.V or 0) == 0 then
		return -- V0: Roblox-Avatar bleibt unveraendert
	end
	local ok, desc = pcall(function()
		return hum:GetAppliedDescription()
	end)
	if not ok or not desc then
		return
	end
	local skin = CharacterService.SkinTones[a.Skin] or CharacterService.SkinTones[1]
	desc.HeadColor, desc.TorsoColor = skin, skin
	desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = skin, skin, skin, skin
	desc.HeightScale = HEIGHTS[a.Height] or 1
	desc.WidthScale = BUILDS[a.Build] or 1
	desc.DepthScale = BUILDS[a.Build] or 1
	pcall(function()
		hum:ApplyDescription(desc)
	end)
end

function CharacterService.IsV2(player)
	local d = DataService.Get(player)
	return d and d.Character.Appearance and d.Character.Appearance.V == 2
end

-- Eigenen Roblox-Avatar neu laden (nur V1, "eigene Kleidung" im Kleidungsgeschaeft)
function CharacterService.ApplyBase(player)
	if CharacterService.IsV2(player) then
		return CharacterService.ApplyLook(player)
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or player.UserId <= 0 then
		return
	end
	local ok, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	if ok and desc then
		pcall(function()
			hum:ApplyDescription(desc)
		end)
	end
	applyLegacy(player)
end

-- Gespeichertes Aussehen anlegen (Spawn, Respawn, nach Erstellung)
function CharacterService.ApplySaved(player)
	local d = DataService.Get(player)
	if not d or not d.Character.Created then
		return
	end
	if d.Character.Appearance.V == 2 then
		CharacterService.ApplyLook(player)
	else
		applyLegacy(player)
		if CharacterService.AfterAppearance then
			pcall(CharacterService.AfterAppearance, player)
		end
	end
	hideOverhead(player.Character)
end

local function onCharacter(player)
	hideOverhead(player.Character)
	task.wait(0.5)
	CharacterService.ApplySaved(player)
end

-- Vorschau in der Lobby (nicht gespeichert, Takt 0.25 s)
function CharacterService.Preview(player, p)
	if not player:GetAttribute("InLobby") then
		return false, "Vorschau nur in der Charaktererstellung"
	end
	if lastPreview[player] and os.clock() - lastPreview[player] < 0.25 then
		return false
	end
	lastPreview[player] = os.clock()
	local d = DataService.Get(player)
	if d.Character.Created then
		return false, "Charakter existiert bereits"
	end
	local look, err = CharacterService.ValidateLook(typeof(p) == "table" and p.Look)
	if not look then
		return false, err
	end
	local outfit, err2 = CharacterService.ValidateStarterOutfit(typeof(p) == "table" and p.Outfit)
	if not outfit then
		return false, err2
	end
	return CharacterService.ApplyLook(player, look, outfit)
end

-- payload: { FirstName, LastName, Gender, BirthYear } - Aussehen = eigener Roblox-Avatar (V0)
function CharacterService.Create(player, payload)
	if typeof(payload) ~= "table" then
		return false, "Ungueltige Daten"
	end
	local d = DataService.Get(player)
	if not d then
		return false, "Profil nicht geladen"
	end
	if d.Character.Created then
		return false, "Charakter existiert bereits"
	end
	local first, last = cleanName(payload.FirstName), cleanName(payload.LastName)
	if not first then
		return false, "Vorname: 2-16 Buchstaben, keine Zahlen oder Sonderzeichen"
	end
	if not last then
		return false, "Nachname: 2-16 Buchstaben, keine Zahlen oder Sonderzeichen"
	end
	local gender = payload.Gender
	if typeof(gender) ~= "string" or not GENDERS[gender] then
		return false, "Bitte Geschlecht waehlen"
	end
	local by = payload.BirthYear
	if typeof(by) ~= "number" or by % 1 ~= 0 or by < 1940 or by > 2008 then
		return false, "Geburtsjahr 1940-2008"
	end
	local look = { V = 0 }
	local f1, f2 = filtered(first, player.UserId), filtered(last, player.UserId)
	if not f1 or not f2 then
		return false, "Namenspruefung nicht erreichbar, bitte erneut versuchen"
	end
	if f1 ~= first or f2 ~= last then
		return false, "Dieser Name ist nicht erlaubt"
	end
	local id = DataService.NewCharacterId(player.UserId, 1)
	local ok, e = DataService.Mutate(player, "CharacterCreate", function(data)
		if data.Character.Created then
			return false, "Charakter existiert bereits"
		end
		data.Character = {
			Created = true, Id = id, Slot = data.Account.Active or 1, FirstName = first, LastName = last, Gender = gender, BirthYear = by,
			Appearance = look, CreatedAt = os.time(), LastPosition = {},
		}
	end)
	if not ok then
		return false, e
	end
	-- sofort sichern (Charakter darf durch Verlassen nicht verloren gehen)
	task.spawn(DataService.Save, player, false)
	task.spawn(CharacterService.ApplyBase, player)
	print(string.format("[Character] %s hat Charakter %s %s (%s) erstellt", player.Name, first, last, id))
	return true, "Willkommen in Miami State, " .. first .. "!"
end

-- Friseur: Frisur, Haarfarbe, Augenbrauen, Bart. p = { Hair, HairColor, Brows, Beard, Method }
function CharacterService.Barber(player, p)
	if typeof(p) ~= "table" then
		return false, "Ungueltig"
	end
	if lastBarber[player] and os.clock() - lastBarber[player] < 1 then
		return false, "Bitte kurz warten"
	end
	lastBarber[player] = os.clock()
	if not (S.ShopService and S.ShopService.AtShop(player, "Barber")) then
		return false, "Nur im Barber Shop"
	end
	if p.Method ~= "Cash" and p.Method ~= "Bank" then
		return false, "Ungueltige Zahlungsart"
	end
	local d = DataService.Get(player)
	local cur = d.Character.Appearance
	if cur.V ~= 2 then
		-- Roblox-Avatar-Charaktere behalten ihr eigenes Aussehen
		return false, "Dein Aussehen kommt von deinem Roblox-Avatar"
	end
	local base = table.clone(cur)
	base.Hair, base.HairColor, base.Brows, base.Beard = p.Hair, p.HairColor, p.Brows, p.Beard
	local look, err = CharacterService.ValidateLook(base)
	if not look then
		return false, err
	end
	local ok, e = S.EconomyService.Charge(player, p.Method, Appearance.BarberPrice, "Barber Shop")
	if not ok then
		return false, e
	end
	DataService.Mutate(player, "Barber", function(data)
		data.Character.Appearance = look
	end)
	task.spawn(CharacterService.ApplyLook, player)
	return true, string.format("Neuer Look! ($%d)", Appearance.BarberPrice)
end

function CharacterService.Init(services)
	S = services
	DataService = services.DataService
end

function CharacterService.Start()
	local function hook(player)
		player.CharacterAdded:Connect(function(char)
			hideOverhead(char)
			if DataService.Get(player) then
				onCharacter(player)
			end
		end)
		if player.Character then
			hideOverhead(player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	DataService.ProfileLoaded:Connect(function(player)
		if player.Character then
			task.spawn(onCharacter, player)
		end
	end)
	DataService.Changed:Connect(function(player, _, reason)
		if reason == "SetJob" or reason == "Duty" or reason == "Resign" then
			CharacterService.UpdateTag(player)
		end
	end)
end

return CharacterService
