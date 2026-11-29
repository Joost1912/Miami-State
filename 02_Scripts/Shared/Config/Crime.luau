-- Kriminalitaet (Prompt 09, Umbau Prompt 15): rein fiktive, abstrakte Gameplay-Mechaniken.
-- Der Server rechnet AUSSCHLIESSLICH mit diesen Werten (Clients zeigen sie nur an). Alle Zeiten in Sekunden.
local rgb = Color3.fromRGB
local Crime = {}

-- Fahndungssterne (Record.WantedLevel = Anzahl Sterne). Duration = Countdown, nach dem ALLE Sterne verfallen
-- (laeuft nur online, nicht in Haft und nicht waehrend einer aktiven Verfolgung durch die Polizei).
Crime.MaxWantedLevel = 5
Crime.WantedLevels = {
	[0] = { Name = "Unauffaellig", Color = rgb(80, 220, 140), Duration = 0 },
	[1] = { Name = "Gesucht", Color = rgb(255, 210, 90), Duration = 180 },
	[2] = { Name = "Gesucht", Color = rgb(255, 180, 70), Duration = 300 },
	[3] = { Name = "Hoch gesucht", Color = rgb(255, 140, 60), Duration = 420 },
	[4] = { Name = "Prioritaetsfahndung", Color = rgb(255, 90, 70), Duration = 600 },
	[5] = { Name = "Staatsweite Fahndung", Color = rgb(255, 50, 70), Duration = 900 },
}
-- Sterne je Straftat (werden zur aktuellen Anzahl addiert, maximal MaxWantedLevel). Countdown startet neu.
Crime.Stars = {
	Jeweler = 2, -- Vitrine im Juwelier eingeschlagen
	Bank = 4, -- Tresor gesprengt
	Vending = 1, -- Automat aufgebrochen
	MDTWanted = 1, -- Fahndung durch die Polizei (mindestens)
	Warrant = 2, -- Haftbefehl (mindestens)
}
-- Aktive Verfolgung: Polizist im Dienst in diesem Umkreis (mit Sichtlinie) -> Countdown pausiert ("Pause")
-- oder wird auf die volle Zeit der aktuellen Stufe zurueckgesetzt ("Reset").
Crime.Pursuit = { Radius = 110, LineOfSight = true, Rule = "Pause", GraceSeconds = 8 }

-- Schwarzgeld: illegale Einnahmen werden waehrend der Fahndung zurueckgehalten (Profil Crime.BlackMoney) und
-- nach Ablauf aller Sterne automatisch aufs Bankkonto gebucht. Bei Inhaftierung wird es beschlagnahmt.
Crime.BlackMoney = { PayoutAccount = "Bank" }

-- Polizei
Crime.ArrestReward = 2000 -- an den inhaftierenden Beamten, nur wenn der Taeter gesucht war (einmal je Inhaftierung)
Crime.JailMinutesPerStar = 2 -- Mindesthaft = Sterne x Minuten (zusaetzlich zu den Tatbestaenden, max. Police.MaxJailMinutes)

-- Schlag-/Zerstoerungssystem (Taste F)
Crime.Melee = {
	Reach = 7.5, -- Studs zwischen Spieler und Ziel
	Cooldown = 0.55, -- Sekunden zwischen zwei Schlaegen (serverseitig)
	BareDamage = 1, -- Schaden je Faustschlag
	WeaponDamage = { BaseballBat = 2, PoliceBaton = 2 }, -- Schlagwaffen in der Hand
}

-- Soundeffekte (freie Creator-Store-Audios)
Crime.Sounds = {
	Punch = "rbxassetid://132504023010884", -- Treffer
	Glass = "rbxassetid://132535085898211", -- Glas bricht
	Explosion = "rbxassetid://138533090376585", -- Tresor gesprengt
	-- Abgestimmte Lautstaerken: nichts ist ploetzlich laut, Alarm bleibt im Hintergrund
	Volume = { Punch = 0.16, Glass = 0.24, Explosion = 0.42, Beep = 0.09, Alarm = 0.05, AlarmPings = 5, AlarmInterval = 2.4, PoliceAlert = 0.14, Metal = 0.16, Vending = 0.14 },
}

