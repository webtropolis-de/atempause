# Recherche und Umfang

Stand: 16.11.2026. Verglichen wurden die offiziellen Produktseiten und die
Projektbeschreibung von Stretchly. Die Apps wurden für diesen Vergleich nicht
installiert oder auf ihren Ressourcenverbrauch vermessen. Funktionsangaben
beschreiben die Dokumentation der Anbieter; sie sind keine eigenen Laufzeittests.

## Vergleich

| App | Dokumentierte Funktionen | Übernahme für Break Timer |
| --- | --- | --- |
| [Time Out](https://dejal.com/timeout/) | Kurze und lange Pausen, Stunden und Wochentage, natürliche Pausen, Regeln für Apps, Fokus und Kalender, Abdunklung, Töne, Aufschieben und optional sichtbare Pause bis zur Bestätigung | Frei einstellbarer Rhythmus, aktive Zeitfenster, prominente Pause und bewusste Rückkehr |
| [Stretchly](https://github.com/hovancik/stretchly) | Menüleiste, kurze und lange Pausen, Vorwarnung, begrenztes Aufschieben, Inaktivitätserkennung, Nicht stören, mehrere Bildschirme und Töne; Electron als technische Basis | Einfache Statusanzeige und Aufschieben; technische Umsetzung bewusst nativ |
| [LookAway](https://lookaway.com/) | Native Mac-App, Menüleistenstatus, Vorwarnung und Aufschieben, automatisches Pausieren bei Meetings, Aufnahmen und Videos, Fokusfilter und anpassbare Töne | Ruhige native Oberfläche; aufwendige App- und Meeting-Erkennung zunächst weglassen |
| [BreakTimer](https://breaktimer.app/) | Einstellbare Häufigkeit und Dauer, Arbeitszeiten, eigene Farben und Texte sowie Vorwarnung mit Aufschieben und Überspringen | Kleiner Kern aus Rhythmus, Zeitfenster und klarer Erinnerung |

Gemeinsam ist diesen Angeboten ein anpassbarer Pausenrhythmus. Die größeren
Produkte ergänzen ihn um Regeln und Integrationen. Für den persönlichen Einsatz
ist zunächst ein verlässlicher, verständlicher Ablauf wichtiger als diese Breite.

## Umfang der ersten Version

- **Native SwiftUI-App ab macOS 14:** Menüleistenoberfläche, Einstellungen und
  Pausenansicht ohne Electron, externe Bibliotheken oder WebView. Apples
  [MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra)
  unterstützt eine reine Menüleisten-App und eine Popover-artige Fensteransicht.
  `LSUIElement` ermöglicht den Betrieb ohne Dock-Symbol.
- **Ein Arbeitsintervall und eine Pausendauer:** Beide sind einstellbar. Aktive
  Uhrzeiten und Wochentage grenzen die Erinnerungen ein.
- **Zwei ausdrückliche Bestätigungen:** Eine fällige Pause startet erst mit
  „Pause starten“. Nach dem Pausencountdown setzt „Ich bin zurück“ den nächsten
  Arbeitsblock in Gang. Eine angezeigte Erinnerung zählt noch nicht als Pause.
- **Prominentes eigenes Panel und optionaler Systemton:** Die Kernfunktion
  hängt nicht von einer erteilten Mitteilungsberechtigung ab. Es gibt keine
  verpflichtende macOS-Mitteilung und keine vollständige Eingabesperre.
- **Aufschieben und vorübergehendes Pausieren:** Die App bleibt im Alltag
  bedienbar, etwa während eines Gesprächs. Der aktuelle Zustand bleibt sichtbar.
- **Lokale Tageslernzeit:** Gezählt wird vom Lernstart bis zum ausdrücklich
  bestätigten Pausenstart, einschließlich einer noch offenen Erinnerung.
  Die Zahl ist die von der App erfasste Lernzeit, kein Nachweis
  tatsächlicher Aufmerksamkeit. Pausen und ein angehaltener
  Timer werden nicht mitgezählt. Keine Überwachung von Tastatur, Maus, Apps oder
  Bildschirminhalten.
- **Lokale Datenhaltung:** Einstellungen und Tageswerte bleiben auf dem Mac.
  Kein Konto, keine Cloud und keine Analyse- oder Telemetriedienste.
- **Sparsamer Betrieb:** Termine und Systemereignisse steuern den Ablauf. Eine
  laufende Sekundenanzeige ist nur für sichtbare Ansichten erforderlich. Ein
  niedriger Ressourcenverbrauch muss am fertigen Build geprüft werden; die
  Architektur allein ist dafür noch kein Messergebnis.

## macOS-Grenzen und Prüfpunkte

Gewöhnliche Mitteilungen können durch Berechtigungen und Fokus-Einstellungen
gefiltert werden. Apple beschreibt das in
[Managing notifications](https://developer.apple.com/design/human-interface-guidelines/managing-notifications).
„Kritische“ Mitteilungen benötigen ein besonderes Entitlement und sind für die
Kernfunktion dieses Tools nicht vorgesehen.

Ein eigenes Panel vermeidet die Abhängigkeit von Mitteilungsberechtigungen.
Seine Darstellung über Vollbild-Apps, in verschiedenen Spaces und auf mehreren
Monitoren muss dennoch praktisch geprüft werden. Eine garantierte Überlagerung
jedes Systemzustands wird nicht vorausgesetzt.

Schlafen und Aufwachen, Bildschirmsperre, Tageswechsel sowie Änderungen am
Zeitfenster benötigen eigene Prüfungen. Alte Fälligkeiten dürfen nach langer
Abwesenheit keinen Stapel von Erinnerungen auslösen. Die Tageslernzeit darf
solche Abwesenheitszeiten nicht als Lernen verbuchen.

## Spätere Erweiterungen

Kurze zusätzliche Augenpausen und globale Tastenkürzel wären überschaubare
nächste Schritte. Die lokale Tages-, Wochen- und Monatsstatistik wurde auf
Wunsch bereits in den ersten Umfang aufgenommen. Kalenderzugriff,
Meeting-Erkennung, Kameraauswertung, iPhone-Synchronisation, umfangreiche
Auswertungen über die Lernzeit hinaus und App-Überwachung gehören zunächst nicht zum Umfang.

Das Tool unterstützt regelmäßige Bildschirmpausen. Aus den beworbenen
Erfahrungen anderer Apps werden keine Aussagen über eine Behandlung oder eine
garantierte Vermeidung von Kopfschmerzen abgeleitet.
