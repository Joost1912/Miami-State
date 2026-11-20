-- Aussehen (Prompt 16): Charaktererstellung, Friseur, Vorschau. Eigene Inhalte ohne fremde Assets:
-- Hautton/Koerper ueber HumanoidDescription, Haare/Bart/Augenbrauen aus Teilen (Accessoires "AP_*").
-- Der Server prueft jede Auswahl gegen diese Listen (Indizes bzw. Ids).
local rgb = Color3.fromRGB
local A = {}

A.Version = 2 -- Appearance.V = 2: vollstaendig eigenes Aussehen (V1/alt = Roblox-Avatar + Hautton)

A.Genders = { { Id = "m", Name = "Maennlich" }, { Id = "w", Name = "Weiblich" }, { Id = "d", Name = "Divers" } }

A.SkinTones = {
	rgb(255, 229, 205), rgb(255, 224, 196), rgb(241, 194, 160), rgb(234, 184, 146), rgb(224, 172, 128), rgb(198, 142, 98),
	rgb(176, 122, 82), rgb(160, 110, 74), rgb(124, 84, 56), rgb(104, 70, 46), rgb(94, 62, 42), rgb(66, 44, 30),
}

-- Koerpermodell: Breite/Tiefe/Proportion (HumanoidDescription), Groesse separat
A.BodyTypes = {
	{ Id = "Standard", Name = "Standard", Width = 1.0, Depth = 1.0, Proportion = 0, BodyType = 0 },
	{ Id = "Slim", Name = "Schmal", Width = 0.9, Depth = 0.9, Proportion = 0.2, BodyType = 0 },
	{ Id = "Athletic", Name = "Athletisch", Width = 1.05, Depth = 1.0, Proportion = 0, BodyType = 0.15 },
	{ Id = "Strong", Name = "Kraeftig", Width = 1.12, Depth = 1.1, Proportion = 0, BodyType = 0 },
}
A.Heights = { { Name = "Klein", Scale = 0.94 }, { Name = "Mittel", Scale = 1.0 }, { Name = "Gross", Scale = 1.06 } }

A.HairStyles = {
	{ Id = "Bald", Name = "Glatze" },
	{ Id = "Buzz", Name = "Buzzcut" },
	{ Id = "Short", Name = "Kurz" },
	{ Id = "SidePart", Name = "Seitenscheitel" },
	{ Id = "Curly", Name = "Locken kurz" },
	{ Id = "Afro", Name = "Afro" },
	{ Id = "Long", Name = "Lang glatt" },
	{ Id = "LongCurly", Name = "Lang lockig" },
	{ Id = "Ponytail", Name = "Pferdeschwanz" },
	{ Id = "Bun", Name = "Dutt" },
}
A.HairColors = {
	{ Name = "Schwarz", Color = rgb(24, 22, 22) }, { Name = "Dunkelbraun", Color = rgb(58, 38, 28) }, { Name = "Braun", Color = rgb(96, 62, 40) },
	{ Name = "Hellbraun", Color = rgb(140, 98, 62) }, { Name = "Blond", Color = rgb(214, 180, 112) }, { Name = "Platin", Color = rgb(232, 224, 200) },
	{ Name = "Rot", Color = rgb(150, 60, 36) }, { Name = "Grau", Color = rgb(150, 150, 150) }, { Name = "Weiss", Color = rgb(236, 236, 232) },
}
A.Brows = { { Id = "None", Name = "Keine" }, { Id = "Thin", Name = "Schmal" }, { Id = "Normal", Name = "Normal" }, { Id = "Thick", Name = "Kraeftig" } }
A.Beards = { { Id = "None", Name = "Kein Bart" }, { Id = "Stubble", Name = "Dreitagebart" }, { Id = "Mustache", Name = "Schnurrbart" }, { Id = "Goatee", Name = "Kinnbart" }, { Id = "Full", Name = "Vollbart" } }

-- Start-Kleidung (Ids aus Config.Clothing). Bei der Erstellung sind nur diese Teile waehlbar und kostenlos.
A.StarterItems = {
	Top = { "Tee_White", "Tee_Black", "Tee_Coral", "Tee_Teal", "Polo_Navy", "Polo_Mint", "Shirt_Linen", "Shirt_Hawaii", "Hoodie_Grey", "Hoodie_Black", "Jacket_Denim" },
	Bottom = { "Jeans_Blue", "Jeans_Black", "Chinos_Beige", "Chinos_Olive", "Shorts_Khaki", "Shorts_Navy", "Joggers_Grey" },
	Shoes = { "Sneakers_White", "Sneakers_Black", "Boots_Tan", "Loafers_Brown" },
	Hat = { "Cap_Black", "Cap_Teal", "Beanie_Grey", "Bucket_White" },
	Glasses = { "Shades_Black", "Glasses_Clear" },
}
A.StarterOutfits = {
	{ Name = "Casual", Top = "Tee_White", Bottom = "Jeans_Blue", Shoes = "Sneakers_White" },
	{ Name = "Streetwear", Top = "Hoodie_Black", Bottom = "Joggers_Grey", Shoes = "Sneakers_Black", Hat = "Cap_Black" },
	{ Name = "Business Casual", Top = "Shirt_Linen", Bottom = "Chinos_Beige", Shoes = "Loafers_Brown" },
	{ Name = "Miami Beach", Top = "Shirt_Hawaii", Bottom = "Shorts_Khaki", Shoes = "Sneakers_White", Glasses = "Shades_Black" },
	{ Name = "Smart", Top = "Polo_Navy", Bottom = "Chinos_Olive", Shoes = "Boots_Tan" },
	{ Name = "Denim", Top = "Jacket_Denim", Bottom = "Jeans_Black", Shoes = "Sneakers_Black" },
}

-- Friseur (Barber Shop): Preis fuer eine Aenderung von Frisur/Farbe/Bart/Augenbrauen
A.BarberPrice = 35

-- Standard fuer neue Charaktere / Migration
A.Default = { V = 2, Skin = 3, Height = 2, Build = 2, Body = "Standard", Hair = "Short", HairColor = 2, Brows = "Normal", Beard = "None" }

function A.Find(list, id)
	for i, e in ipairs(list) do
		if e.Id == id then
			return e, i
		end
	end
end

return A
