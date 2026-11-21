-- Ladensortimente (gemeinsame Grundlage fuer ALLE Geschaefte, Prompt 08).
-- Zuordnung ueber den Namen am Laden-Marker (Attribut "StoreName" bzw. "Shop") oder direkt per Attribut "ShopId"
-- an einer Kasse (Tag "Interactable", InteractType "Shop").
-- Preise in Dollar, Bezahlung bar oder per Karte (Bankkonto). Abgerechnet wird NUR mit diesen Serverwerten.
--
-- Katalogfelder:  Title, Subtitle, Kind ("Retail" | "Weapons" | "Clothing" | "Jeweler"), Icon, Color,
--                 Requires = { ... } (gilt fuer alle Artikel), MinPlayHours, Info (Text fuer Infobereich)
-- Artikelfelder:  Id, Price, Pack (Stueck pro Kauf, z.B. Munition), Requires = { ... }, MinPlayHours
-- Bedingungen:    "WeaponLicense" (Waffenschein im Inventar), "NoLicense" (noch keiner), "CleanRecord"
--                 (keine Fahndung/kein Haftbefehl), "Age21" (Charakter mind. 21 Jahre)
-- Neuer Laden: Katalog hier ergaenzen, Namen in Shops.ByName eintragen - fertig.
local Shops = {}
local rgb = Color3.fromRGB