-- Juwelier: Vitrinen einschlagen, Schmuck einzeln entnehmen
Crime.Jeweler = {
	Name = "Miami Gold Jewelers",
	CaseHealth = 4, -- Treffer bis das Glas bricht (Schlaeger: halb so viele)
	ResetSeconds = 600, -- Vitrine 10 Minuten ausser Betrieb, dann Glas + Schmuck neu
	MinPolice = 0, -- Polizisten im Dienst noetig (0 = immer moeglich)
	AlertCooldown = 120, -- PD-Meldung hoechstens alle 2 Minuten
	TakeHold = 0.6, -- Haltezeit beim Entnehmen eines Schmuckstuecks
	CallCategory = "JewelryRobbery", CallName = "10-90 Juwelierueberfall - Miami Gold Jewelers",
}

-- Bank: nur noch per Tresorbohrer (Sprengsatz an der Bank abgeschafft), danach Beute einzeln einpacken
Crime.Bank = {
	Name = "Miami State Bank",
	BombItem = "BankBomb",
	FuseSeconds = 12, -- Zuendzeit
	PlantHold = 3, -- Prompt halten zum Anbringen
	LootHold = 0.8, -- Prompt halten je einzelnem Buendel oder Barren
	Cooldown = 1800, -- 30 Minuten bis der Tresor wieder verschlossen/gefuellt ist
	MinPolice = 2,
	PlayerCooldown = 2700,
	MinPlayHours = 1,
	-- Beute im Tresor (Positionen im Modell): Cash = Schwarzgeld je Stapel, Gold = Goldbarren, Jewelry = Schmuckschatulle
	CashBundle = { 260, 420 }, -- je einzelnem Geldbuendel
	JewelBox = { "LootNecklace", "LootWatch", "LootRing" }, -- zufaelliges Stueck je Schatulle
	CartBundle = { 900, 1400 }, -- je Geldwagen (vorne im Tresorraum, vor dem Gitter)
	-- Tresorbohrer (Taste G halten): stiller Alarm erst nach SilentAlarm s,
	-- keine Verletzten, dafuer langsamer. Polizei im Dienst kann den Bohrer abbauen (dann bleibt der Tresor zu).
	DrillItem = "VaultDrill",
	DrillHold = 3,
	DrillSeconds = 30,
	SilentAlarm = 20,
	CallCategory = "BankRobbery", CallName = "10-90 Bankueberfall - Miami State Bank",
}

-- Geldautomaten aufbrechen (Brechstange aus dem Baumarkt, Taste G halten). Automat danach ausser Betrieb, Bargeld als Schwarzgeld.
Crime.ATM = {
	Item = "Crowbar",
	Hold = 8,
	Cash = { 500, 950 },
	ResetSeconds = 900, -- 15 Minuten ausser Betrieb
	MinPolice = 1,
	PlayerCooldown = 600,
	AlertCooldown = 45,
	CallCategory = "ATMRobbery", CallName = "10-90 Geldautomat aufgebrochen",
}
Crime.Stars.ATM = 2

