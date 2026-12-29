# **ETS-Wissen für OpenKNX-Entwickler**

Wie sich die ETS wirklich verhält, soweit es nicht oder nur schwer in der Hilfe zu finden ist. Die Datei gilt für alle OpenKNX-Projekte und ist
für Menschen und KI-Werkzeuge gedacht. Bitte vor Änderungen an ETS-XML oder ETS-Skripten lesen.

## Neue Erkenntnisse eintragen

- Je Erkenntnis ein Eintrag: Verhalten, dann die **Folge** für das eigene Projekt, dann der **Beleg**.
- Nur Allgemeines über die ETS. Was nur ein Modul betrifft, gehört in dessen Dokumentation.
- Widerspricht ein Test einem Eintrag, den Eintrag ändern und beide Belege nennen, nicht einen zweiten daneben stellen.

| Beleg | Bedeutung |
|---|---|
| Test ETS5 / ETS6 (Datum) | In dieser ETS ausprobiert. Für die andere Version gilt es nur, wenn sie auch genannt ist |
| Hilfe | Hilfe des KNX Manufacturer Tool 6.3.0, siehe [Quellen](#quellen) |
| Schema | `knx.xsd` für `project/20` |
| Kommentar | Steht so im Quelltext eines Moduls, dort nachlesen |
| Team | Erfahrung eines Entwicklers, ohne protokollierten Test |
| Ungeprüft | Vermutung oder aus Programmcode gelesen, vor dem Verwenden testen |

## Layout

- **Die Breite einer Tabelle (`Layout="Grid"`) ist konstant und hängt nicht vom Fenster ab**, obwohl man die Spalten in Prozent angibt. 100 % sind etwa
  530 px. Eine Spalte darf höchstens 100 % breit sein (nur ganze Zahlen), alle zusammen höchstens 200 %.
  - Folge: Prozente lassen sich in feste Pixel umrechnen, 1 % sind gut 5 px. Eine Tabelle muss man nicht bei verschiedenen Fensterbreiten prüfen.
    Für mehr Platz darf sie breiter als 100 % sein.
  - Beleg: Team, Breite einer Spalte auch Schema. 530 px: gemessen in ETS6 (2026-12-29), die Messung ETS5 für den Generator ergab 525 bis 538 px. Deren Dokumentation sagt
    allerdings, die Seitenbreite folge dem Fenster.
- **Text in einer Tabellenzelle (`Layout="Grid"`) wird nicht umgebrochen.**
  - Folge: Lange Texte gehören außerhalb der Tabelle. Ein Textparameter mit `Access="Read"` bricht dort von selbst um, ohne weitere Angaben.
  - Beleg: Zelle: Team. Umbruch außerhalb: Test ETS6 (2026-12-29).
- **Texte in einer Zelle haben links etwa 3 px Rand.**
  - Folge: Eine Spalte für „1.“, „2.“ usw. braucht 3 %, 2 % sind zu wenig.
  - Beleg: Test ETS6 (2026-12-30).
- **Knöpfe haben einen Rand, Dropdowns nicht.** In derselben Spalte ist ein Knopf links und rechts etwa 3 bis 4 px schmaler. Eine Breite kann man
  für ihn nicht angeben, Zellen lassen sich nicht verbinden.
  - Folge: Für gleiche Breiten muss man das Dropdown schmaler machen, z. B. mit einer inneren Tabelle, siehe nächster Punkt.
    1 % davor und dahinter passt bis auf 1 px.
  - Beleg: Test ETS6 (2026-12-29), Schema.
- **Ein eingebetteter Block in einer Zelle kann eine Scrollleiste bekommen.**
  - Folge: Innere Tabellen immer auch in der ETS5 ansehen. Eine Tabelle mit einer Zeile und einem Dropdown geht ohne Scrollleiste.
  - Beleg: Scrollleiste: Messung ETS5 für den Generator im Branch `ec/feat-hw-profiler` von OGM-HardwareConfig. Eine Zeile ohne Scrollleiste: Test ETS5
    und ETS6 (2026-12-29).
- **Leerzeichen am Anfang eines `ParameterSeparator`-Textes bleiben erhalten.**
  - Folge: Damit kann man einrücken, ein Leerzeichen ist etwa 3,5 px breit.
  - Beleg: Test ETS6 (2026-12-29).
- **Bilder werden an der Spaltenbreite abgeschnitten, nicht an sie angepasst.** `HorizontalAlignment="Stretch"` hilft in der ETS5 nicht. Mit
  der Windows-Skalierung (z. B. 125 %) wachsen Bilder, Text im Bild wird dabei weich.
  - Folge: Bilder auf ganzer Breite zeigen, höchstens 500 px breit. Zentriert steht ein Bild mit `HorizontalAlignment="Middle"` in
    einer Tabelle mit einer Spalte zu 100 %.
  - Beleg: Test ETS5 und ETS6 (2026-12-28), `Stretch` und Skalierung aus der Messung für den Generator.
- **Die ETS hat kein dunkles Design.**
  - Folge: Bilder müssen nur auf hellem Hintergrund gut aussehen.
  - Beleg: Team, mit ETS6 geprüft (2026-12-29).

## Texte, Felder und Auswahllisten

- **Texte in der Oberfläche haben höchstens 255 Zeichen.**
  - Folge: Längere Texte auf mehrere Elemente verteilen.
  - Beleg: Schema.
- **Aus einem `ParameterSeparator` und aus einem Parameter mit `Access="Read"` kann man nicht kopieren.**
  - Folge: Soll man einen Text kopieren können (z. B. eine URL), braucht er ein änderbares Feld. Eine `ParameterCalculation` setzt Änderungen sofort
    zurück: Das Feld ist ihr Eingang und Ausgang, der richtige Text steht in `LRTransformationParameters`. Für jeden Text ein eigenes Feld nehmen,
    ein gemeinsames zeigt nach einem Wechsel den vorigen Text. Vorlage: `BASE_hwKeepUrl` in OGM-Common.
    Diese Wege klappen nicht: Exception in der Berechnung, `Pattern` am Typ (rahmt das Feld nur rot ein), nur ein `Assign`.
  - Beleg: Kopieren aus `Access="Read"`: Test ETS6 (2026-12-28). Eigenes Feld: Test ETS5 und ETS6 (2026-12-28).
- **Einzelne Einträge einer Auswahlliste lassen sich nicht ausblenden.**
  - Folge: Je Teilmenge einen eigenen Typ und Parameter anlegen und per `choose` umschalten.
  - Beleg: Dokumentation des Generators.

## Parameter, `choose`, `Assign` und Berechnungen

- **Ein Parameter, der nur in einem `choose` oder einer `ParameterCalculation` vorkommt, gilt als nicht benutzt.** Ein `choose` darauf trifft dann
  kein `when`, die Seite bleibt leer.
  - Folge: Ihn zusätzlich als aktives `ParameterRefRef` einbinden, unsichtbar mit `Access="None"`.
  - Beleg: Kommentar in OFM-SwitchActuator und OFM-BleObserver.
- **`Assign` ist eine Verbindung auf Zeit.** Der Wert gilt, solange das `when` aktiv ist, danach erscheint wieder der eigene Wert. Die Zeile bleibt
  änderbar, aber laut Hilfe ist der Wert dann nicht eindeutig. Die ETS hält den Wert je `ParameterRef`.
  - Folge: Soll die Zeile gesperrt sein, braucht sie eine eigene `ParameterRef` mit `Access="Read"` und ein eigenes `Assign`.
  - Beleg: Hilfe, Messung ETS6 für den Generator.
- **`Assign` darf nur in einem `when` innerhalb eines `ParameterBlock` stehen**, nicht direkt unter `Channel`.
  - Beleg: Schema, laut Dokumentation des Generators.
- **Berechnungen, die sich einen Parameter teilen, führt die ETS nicht aus.**
  - Folge: Jeden Parameter nur in einer `ParameterCalculation` verwenden, bei Abhängigkeiten eine zentrale Berechnung bauen.
  - Beleg: Kommentar „tested“ in OFM-SwitchActuator (`SWA_Relation`).
- **Offen: Startet ein `Assign` eine Berechnung?** OFM-SwitchActuator sagt nein, die Messung für den Generator in der ETS6 sagt ja.
  - Folge: Nicht darauf verlassen, im eigenen Fall testen.
- **Wirft eine `ParameterCalculation` eine Exception, nimmt die ETS die auslösende Änderung zurück**, ohne Meldung für den Anwender.
  - Folge: Berechnungen dürfen nicht werfen, auch nicht, um etwas zu verhindern.
  - Beleg: Test ETS6 (2026-12-28).
- **Der `AliasName` muss auf der linken und rechten Seite einer Berechnung verschieden sein**, auch bei demselben Parameter. Sonst schlägt das
  Signieren fehl.
  - Beleg: Beim Bau eines Prototyps aufgetreten (2026-12-28).
- **Unsichtbare Parameter mit Gerätespeicher bekommen beim Download den Standardwert.**
  - Folge: Braucht die Firmware den Wert, muss der Parameter aktiv sein.
  - Beleg: Ungeprüft, aus den DLLs der ETS gelesen (Dokumentation des Generators).

## Skripte

- **Die ETS nutzt JScript 5.8, also ECMAScript 3.** Es gibt kein `let`, `const`, keine Pfeilfunktionen, kein `JSON` und kein `Array.indexOf`. Ein
  zentrales Skript geht ab ETS 5.6.
  - Folge: Auch keine Microsoft-Erweiterungen verwenden, spätere ETS-Versionen können eine andere Engine haben.
  - Beleg: Hilfe, Kommentar in OFM-BleObserver.
- **Zahlen als Zahl setzen, nicht als Text.** In einem Text erwartet die ETS das Dezimaltrennzeichen ihrer Sprache. Zahlen, Auswahllisten, Zeiten und
  Farben sind `Number`, Texte und IP-Adressen `String`, ein Datum ist ein `String` im Format `yyyy-mm-dd`.
  - Folge: Am besten nach `typeof param.value` entscheiden. Texte, Kommazahlen und Farben lassen sich so setzen.
  - Beleg: Hilfe, Test ETS6 mit Text, Kommazahl und Farbe (2026-12-29).
- **Ein Skript kann auch inaktive Parameter setzen**, z. B. die eines abgeschalteten Moduls. Die Werte gelten, sobald man sie einschaltet.
  - Beleg: Test ETS6 (2026-12-28).
- **Ohne `EventHandlerOnline` am Knopf gibt es kein `online` und kein `progress`.**
  - Folge: In gemeinsamen Funktionen vorher prüfen. Einen Abbruch sieht der Anwender dann nur, wenn das Skript ihn z. B. in einen Parameter schreibt.
  - Beleg: Hilfe, Test ETS6 (2026-12-28).
- **Wirft ein Knopf ohne Online-Zugriff eine Exception, nimmt die ETS alle Änderungen dieses Laufs zurück**, auch eine Meldung, die das Skript in einen Parameter schrieb.
  - Folge: Soll die Meldung stehen bleiben, die Exception abfangen und die alten Werte selbst zurückschreiben.
  - Beleg: Test ETS6 (2026-12-28).
- **Ein Knopf ohne Online-Zugriff ist ein einziger Undo-Schritt, ein Online-Knopf nicht.** Für ihn gibt es `device.withUndo(text, function)`, aber
  erst ab ETS 6.1.1.
  - Beleg: Hilfe, `withUndo` auch Test ETS6 (2026-12-29).
- **Während einer Online-Aktion sperrt die ETS6 das Gerät**, auch noch nach `online.disconnect()` und mit `withUndo`. Parameter lassen sich setzen. Fällt
  dadurch ein KO mit Gruppenadresse weg, kommt keine Rückfrage, und das Skript bekommt einen Fehler („The operation 'Unlink ...“).
  - Folge: Ein Online-Knopf darf nichts ändern, was KOs ausblendet. Besser zwei Knöpfe: der eine liest, der andere übernimmt ohne Online-Zugriff.
  - Beleg: Test ETS6 (2026-12-29), im Protokoll: „Ein oder mehrere Geräte sind zur Bearbeitung gesperrt“.
- **Antworten von `invokeFunctionProperty` können Byte-Arrays aus .NET sein.**
  - Folge: Nur `length` und `[]` verwenden.
  - Beleg: Kommentar in `Hardware.script.js` (OGM-Common).
- **`Log.error(text)` schreibt in das Protokoll der ETS**, bei der ETS6 `%LOCALAPPDATA%\KNX\ETS6\Log\ETS6.log`.
  - Folge: Gut für lange Fehlertexte, die in der Oberfläche abgeschnitten werden. Dort stehen auch Gründe, die die ETS sonst nicht zeigt.
  - Beleg: Hilfe, Test ETS6 (2026-12-29).

## Gruppenadressen

- **Blendet eine Änderung ein KO aus, trennt die ETS dessen Gruppenadressen.** Die ETS6 fragt vorher nach, die ETS5 nicht.
  - Folge: Den Anwender in der Hilfe darauf hinweisen.
  - Beleg: Test ETS5 und ETS6 (2026-12-28, 2026-12-29).
- **Antwortet man in der ETS6 mit „Nein“, bekommt das Skript eine Exception** mit `AbortActivityCalculationException` im Text.
  - Folge: Das Skript kann sie abfangen, alles zurücksetzen und einen Abbruch melden. Die Gruppenadresse bleibt verbunden.
  - Beleg: Test ETS6 (2026-12-28, 2026-12-29).

## Update der Applikation

- **Die ETS ordnet alte Werte über die Nummer hinter `_R-` zu.** Sie übernimmt den alten Wert, wenn er zum neuen Typ und in dessen Grenzen passt. Sonst
  gilt der Default. Ob der Parameter gerade aktiv ist, spielt keine Rolle.
  - Folge: Diese Nummern nach der Auslieferung nicht ändern und nicht für andere Parameter wiederverwenden.
  - Beleg: Team. Dass Werte ein Update überstehen: Test ETS6 (2026-12-28, 2026-12-29).

Mehr zum Ablauf steht in [Update-ETS-Application.md](Update-ETS-Application.md).

## knxprod und Signatur

- **Dateinamen können die Signatur ungültig machen.** Die Signatur hängt von der Reihenfolge der Dateien ab, und die ETS sortiert manche Zeichen
  anders als .NET auf dem Build-Rechner. Beim Import heißt es dann „Projektdatei hat keine gültige Signatur“, obwohl der Bau ohne Fehler durchlief.
  - Folge: In Namen von Baggages nur A-Z, a-z, 0-9, `_`, Punkt und Leerzeichen verwenden. Zwei Namen dürfen sich nicht zuerst bei `_` gegen Punkt
    oder Ordner unterscheiden (`Help.zip` neben `Help_x.zip`). Der OpenKNXproducer prüft das ab 4.6.1.
    Prüfen kann man eine knxprod mit `CheckDirectorySignature` aus der `Knx.Ets.XmlSigning.dll` der ETS5, aber nur unter Windows PowerShell 5.1 (.NET Framework).
  - Beleg: Test ETS6 (2026-12-29), dazu Testsignaturen mit der Prüfung der ETS5.
- **Alle Applikationen eines Herstellers teilen sich in der ETS die Baggages.**
  - Folge: Gleicher Pfad und Name muss gleicher Inhalt sein. Der Producer legt sie deshalb in einen Ordner je Applikation.
  - Beleg: Team.
- **In der Applikationsversion darf die Zahl nach dem Punkt höchstens 15 sein.** Nach 0.15 kommt 1.0. Die Version ist eine einzige Zahl, die
  oberen Stellen sind `Zahl / 16`, die unteren `Zahl % 16`.
  - Beleg: So rechnet auch der OpenKNXproducer.

## Quellen

- **Hilfe des KNX Manufacturer Tool:** `knxprod-support/KnxManufacturerTool_6.3.0.chm` im Repository Organization. Die Skript-API (`device`, `online`,
  `progress`, `Log`) steht unter Reference > Scripting support. Entpacken: `hh.exe -decompile <ziel> <chm>`.
- **Schema:** `knxprod-support/knx_project_20` im selben Repository.
