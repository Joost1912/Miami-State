-- Kartendaten fuer Leitstellen-/MDT-Karte und Standortbestimmung (deckungsgleich mit den Bauschritten).
local MapData = {}

MapData.Bounds = { X0 = -1260, X1 = 2240, Z0 = -1840, Z1 = 1120 } -- neue Stadt mit Hafen und South Beach (Schritt 61-69)
-- Landflaechen der Karte: Hauptinsel, Gefaengnisinsel, Bruecke
MapData.LandRects = {
	{ X0 = -1080, X1 = 930, Z0 = -870, Z1 = 870 },
	{ X0 = -1065, X1 = 330, Z0 = 870, Z1 = 1000 }, -- Hafenkai
	{ X0 = 930, X1 = 1409, Z0 = -20, Z1 = 20 }, -- Bruecke
	{ X0 = 1409, X1 = 2110, Z0 = -391, Z1 = 391 }, -- South Beach
	{ X0 = -574, X1 = -26, Z0 = -1793, Z1 = -999 },
	{ X0 = -427, X1 = -393, Z0 = -1002, Z1 = -862 },
}

-- Reihenfolge = Prioritaet bei Ueberschneidung
MapData.Districts = {
	{ Name = "State Prison", X0 = -574, X1 = -26, Z0 = -1793, Z1 = -900, Color = Color3.fromRGB(170, 130, 90) },
	{ Name = "South Beach", X0 = 990, X1 = 2240, Z0 = -500, Z1 = 500, Color = Color3.fromRGB(255, 150, 120) },
	{ Name = "Port Meridian", X0 = -1130, X1 = 780, Z0 = 560, Z1 = 1120, Color = Color3.fromRGB(200, 140, 60) },
	{ Name = "Ocean Drive", X0 = 460, X1 = 990, Z0 = -895, Z1 = 280, Color = Color3.fromRGB(255, 90, 180) },
	{ Name = "Downtown", X0 = -200, X1 = 460, Z0 = -895, Z1 = 280, Color = Color3.fromRGB(70, 140, 230) },
	{ Name = "Business District", X0 = -480, X1 = 1100, Z0 = -895, Z1 = 560, Color = Color3.fromRGB(110, 130, 200) },
	{ Name = "Coconut Grove", X0 = -1130, X1 = -480, Z0 = -895, Z1 = 560, Color = Color3.fromRGB(90, 170, 110) },
}

-- Hauptstrassen (fuer die Kartenzeichnung)
MapData.Roads = {
	{ -1080, -840, -1080, 840, "Street" }, { -780, -840, -780, 840, "Street" }, { -480, -840, -480, 840, "Street" },
	{ -200, -840, -200, 840, "Street" }, { 140, -840, 140, 840, "Boulevard" }, { 460, -840, 460, 840, "Street" },
	{ 780, -840, 780, 840, "Boulevard" }, { -1080, -840, 780, -840, "Street" }, { -1080, -560, 780, -560, "Street" },
	{ -1080, -280, 780, -280, "Street" }, { -1080, 0, 780, 0, "Boulevard" }, { -1080, 280, 780, 280, "Street" },
	{ -1080, 560, 780, 560, "Street" }, { -1080, 840, 780, 840, "Street" }, { -410, -1000, -410, -840, "Bridge" }, { 780, 0, 1440, 0, "Bridge" },
}

-- Wichtige Orte (Markierungen auf der Karte)
MapData.Landmarks = {
	{ Name = "Police HQ", X = -34, Z = -120 }, { Name = "Fire Station", X = -35, Z = 460 },
	{ Name = "Miami General", X = -34, Z = -430 }, { Name = "Jobcenter", X = 379, Z = -32 },
	{ Name = "Sawgrass Motors", X = -780, Z = 410 }, { Name = "Port Meridian", X = -470, Z = 930 }, { Name = "South Beach", X = 1700, Z = 0 },
}

