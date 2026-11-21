# Entwicklungsbericht Update 3 – Grafik, Karte, Item-Wheel, E-Scooter, Admin

Stand 21.11.2026 · Studio-Version 108 gespeichert (nicht veröffentlicht) · Sicherung vorher: Version 105 und Commit `5390d86`

## 1. Vollständig umgesetzt und in Studio getestet

| Bereich | Ergebnis |
|---|---|
| **Admin-System** | Zugriff nur über die Roblox-UserId in `Shared/Config/Admin.luau`. Jede Aktion wird auf dem Server erneut geprüft und protokolliert; der Client kann sich keine Rechte geben. F6 öffnet das Menü mit drei Reitern: **Spieler**, **Ich**, **Tests**. Alles unten Genannte ist getestet. |
| **Item-Wheel (TAB)** | Rundes Rad aus dem bestehenden Inventar, mit Icons und Mengenanzeige. Bei mehr als 10 Gegenständen blättert man mit Mausrad oder Q/E. Getestet: TAB öffnet, Auswahl mit Pfeiltasten und Enter, Cookie wurde gegessen (4 → 3), das Rad schloss sich danach. |
| **E-Scooter-Stationen** | 7 Stationen mit 22 Rollern. Getestet: ausleihen, zweiter Roller abgelehnt, Rückgabe fern der Station abgelehnt (mit Entfernung zur nächsten Station), Rückgabe an der Station dockt den Roller ein. |
| **Nebel/Wetter** | Gelegentlicher Nebel, vor allem abends und nachts. Er blendet in 75 Sekunden weich ein und aus. Drei Stärken, alle Werte in `Shared/Config/Weather.luau`. Die maximale Dichte ist begrenzt, damit man immer fahren kann. Admin: Auto, Aus, Leicht, Dicht (getestet). |
| **Fensterlicht** | 2.970 Fenster schalten einzeln und zeitversetzt je Uhrzeit. Jedes Gebäude hat eine eigene Belegung, es gibt 4 Helligkeiten, die Zustände bleiben stabil (kein Flackern), und es entstehen keine zusätzlichen Lichtquellen. Getestet: 22 Uhr → 49 % leuchten, tagsüber keines. |
| **Kartenansicht** | Transparenter, rahmenloser Stil wie in der Referenz: helle Straßen, dezente Flächen, wichtige Orte mit Namen, transparente Legende. Getestet: Karte öffnet fehlerfrei, 260 beschriftete Orte. |
| **Glas / Einblicke** | 533 Fensterbänder und Glasschächte nicht begehbarer Gebäude sind jetzt getönt und spiegelnd statt durchsichtig. Begehbare Gebäude (Läden, Bank, Juwelier, Krankenhaus, Wachen, Clubs) und Glasgeländer sind unverändert. |
| **Sawgrass-Siedlung (oben links)** | 82 Häuser (äußere Reihen und jedes vierte) ausgedünnt; sie liegen in `ServerStorage.Backup_Update3`. Freie Grundstücke wurden zu Gärten mit Palmen und Bäumen. Die übrigen 110 Häuser haben unterschiedliche Dach- und Fassadenfarben und je ein Klimagerät. Karte und Minimap zeigen die entfernten Häuser nicht mehr. |
| **Straßen-/Fassadendetails** | 640 Gullydeckel ohne Kollision (Fahrzeuge unbeeinträchtigt) und 183 Klimageräte bündig an Fassaden. |

**Admin-Funktionen im Detail**
- **Spieler:** Geld bar, aufs Konto oder als Schwarzgeld geben; Gegenstände, Waffen (geladen) und Munition aus einer Suchliste mit Menge; heilen; wiederbeleben; Ausdauer füllen; Sterne ±1; Fahndung löschen; zu Spieler teleportieren; Spieler zu mir holen.
- **Ich:**
  - Fly-Modus mit Taste G: Blickrichtung + WASD, Leertaste/Strg für hoch/runter, Shift = schneller, 4 Tempostufen.
  - No-Clip, 14 Schnell-Teleports, Teleport zu Koordinaten, schnelle Selbsthilfe (heilen, Ausdauer, Sterne weg, +$10.000).
