# Prüfstand

Stand: 17.11.2026, Version 0.4.1. Lokaler Build für Apple Silicon auf
macOS 27.2 mit Swift 6.4. Mindestziel ist macOS 14. Ältere macOS-Versionen und
Intel-Macs wurden nicht separat getestet.

## Erfolgreich geprüft

- Release-Build und App-Paket über `scripts/build-app.sh`.
- 86 tatsächlich ausgeführte XCTest-Tests über `scripts/test.sh`, keine Fehler.
  Sie decken expliziten Pausenstart und Check-in, Aufschieben, manuelles Anhalten,
  Arbeitszeitfenster, Nachtfenster, Ruhezustand, Einstellungsänderungen direkt an
  der Fälligkeit, Tagesgrenzen, Sommerzeit und das lokale Tagesarchiv ab.
  Neue Fälle prüfen Session-Auswahl, die Übernahme alter JSON-Einstellungen,
  geplante und manuelle Mittagspausen, Überschneidungen, Snooze und verpasste
  Mittagstermine nach Schlaf. Der große Countdown und sein Fortschritt beziehen
  sich auf das gewählte Lernintervall. Frühere Mittagspausen werden separat
  angezeigt. Vorwarnungen beziehen sich auf den tatsächlichen Pausentermin.
- Der Screenshot-Fall ist nachgestellt: Start am 17.11.2026 um 11:40:33,
  Lernintervall 60 Minuten, Mittagspause um 12:30. Die Session hat volle 3600
  Sekunden Restzeit, der separate Mittagstermin liegt 49:27 Minuten entfernt.
- Siebzehn Controller-Integrationstests mit injizierter Uhr und Idlequelle prüfen
  die Buchung an der Inaktivitätsschwelle, erhaltene Restzeit, ausdrückliches
  Fortsetzen, Vorwarnung ohne Doppelmeldung und optionale Blickpausen. Auch
  Beenden und Einstellungsänderungen buchen keine Zeit nach einer erkannten
  Schwelle. Der Prüfungsmodus endet beim nächsten normalen Check-in.
- Inaktivitätserkennung ist bei neuen Einstellungen und fehlendem JSON-Feld
  standardmäßig aus. Eine ausdrücklich gespeicherte Aktivierung bleibt gültig.
  Der Regressionstest zählt 30 Minuten ohne Eingabe vollständig als Lernzeit,
  wenn die Erkennung ausgeschaltet ist.
- In der laufenden installierten App wurde **Automatisch anhalten** ausgeschaltet
  und mit **Übernehmen** gespeichert. Der ausgeschaltete Schalter und
  **Einstellungen gespeichert** wurden nativ bestätigt. Eine unabhängige
  Abfrage des gespeicherten Einstellungswertes bestätigt ebenfalls `false`.
  Die App wurde dafür nicht beendet oder neu gestartet.
- Session-Ende ist aus allen Phasen geprüft, auch während Pause und
  Rückkehrbestätigung. Lernzeit bleibt gespeichert. Tageswechsel, Aufwachen,
  Einstellungsänderung und verspätete Check-in- oder Snooze-Aufrufe starten keine
  neue Session. Ein ausdrücklicher neuer Start beginnt mit dem vollen Intervall.
- Der Prüfungsmodus unterdrückt Vorwarnung, Blickpausen, Inaktivitätserkennung
  und geplante Mittagspausen. Die Hauptpause am Sessionende bleibt aktiv. Der
  Modus wird nicht im JSON gespeichert.
- Die Lernzeit läuft auch während einer offenen Pausenerinnerung bis zur
  ausdrücklichen Bestätigung „Pause starten“ weiter. Während Pause,
  Rückkehr-Wartestatus, manuellem Anhalten und Ruhezustand zählt sie nicht.
  Nur bei manuell aktivierter Inaktivitätserkennung bleibt die Toleranzzeit vor
  der Schwelle gezählt. Danach wird bis zum ausdrücklichen Fortsetzen nichts
  hinzugefügt. Standardmäßig zählen Lesen und Videos ohne Eingaben weiter.