-- Kartenmarker-Kategorien (Stadtkarte + Minimap). Die Orte selbst erzeugt 22_MapExport in MapGeo.POI.
MapData.POICategories = {
	{ Id = "Police", Name = "Polizei", Icon = "🚓", Color = Color3.fromRGB(60, 120, 255), Mini = true },
	{ Id = "Hospital", Name = "Krankenhaus", Icon = "🏥", Color = Color3.fromRGB(235, 60, 70), Mini = true },
	{ Id = "Fire", Name = "Feuerwehr", Icon = "🚒", Color = Color3.fromRGB(255, 110, 40), Mini = true },
	{ Id = "Bank", Name = "Bank / Geldautomat", Icon = "🏧", Color = Color3.fromRGB(70, 200, 120), Mini = true },
	{ Id = "Gas", Name = "Tankstelle", Icon = "⛽", Color = Color3.fromRGB(255, 170, 40), Mini = true },
	{ Id = "Dealership", Name = "Autohaus", Icon = "🚗", Color = Color3.fromRGB(40, 190, 200), Mini = true },
	{ Id = "Workshop", Name = "Werkstatt", Icon = "🔧", Color = Color3.fromRGB(150, 156, 170), Mini = true },
	{ Id = "Port", Name = "Hafen", Icon = "⚓", Color = Color3.fromRGB(70, 110, 190), Mini = false },
	{ Id = "Jeweler", Name = "Juwelier", Icon = "💎", Color = Color3.fromRGB(170, 110, 255), Mini = false },
	{ Id = "Guns", Name = "Waffenhaendler", Icon = "🎯", Color = Color3.fromRGB(200, 120, 60), Mini = false },
	{ Id = "Club", Name = "Clubs & Unterhaltung", Icon = "🎵", Color = Color3.fromRGB(255, 72, 168), Mini = false },
	{ Id = "Shop", Name = "Geschaefte", Icon = "🛍", Color = Color3.fromRGB(64, 224, 255), Mini = false, Detail = true },
	{ Id = "Parking", Name = "Parkhaus", Icon = "🅿", Color = Color3.fromRGB(80, 140, 255), Mini = false, Detail = true },
	{ Id = "Jobs", Name = "Arbeit & Behoerden", Icon = "💼", Color = Color3.fromRGB(200, 150, 90), Mini = true },
	-- Prompt 10
	{ Id = "Home", Name = "Apartments", Icon = "🏢", Color = Color3.fromRGB(120, 200, 140), Mini = true },
	{ Id = "Leisure", Name = "Freizeit", Icon = "🎳", Color = Color3.fromRGB(170, 110, 255), Mini = false, Detail = true },
}

-- Prompt 15: Kartenbereinigung. "Detail"-Kategorien und Geldautomaten erscheinen auf der Stadtkarte erst beim
-- Hineinzoomen (MapData.DetailZoom), auf der Minimap nie. Temporaere/illegale Orte (Dealer, Automaten) kommen
-- nur ueber den Server-Push "NearbyPOI" - also nur in der Naehe des Spielers.
MapData.DetailZoom = 2.2
MapData.NearbyCategories = {
	Dealer = { Id = "Dealer", Name = "Strassenhaendler", Icon = "🕶", Color = Color3.fromRGB(150, 60, 200) },
	Vending = { Id = "Vending", Name = "Snackautomat", Icon = "🥤", Color = Color3.fromRGB(60, 200, 120) },
}
function MapData.IsDetail(p)
	if p[2] == "Geldautomat" then
		return true
	end
	local c = MapData.Category(p[1])
	return c.Detail == true
end

function MapData.Category(id)
	for _, c in ipairs(MapData.POICategories) do
		if c.Id == id then
			return c
		end
	end
	return MapData.POICategories[#MapData.POICategories]
end

function MapData.DistrictAt(x, z)
	for _, d in ipairs(MapData.Districts) do
		if x >= d.X0 and x <= d.X1 and z >= d.Z0 and z <= d.Z1 then
			return d.Name
		end
	end
	return "Stadtgebiet"
end

return MapData
