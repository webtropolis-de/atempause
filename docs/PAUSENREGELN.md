# Bildschirmpausen und Session-Auswahl

Stand: 16.11.2026. Die folgenden Intervalle sind Vorschläge für die App,
keine individuell festgelegte medizinische Pausenregel.

## Was die Quellen empfehlen

- Die [BAuA, ASR A6, Abschnitt 5.3](https://www.baua.de/DE/Angebote/Regelwerk/ASR/pdf/ASR-A6.pdf?__blob=publicationFile&v=3)
  sieht regelmäßige Unterbrechungen der Bildschirmarbeit durch andere Tätigkeiten
  vor. Wenn das nicht möglich ist, sind kurze Erholungszeiten vorzusehen.
  Mehrere kurze Unterbrechungen werden wenigen langen mit gleicher Gesamtdauer
  vorgezogen. Als bewährte Praxis nennt der Hinweis etwa fünf Minuten pro Stunde
  ununterbrochener Bildschirmarbeit. Die konkrete Gestaltung hängt von der
  Belastung ab.
- Die britische [HSE: Work routine and breaks](https://www.hse.gov.uk/msd/dse/work-routine.htm)
  empfiehlt kurze, häufige Unterbrechungen. Ihr Beispiel: fünf bis zehn Minuten
  je Stunde sind günstiger als zwanzig Minuten alle zwei Stunden. Die Pause oder
  ein Tätigkeitswechsel soll Bewegung beziehungsweise einen Haltungswechsel
  ermöglichen. Das ist keine deutsche Rechtsvorgabe.
- Die [DGUV-Handlungshilfe zu mobilen Endgeräten, gedruckte Seite 107](https://www.dguv.de/projektdatenbank/0457/handlungshilfe_zur_einfuehrung-_auswahl_und_gefaehrdungsbeurteilung_mobiler_endgeraete.pdf#page=107)
  greift die ungefähr fünf Minuten nach einer Stunde aus ASR A6 auf, bevorzugt
  ebenfalls mehrere kurze Pausen und empfiehlt, das Gerät während der Pause
  nicht weiterzuverwenden.
- Die [American Optometric Association: 20-20-20-Regel](https://www.aoa.org/AOA/Images/Patients/Eye%20Conditions/20-20-20-rule.pdf)
  empfiehlt für die Augen, nach zwanzig Minuten für zwanzig Sekunden auf etwas
  ungefähr sechs Meter Entferntes zu schauen. Eine solche kurze Blickpause ist
  eine andere Funktion als eine längere Lern- oder Mittagspause.

## Ableitung für Atempause

| Auswahl | Lernen | Pause | Verwendung |
| --- | ---: | ---: | --- |
| Kurz | 30 Min. | 5 Min. | Kürzere Lernabschnitte |
| Standard | 60 Min. | 10 Min. | Aus den Empfehlungen abgeleiteter App-Vorschlag für Bildschirmarbeit |
| Lang | 90 Min. | 15 Min. | Längerer selbst gewählter Lern- oder Prüfungsblock |
| Unterricht | 90 Min. | 30 Min. | Unterrichtsrhythmus des Nutzers |
| Benutzerdefiniert | einstellbar | einstellbar | Abweichende Lern- und Pausenzeiten |

Diese Kombinationen sind Produktvorschläge. Insbesondere 90/15 und 90/30 sind
keine aus den Quellen abgeleiteten optimalen Bildschirmintervalle. Eine längere
Pause nach neunzig Minuten ersetzt die empfohlenen kurzen Unterbrechungen
innerhalb eines längeren Bildschirmblocks nicht. Prüfungs- und Unterrichtsregeln
können den tatsächlichen Ablauf zusätzlich vorgeben.

Eine Mittagspause lässt sich separat mit Uhrzeit und Dauer planen, beispielsweise
12:30 Uhr für dreißig Minuten. Diese Uhrzeit und Dauer sind frei gewählte
Planungswerte. Sie ersetzen keine kurzen Bildschirmpausen. Aus den Quellen
wird keine pauschale gesetzliche Minutenregel für jede Lernsituation abgeleitet.

## In Version 0.3 umgesetzt

- Blickpausen sind optional und zunächst ausgeschaltet. Session und Lernzeit
  laufen während des kurzen Hinweises weiter.
- Eine stille Vorwarnung erscheint vor der nächsten Pause.
- Die Inaktivitätserkennung hält die Zeit nach einer einstellbaren Eingabepause
  an. Die Toleranzzeit davor bleibt gezählt. Zum Fortsetzen ist ein Klick nötig.
- Der Prüfungsmodus setzt diese drei Funktionen und den Mittagspausenplan nur
  für die aktuelle Session aus. Die Hauptpause am Sessionende bleibt aktiv.

## Weitere mögliche Ergänzungen

- Wählbarer Ton und Lautstärke für Erinnerung und Rückkehr.
- Globale Tastenkürzel für Pausenstart und Rückkehr.

Kalender-, Meeting- und Videoerkennung würden mehr Zugriffe und Sonderfälle
erfordern. Sie gehören nicht zum aktuellen Umfang.
