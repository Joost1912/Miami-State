# Entwicklungsbericht Prompt 15 – Großer System-Umbau

Stand: 20.11.2026 · Studio-Version 104 gespeichert (nicht veröffentlicht) · Sicherung vorher: Version 101 und Commit `38046da`

## 1. Vollständig umgesetzt und in Studio getestet

| Bereich | Ergebnis |
|---|---|
| **F-Schlagsystem** | Taste F schlägt das nächste intakte zerstörbare Objekt in Reichweite (7,5 Studs). Sichtbarer Hinweis „[F] Zuschlagen“ mit Haltbarkeitsbalken, Schlag-Animation für alle Spieler (Roblox-eigene R15-Animation), Aufprall- und Glas-Sound, Risse pro Treffer, Scherben beim Bruch. Der Server prüft Abstand, Blickrichtung, Takt (0,55 s) und Spielerzustand. F-Spam getestet: von 3 schnellen Schlägen zählt nur einer. F-Interaktionen (Fahrzeug, Dealer) haben Vorrang; an Türen öffnet F die Tür. |
| **Juwelier** | 6 neue Glasvitrinen mit je 4 einzeln sichtbaren Schmuckstücken (Uhren, Ketten, Ringe, Armbänder, Ohrringe), Spots über jeder Vitrine. 4 Schläge → Glas bricht → Stücke einzeln entnehmbar, jedes als eigenes Item mit Wert aus der Config. Eine Vitrine kann nicht erneut geplündert werden. Reset nach 10 Minuten serverseitig. Meldung nur an die Polizei im Dienst (Ort, Uhrzeit, Leitstellen-Einsatz). |
| **Waffen legal** | Waffenladen verkauft nur Pistole, Baseballschläger, Munition und den Waffenschein. Kauf nur mit gültigem Schein. MP5 im legalen Laden: „Artikel nicht im Sortiment“ (getestet). |
| **Dealer** | 3 Dealer an wechselnden Hinterhof-Standorten, die alle 15–25 Minuten rotieren. Kartenmarker nur in der Nähe (140 Studs), vom Server pro Spieler berechnet. F öffnet das Menü, Bezahlung nur bar. Sortiment: bessere Pistole, MP5, Micro-SMG, abgesägte Schrotflinte, Munition und Bank-Sprengsatz. Kauf per Karte wird abgelehnt (getestet). |
| **Bankraub** | Geschlossene Tresortür mit Sprengpunkt. Dafür nötig: der Sprengsatz vom Dealer, Mindestanzahl Polizei, Spielzeit und Cooldown. 12 s Zünder, Explosion, Tür offen. 6 Beutestellen: 2× Bargeld (als Schwarzgeld), 2× Goldbarren, 2× Schmuckkassetten. Komplett getestet. |
| **Hehler** | Verkauft einzelne Stücke oder alles, mit 15 % Abschlag und Stundenlimit. Schmuck und Gold sind nicht direkt in Geld umwandelbar. Funktioniert nur in Hehlernähe (getestet). |
| **GTA-Sterne** | 0–5 Sterne je nach Tat (Juwelier 2, Bank 4, Automat 1). Sterne oben rechts mit Countdown und „VERFOLGUNG“. Der Countdown pausiert, solange Polizei im Dienst mit Sichtlinie im Umkreis ist (Regel in `Config/Crime.luau`: `Pursuit.Rule`). Die Polizei sieht gesuchte Spieler mit Sternen über dem Kopf und in der MDT-Fahndungsliste. |
| **Schwarzgeld** | Einnahmen mit Sternen werden als Schwarzgeld gesperrt. Läuft die Fahndung ab, wird es atomar und genau einmal aufs Konto gebucht (getestet: 2.507 $ einmal ausgezahlt). Bleibt nach Reconnect erhalten (getestet). Bei Festnahme wird es beschlagnahmt. |
| **App „KRIMINELL“** | Zeigt Sterne, Restzeit, gesperrtes Schwarzgeld, Beutewert im Inventar, Auszahlungsstatus, Gesamteinnahmen und die letzten Aktivitäten – nur echte Serverdaten (im Handy getestet). |
| **Festnahme/Haft** | Haftzeit mindestens 2 Min. pro Stern. Beschlagnahmt werden illegale Items, Waffen und Munition ohne Schein sowie Schmuck und Gold; legale Items bleiben. Festnahmeprämie: 2.000 $ genau einmal an den Beamten, der die Inhaftierung durchführt (nur wenn die Person Sterne hatte). Alles getestet. |
| **PD-Waffenschrank** | Schrank im Umkleideraum der Wache. G17 (geladen) und Taser ab Police Officer, Schlagstock ab Cadet. Keine Doppelausgabe. Rückgabe am Schrank, automatisch bei Dienstende und beim Neubeitritt (alles getestet). |
| **NPC-Verkehr** | Clientseitige NPC-Autos sind abgeschaltet, ebenso der Schalter im Handy. Spielerfahrzeuge, Autohaus und Garagen bleiben unverändert. |
| **Snackautomaten** | 18 Automaten (Bushaltestellen, Tankstellen, Wache, Krankenhaus) mit grüner Status-Leuchte und 2–6 zufälligen Produkten. Cookie +25 % HP, Riegel/Brezel +15 %, Chips +10 %, „Rush Energy“ füllt die Ausdauer (Sprint mit Shift). Kauf-Animation (Produkt fällt in den Schacht). |
| **Automatenaufbruch** | 3 Schläge → Glas bricht, Leuchte rot, Produkte einzeln entnehmbar und wirklich aus dem Fach entfernt. Meldung nur an die Polizei. Reset nach 5 Minuten mit neuem Sortiment (getestet bis auf das Abwarten der 5 Minuten). |
| **Karte aufgeräumt** | Läden, Restaurants, Parkhäuser, Freizeit und Geldautomaten erscheinen auf der Stadtkarte erst beim Hineinzoomen. Auf der Minimap gibt es keine Geldautomaten mehr. Dealer und Automaten erscheinen nur in der Nähe. |