Shops.Catalogs = {
	-- Prompt 16: Friseur - keine Artikel, eigene Ansicht im Shop-Menue (Kind "Barber")
	Barber = {
		Title = "Sunset Barbers", Subtitle = "Friseur - Frisur, Haarfarbe, Bart und Augenbrauen", Kind = "Barber", Icon = "✂", Color = rgb(90, 160, 220),
		Items = {},
	},
	Mart = {
		Title = "Tankstellen-Shop", Kind = "Retail", Icon = "⛽", Color = rgb(230, 150, 50),
		Items = { { Id = "Cookie", Price = 4 }, { Id = "RushEnergy", Price = 5 }, { Id = "Bandage", Price = 15 }, { Id = "Flashlight", Price = 25 } },
	},
	Supermarket = {
		Title = "Freshway Market", Subtitle = "Supermarkt - Alltag, Cookies & Energy", Kind = "Retail", Icon = "🛒", Color = rgb(70, 170, 90),
		Items = {
			{ Id = "Cookie", Price = 3 }, { Id = "RushEnergy", Price = 4 },
			{ Id = "Bandage", Price = 14 }, { Id = "Batteries", Price = 6 }, { Id = "Sunscreen", Price = 12 }, { Id = "Umbrella", Price = 18 },
		},
	},
	-- Prompt 15: legaler Waffenhandel - AUSSCHLIESSLICH Pistole und Baseballschlaeger (beides nur mit Waffenschein)
	GunStore = {
		Title = "Suncoast Arms", Subtitle = "Lizenzierter Waffenhandel - Pistole & Baseballschlaeger", Kind = "Weapons", Icon = "🎯", Color = rgb(200, 120, 60),
		Info = "Verkauf nur mit gueltigem Waffenschein. Den Waffenschein stellen wir aus, wenn du mindestens 21 bist und keine offene Fahndung oder Haftbefehl hast. Ohne Schein gelten Waffen bei Kontrollen als illegal.",
		Items = {
			{ Id = "WeaponLicense", Price = 500, Requires = { "NoLicense", "Age21", "CleanRecord" } },
			{ Id = "Pistol", Price = 850, Requires = { "WeaponLicense", "CleanRecord" } },
			{ Id = "BaseballBat", Price = 150, Requires = { "WeaponLicense", "CleanRecord" } },
			{ Id = "Ammo9mm", Price = 30, Pack = 15, Requires = { "WeaponLicense" } },
		},
	},
	LongGuns = {
		Title = "Everglades Outfitters", Subtitle = "Sport & Outdoor - Pistole & Baseballschlaeger", Kind = "Weapons", Icon = "🦌", Color = rgb(110, 140, 80),
		Info = "Legaler Waffenhandel: nur Pistole und Baseballschlaeger, jeweils mit Waffenschein. Langwaffen werden nicht mehr verkauft.",
		Items = {
			{ Id = "WeaponLicense", Price = 500, Requires = { "NoLicense", "Age21", "CleanRecord" } },
			{ Id = "Pistol", Price = 850, Requires = { "WeaponLicense", "CleanRecord" } },
			{ Id = "BaseballBat", Price = 150, Requires = { "WeaponLicense", "CleanRecord" } },
			{ Id = "Ammo9mm", Price = 30, Pack = 15, Requires = { "WeaponLicense" } },
		},
	},
	-- Prompt 15: illegaler Dealer (wechselnde Standorte, nur Bargeld, nicht fuer Einsatzkraefte im Dienst)
	Dealer = {
		Title = "Strassenhaendler", Subtitle = "Schwarzmarkt - nur Bargeld, keine Fragen", Kind = "Dealer", Icon = "🕶", Color = rgb(150, 60, 70),
		CashOnly = true, Requires = { "NotOnDuty" },
		Info = "Ware vom Schwarzmarkt ist illegal. Bei einer Festnahme ist alles weg. Der Sprengsatz oeffnet den Tresor der Miami State Bank.",
		Items = {
			{ Id = "ViperPistol", Price = 4200 },
			{ Id = "MicroSMG", Price = 6500 },
			{ Id = "MP5", Price = 9000 },
			{ Id = "SawnOff", Price = 5500 },
			{ Id = "Ammo50", Price = 140, Pack = 7 },
			{ Id = "Ammo9mm", Price = 110, Pack = 30 },
			{ Id = "Ammo12g", Price = 80, Pack = 6 },
			{ Id = "BankBomb", Price = 12000 },
		},
	},
	Clothing = {
		Title = "Palm Boutique", Subtitle = "Mode fuer Miami - kaufen, anprobieren, Outfits speichern", Kind = "Clothing", Icon = "👕", Color = rgb(230, 110, 150),
		Items = {
			{ Id = "Tee_White", Price = 25 }, { Id = "Tee_Black", Price = 25 }, { Id = "Tee_Coral", Price = 28 }, { Id = "Tee_Teal", Price = 28 },
			{ Id = "Polo_Navy", Price = 40 }, { Id = "Polo_Mint", Price = 40 }, { Id = "Shirt_Linen", Price = 55 }, { Id = "Shirt_Hawaii", Price = 45 },
			{ Id = "Hoodie_Grey", Price = 60 }, { Id = "Hoodie_Black", Price = 60 }, { Id = "Jacket_Denim", Price = 85 },
			{ Id = "Blazer_Navy", Price = 180 }, { Id = "Blazer_White", Price = 220 },
			{ Id = "Jeans_Blue", Price = 60 }, { Id = "Jeans_Black", Price = 60 }, { Id = "Chinos_Beige", Price = 50 }, { Id = "Chinos_Olive", Price = 50 },
			{ Id = "Shorts_Khaki", Price = 35 }, { Id = "Shorts_Navy", Price = 35 }, { Id = "Suit_Navy", Price = 120 }, { Id = "Joggers_Grey", Price = 40 },
			{ Id = "Sneakers_White", Price = 90 }, { Id = "Sneakers_Black", Price = 90 }, { Id = "Loafers_Brown", Price = 140 }, { Id = "Boots_Tan", Price = 120 },
			{ Id = "Cap_Black", Price = 25 }, { Id = "Cap_Teal", Price = 25 }, { Id = "Cap_Red", Price = 25 }, { Id = "Beanie_Grey", Price = 22 },
			{ Id = "Fedora_Straw", Price = 60 }, { Id = "Bucket_White", Price = 35 },
			{ Id = "Shades_Black", Price = 45 }, { Id = "Shades_Gold", Price = 160 }, { Id = "Glasses_Clear", Price = 40 },
		},
	},
	Sneakers = {
		Title = "Sneaker Station", Subtitle = "Schuhe und Caps", Kind = "Clothing", Icon = "👟", Color = rgb(240, 150, 60),
		Items = {
			{ Id = "Sneakers_White", Price = 85 }, { Id = "Sneakers_Black", Price = 85 }, { Id = "Boots_Tan", Price = 115 }, { Id = "Loafers_Brown", Price = 135 },
			{ Id = "Cap_Black", Price = 24 }, { Id = "Cap_Teal", Price = 24 }, { Id = "Cap_Red", Price = 24 },
		},
	},
	Jeweler = {
		Title = "Miami Gold Jewelers", Subtitle = "Feiner Schmuck seit 1962 - Bayfront Downtown", Kind = "Jeweler", Icon = "💎", Color = rgb(220, 180, 80),
		Info = "Willkommen bei Miami Gold Jewelers. In unseren Vitrinen finden Sie Uhren, Ringe, Ketten und Diamantschmuck. Alle Stuecke sind versichert, die Ausstellung ist alarmgesichert und videoueberwacht.",
		Items = { { Id = "GoldRing", Price = 900 }, { Id = "Necklace", Price = 1200 }, { Id = "Watch", Price = 1500 }, { Id = "DiamondEarrings", Price = 2800 } },
	},
	Pharmacy = {
		Title = "Apotheke", Kind = "Retail", Icon = "💊", Color = rgb(220, 70, 80),
		Items = { { Id = "Bandage", Price = 12 }, { Id = "Medkit", Price = 75 } },
	},
	Electronics = {
		Title = "Elektronik", Kind = "Retail", Icon = "📱", Color = rgb(80, 130, 230),
		Items = { { Id = "Phone", Price = 400 }, { Id = "Flashlight", Price = 20 } },
	},
	Hardware = {
		Title = "Gulf Coast Supply", Subtitle = "Werkzeugladen - Werkzeug & Baubedarf", Kind = "Retail", Icon = "🔧", Color = rgb(230, 170, 40),
		Items = {
			{ Id = "Hammer", Price = 25 }, { Id = "Screwdriver", Price = 18 }, { Id = "Wrench", Price = 35 }, { Id = "DuctTape", Price = 8 },
			{ Id = "Crowbar", Price = 45 }, { Id = "Toolbox", Price = 120 }, { Id = "RepairKit", Price = 150 }, { Id = "Flashlight", Price = 22 }, { Id = "Batteries", Price = 6 },
		},
	},
	ClubBar = {
		Title = "Club-Bar", Subtitle = "VIP-Zugang", Kind = "Restaurant", Icon = "🍹", Color = rgb(255, 72, 168),
		Info = "Das VIP-Armband gilt dauerhaft fuer die VIP-Lounges aller Clubs.",
		Items = { { Id = "VIPPass", Price = 750 } },
	},
	CinemaBox = {
		Title = "Bayfront Social - Kasse", Subtitle = "Kino, Bowling, Arcade", Kind = "Restaurant", Icon = "🎬", Color = rgb(150, 90, 255),
		Items = { { Id = "CinemaTicket", Price = 12 }, },
	},
	GymDesk = {
		Title = "Iron Bay Fitness - Empfang", Subtitle = "Mitgliedschaft", Kind = "Retail", Icon = "🏋", Color = rgb(80, 220, 140),
		Info = "Mit Mitgliedschaft trainierst du ohne Tagesgebuehr ($15).",
		Items = { { Id = "GymPass", Price = 450 }, },
	},
	-- Prompt 10: weitere Geschaefte
	Sports = {
		Title = "Pro Sports", Subtitle = "Sportartikel", Kind = "Retail", Icon = "🏀", Color = rgb(255, 140, 50),
		Items = { { Id = "Basketball", Price = 35 }, { Id = "Sunglasses", Price = 60 }, },
	},
	Books = {
		Title = "Buchhandlung", Kind = "Retail", Icon = "📚", Color = rgb(170, 130, 90),
		Items = { { Id = "Book", Price = 18 }, },
	},
	Florist = {
		Title = "Blumenladen", Kind = "Retail", Icon = "💐", Color = rgb(240, 120, 170),
		Items = { { Id = "Flowers", Price = 35 } },
	},
	Toys = {
		Title = "Spielwaren", Kind = "Retail", Icon = "🧸", Color = rgb(255, 190, 60),
		Items = { { Id = "Toy", Price = 25 }, { Id = "Basketball", Price = 30 } },
	},
	Surf = {
		Title = "Surf & Sun", Subtitle = "Surfbretter, Sonnenbrillen, Strand", Kind = "Retail", Icon = "🏄", Color = rgb(60, 200, 230),
		Items = { { Id = "Surfboard", Price = 480 }, { Id = "Sunglasses", Price = 55 }, { Id = "Sunscreen", Price = 12 } },
	},
	Optician = {
		Title = "Optiker", Kind = "Clothing", Icon = "👓", Color = rgb(120, 160, 230),
		Items = { { Id = "Glasses_Clear", Price = 40 }, { Id = "Shades_Black", Price = 45 }, { Id = "Shades_Gold", Price = 150 } },
	},
	Market = {
		Title = "Corner Market", Subtitle = "Kleiner Supermarkt", Kind = "Retail", Icon = "🛒", Color = rgb(90, 180, 110),
		Items = { { Id = "Cookie", Price = 3 }, { Id = "RushEnergy", Price = 4 }, { Id = "Batteries", Price = 6 } },
	},
}

