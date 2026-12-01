# Atempause 0.4.1

Eine kleine native macOS-App für regelmäßige Bildschirmpausen und lokal erfasste
Lernzeit. Sie lebt in der Menüleiste und zeigt kein Dock-Symbol. Benötigt
macOS 14 oder neuer.

## Ein Blick in die App

| Laufende Lernsession | Pausenerinnerung |
| --- | --- |
| [![Atempause-Timer mit Lernzeit und Session-Bedienung](docs/screenshots/lernzeit.png)](docs/screenshots/lernzeit.png) | [![Pausenfenster mit Start- und Aufschiebeoption](docs/screenshots/pausenerinnerung.png)](docs/screenshots/pausenerinnerung.png) |

Beide Vorschauen zeigen fiktive Beispieldaten.

## Funktionen

- Menüleistenstatus mit Text und farbigem Symbol für Lernen, Pause und Rückkehr.
- Session-Auswahl vor dem Start und vor dem nächsten Check-in.
- Session vollständig beenden, auch während einer Pause.
- Einstellbare Lernintervalle, Pausendauer und Aufschiebezeit.
- Optionale tägliche Mittagspause mit Uhrzeit und Dauer.
- Aktive Uhrzeiten und Wochentage, auch mit Zeitfenstern über Mitternacht.
- Prominentes Pausenfenster und optionaler Systemton.
- Stille Vorwarnung vor der nächsten Pause.
- Optionales automatisches Anhalten bei längerer Inaktivität, standardmäßig aus.
- Optionale Blickpausen und Prüfungsmodus pro Session.
- Ablauf: **Session wählen → Session starten → Pause starten → Ich bin zurück**.
- Wochen- und Monatsstatistik mit Diagramm, Tagesliste einschließlich Nulltagen,
  vergangenen Zeiträumen und CSV-Export.
- Optionaler Autostart und helle beziehungsweise dunkle Systemdarstellung.

Die Tageslernzeit zählt vom Lernstart bis zum bestätigten Pausenstart, auch wenn
bereits eine Erinnerung fällig ist. Lesen und Videos ohne Eingaben zählen weiter.
Nur bei ausdrücklich aktivierter Inaktivitätserkennung stoppt sie ab der
eingestellten Schwelle. Sie misst keine tatsächliche Aufmerksamkeit.
Für die Inaktivitätserkennung wird nur die Zeit seit der letzten Eingabe
abgefragt. Tastatureingaben, Mauspositionen und Bildschirminhalte werden nicht
aufgezeichnet. Es gibt keine automatische Meeting- oder Video-Erkennung.

## Bauen und starten

```sh
git clone https://github.com/webtropolis-de/atempause.git
cd atempause
./scripts/build-app.sh
open dist/Atempause.app
```

Das Buildskript erzeugt `dist/Atempause.app` mit lokaler Ad-hoc-Signatur. Die App
kann auch per Doppelklick gestartet werden. Sie ist weder von Apple notarisiert
noch als App-Store-Paket vorbereitet.

Zusätzlich entsteht `dist/Atempause.zip` aus einem frisch signierten Bundle.
Dieses Paket eignet sich zum Kopieren nach „Programme“, insbesondere wenn der
Projektordner über einen Cloud-Anbieter synchronisiert wird.

Der Build verwendet die installierten Command Line Tools und bindet vorhandene
Xcode-Makro-Plug-ins ein. Bei neueren SDKs kann eine vollständige Xcode-Installation
für diese Plug-ins erforderlich sein. Es werden keine externen Paketabhängigkeiten
heruntergeladen.

Für den dauerhaften Einsatz die App manuell nach `/Applications` kopieren und
von dort starten. Das ist besonders für einen stabilen Autostart sinnvoll. Das
Buildskript installiert die App nicht selbst.

Eine bereits unter `/Applications` laufende ältere Version wird durch den Build
nicht ersetzt. Zum Aktualisieren die alte App über **App beenden** schließen, das
neue ZIP entpacken, die App in „Programme“ ersetzen und erneut starten.
Einstellungen und Lernstatistik bleiben in derselben App-Domäne erhalten.

## Menüleistenstatus