- Native PNG-Vorschauen von Menüleistenstatus, Session-Auswahl, Erinnerung,
  laufender Pause, Mittagspause, Check-in, Einstellungen und Statistik in heller
  und dunkler Darstellung visuell geprüft. Dazu kommen stille Vorwarnung,
  Blickpause, Inaktivitätsstatus und die deaktivierten Blickpausen im Prüfungsmodus.
  Version 0.4 ergänzt Ansichten für eine volle Session mit früherer Mittagspause
  und für die vollständig beendete Session.
  Diese Ansichten verwenden ausschließlich künstliche Beispieldaten.
- Version 0.1.0 wurde nativ gestartet. Begrüßungsfenster und Bedienelemente wurden vom
  macOS-Bedienungshilfenbaum erkannt. Der Starttest verwendete die separate
  Domäne `de.eric.atempause.ui-test`. Er hat keine persönlichen Lernwerte erzeugt.
  Version 0.4.0 wurde zum Rendern der nativen Vorschauen gestartet. Die bereits
  in „Programme“ laufende Version wurde weder ersetzt noch beendet.
- `Info.plist`, Shell-Syntax und Whitespace geprüft.
- Die macOS-Idlequelle liefert bei einer einmaligen nativen Abfrage einen
  endlichen, nicht negativen Wert. Es wurden keine Tasten- oder Mausereignisse
  mitgelesen und keine Eingabeinhalte ausgegeben.
- Das ZIP enthält ein lokal signiertes App-Bundle. Nach Entpacken in einen
  temporären Ordner besteht `codesign --verify --strict`.

## Kleine Ressourcenstichprobe

Version 0.4.0 belegt rund **1,9 MB** auf dem Datenträger. Für diese Version wurde
keine neue CPU- oder Speichermessung durchgeführt.

Zwei kurze `top`-Messungen an Version 0.1.0 im angehaltenen Zustand mit geöffnetem
Begrüßungsfenster zeigten **0,0 % CPU**, **32–34 MB Speicher** und drei Threads.
Das ist keine Langzeitmessung und keine Messung mit aktivem Diagramm.

Im Hintergrund gibt es einen einzelnen nächsten Steuerungstermin. Bei aktiver
Inaktivitätserkennung wird in Abständen von 15 Sekunden geprüft, kurz vor der
Schwelle bei Bedarf früher. Nach dem Anhalten endet auch diese Prüfung. Die
Statistik wird weiterhin ungefähr minütlich und bei Statuswechseln gespeichert.
Für einen sichtbaren Hinweis gibt es zusätzlich einen einmaligen Schließtermin.
Sekündliche Anzeigeupdates laufen
nur bei tatsächlich sichtbaren Ansichten. Dafür wird die Sichtbarkeit des
nativen Fensters beobachtet.

## Noch praktisch zu prüfen

Der vollständige Klickablauf durch Pause und Rückkehr wurde für Version 0.4.0
nicht wiederholt. Der vorherige Versuch endete nach dem Lesen des
Begrüßungsfensters mit Timeouts der Computersteuerung. Die zugrunde liegenden
Zustandsübergänge und Controller-Aufrufe sind automatisiert getestet. Ein
vollständiger Live-Test über mehrere Minuten Inaktivität und der Fokuswechsel
aller Fensterarten wurde nicht durchgeführt. Die Hinweise werden als
nichtaktivierende Fenster ohne Aktivierungsaufruf dargestellt.

Autostart, physisches Schlafen/Aufwachen beziehungsweise Sperren, Tonausgabe,
CSV-Speichern im nativen Dialog, Tastatur-/VoiceOver-Bedienung und das Verhalten
über unterschiedlichen Vollbild-Apps, Spaces und Monitoren wurden nicht
vollständig interaktiv geprüft. Die Sperrerkennung ergänzt dokumentierte
Workspace-Ereignisse um systemweite Sperrbenachrichtigungen. Sie sollte am
jeweiligen Mac praktisch geprüft werden.

## Paket und lokale Vorschau

`dist/Atempause.zip` wird aus einem frisch signierten temporären Bundle erzeugt.
Das schützt das Paket vor zusätzlichen Finder-Metadaten, die synchronisierte
Dokumentordner nachträglich an eine lose `.app` anhängen können. Die lokale
`dist/Atempause.app` ist ebenfalls vorhanden. Für die dauerhafte Nutzung das
ZIP entpacken und die App nach „Programme“ kopieren.

Der Build ist lokal ad hoc signiert. Eine Apple-Notarisierung oder ein
App-Store-Release gehört nicht zu dieser Version.
