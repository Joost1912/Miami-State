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
	{ Name = "Polizeiwache", X = -8, Z = -38 },
	{ Name = "Krankenhaus", X = -10, Z = -325 },
	{ Name = "Feuerwache", X = -2, Z = 540 },
	{ Name = "Juwelier", X = 510, Z = 20 },
	{ Name = "Bank", X = 200, Z = -262 },
	{ Name = "Waffenladen", X = -223, Z = -463 },
	{ Name = "Hehler", X = -925, Z = 731 },
	{ Name = "Rathaus / Jobcenter", X = 379, Z = -32 },
	{ Name = "Autohaus", X = -780, Z = 520 },
	{ Name = "Hafen", X = -300, Z = 700 },
	{ Name = "Ocean Drive", X = 810, Z = -200 },
	{ Name = "Strand (Beach Club)", X = 900, Z = -300 },
	{ Name = "Wohnviertel", X = -930, Z = -270 },
	{ Name = "Gefaengnis", X = -410, Z = -950 },
}

function Admin.IsAdminId(userId)
	return typeof(userId) == "number" and table.find(Admin.AdminUserIds, userId) ~= nil
end

return Admin