| Anzeige | Bedeutung |
| --- | --- |
| Lernen, grünes Buch | Lernzeiterfassung läuft |
| Pause fällig / Mittag fällig, oranges Ausrufezeichen | Pause noch nicht bestätigt. Lernzeit läuft weiter |
| Pause / Mittagspause, blaue Tasse | Pause läuft. Keine Lernzeiterfassung |
| Einchecken, blaues Häkchen | Pause beendet. Rückkehr bestätigen |
| Stopp, graues Pausensymbol | Manuell angehalten |
| Inaktiv, graues Pausensymbol | Wegen ausbleibender Eingaben angehalten |
| Aus, graue Uhr | Außerhalb der aktiven Lernzeiten |

## Sessions

Die Auswahl zeigt immer **Lernen / Pause**:

| Auswahl | Lernen | Pause |
| --- | ---: | ---: |
| 30 / 5 Minuten | 30 Min. | 5 Min. |
| 60 / 10 Minuten | 60 Min. | 10 Min. |
| 90 / 15 Minuten | 90 Min. | 15 Min. |
| 90 / 30 Minuten (Unterricht) | 90 Min. | 30 Min. |
| Eigene Zeiten | 5–180 Min. | 1–120 Min. |

Bei einer neuen Einrichtung gilt **60 / 10 Minuten**. Bestehende Einstellungen,
einschließlich des bisherigen Standards 30 / 3 Minuten, werden übernommen.

Eine laufende Session lässt sich über **Session wechseln …** und anschließend
**Session starten** durch ein neues vollständiges Lernintervall ersetzen.
Bereits erfasste Lernzeit bleibt erhalten. Nach manuellem Anhalten setzt
**Fortsetzen** die verbleibende Zeit fort. **Neue Session …** beginnt nach
Auswahl und Bestätigung ein vollständiges Intervall.

Vor **Ich bin zurück** kann die nächste Session gewählt werden. Die Auswahl
verkürzt keine bereits laufende Pause.

Der große Timer zeigt die **Session-Restzeit**. Eine neue 60-Minuten-Session
startet mit 60:00. Eine früher geplante Mittagspause wird separat mit Uhrzeit
angezeigt und als früher fällig gekennzeichnet. Der Mittagshinweis erscheint
weiterhin zur geplanten Uhrzeit. Vorwarnungen richten sich nach der
tatsächlich nächsten Pause.

**Anhalten** friert die verbleibende Zeit ein. **Session beenden** beendet den
Lernbetrieb vollständig und schließt offene Hinweise. Danach wird keine Lernzeit
gezählt und keine Pause mehr eingefordert, auch nicht nach einem Tageswechsel
oder einer Einstellungsänderung. Die App bleibt für Statistik und Einstellungen
in der Menüleiste verfügbar. **Session starten** beginnt später wieder mit dem
vollen gewählten Lernintervall. Die bereits erfasste Lernzeit bleibt erhalten.

**Session beenden** ist in der Menüleiste, im Pausenfenster und im Menü
**Lernzeit** erreichbar. **App beenden** schließt die gesamte App.

Mit **Blickpausen** lassen sich die kurzen Hinweise vor dem Sessionstart ein-
oder ausschalten. **Prüfungsmodus** schaltet Vorwarnung, Inaktivitätserkennung,
Blickpausen und geplante Mittagserinnerungen für diese Session aus. Die normale
Pause am Sessionende bleibt aktiv. Der Prüfungsmodus wird nicht gespeichert.
Bei der nächsten Session ist er zunächst ausgeschaltet.

## Bedienung

1. Die Statusanzeige in der Menüleiste öffnen, eine Session auswählen und
   **Session starten** wählen.
   Nach jedem App-Neustart ist der Timer zunächst angehalten. Er erfasst keine
   Lernzeit im Hintergrund, bevor du ihn startest.
2. Wird eine Pause fällig, erscheint das Pausenfenster. Erst **Pause starten**
   beginnt die Pause. Mit **Noch … Minuten** kannst du vorher noch weiterarbeiten.
3. Nach dem Countdown bestätigst du **Ich bin zurück**. Erst dann beginnt das
   nächste Lernintervall. Du kannst länger in der Pause bleiben.
4. Über **Einstellungen** Lernintervall, Pausendauer und aktive Zeiten anpassen.
   **Übernehmen** speichert diese Änderungen. Der Schalter **Beim Anmelden öffnen**
   wirkt sofort. Falls macOS eine Freigabe verlangt, zeigt die App den Weg zu den
   Systemeinstellungen.