- **Tests:** Vitrinen-, Bank- und Automaten-Reset; PD-Testmeldung; mich +1 Stern; Dealer herholen; mich verletzen/wiederbeleben; Nebel; Uhrzeit; Fahrzeug spawnen; Gegenstand für mich.

**E-Scooter-Ablauf:** Am Terminal F drücken → Menü → freien Roller wählen → ausleihen (Bar oder Konto). Zurückgeben nur an einer Station mit freiem Platz; der Roller wird dann ordentlich eingeparkt. Bei Spielende, Geldmangel oder verlorenem Roller kommt er automatisch an seine Station zurück. Ein Roller kann nur einem Spieler gehören, ein Spieler hat nur einen Roller.

**Item-Wheel im Detail:**
- Waffe → ausrüsten oder wegstecken; Essen und Trinken → benutzen; „Hände“ → Waffe wegstecken.
- Schmuck und Gold zeigen den Hinweis „Beim Hehler verkaufen“; der Sprengsatz „An der Tresortür anbringen“.
- Inventaränderungen erscheinen sofort im Rad.
- Auf Handys gibt es einen eigenen Knopf zum Öffnen.

## 2. Neue und geänderte Skripte

**Neu**
- Server: `AdminService.luau`
- Client: `Admin.luau`, `ItemWheel.luau`
- Configs: `Admin.luau`, `Weather.luau`
- Bauschritte: `36_LottStations`, `37_InstallU3` (installiert nur Update-3-Skripte), `38_Update3Visuals`

**Geändert**
- Server: `LottService` (Stationen), `MedicalService` (`AdminRevive`), `DayNightController` (Nebel und Fensterlicht), `Main` (Aktion `Admin.Do`, Service-Listen)
- Client: `MainClient` (neue Pushes und Controller, entfernte Häuser aus der Karte filtern), `Lott` (Stationsmenü), `CityMap` (neuer Kartenstil)
- Configs: `Lott` (Stations-Reichweiten), `MapExtra` (`RemoveBuildings`)
- Bauschritt `18_Gameplay` (Modullisten ergänzt)

## 3. Gefundene und behobene Fehler

1. Beim Zurückgeben eines Rollers mit Fahrer entstand ein Serverfehler: Nach dem Lösen der Sitzverbindung war der Sitz bereits leer. Behoben, Rückgabe danach erneut getestet.
2. Taste F7 für den Fly-Modus wird im Studio-Test von Studio selbst abgefangen. Fly liegt jetzt auf **G** (in Studio getestet).
3. Ein doppeltes Komma in `MapExtra` (aus meinem Einbau) verhinderte das Laden des Kartenmoduls. Behoben; das Spiel startet ohne Client-Fehler.

## 4. Noch offen oder nur teilweise (ehrlich)

- **Map verkleinern:** Die Map wurde **nicht** verkleinert. Straßen wurden nicht gekürzt, Brücken und Bezirke nicht verschoben. Ich habe nur die Sawgrass-Siedlung ausgedünnt und aufgewertet. Ein echtes Verkleinern bedeutet Straßen-Umbau, Neu-Export der Navigationsdaten und das Versetzen von Spawns und Orten. Das ist riskant und sollte als eigener Schritt gemeinsam geplant werden.
- **Straßen komplett überarbeiten:** Neu sind nur die Gullydeckel. Neue Asphalt-Texturen, Abbiegespuren, Schilder und neu gestaltete Kreuzungen gab es nicht; Zebrastreifen, Ampeln und Laternen waren schon vorhanden.
- **Gebäude komplett überarbeiten:** Teilweise erledigt (Glas, Klimageräte, Sawgrass-Farben). Balkone, Vordächer und unterschiedliche Architekturstile für alle Gebäude stehen noch aus.
- **Downtown:** Optisch geprüft, aber nicht verdichtet. „Oben links“ habe ich als Sawgrass-Siedlung gedeutet, denn dort steht auf der Karte die dichte Bebauung.
- **Diese Raubzüge gibt es im Spiel noch nicht:** Containerraub, Club-Tresor, Tankstellenkassen. Deshalb fehlen dafür auch Admin-Resets.
- **Multiplayer:** Nur mit einem Spieler getestet. Noch mit 2 Spielern prüfen: zwei Spieler am selben Roller, ein Nicht-Admin bekommt kein Menü.
- **Ausschalten des Fly-Modus in der Luft:** Man fällt herunter und bekommt geringen Fallschaden (von 120 Studs: 0,7 HP).
- **Spielerliste:** Die Roblox-Spielerliste (früher auf TAB) ist abgeschaltet, weil TAB jetzt das Item-Wheel öffnet.