-- Villa Del Mar: Einbruch nur nachts. Tagsueber ist das Anwesen abgeschlossen und bewacht.
-- Ablauf: Tor aufbrechen (E halten) -> ins Haus per Glasfront einschlagen (F) oder Sprengsatz an der Haustuer
-- -> Alarm + Polizei -> Tresore knacken (E halten) -> Beute einzeln einpacken.
Crime.Villa = {
	Name = "Villa Del Mar",
	ArmedFrom = 21, ArmedTo = 5, -- Spieluhr: Alarmanlage scharf, nur dann ist ein Einbruch moeglich
	GateHold = 5, -- Tor aufbrechen (leise, noch kein Alarm)
	WindowHealth = 6, -- Treffer bis die Glasfront bricht (Schlaeger: weniger)
	BombItem = "BankBomb", FuseSeconds = 8, PlantHold = 2.5, -- Sprengsatz an der Haustuer
	SafeHold = 7, -- Tresor knacken
	LootHold = 0.8,
	MinPolice = 1,
	Cooldown = 1500, -- 25 Minuten bis die Villa wieder gesichert und gefuellt ist (fruehestens in der naechsten Nacht)
	PlayerCooldown = 1800,
	CashBundle = { 320, 560 },
	Valuables = { "LootWatch", "LootNecklace", "LootBracelet", "GoldBar" },
	CallCategory = "VillaBurglary", CallName = "10-62 Einbruch - Villa Del Mar",
}
Crime.Stars.Villa = 3

-- Essensautomaten: kaufen oder aufbrechen
Crime.Vending = {
	Health = 3, -- Treffer bis die Scheibe bricht
	ResetSeconds = 300, -- 5 Minuten ausser Betrieb, danach neues Sortiment
	MinProducts = 2, MaxProducts = 6,
	ShowRadius = 160, -- Kartenmarker nur in der Naehe
	AlertCooldown = 90,
	CallCategory = "VendingRobbery", CallName = "Automat aufgebrochen",
	-- Sortiment: Artikel aus Config.Items (Use "Vend"), Preis beim Kauf
	Products = {
		-- Update 4: nur noch Cookies und Rush Energy (alle anderen Lebensmittel entfernt)
		{ Id = "Cookie", Price = 3 }, { Id = "RushEnergy", Price = 4 },
	},
}

-- Illegale Dealer: wechselnde Standorte, Marker nur in der Naehe, Sortiment = Shops.Catalogs.Dealer
Crime.Dealers = {
	Active = 3, -- gleichzeitig aktive Dealer
	RotateSeconds = { 900, 1500 }, -- Standortwechsel je Dealer
	ShowRadius = 140, -- Kartenmarker nur in diesem Umkreis
	MinSpotDistance = 600, -- Abstand zwischen aktiven Dealern
	Catalog = "Dealer",
	-- Standorte: Hinterhoefe der Ladenzeilen (Muellcontainer der Stadtueberarbeitung) + feste Zusatzpunkte
	ExtraSpots = { Vector3.new(-930, 1.6, 700), Vector3.new(-620, 1.6, 700), Vector3.new(-40, 1.6, 700) },
}

-- Hehler: Ankaufpreise je Beute stehen in Config.Items (Feld Value). Cut = Abschlag des Hehlers.
Crime.Fence = {
	Cut = 0.15,
	HourlyCap = 25000, -- max. $ Ankauf pro Spieler und Stunde
	Range = 10,
}

-- Bestehende Werte (Prompt 09), weiterhin genutzt
Crime.LootValue = { MarkedCash = 100, StolenJewelry = 250 }
Crime.StudioTestMinPolice = 0

-- Vorbereitete Aktivitaeten (technische Grundlage, noch nicht spielbar). CrimeService.Register(id, handler) schaltet frei.
Crime.Activities = {
	Shoplifting = { Name = "Ladendiebstahl", Enabled = false, Wanted = 1, Charges = { "PC-201" }, Note = "Kassen in begehbaren Laeden" },
	CarTheft = { Name = "Fahrzeugdiebstahl", Enabled = false, Wanted = 2, Charges = { "PC-301" }, Note = "Abgabe beim Hehler" },
	IllegalRace = { Name = "Illegales Rennen", Enabled = false, Wanted = 1, Charges = { "PC-302" }, Note = "Start/Ziel-Marker" },
}
Crime.Organizations = { Enabled = false, MaxMembers = 8 }

return Crime
