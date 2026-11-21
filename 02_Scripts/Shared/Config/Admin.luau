-- Admin-System (Update 3). Zugriff AUSSCHLIESSLICH ueber die echte Roblox-UserId (nie ueber den Namen).
-- Der Server prueft jede Admin-Aktion erneut gegen diese Liste; der Client kann sich keine Rechte geben.
local Admin = {}

-- >>> HIER DIE EIGENE ROBLOX-USERID EINTRAGEN <<<
-- Eingetragen: 5638128490 (Konto "jojotu77", aus dem Studio-Test uebernommen). Weitere IDs mit Komma ergaenzen.
Admin.AdminUserIds = {
	5638128490,
}

Admin.MenuKey = Enum.KeyCode.F6 -- Admin-Menue oeffnen/schliessen
Admin.FlyKey = Enum.KeyCode.G -- Fly-Modus umschalten (nur Admins; F7 belegt Roblox Studio im Test)
Admin.FlySpeeds = { 40, 80, 160, 320 }

-- Obergrenzen je Aktion (Schutz vor Tippfehlern)
Admin.MaxMoney = 10000000
Admin.MaxItems = 100
Admin.MaxStars = 5

-- Schnell-Teleports (Bodenhoehe wird serverseitig per Raycast ermittelt)
Admin.Locations = {
	{ Name = "Polizeiwache", X = -146, Z = 12 },
	{ Name = "Krankenhaus", X = -126, Z = -770 },
	{ Name = "Feuerwache", X = -126, Z = 490 },
	{ Name = "Juwelier", X = -266, Z = -566 },
	{ Name = "Bank", X = -147, Z = -258 },
	{ Name = "Waffenladen", X = 393, Z = -566 },
	{ Name = "Hehler", X = -275, Z = 1104 },
	{ Name = "Rathaus / Jobcenter", X = 287, Z = -40 },
	{ Name = "Autohaus", X = -2693, Z = 800 },
	{ Name = "Hafen", X = -150, Z = 1130 },
	{ Name = "Casino", X = 287, Z = -1630 },
	{ Name = "Strand (Beach Club)", X = 2560, Z = -802 },
	{ Name = "Sawgrass Park", X = -2400, Z = -1000 },
	{ Name = "Marina", X = 1042, Z = -2440 },
}

function Admin.IsAdminId(userId)
	return typeof(userId) == "number" and table.find(Admin.AdminUserIds, userId) ~= nil
end

return Admin