## 2. Geänderte Systeme

- **Configs:** `Crime` (neu aufgebaut), `Items` (Beute, Dealer-Waffen, PD-Ausrüstung, Automaten-Produkte, 32 Slots), `Shops` (legaler Laden reduziert, Dealer-Katalog), `Police` (Waffenschrank, Einsatzart Automat), `MapData` (Detail-Zoom, Nähe-Kategorien).
- **Server:**
  - `CrimeService` (neu geschrieben), `WantedService` (neu geschrieben).
  - `DataService` (Schema 7 mit Migration), `JusticeService` (Sterne, Beschlagnahme, Prämie), `PoliceService` (Waffenschrank), `ShopService` (nur bar, „Nicht im Dienst“).
  - `WeaponService` (Schlag-, Taser- und SMG-Modelle), `InteractionService` (Taste je Objekt), `Main` (neue Aktionen und Debug-Befehle).
- **Client:**
  - `Crime` (Sterne-HUD, Polizeimeldungen, Fahndungsmarker, Hehler), `PhoneApps` (KRIMINELL), `CityMap`/`Minimap` (Bereinigung, Nähe-Marker).
  - `Shop` (nur bar), `MDT` (Sterne, neue Raubdaten), `Hud` (Ausdauerbalken), `Phone` und `Traffic` (NPC-Verkehr aus), `MainClient`.

## 3. Neue Skripte

- `Server/Services/DestructionService.luau` – Schlag- und Zerstörungssystem
- `Server/Services/VendingService.luau` – Snackautomaten
- `Server/Services/DealerService.luau` – Straßenhändler
- `Server/Services/MapPingService.luau` – Kartenmarker nur in der Nähe
- `Client/Controllers/Street.luau` – Taste F, Sprint/Ausdauer, Automaten- und Waffenschrank-Menü
- `MapBuild/Steps/34_Prompt15.luau` – Weltobjekte (Vitrinen, Tresor, Automaten, Waffenschrank)
- `MapBuild/Steps/35_Install15.luau` – installiert nur die geänderten Skripte
- `MapBuild/studio_sync.ps1` – Abgleich Studio ↔ Repo über localhost

## 4. Gefundene und behobene Fehler