-- Update 4: Gastronomie entfernt (keine Essenslaeden mehr). Diese Ladennamen haben keine Funktion und keinen Kartenmarker.
Shops.RemovedFood = {
	"BEAN & LEAF", "SUNNY CAFE", "CAFE MOKA", "DONUT TIME", "BAKERY", "LITTLE HAVANA DINER", "SAWGRASS DINER", "THE BURGER JOINT",
	"BURGER BAR", "STAR BURGER", "MIAMI PIZZA CO.", "PIZZA NAPOLI", "PIZZA SLICE", "PASTA PALMA", "SUSHI WAVE", "SUSHI GO", "OCEAN TACOS",
	"TACO LOCO", "TAQUERIA", "LA COCINA", "CUBAN CORNER CAFE", "BAYSIDE GRILL", "DELI & GRILL", "SMOKEHOUSE BBQ", "THAI ORCHID", "GELATERIA",
	"GELATO", "OCEANGRILL", "PRIMESTEAKHOUSE", "CAFESOLEIL", "MarinaGrill", "SUNNY CAFE", "BEAN & LEAF",
}

-- Ladenname -> Katalog
Shops.ByName = {
	GasStationShop = "Mart",
	["FRESHWAY MARKET"] = "Supermarket",
	["CAREPLUS PHARMACY"] = "Pharmacy",
	["VOLT ELECTRONICS"] = "Electronics",
	["GULF COAST SUPPLY"] = "Hardware",
	-- Prompt 08
	["SUNCOAST ARMS"] = "GunStore",
	["EVERGLADES OUTFITTERS"] = "LongGuns",
	["PALM BOUTIQUE"] = "Clothing",
	["URBAN THREADS"] = "Clothing",
	["SNEAKER STATION"] = "Sneakers",
	["MIAMI GOLD JEWELERS"] = "Jeweler",
	-- Prompt 16: Friseur (Frisur, Haarfarbe, Bart, Augenbrauen - CharacterService.Barber)
	["SUNSET BARBERS"] = "Barber",
	["BARBER CO"] = "Barber",
	["HAIR STUDIO"] = "Barber",
	-- Prompt 10: Gastronomie und weitere Geschaefte an bestehenden Ladenmarkern
	["PRO SPORTS"] = "Sports",
	["BOOK NOOK"] = "Books",
	["BAYSIDE BOOKS"] = "Books",
	["FLOWER SHOP"] = "Florist",
	["FLORIDA FLOWERS"] = "Florist",
	["TOY BOX"] = "Toys",
	["SURF & SUN"] = "Surf",
	["OPTICIAN"] = "Optician",
	["OPTICAL VISION"] = "Optician",
	["CORNER MARKET"] = "Market",
	["THRIFT SHOP"] = "Clothing",
}

return Shops