Eine fällige Erinnerung zählt weiterhin als Lernzeit, bis du die Pause ausdrücklich
startest. Sie zählt noch nicht als absolvierte Pause. Außerhalb des aktiven
Zeitfensters wird keine Lernzeit erfasst. Ruhezustand, ausgeschalteter Bildschirm
und Bildschirmsperre halten die Erfassung ebenfalls an. Eine bereits laufende
Pause kannst du anschließend ausdrücklich abschließen.

Das Pausenfenster benötigt keine Mitteilungs- oder Bedienungshilfen-Berechtigung.
Es sperrt den Computer nicht. Die Darstellung in allen Kombinationen aus Fokus,
Vollbild-Apps, Spaces und mehreren Monitoren ist noch nicht universell getestet.

## Vorwarnung

Die Vorwarnung ist zunächst aktiviert und erscheint eine Minute vor der
nächsten Pause. Unter **Einstellungen → Vorwarnung** lässt sich der Abstand
zwischen einer und fünf Minuten wählen oder der Hinweis ausschalten.

Der Hinweis bleibt acht Sekunden sichtbar, spielt keinen Ton ab und wechselt
nicht den Eingabefokus. Die Lernzeit läuft weiter.

## Inaktivität

Die Inaktivitätserkennung ist standardmäßig ausgeschaltet. Lesen, Videos und
Arbeiten auf Papier zählen deshalb auch ohne Maus- oder Tastatureingabe weiter
als Lernzeit. Unter **Einstellungen → Inaktivität → Automatisch anhalten** lässt
sich die Erkennung bei Bedarf einschalten. Erst dann hält sie nach der
eingestellten Eingabepause die Lernzeit und Session-Restzeit an. Die Schwelle
ist von einer bis dreißig Minuten einstellbar, voreingestellt sind fünf Minuten.

Die Zeit bis zur Schwelle bleibt als Toleranzzeit gezählt. Ab der Schwelle
wird bis zum ausdrücklichen **Fortsetzen** keine Lernzeit erfasst. Bereits
gespeicherte Tageswerte werden nicht rückwirkend gekürzt. Eine neue Maus- oder
Tastatureingabe startet die Session nicht automatisch wieder.

Auch Lesen, Videos oder Arbeiten auf Papier können ohne Eingaben stattfinden.
In solchen Fällen die Erkennung ausschalten oder für eine Prüfung den
**Prüfungsmodus** aktivieren.

## Blickpausen

Blickpausen sind zunächst ausgeschaltet. Sie lassen sich unter
**Einstellungen → Blickpausen** oder vor dem Start in der Session-Auswahl
aktivieren.

Voreingestellt ist alle zwanzig Minuten ein stiller Hinweis für zwanzig
Sekunden. Einstellbar sind Intervalle von fünf bis sechzig Minuten und eine
Dauer von zehn bis sechzig Sekunden. Der Hinweis fordert zum Blick in die
Ferne auf. Session und Lernzeiterfassung laufen dabei unverändert weiter.
Im Prüfungsmodus erscheinen keine Blickpausen.

## Mittagspause

Unter **Einstellungen → Mittagspause** lässt sich **Täglich erinnern** aktivieren.
Voreingestellt sind 12:30 Uhr und dreißig Minuten. Uhrzeit und Dauer sind
anpassbar. Die Dauer lässt sich in der Oberfläche von fünf bis 120 Minuten
einstellen. Der Plan erinnert nur während der laufenden Lernerfassung.

Die Mittagspause beginnt erst mit **Pause starten**. Über
**Mittagspause starten (…)** kann sie während einer Lernphase auch ohne
aktivierten Tagesplan gestartet werden. **Noch … Minuten** verschiebt die
fällige Mittagspause, ohne sie in eine normale Pause umzuwandeln.

Eine bereits laufende normale Pause bleibt unverändert. Überschneidet sie sich
mit dem Mittagstermin, wird keine zweite Pause verlangt. Wird erst nach Ende
des konfigurierten Mittagspausenfensters weitergearbeitet, wird kein veralteter
Mittagstermin nachgeholt, etwa nach Ruhezustand oder einem späteren Neustart.

## Statistik und lokale Daten