1. Die Schlag-Animation schlug beim neuen Avatar-Rig fehl (AnimationConstraint statt Motor6D). Umgestellt auf die Roblox-eigene R15-Animation über den Animator; ein Fallback für alte Rigs bleibt.
2. Bei einem aufgebrochenen Automaten verdeckte der Kauf-Prompt die Fächer. Er wird jetzt deaktiviert, solange der Automat kaputt ist.
3. Ein leeres Fach behielt seinen Entnahme-Prompt. Behoben.
4. Der Automat in der Wache stand am Dienstterminal (Prompt-Konflikt). Er wurde in die Lobby verlegt.
5. Das MDT erwartete alte Überfalldaten (`Progress`/`Duration`), was einen Absturz der Ansicht verursacht hätte. Daten und Anzeige wurden angepasst.
6. Handschellen blieben nach Verbindungsabbruch im Dienst im Inventar. Sie werden jetzt beim Neubeitritt entfernt.
7. Der Debug-Befehl `CrimeWipe` kannte die neuen Schwarzgeld-Felder nicht. Ergänzt.

## 5. Nicht oder nur teilweise umgesetzt (ehrlich)

- **Multiplayer:** Mit nur einem Studio-Client wurde mit einer Studio-Testperson (Tony Vega) getestet. Ein echter Test mit 2+ Spielern steht noch aus: Team-Test oder „Server + 2 Spieler“ im Test-Tab. Das gilt besonders für Sterne über Köpfen, Polizeimeldungen und Verfolgungserkennung.
- **Visuelle Kontrolle:** Die Studio-Bildschirmaufnahme liefert leere Bilder. Vitrinen, Tresor, Automaten und Waffenschrank sind technisch geprüft, aber nicht optisch abgenommen. Bitte einmal ansehen: Juwelier (-266, -545), Bank-Tresor (-155, -289), Waffenschrank (-178, -60), Automaten z. B. an der Bushaltestelle (343, -244).
- **Fassaden und Innenräume:** Der Juwelier hat neue Vitrinen und Licht bekommen, die Bank einen echten Tresor. Eine umfassende Fassadenaufwertung aller Läden, Restaurants und Waffenläden wurde **nicht** gemacht.
- **Schwebende Aktionspunkte:** Die neuen Punkte sitzen an Theken, Türen und Objekten. Eine stadtweite Prüfung aller alten Punkte steht noch aus.
- **Einheitliches Premium-UI:** Die neuen Fenster nutzen das bestehende dunkle Design. Eine komplette Überarbeitung von `Shared/UI.luau` gab es nicht.
- **Timer nicht abgewartet:** Den 10-Minuten-Reset der Vitrinen und den 5-Minuten-Reset der Automaten habe ich nicht in voller Länge abgewartet. Die Logik ist serverseitig per Timer umgesetzt.
- **Taser:** Er ist als Ausrüstungsgegenstand und Waffenmodell vorhanden, hat aber noch keine eigene Betäubungsmechanik.
- **Schritt 18:** `18_Gameplay` enthält weiterhin nicht alle Module, die in späteren Prompts direkt in Studio entstanden sind (z. B. LoginService). Für Aktualisierungen bitte `35_Install15` verwenden, nicht Schritt 18 neu ausführen.

## 6. Manuelle Schritte in Studio

1. Einmal optisch durchgehen (Positionen siehe Abschnitt 5) und bei Bedarf Feinplatzierung in Studio korrigieren.
2. Multiplayer-Test mit 2–3 Spielern: Polizist und Täter. Prüfen: Verfolgung pausiert den Countdown, Sterne über Köpfen, Raubmeldung nur bei der Polizei.
3. Für Tests stehen in `ServerStorage.MiamiDebug` bereit: `SetStars`, `WantedRemaining`, `DealerNear`, `SuspectStars`, `CrimeReset`, `CrimeTest(0)` (Polizei-Mindestanzahl aufheben).
4. Alte Objekte (alte Vitrinen, altes Tresor-Panel, offene Deko-Tresortür) liegen in `ServerStorage.Backup_Prompt15` mit Attribut `OrigPath`. Sie können später gelöscht werden.
5. Werte (Preise, Sterne, Zeiten, Heilung) stehen zentral in `Shared/Config/Crime.luau`, `Items.luau` und `Shops.luau`.
6. Veröffentlichen erst nach deiner Freigabe – es wurde **nichts veröffentlicht**.
