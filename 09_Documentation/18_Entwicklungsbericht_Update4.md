# Entwicklungsbericht Update 4 – Inventar, Karte, Essensläden, Spawn

Stand 21.11.2026 · Studio-Version 114 gespeichert (nicht veröffentlicht) · Stand davor: Version 112

## 1. Umgesetzt und in Studio getestet

### Essensläden entfernt
- **Kataloge:** Alle Gastronomie-Kataloge sind gelöscht (Cafés, Diner, Fast Food, Pizza, Sushi, Taqueria, Cuban, Grill, BBQ, Thai, Gelateria, Bäckerei, Straßenimbiss, Maison Azure, Bayfront Kitchen, Skyline 52). Aus allen übrigen Läden (Tankstelle, Supermarkt, Kino, Club-Bar, Fitness, Sport, Buchladen) ist jedes Lebensmittel raus.
- **Was übrig bleibt:** Nur noch Cookie und Rush Energy, erhältlich an Tankstelle, Freshway Market, Corner Market und den Snackautomaten.
  - Cookie: +50 % Ausdauer und +10 % Leben. Getestet: „Cookie gegessen (+10 HP, +50 % Ausdauer)“.
  - Rush Energy: Ausdauer komplett.
- **Welt (Bauschritt 40):**
  - 6 Imbisswagen liegen gesichert in `ServerStorage.Backup_Update4`.
  - 10 Restaurant-/Café-Kassen und 7 Büros der Gastro-Firmen haben keine Interaktion mehr.
  - Zusätzlich bekommt ein Laden ohne Katalog vom Server nie mehr einen Prompt. Getestet: 0 verwaiste Laden-Prompts.
- **Gebäude:** Die Gebäude stehen weiter, sind aber geschlossen (keine Kasse, kein Kartenmarker).
- **Karte:** Die Kategorie „Restaurants & Cafés“ und alle Gastro-Namen sind weg.
- **Spielstände (Schema 8):** Alte Lebensmittel werden beim Laden aus jedem Inventar entfernt, nur Cookie und Rush Energy bleiben. Getestet: Dein Profil hat danach kein altes Essen mehr.
- **Firmen:** Die 7 Gastro-Unternehmen sind geschlossen. Man kann sie nicht mehr kaufen, bisherige Besitzer sehen sie weiter.

### Inventar (TAB, auch I)
- Das neue Inventar ersetzt das alte Fenster und das Item-Wheel; das Item-Wheel ist gelöscht, es gibt kein doppeltes System mehr.
- Es zeigt nur, was du wirklich dabei hast.
- **Links „Waffen“:**
  - Feld „Hände“ und jede mitgeführte Waffe, mit Magazin und Reserve.
  - Klick rüstet aus bzw. steckt weg; die ausgerüstete Waffe ist türkis umrandet und als „AUSGERÜSTET“ markiert. „Nachladen“ steht direkt darunter.
- **Rechts „Gegenstände“:** Raster mit Symbol und Anzahl. Linksklick benutzt (essen, trinken, zeigen), Rechtsklick legt 1 ab. Die Info-Leiste unten zeigt Beschreibung und mögliche Aktion.
- **Getestet:** TAB öffnet und schließt. Baseballschläger per Klick ausgerüstet und markiert, „Hände“ steckt ihn wieder weg.
- **Sicherheit:** Besitz prüft weiterhin der Server (Weapon.Equip, Inventory.Use, Inventory.Drop).
- **TAB-Belegung:** Die Roblox-Spielerliste ist abgeschaltet, deshalb kein Konflikt. V (Karte) und TAB schließen sich gegenseitig, weil immer nur ein Menü offen ist.

### Große Karte (V)
- **Format:** Die Karte nutzt fast den ganzen Bildschirm (im Test 1404 × 605 px bei 1452 × 793 Fenster). Sie startet so, dass die ganze Kartenbreite sichtbar und auf dich zentriert ist.
- **Bedienung:** Oben stehen Titel und Bedienhinweise, rechts ein großes ✕.
- **Legende:** Eine Leiste unter der Karte mit farbigen Kategorien (anklicken = ein-/ausblenden), Zoom und „Mich zeigen“.
- **Orte:** Wichtige Orte erscheinen mit Symbol und Namen.
- **Spielerposition:** Ein türkiser Kreis mit Blickpfeil und „DU“.
- **Ortsinfo:** Eine Karte unten links mit „Navigation starten“.

### Charakterauswahl entfernt und Spawn-Kamerafahrt
- **Einstieg:** Kein Auswahlmenü mehr. Nach dem Ladebildschirm geht es direkt ins Spiel; neue Spieler sehen zuerst den Charakter-Editor. Charakterdaten bleiben unverändert.
- **Kamerafahrt (7,5 s):** Sie startet 1.700 Studs über dem Spawnpunkt und sinkt in einer weichen Spirale mit Zoom (FOV 50 → 70). Sie endet exakt dort, wo die normale Spielerkamera beginnt, ohne Sprung beim Übergang.
- **Sperre:** Steuerung und HUD sind während der Fahrt gesperrt.
- **Getestet:** Kamera von 1.695 auf Spielerhöhe, danach normale Kamera, keine Fehler.

## 2. Nebenbei gefundener Fehler (behoben)
- Die Waffenanzeige unten rechts stürzte bei Nahkampfwaffen (Baseballschläger, Schlagstock, Taser) ab, weil diese keine Munition haben. Sie zeigt jetzt „NAHKAMPF · Taste F: zuschlagen“.

## 3. Hinweise und offene Punkte
- **Kein Tastenkonflikt:** Waffen wählt man im Inventar per Klick, nicht über die Zifferntasten 1–9. Die gehören der Roblox-Werkzeugleiste, die Feuerwehr und EMS für ihre Ausrüstung brauchen.
- **Name des Energy-Drinks:** „Rush Energy“ statt „Red Bull“, denn echte Markennamen sind auf Roblox nicht erlaubt.
- **Gastro-Gebäude:** Fassaden und Schilder (z. B. „THE BURGER JOINT“) stehen noch. Soll ich sie umbenennen oder durch andere Läden ersetzen?
- **Nicht getestet:**
  - Die Kamerafahrt auf Handy-Bildschirmen.
  - Der Einstieg eines komplett neuen Spielers (Charakter-Editor → Kamerafahrt).

## 4. Neue und geänderte Skripte
- **Neu:** Bauschritte `40_RemoveFood` und `41_InstallU4`
- **Ersetzt:** `Client/Controllers/Inventory.luau`
- **Entfernt:** `Client/Controllers/ItemWheel.luau`
- **Geändert:**
  - Client: `Login`, `CityMap`, `WeaponHud`, `MainClient`
  - Server: `DataService` (Schema 8), `VendingService`, `BusinessService`, `InteractionService`
  - Configs: `Shops`, `Items`, `Crime`, `Work`, `MapData`