**Statistik** zeigt Heute, Diese Woche und Letzte 7 Tage sowie Wochen- und
Monatsverläufe. Wochen beginnen am Montag. Die Tagesliste lässt sich nach Datum
nachvollziehen. Tage ohne Lernzeit erscheinen mit null Minuten.

**CSV exportieren** speichert die archivierten Tageswerte mit den Spalten
`Datum`, `Lernzeit_Sekunden` und `Lernzeit_Stunden`. Die Datei verwendet UTF-8,
Semikolons und deutsche Dezimaltrennzeichen. Das Datum hat das Format `JJJJ-MM-TT`.

Einstellungen und Tagesarchiv liegen ausschließlich in `UserDefaults` in der
App-Domäne `de.eric.atempause`:

| Schlüssel | Inhalt |
| --- | --- |
| `settings.v1` | Intervalle, Mittagspause, aktive Zeiten, Vorwarnung, Inaktivität, Blickpausen und Ton |
| `learning.v1` | Summierte Lernsekunden je lokalem Kalenderdatum |

Während der laufenden Lernerfassung werden regelmäßig Zwischenstände gespeichert.
Zeitintervalle werden an Tagesgrenzen aufgeteilt und am bestätigten Pausenstart,
an der Inaktivitätsschwelle beziehungsweise an der Zeitfenstergrenze beendet.
Es gibt kein Konto, keine Cloud und keine Telemetrie.

Bestehende Lernwerte und bisherige Einstellungen bleiben erhalten. Beim Laden
älterer Einstellungen werden nur die neuen Optionen mit ihren Standardwerten
ergänzt. Der Prüfungsmodus ist ein Laufzeitwert und steht nicht in der
gespeicherten Konfiguration.

## Prüfen und Vorschauen

```sh
./scripts/test.sh
```

Die XCTest-Tests benötigen eine vollständige Xcode-Installation. Das Testskript
führt das erzeugte XCTest-Bundle ausdrücklich aus und prüft, dass tatsächlich
Tests ohne Fehler gelaufen sind. Die Kernlogik wird unabhängig von der Oberfläche
auf Pausenübergänge, Zeitfenster und Tageserfassung geprüft.

Nach einem Build lassen sich Ansichten ohne Bedienung der App als PNG rendern:

```sh
./dist/Atempause.app/Contents/MacOS/Atempause --render-preview "$PWD/dist/previews"
```

Die hellen und dunklen Vorschauen landen in `dist/previews`. Sie verwenden
künstliche Beispieldaten und verändern die persönliche Lernstatistik nicht.
Vorschauen ersetzen keinen interaktiven Test von Autostart, Ruhezustand oder
Fensterverhalten.

Der konkrete [Prüfstand](docs/VALIDIERUNG.md) dokumentiert die ausgeführten Tests,
Ressourcenmessungen und noch offene praktische Prüfungen.

## Aufbau

Nativ mit SwiftUI, AppKit und Swift Charts. Keine externen Bibliotheken.

- `Sources/BreakTimerCore`: Pausenzustände, Zeitfenster und Tagesarchiv ohne UI.
- `Sources/BreakTimer/BreakController.swift`: Termine, Systemereignisse,
  Persistenz, Autostart und CSV-Export.
- `Sources/BreakTimer`: Menüleistenansicht, Pausenfenster, Einstellungen und Statistik.
- `Sources/BreakTimer/PreviewRenderer.swift`: isolierte Ansichtsvorschauen.
- `Tests/BreakTimerCoreTests` und `scripts`: Kernprüfungen und lokaler App-Build.

Der [App-Vergleich](docs/RESEARCH.md) umfasst Time Out, Stretchly, LookAway und
BreakTimer. Kalenderintegration,
Meeting-Erkennung und geräteübergreifende Synchronisation gehören zunächst
nicht zu Atempause. Der Ressourcenverbrauch muss am laufenden Build gemessen
werden. Eine native Umsetzung allein belegt noch keine bestimmte CPU- oder
Speichernutzung.

[Pausenregeln und weitere Verbesserungen](docs/PAUSENREGELN.md) enthalten
Primärquellen von BAuA, DGUV, HSE und AOA sowie die Einordnung der Session-Vorgaben.
Die 90-Minuten-Auswahl bildet längere Lern- oder Unterrichtsblöcke ab. Sie ist
keine allgemeine Empfehlung für ununterbrochene Bildschirmarbeit.
