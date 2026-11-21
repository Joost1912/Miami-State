-- Wetter (Update 3): gelegentlicher Nebel + dynamische Fensterbeleuchtung. Wird vom DayNightController (Server) gelesen.
local Weather = {}

Weather.Fog = {
	Enabled = true,
	CheckEvery = 150, -- Sekunden (Echtzeit) zwischen zwei Wuerfelversuchen, solange kein Nebel liegt
	ChanceNight = 0.32, -- Wahrscheinlichkeit pro Versuch zwischen 18 und 7 Uhr
	ChanceDay = 0.04, -- tagsueber sehr selten (Morgendunst)
	Duration = { 240, 540 }, -- Sekunden, die ein Nebelereignis anhaelt
	FadeSeconds = 75, -- weiches Ein-/Ausblenden
	Levels = { -- Staerke 0..1 und Gewicht
		{ Name = "Leichter Dunst", Level = 0.3, Weight = 5 },
		{ Name = "Nebel", Level = 0.55, Weight = 3 },
		{ Name = "Dichter Nebel", Level = 0.8, Weight = 1 },
	},
	-- Umrechnung Staerke -> Atmosphere (bei 1.0). Begrenzung haelt das Fahren immer moeglich.
	MaxDensityAdd = 0.32,
	MaxHazeAdd = 2.2,
	FogColor = Color3.fromRGB(170, 178, 190),
}

-- Anteil beleuchteter Fenster je Uhrzeit (0..1). Fenster schalten nacheinander (nicht alle gleichzeitig).
Weather.Windows = {
	Curve = {
		{ T = 0.0, F = 0.32 }, { T = 2.0, F = 0.2 }, { T = 4.5, F = 0.12 }, { T = 6.0, F = 0.1 }, { T = 8.0, F = 0.05 },
		{ T = 16.5, F = 0.05 }, { T = 18.2, F = 0.24 }, { T = 19.5, F = 0.55 }, { T = 21.0, F = 0.68 }, { T = 23.0, F = 0.5 },
		{ T = 24.0, F = 0.32 },
	},
	UpdateEvery = 8, -- Sekunden zwischen zwei Abgleichen (nur geaenderte Fenster werden angefasst)
	ReshuffleEvery = 240, -- Sekunden: ein kleiner Teil der Fenster wechselt dauerhaft die "Bewohner"-Zufallszahl
	ReshuffleShare = 0.04,
	Brightness = { 0.0, 0.35 }, -- Transparenz-Spanne leuchtender Fenster (unterschiedliche Helligkeit)
}

return Weather