## 5. Manuelle Schritte

1. **Admin-UserId:**
   - Datei: `02_Scripts/Shared/Config/Admin.luau`, Tabelle `Admin.AdminUserIds`.
   - Eingetragen ist **5638128490**. Das ist dein Konto jojotu77 und wurde im Test bestätigt.
   - Weitere Admins mit Komma ergänzen und danach Schritt `37_InstallU3` ausführen.
2. **Optik prüfen:** Sawgrass (ca. -2700 / -1650), Stationen (z. B. Downtown -179 / -263), Nebel nachts über das Admin-Menü → Tests.
3. **Zurückholen:** Entfernte Häuser liegen in `ServerStorage.Backup_Update3` mit Attribut `OrigPath`. Die getönten Gläser haben `OrigTransparency`/`OrigColor`-Attribute, alte Werte sind also wiederherstellbar.
4. **Nichts veröffentlicht.** Veröffentlichen erst nach deiner Freigabe.

## 6. Nachtrag: Map verkleinert (Schritt 39, Studio-Version 110)

- **West:** Alles westlich der Cypress Ave (X < −3640) ist jetzt Meer mit Sandstrand. Dazu gehören die Glades Rd, die westlichsten Straßenabschnitte, Häuser, Parkflächen und Deko.
- **Nord:** Westlich des Highways (X < −720) ist alles nördlich der Mango Ln (Z < −2085) Meer. Dazu gehören die Seagrape Ln, die obersten Hausreihen und das leere Gelände von Coconut Heights. Der Highway führt dort wie ein Damm übers Wasser.
- **Ergebnis:** Das Festland ist im Westen 560 Studs schmaler, und Sawgrass/Coconut Heights sind im Norden ~500 Studs kürzer.
- **Sicherung:** 1.061 Objekte liegen in `ServerStorage.Backup_MapCompact` (mit `OrigPath`); gelöscht wurde nichts. Das Gelände (Terrain) ist darin nicht gesichert – die Version vor dem Schnitt ist Studio-Version 108.
- **Neue Küste:** Sandstrand mit flacher Böschung, Ufermauer mit Geländer, damit Fahrzeuge nicht ins Wasser fahren, und 158 Palmen.
- **Erhalten:** Alle Jobs (Werkstatt, Baufirma), Autohäuser, Garagen, Läden, LOTT-Stationen, Automaten, Spawns und Interaktionen. Vor dem Schnitt wurde geprüft, dass im Schnittbereich keine Interaktionen liegen.
- **Kartendaten:**
  - `MapData.Bounds` und die Bezirke sind angepasst; Festlandflächen kommen aus `MapData.LandRects`.
  - Mit `MapExtra.Clip` blenden Karte und Minimap Straßen, Gebäude und Orte im Wasser aus.
  - Die Navigation führt nicht mehr durch das Wasser.
- **Sicherer Spawn:** Liegt die gespeicherte Position eines Spielers jetzt im Wasser, landet er am sicheren Startpunkt (bestehende Prüfung in `LoginService.SafeSpawnAt`).
- **Getestet:** Strand und Wasser per Raycast und Bildschirmaufnahme, Spieleinstieg und Kartenansicht ohne Fehler. **Nicht getestet:** eine Fahrt mit dem Auto entlang der neuen Ufermauer.
