# **Hardwarekonfiguration für OpenKNX-Geräte**

> **Status:** Die Hardware-Seite in OGM-Common samt „Vom Gerät lesen“, der OpenKNXproducer, der Build je Eintrag und die Antwort der Firmware sind
> umgesetzt (Schritte 1 bis 4 im [Vorgehen](#vorgehen)). Die Umstellung der OAMs und der Agent folgen. Die Hardware-Seite ist in ETS5
> und ETS6 getestet, das Lesen mit einem REG1-Base. Rückmeldungen von Testern können einzelne Punkte noch ändern.

Kurze Begriffe: *OAM* ist eine OpenKNX-Applikation, *HW-Werte* sind Parameter, die von der Hardware abhängen (z. B. die Zahl der Relais),
*Device-Registry* sind die Gerätedateien in `OGM-HardwareConfig/devices`.

## Ausgangslage

Eine OpenKNX-Applikation (OAM) läuft auf verschiedener Hardware, OAM-Shelly z. B. auf 28 Shellys. Die ETS zeigt heute die Obermenge aller
Parameter. Künftig wählt man die Hardware in der ETS aus oder liest sie vom Gerät, danach erscheinen nur noch passende Parameter. Das
Verfahren ist für alle OAMs gleich. Ein Agent hilft den anderen Projektmitgliedern bei der Umstellung.

## Ziele und Grenzen

- Je Gerät lässt sich jeder Parameter setzen und jedes Modul ausblenden.
- Eine ausgewählte Hardware bleibt bei Firmware- und Applikations-Updates erhalten.
- Ohne Auswahl („Alles“) gelten die Defaults aus dem XML, also das heutige Verhalten.
- Ein OAM ohne Build-JSON ändert sich nicht.
- Nicht vorgesehen: Pin-Auswahl, GPIO-Konfliktprüfung, QR-Code (stattdessen eine kopierbare URL), HW-Werte aus der Firmware lesen (über 255 Byte, zu viele Roundtrips).

## Überblick

```
src/Shelly.build.json (pflegt der Entwickler)          Device-Registry (Name, Nummer)
        |                                                        |
        +--> OpenKNXproducer: prüft, setzt Daten in die Vorlagen aus OGM-Common ein --> knxprod
        |                     schreibt src/Shelly.build.proposal.json (Vorschlag)
        +--> Build-Hardware.ps1: baut die Firmware je Eintrag
        +--> prepare.py:         gibt der Firmware die Prüfzahl ihres "info" mit --> Antwort auf "Vom Gerät lesen"
```

## Das JSON

Eine Datei je OAM für alle Build-Arten: `src/<OAM>.build.json`, z. B. `Shelly.build.json`. `<OAM>` ist der `sourceName` aus
`OpenKNX-Build-Settings.ps1`, also der Name der Haupt-XML ohne Build-Art.

- Der Producer findet die Datei neben der Haupt-XML über den Namen. Zu `Shelly.xml` und `Shelly-Release.xml` gehört
  `Shelly.build.json`. Eine Zeile im XML ist nicht nötig. Gibt es die Datei nicht, ändert sich an der knxprod nichts.
- Ohne die Datei braucht der Producer den OAM-Namen nur für den Vorschlag: Es ist der kürzeste Namensanfang (an `-` getrennt), zu dem es eine XML gibt.
  Gibt es keine, entfällt ein letzter Teil `Dev`, `Release` oder `Beta`.
- `prepare.py` sucht `src/*.build.json`. Mehr als eine Datei ist ein Fehler.

```json
{
  "$schema": "../lib/OGM-Common/scripts/setup/build.schema.json",
  "OpenKnxContentType": "OpenKNX/ApplicationBuild",
  "OpenKnxFormatVersion": "v1.0.0",
  "devices": [
    {
      "id": "SHELLY-PLUS-1",
      "text": "1 Relais (potentialfrei), 1 Schalteingang, keine Leistungsmessung.",
      "build": { "pioEnv": "release_SHELLY_PLUS_1", "featureSet": "esp32-ip" },
      "hwConfig": {
        "SWA_VisibleChannels": 1,
        "SWA_HardwareVariantHasTemperature": true,
        "SWA_HardwareVariantCanMeasure": false,
        "SWA_HardwareVariantHasFrontControls": false,
        "SWA_HardwareVariantHasPowerLossDetection": false,
        "BI_VisibleChannels": 1,
        "SHC_VisibleChannels": 0,
        "PWR_VisibleChannels": 1,
        "PWR_HardwareHasFrequency": false,
        "PWR_HardwareHasPowerFactor": false,
        "SLED_VisibleChannels": 1,
        "BLE_VisibleChannels": 10,
        "BASE_ModuleEnabled_SWA": true,
        "BASE_ModuleEnabled_BI": true,
        "BASE_ModuleEnabled_BLE": true,
        "BASE_ModuleEnabled_SHC": false,
        "BASE_ModuleEnabled_PWR": false,
        "BASE_ModuleEnabled_SLED": false,
        "BASE_ModuleEnabled_LED": false
      }
    },
    {
      "id": "SHELLY-2PM-GEN3",
      "image": "Baggages/Hardware/SHELLY-2PM-GEN3.png",
      "text": "2 Relais oder 1 Rollladen, 2 Schalteingänge, Leistungsmessung je Relais (ADE7953).",
      "url": "https://device.openknx.de/SHELLY-2PM-GEN3",
      "build": { "pioEnv": "release_SHELLY_2PM_GEN3", "featureSet": "esp32-ip" },
      "hwConfig": {
        "SWA_VisibleChannels": 2,
        "SWA_HardwareVariantHasTemperature": true,
        "SWA_HardwareVariantCanMeasure": true,
        "SWA_HardwareVariantHasFrontControls": false,
        "SWA_HardwareVariantHasPowerLossDetection": false,
        "BI_VisibleChannels": 2,
        "SHC_VisibleChannels": 1,
        "PWR_VisibleChannels": 2,
        "PWR_HardwareHasFrequency": true,
        "PWR_HardwareHasPowerFactor": true,
        "SLED_VisibleChannels": 1,
        "BLE_VisibleChannels": 10,
        "BASE_ModuleEnabled_SWA": true,
        "BASE_ModuleEnabled_BI": true,
        "BASE_ModuleEnabled_BLE": true,
        "BASE_ModuleEnabled_SHC": true,
        "BASE_ModuleEnabled_PWR": true,
        "BASE_ModuleEnabled_SLED": false,
        "BASE_ModuleEnabled_LED": false
      }
    },
    {
      "id": "SHELLY-I4-GEN3",
      "text": "4 Schalteingänge, kein Relais.",
      "build": { "pioEnv": "release_SHELLY_I4_GEN3", "featureSet": "esp32-ip" },
      "hwConfig": {
        "SWA_VisibleChannels": 1,
        "SWA_HardwareVariantHasTemperature": false,
        "SWA_HardwareVariantCanMeasure": false,
        "SWA_HardwareVariantHasFrontControls": false,
        "SWA_HardwareVariantHasPowerLossDetection": false,
        "BI_VisibleChannels": 4,
        "SHC_VisibleChannels": 0,
        "PWR_VisibleChannels": 1,
        "PWR_HardwareHasFrequency": false,
        "PWR_HardwareHasPowerFactor": false,
        "SLED_VisibleChannels": 1,
        "BLE_VisibleChannels": 10,
        "BASE_ModuleEnabled_SWA": false,
        "BASE_ModuleEnabled_BI": true,
        "BASE_ModuleEnabled_BLE": true,
        "BASE_ModuleEnabled_SHC": false,
        "BASE_ModuleEnabled_PWR": false,
        "BASE_ModuleEnabled_SLED": false,
        "BASE_ModuleEnabled_LED": false
      }
    }
  ]
}
```

Sonderfälle: mehrere Firmwares für ein Gerät, Angabe nur mit Nummer, nicht registriertes Gerät. `hwConfig` ist hier weggelassen.

```json
{ "id": "REG1-LAN-SEN-Multi", "info": "WIFI",
  "build": { "pioEnv": "release_DEVICE_REG1_WIFI_SEN_MULTI", "featureSet": "esp32-ip", "onlyFor": ["Beta", "Testers"], "debugFor": "Beta" } }

{ "no": "0x2511", "build": { "pioEnv": "release_SHELLY_PLUG_S_GEN3", "featureSet": "esp32-ip" } }

{ "id": "MEIN-GERAET", "name": "Mein privates Gerät", "no": "0xF001",
  "build": { "pioEnv": "release_MEIN_GERAET", "featureSet": "rp2040-tp" },
  "nowarn": [ { "id": 15 }, { "id": 16, "regex": "LOG_SomeParameter" } ],
  "removed": { "SWA_OldParameter": 3 } }
```

| Feld | Bedeutung |
|---|---|
| `id`, `no` | `DEVICE_ID` und `DEVICE_NO`, eines von beiden genügt. Der Producer sucht das Gerät damit in `OGM-HardwareConfig/devices/`. Stehen beide da, müssen sie zusammenpassen |
| `info` | Nur bei mehreren Firmwares für ein Gerät, Zeichen `A-Z a-z 0-9 -`. Erscheint im Dropdown als „… (WIFI)“, `Build-Hardware.ps1` macht daraus `[auto]_WIFI` |
| `name` | Nur für Geräte, die nicht in der Registry stehen, höchstens 100 Zeichen. Sie brauchen `id`, `no` und `name`. Steht das Gerät in der Registry, gilt deren Name |
| `image` | Optional, Pfad relativ zum JSON, PNG oder JPEG, höchstens 500 px breit, empfohlen etwa 270 x 170 px mit transparentem Hintergrund |
| `text` | Optional, Infotext für zwei Textelemente zu je 255 Zeichen. Der Producer teilt ihn an einem Zeilenumbruch oder Leerzeichen. Leerzeichen und Zeilenumbrüche an der Teilung und am Ende entfallen |
| `url` | Optional, Link zu weiteren Informationen, höchstens 255 Zeichen. Ersetzt den QR-Code |
| `build` | Pflicht. Parameter von `Build-Step.ps1`, die [`Build-Hardware.ps1`](Build-and-release-environment.md#build-hardwareps1) weitergibt: `pioEnv`, `featureSet`, optional `firmwareName` (sonst `[auto]`), `productName`, `fixedName` |
| `build.onlyFor` | Optional: nur für diese Build-Arten bauen, einzeln oder als Array. Namen wie beim Aufruf des Build-Skripts, z. B. `Beta`, `Release`, `Big`, `Testers`. Groß- und Kleinschreibung spielt keine Rolle. Fehlt das Feld, gilt der Eintrag für alle. Die `hwConfig` prüft der Producer nur beim Lauf für diese Build-Arten: Einen Fehler in einem Eintrag für `Big` meldet erst der Lauf für `Big` |
| `build.debugFor` | Optional: für diese Build-Arten als Debug-Build, einzeln oder als Array (braucht OAM-RaumController) |
| `hwConfig` | Parameter mit Namen und Wert, siehe [Werte](#werte). Was fehlt, bekommt den Default |
| `removed` | Entfallene Parameter mit letztem Wert. Für die ETS und den Build zählt der Abschnitt nicht. Gibt es einen Parameter wieder, kommt er im Vorschlag mit dem alten Wert zurück nach `hwConfig` |
| `nowarn` | Unterdrückt Warnungen nur für dieses Gerät, `regex` ist optional. Eine Warnung zu einem Parameter oder Modul, das mehrere Geräte nutzen, erscheint nur einmal und verschwindet erst, wenn alle diese Geräte sie unterdrücken. `op:nowarn` im XML gilt für alle Geräte. Fehler lassen sich nicht unterdrücken |

Regeln:

- Felder, die es auch in der Device-Registry gibt, heißen gleich (`id`, `name`, `no`, dazu die drei Kopfzeilen).
- Unbekannte Felder sind ein Fehler, sonst bliebe ein Tippfehler wie `hwConfg` unbemerkt.
- Ein Eintrag ist durch das Gerät und `info` eindeutig. Nicht mehr unterstützte Geräte löscht der Entwickler einfach.
- Ein Gerät ohne `onlyFor` steht in den Applikationen aller Build-Arten. Seine Werte müssen deshalb in allen gültig sein, z. B. muss die Zahl der
  Kanäle in jeder davon reichen. Verschiedene Werte je Build-Art sind für denselben Eintrag nicht möglich.
- Der Text im Dropdown (Name und `info`) muss innerhalb einer Build-Art eindeutig sein.
- „Alles“ steht nicht im JSON. Wer es ändern will, ändert die Defaults im XML.
- Hat ein Gerät ein Modul nicht, wird das Modul abgeschaltet. Eine Kanalzahl 0 erlauben die meisten Module nicht (Minimum 1).
- Werte abgeschalteter Module werden genauso ausgewertet und gesetzt, denn der Anwender kann das Modul trotzdem einschalten.
- Modul-Kästchen stehen nur für hardwareabhängige Module im JSON. Andere wie LOG oder MTR fasst das Skript nicht an, sonst schaltete der
  Knopf Module wieder ein, die der Anwender abgeschaltet hat.
- Hardwareabhängig ist ein Modul, wenn sein `<Channel>` in der `*.share.xml` mit `op:hardwareDefault="true"` markiert ist. Das Kästchen
  entsteht erst im Producer, der `<Channel>` ist aber fester Teil des Moduls, und genau ihn blendet das Kästchen aus. So entscheidet wie bei
  den Parametern der Modulentwickler. Für Sonderfälle trägt der Entwickler des OAM ein Kästchen von Hand in die `hwConfig` ein.

### Werte

In der `hwConfig` ist jeder ETS-Parameter der Applikation möglich, der einen Wert hat, `TypePicture` also nicht.

| Art | Schreibweise |
|---|---|
| Zahl, Auswahl, Zeit | Ganze Zahl, bei einer Auswahl der `Value` |
| Ja/Nein | `true` oder `false`. Das sind alle Parameter mit 1 Bit (`PT-CheckBox`, `PT-OnOffYesNo`), auch 0 und 1 sind erlaubt |
| Kommazahl | `52.52` |
| Farbe | `"#FF8000"` |
| Text, IP-Adresse, Datum | Text. Ein Datum und ein `Pattern` prüft erst die ETS |

- **Mehrere `ParameterRef`:** Der Name bekommt wie bei ConfigTransfer die Endung `:n`, z. B. `MOD_TwoRefs:2`. Ohne Endung ist es ein Fehler.
  Markiert ein Modul einen solchen Parameter mit `op:hardwareDefault`, ist das ebenfalls ein Fehler, sobald das OAM ein Build-JSON hat. Beheben
  kann ihn nur der Modulentwickler.
- **Tippfehler im Prefix:** Er ergibt nur Warnung 17, denn der Producer hält ihn für ein fehlendes Modul (P17). Der Wert fehlt dann in der ETS.

## Verhalten in der ETS

Die Seite liegt in OGM-Common:

```
Gerät auswählen
1.  Gerät bestimmen              [         Vom Gerät lesen          ]
    oder selbst auswählen        [ Shelly 2PM Gen3                v ]
2.  Hardware-Werte setzen        [    Hardware-Werte übernehmen     ]
    Letztes Ergebnis             Shelly 2PM Gen3 übernommen, 11 Werte geändert.

Aktuelles Gerät
Shelly 2PM Gen3
2 Relais oder 1 Rollladen, 2 Schalteingänge, ...
                      [Bild, zentriert]
Weitere Informationen            [ https://device.openknx.de/SHELLY-2PM-GEN3 ]      <- nur mit url, nicht änderbar, aber kopierbar
```

- **Zwei Schritte:** Erst das Gerät bestimmen, durch Lesen oder von Hand, dann die Werte übernehmen. Nur der zweite Schritt ändert HW-Werte.
- **Aktuelles Gerät:** Name, Text, Bild und URL erscheinen erst, wenn die Werte übernommen sind. Bis dahin stehen dort der Hinweis „noch nicht
  übernommen“ und ein Bild mit einem Fragezeichen, damit die Seite nicht springt. Dieses Bild erscheint auch bei „Alles“. Name und Text stehen über
  dem Bild, der Name ist immer da.
- **Bild:** Es steht zentriert auf ganzer Breite. Die ETS skaliert Bilder nicht, sie schneidet sie an der Spaltenbreite ab. Gut passen etwa
  270 x 170 px.
- **Tabelle:** Die ETS zeichnet Knöpfe mit einem Rand, das Dropdown nicht. Es steht deshalb in einer inneren Tabelle mit 1 % Abstand links und
  rechts. „Letztes Ergebnis“ steht unter der Tabelle, weil die ETS Texte in einer Zelle nicht umbricht.
- **URL:** Aus einem `ParameterSeparator` oder einem Parameter mit `Access="Read"` kann man in der ETS nicht kopieren. Jedes Gerät mit `url`
  hat deshalb ein eigenes, änderbares Feld mit der URL als Default. Das Dropdown blendet das passende ein. Eine `ParameterCalculation` je Feld
  setzt Änderungen sofort zurück: Das Feld ist ihr Eingang und Ausgang, die URL steht in `LRTransformationParameters`. Der `AliasName` muss
  auf beiden Seiten verschieden sein, sonst schlägt das Signieren fehl. Darunter steht, dass man die URL nur kopieren kann.

- **Dropdown:** „Alles“ (Wert 0, Default), dann die Geräte, für die der aktuelle Build Firmware baut (`onlyFor`). Fehlt der gewählte
  Wert nach einem Update, fällt die ETS auf „Alles“ zurück.
- **Übernehmen:** setzt die Werte ohne Gerät, bei „Alles“ die Defaults.
- **Vom Gerät lesen:** fragt das Gerät mit der [Abfrage `158/4`](#firmware-und-build) nach `DEVICE_NO` und der Prüfzahl von `info` und stellt das
  Dropdown um. Die Werte übernimmt es nicht. Das Gerät braucht dafür nur die physikalische Adresse, die im Projekt eingetragen ist, und eine Firmware,
  die die Abfrage kennt. Es muss nicht mit dieser Applikation programmiert sein. In diesen Fällen kommt eine Meldung, und nichts ändert sich:
  - Das Gerät antwortet nicht oder ungültig, z. B. weil es nicht verbunden oder die Firmware zu alt ist.
  - Die Firmware hat keine `DEVICE_NO`.
  - Die Nummer steht nicht im Dropdown. Die Meldung nennt sie, z. B. `0x0400`, und empfiehlt, die Hardware von Hand auszuwählen, im Zweifel „Alles“.
    Das Skript wählt „Alles“ nicht selbst: Es könnte das falsche Gerät geantwortet haben, oder die bisherige Auswahl passt bis auf die Variante.
  - Die Nummer steht im Dropdown, aber nicht mit diesem `info`. Die Meldung sagt, dass diese Firmware-Variante fehlt, und empfiehlt dasselbe.

  Warum es nicht gleich übernimmt: Die ETS6 sperrt das Gerät bis zum Ende der Online-Aktion, auch wenn die Verbindung schon getrennt ist. Parameter
  lassen sich dann schreiben. Fällt dadurch aber ein KO mit Gruppenadresse weg, fragt die ETS nicht nach, und das Trennen schlägt fehl.
- **Letztes Ergebnis:** Ohne Verbindung zum Gerät gibt es keinen Fortschrittsdialog, ein Abbruch wäre sonst nicht zu sehen. Den ganzen Text eines
  Fehlers schreibt das Skript in das Protokoll der ETS (`Log.error`, `%LOCALAPPDATA%\KNX\ETS6\Log\ETS6.log`), in der Zeile kann er abgeschnitten sein.
- **Build-Art:** Sie kommt aus dem Namen der Haupt-XML, beim Producer wie beim Build-Skript: `Shelly.xml` = `Beta`,
  `Shelly-Release.xml` = `Release`, `PMmodul-Big.xml` = `Big`. Der Name gilt wörtlich: Einen Eintrag nur für `Logikmodul-IP.xml` erreicht man mit
  `"onlyFor": "IP"`. Eine neue Option für den Aufruf ist nicht nötig. Der Producer nennt bei jedem Lauf die Build-Art und die Zahl der Geräte, denn
  ein Tippfehler in `onlyFor` ist kein Fehler, das Gerät fehlt dann nur im Dropdown.
- **Hinweis:** Je Gerät gibt es eine Prüfzahl über seine `hwConfig` („Alles“ = 0). Der unsichtbare Parameter „HW-Stand“ merkt sich die zuletzt
  übernommene. Weichen beide ab, erscheint der Hinweis: nach einem Update mit geänderten Werten und wenn nur das Dropdown umgestellt wurde, auch auf „Alles“.
  Haben zwei Geräte dieselben Werte, erscheint beim Wechsel zwischen ihnen kein Hinweis, denn es gibt nichts zu übernehmen. „Übernommene Hardware“
  nennt dann das vorige Gerät, bis man den Knopf drückt.
- Sichtbare HW-Werte darf der Anwender ändern. Passt die Auswahl nicht zum programmierten Gerät, passiert nichts.
- Der Abschnitt „Abgleich mit dem Gerät“ auf der Seite „Module“ (zwei Knöpfe) wird abgelöst, zwei Wege sind nicht sinnvoll. Ein OAM mit
  Build-JSON schaltet ihn mit `%BASE_ShowSyncModulesButton%` = 0 ab. Die Modul-Kästchen selbst bleiben. Sind alle OAMs umgestellt, die ihn
  nutzen (LogicModule, RaumController, SensorModule, SensorModuleExtension), entfällt er in Common samt Abfrage `158/2`.
- Blendet ein Wechsel KOs aus, trennt die ETS deren Gruppenadressen. Die ETS6 fragt vorher nach, die ETS5 nicht. Das ist so akzeptiert, die
  ETS5 wird nicht mehr lange produktiv sein. Eigenes bauen wir dafür nicht.

**Was ein Applikations-Update übersteht:** Die ETS vergleicht nur die Nummer hinter `_R-`. Ist sie gleich, übernimmt sie den alten Wert, wenn er
zuweisungskompatibel ist und in die Grenzen des neuen Typs passt. Sonst gilt der Default. Ob der Parameter aktiv ist, spielt keine Rolle.
Werte abgeschalteter Module bleiben also erhalten.

**Parameter** in Common, alle ohne Gerätespeicher, mit fester ID, festem Typ und festen Grenzen. Sie stehen auf der Hardware-Seite:

| Parameter | Inhalt |
|---|---|
| Dropdown | `DEVICE_NO` in Bit 0–15, darüber eine 15-Bit-Prüfzahl aus `info` (ohne `info` 0). Der Wert hängt nicht von der Reihenfolge im JSON ab. `op:configTransfer="never"` |
| HW-Stand | 31-Bit-Prüfzahl der übernommenen Werte, ohne die Werte fehlender Module, Default 0, `Access="None"` |
| Übernommene Hardware | Dropdown-Wert der übernommenen Werte, Default 0, `Access="None"` |

Beide Prüfzahlen sind FNV-1a mit 32 Bit über UTF-8, davon die unteren 15 oder 31 Bit. Aus 0 wird 1. Der HW-Stand rechnet über eine Zeile
`Name=Wert` je Parameter, nach Namen sortiert. Die Reihenfolge im JSON spielt also keine Rolle.

**Ablauf des Skripts** beim Übernehmen:

1. Zielwerte bestimmen: Defaults aller HW-Parameter, darüber die Werte des Geräts. So bleiben beim Wechsel keine alten Werte stehen.
   HW-Parameter sind alle, die in irgendeiner `hwConfig` stehen oder mit `op:hardwareDefault` markiert sind. Bei Einträgen anderer Build-Arten
   zählen nur Parameter, die es in dieser Applikation gibt, die im `Dynamic` eingebunden sind und deren Wert hier gültig ist.
2. Alte Werte merken.
3. Alle Zielwerte samt Modul-Kästchen in einem Durchgang setzen, jeden Parameter höchstens einmal und nur, wenn er sich ändert. Module
   werden nicht vorübergehend eingeschaltet, das könnte Seiteneffekte in der ETS auslösen. JavaScript kann auch inaktive Parameter
   beschreiben (im Prototyp geprüft).
4. HW-Stand und „Übernommene Hardware“ setzen.
5. Bei einer Exception alte Werte und Dropdown zurückschreiben und den Abbruch melden, ohne den Fehler weiterzuwerfen. Wirft das Skript
   weiter, nimmt die ETS alles zurück, auch das Zurücksetzen des Dropdowns. Scheitert das Zurückschreiben, wirft es weiter. Dann bleibt das
   Dropdown auf dem neuen Wert, und der Hinweis erscheint. Nach einem Abbruch geht das Dropdown auf das zuletzt
   übernommene Gerät zurück, denn die neue Auswahl wurde nicht übernommen. Hat ein Update dieses Gerät entfernt, steht es auf „Alles“.
   Das „Nein“ des Anwenders erkennt das Skript am Namen `AbortActivityCalculationException` in der Fehlermeldung und meldet nur
   „Abgebrochen, es wurde nichts geändert.“ Bei allen anderen Fehlern nennt es den Grund.

## Firmware und Build

**Abfrage:** Die ETS liest die Hardware mit der FunctionProperty `158/4`. `158/2` und `158/3` sind in OGM-Common belegt, `158/10` nutzt OAM-NeoPixel.
Die Abfrage beantwortet `Common.cpp`, kein Modul muss etwas tun:

| Byte | Inhalt |
|---|---|
| 0 | Status, 0 = in Ordnung |
| 1 | Formatversion 1. Neue Versionen hängen Bytes nur hinten an |
| 2, 3 | `DEVICE_NO`, höherwertiges Byte zuerst |
| 4, 5 | Prüfzahl von `info`, höherwertiges Byte zuerst, ohne `info` 0 |

Definiert `hardware.h` keine `DEVICE_NO`, besteht die Antwort nur aus dem Status 1. Beide Nummern zusammen ergeben genau den Wert des
Dropdowns (`DEVICE_NO` + Prüfzahl × 65536), das Skript muss also nichts umrechnen.

**Prüfzahl statt Text:** Die Antwort enthält nicht `info` selbst, sondern seine Prüfzahl. Über ältere KNX-Schnittstellen passen nur 12 Byte in die
Antwort, für `info` blieben davon 8 Zeichen. Die Prüfzahl hat immer 2 Byte, und `info` braucht keine Längengrenze. Der Nachteil: Fehlt genau diese
Variante im Dropdown, kann die ETS sie nicht beim Namen nennen. Die Prüfzahl ist dieselbe wie im Producer: FNV-1a mit 32 Bit über UTF-8, davon die
unteren 15 Bit, aus 0 wird 1. Für `WIFI` ist das 30408.

**Übergabe an die Firmware:** `prepare.py` sucht den Eintrag zum PlatformIO-Env, zuerst mit dem genauen Namen, sonst ohne `release_` bzw.
`develop_`. Hat er ein `info`, bekommt die Bibliothek OGM-Common dessen Prüfzahl als Define `OPENKNX_HARDWARE_INFO`. Ein erzeugter Header wird dafür
nicht verwendet: Er läge für alle Envs in `include/`, und zwei gleichzeitige Builds könnten sich das falsche `info` unterschieben. Das Define gilt
nur für diese Bibliothek, so wird bei geändertem `info` auch nur sie neu gebaut.

- Ein Env ohne Eintrag ist kein Fehler, `info` bleibt leer. So lassen sich Entwickler-Envs weiter bauen.
- Der Build bricht ab, wenn das JSON nicht lesbar ist, es mehrere `*.build.json` gibt, mehrere Einträge zum Env verschiedene `info` haben oder
  OGM-Common nicht unter den Bibliotheken ist, obwohl `info` übergeben werden muss.
- `prepare.py` schreibt `info` zusätzlich in `.pio/build/<env>/openknx-build.json`.

**Vergleich nach dem Build:** [`Build-Hardware.ps1`](Build-and-release-environment.md#build-hardwareps1) vergleicht `DEVICE_ID`, `DEVICE_NO` und `info`
aus dieser Datei mit dem Eintrag. Passt die Firmware nicht zum JSON, bricht der Build nach diesem Gerät ab, sonst fände die ETS das Gerät später nicht.

## Änderungen je Werkzeug

### OGM-Common

- `src/Common.share.xml`: Hardware-Seite, Knöpfe, Parameter, der Bereich „Aktuelles Gerät“ für „Alles“ und je eine Vorlage für Dropdown-Eintrag, Hinweis, Name, Bild, Text und URL. Zwei Attribute
  steuern den Producer: Elemente mit `op:hardwareConfig="true"` gibt es nur mit Build-JSON. `op:hardwarePart` (`image`, `text1`, `text2`, `url`) steht an
  den Teilen einer Vorlage, die bei Geräten ohne diese Angabe entfallen.
- `src/Hardware.script.js`: Funktionen der Knöpfe, die Daten setzt der Producer davor. Test: `node test/Hardware.script.test.js`, mit einem
  `<OAM>.debug.xml` als Argument prüft er auch Daten und Seite dieses OAM.
- `src/Baggages/Help_de_Hardware`: Kontexthilfe der Seite. Sie liegt nicht in `Help_de`, damit sie nur in Applikationen mit Build-JSON landet. Der
  Text steht in `doc/Applikationsbeschreibung-Common.md`, der VSCode-Task „OpenKNX-Producer Documentation“ erzeugt daraus die Datei.
- `src/OpenKNX/Common.cpp` (`processFunctionProperty`): [Abfrage `158/4`](#firmware-und-build).
- `scripts/pio/prepare.py`: gibt der Firmware die Prüfzahl von `info` mit, siehe [Firmware und Build](#firmware-und-build). Test:
  `python test/prepare.test.py`.
- `scripts/setup/reusable/Build-Hardware.ps1`: ruft `Build-Step.ps1` je Eintrag auf (nach `onlyFor`) und vergleicht die Firmware mit dem Eintrag.
  `Build-ReleaseJson.ps1 Check` prüft auch die Namen im Build-JSON. Test: `test/Build-Hardware.test.ps1`.

### OpenKNXproducer

Die Änderungen erscheinen als 4.6.x, OGM-Common fordert dann mindestens 4.6.2.

Der Producer orchestriert und setzt nur Daten ein. Vorbild ist die Modulliste (`ModuleListTemplate` und `mScriptModuleIdPrefix` in
`ExtendedEtsSupport.cs`), für Bilder `ProcessBaggage` in `ProcessInclude.cs`.

| Nr | Punkt |
|---|---|
| P1 | JSON und Registry lesen, Dropdown-Einträge und HW-Werte in XML und JavaScript von Common einsetzen. Eingesetzt werden nur die Einträge der aktuellen Build-Art, und nur bei ihnen prüft er die `hwConfig` (P2 bis P4, P17). Aufbau, Registry, Eindeutigkeit, Bild, Text und URL prüft er bei allen. Fehler, wenn es ein JSON gibt, aber keine Hardware-Seite, weil OGM-Common zu alt ist oder das OAM die Seite nicht einbindet |
| P2 | Fehler, wenn ein Parameter der `hwConfig` oder ein markierter nirgends im `Dynamic` eingebunden ist. Es genügt `ParameterRefRef`, `choose` oder `Assign` |
| P3 | Fehler bei unbekanntem Parameter, ungültigem Wert, doppeltem Gerät + `info`, doppeltem Env, doppelter Nummer, `id` und `no` von verschiedenen Geräten und gleicher Prüfzahl zweier `info`. Fehler auch, wenn zwei Geräte der aktuellen Build-Art denselben Text im Dropdown haben |
| P4 | Warnung 16, wenn ein Parameter nicht mit `op:hardwareDefault` markiert ist. Er ist trotzdem erlaubt. Modul-Kästchen gelten als markiert |
| P5 | Warnung 15, wenn das Gerät nicht in der Registry steht. Fehlt dann `id`, `no` oder `name`, ist es ein Fehler. Gibt es `lib/OGM-HardwareConfig/devices` gar nicht, nennt der Fehler nur den fehlenden Ordner |
| P6 | Modul-Kästchen `BASE_ModuleEnabled_<Prefix>` in der `hwConfig` zulassen. In den Vorschlag kommen die von markierten `<Channel>` und die von Hand eingetragenen |
| P7 | `%N%` in `<OAM>.hardware.txt` auflösen, z. B. `BLE_VisibleChannels=10` |
| P8 | Bei jedem Lauf `<OAM>.build.proposal.json` schreiben: vorhandenes JSON, neue markierte Parameter mit Default (Ja/Nein als `true`/`false`), entfallene nach `removed`. Von Hand ergänzte bleiben. Das gepflegte JSON überschreibt er nie. Der Vorschlag entsteht auch, wenn P3 abbricht. Einträge anderer Build-Arten bleiben darin unverändert, denn deren Parameter kennt diese Applikation nicht. Einen Eintrag nur für `Big` aktualisiert also der Lauf für `Big` |
| P9 | Ohne JSON bleibt die knxprod unverändert, Seite und Vorlagen aus Common entfallen. Den Vorschlag schreibt er trotzdem, wenn `op:minOpenKNXproducerVersion` mindestens 4.6.0 fordert. Er enthält dann einen Mustereintrag mit allen Defaults. OAMs mit neuem Common brauchen in `.gitignore` die Zeile `**/*.build.proposal.json` |
| P10 | `op:hardwareDefault` in README und XSD aufnehmen, auch am `<Channel>` |
| P11 | Ungenutzte Versuche entfernen: `HardwareSupportJson.cs`, `HardwareSupportYaml.cs`, `OutputShortC` |
| P12 | Defaults aller HW-Parameter für „Alles“ in das JavaScript einsetzen |
| P13 | Prüfzahl je Gerät berechnen, `choose` für den Hinweis erzeugen |
| P14 | `nowarn` auswerten, Warnungen laufen über `CheckHelper.WriteWarn` |
| P15 | Bilder in die Baggages packen, gleiche nur einmal. Der Dateiname ist dort eine Prüfzahl des Inhalts, denn alle Applikationen eines Herstellers teilen sich die Baggages. Bildtyp, Parameter und `choose` für Bild und Text sowie Parameter und `ParameterCalculation` für die `url` erzeugen |
| P16 | Fehler, wenn ein genanntes Bild fehlt, weder PNG noch JPEG ist oder der Text nicht in zwei Elemente passt. Warnung 18, wenn ein Bild breiter als 500 px ist, der Producer ändert es nicht |
| P17 | Warnung 17 statt Fehler, wenn einer Applikation ein ganzes Modul aus dem JSON fehlt. Beispiel: `Logikmodul.xml` enthält BUZZ, `Logikmodul-IP.xml` nicht, beide nutzen dasselbe JSON. Werte zu BUZZ sind dort kein Fehler, sie werden übergangen und kommen im Vorschlag nicht nach `removed`. Fehlt nur ein Untermodul, z. B. `LED_SC` bei vorhandenem `LED`, sieht der Producer das nicht und meldet einen unbekannten Parameter |
| P18 | Build-Art und Zahl der eingesetzten Geräte ausgeben: „Hardware page for build kind 'Dev': 1 of 3 devices“. Warnung 19, wenn kein Gerät übrig bleibt, die Seite enthält dann nur „Alles“. Sie gehört zu keinem Gerät, unterdrücken lässt sie sich nur mit `op:nowarn` |

### Module

- `op:hardwareDefault` an den Kanalzahlen von OFM-BinaryInput, OFM-ShutterControllerModule und OFM-StatusLED ergänzen, OFM-LedModule prüfen.
- `op:hardwareDefault` am `<Channel>` von SWA, BI, BLE, SHC, PWR, SLED und LED. `knx-editor.xsd` muss das Attribut dort zulassen.
- Defaults, die heute fest auf 0 stehen: Shelly setzt sie per `Shelly.assign.xml` auf 1. Entfällt die Datei, fehlten in „Alles“ Temperatur,
  Frequenz usw. OFM-PowerSensor nutzt von den lokal vorhandenen OAMs nur Shelly, dort wird der Default von `HardwareHasFrequency` und `HardwareHasPowerFactor` direkt 1.
  OFM-SwitchActuator nutzen auch andere OAMs, dort muss 0 bleiben. Damit nur Shelly 1 bekommt, brauchen `HardwareVariantCanMeasure` und
  `HardwareVariantHasTemperature` je ein `op:config`, wie `%SWA_HasFrontControls%` es heute schon ist.

### OAM-Shelly

- `src/Shelly.build.json` für alle 28 Geräte. Werte aus `include/hardware.h`, `platformio.custom.ini` und den Bedingungen in `src/main.cpp`.
- `src/Shelly.assign.xml` entfällt. Damit „Alles“ gleich bleibt, setzt `src/Shelly.conf.xml` die zwei neuen Werte von SWA auf 1 und
  `%SHC_NumChannelsDefault%` auf 2, `%SWA_NumChannelsDefault%` = 1 entfällt. BI, SLED und PWR haben schon das Maximum als Default.
- `include/hardware.h`: `DEVICE_HW_ID` wird `DEVICE_NO`. Alle Shellys kommen in die Device-Registry (Aufgabe des Entwicklers).
- `scripts/Build-Release.ps1`: `Build-Hardware.ps1` statt der 28 Aufrufe, `Build-Libs.ps1` bleibt. `.gitignore`: `**/*.build.proposal.json`.

### Agent

Er liest Build-Skript, platformio-Dateien und `hardware.h`, erstellt das JSON, passt XML und Build-Skript an, lässt den Producer prüfen und
fragt bei unklaren HW-Werten nach. Als Infotext kann er `description` aus der Registry vorschlagen. Er weist auf Header ohne `DEVICE_NO` hin
(in OGM-HardwareConfig `PiPico.h`, `Xiao.h`, `Gledopto.h`, `QuinLed.h`) und darauf, dass ein geändertes `info` für die ETS ein neues Gerät ist.

## Vorgehen

1. **Anforderungen festlegen:** dieses Dokument und das Schema `OGM-Common/scripts/setup/build.schema.json`.
2. **ETS-Prototyp:** Seite, Skript und Daten für die drei Beispiele von Hand schreiben, ohne Producer und Firmware zu ändern. Klärt die Fragen
   unten, bevor der große Aufwand beginnt. Getestet wird in der ETS von Hand.
3. **Common und Producer:** Vorlagen und P1 bis P18, zuerst Lesen, Prüfen und Vorschlag, dann das Einsetzen, zuletzt Bilder und Texte.
4. **Build und Firmware:** `Build-Hardware.ps1`, `prepare.py`, Abfrage der Geräte-ID.
5. **OAM-Shelly** samt Modulen umstellen. Die Markierung `op:hardwareDefault` an `LOG_Gruendonnerstag` ist nur ein Test und fliegt dabei raus.
6. **Agent** erstellen, sobald OAM-Shelly läuft und getestet ist, neben `OGM-Common/.claude/agents/openknx-channelselect.md`. Erste Probe ist
   OAM-Meter: baut `REG1-LAN-SEN-Multi` für LAN und WLAN und prüft damit auch `info`.

## Fragen an den ETS-Prototyp

Was davon allgemein für die ETS gilt, steht auch in [ETS-Wissen.md](ETS-Wissen.md).

1. Kann das Skript Parameter eines abgeschalteten Moduls setzen, und stimmen die Werte noch, wenn man es später einschaltet?
   **Ja (2026-12-28).** Nach dem Wechsel von 2PM Gen3 auf Plus 1 zeigt die von Hand eingeschaltete Leistungsmessung die Werte des Plus 1.
2. Wenn das Skript KOs mit Gruppenadressen ausblendet und man die Rückfrage verneint: Kommt die Exception im Skript an, und lässt sich das
   Dropdown dann zurücksetzen?
   **Ja (2026-12-28).** Die ETS wirft `Knx.Ets.DynamicData.AbortActivityCalculationException`. Dropdown, Werte und Modul-Kästchen ließen sich
   zurücksetzen, die Gruppenadresse blieb verbunden, und die Rückfrage kam nur einmal.
   Auch einen Fehler im Skript selbst fängt es ab und meldet ihn mit Grund.
   **Bei einem Online-Knopf fragt die ETS6 nicht (2026-12-29).** Dort kommt sofort ein Fehler („The operation 'Unlink ...“). Das Zurücksetzen klappt
   auch dann. Der Grund steht im Protokoll der ETS: „Ein oder mehrere Geräte sind zur Bearbeitung gesperrt.“ Weder das Trennen der Verbindung
   vorher noch `device.withUndo` ändern daran etwas. „Vom Gerät lesen“ stellt deshalb nur das Dropdown um.
   **Die ETS5 fragt nicht**, sie entfernt die Gruppenadresse ohne Rückfrage. Das ist so akzeptiert.
3. Läuft `SWA_Relation` (OFM-SwitchActuator) noch, wenn das Skript `SWA_VisibleChannels` setzt?
   **Ja (2026-12-28).** Nach dem Wechsel von 2PM Gen3 auf Plus 1 und zurück ist die Kopplung von Relais 2 mit Relais 1 wieder da.
4. Skaliert die ETS ein Bild mit 500 x 500 px (ETS5 und ETS6)?
   **Nein (2026-12-28).** In einer Tabelle mit 35 % Breite für das Bild war es nach etwa 180 px abgeschnitten. Es steht deshalb auf ganzer
   Breite, dort ist es in ETS5 und ETS6 ganz sichtbar.
5. Lässt sich die URL aus einem Parameter kopieren?
   **Mit `Access="Read"` nicht (ETS6, 2026-12-28).** Aus einem änderbaren Feld geht es, auch bei langen URLs. Ein eigenes Feld je Gerät setzt sich
   zuverlässig zurück, übersteht „Standardwerte“ und zeigt nach einem Update die neue URL, auch mit gleicher Nummer hinter `_R-`.
   Diese Wege scheiden aus:
   - `ParameterCalculation` mit Exception: schlägt auch beim Wechsel im Dropdown fehl und nimmt ihn zurück, eine Meldung erscheint nicht.
   - Typ mit `Pattern`: umrandet das Feld nur rot und stellt die alte URL nicht wieder her.
   - Nur ein `Assign`: setzt das Feld erst beim nächsten Wechsel im Dropdown zurück.
   - Ein gemeinsames Feld für alle Geräte: zeigt nach einem Wechsel im Dropdown die vorherige URL, bis man es ändert.
   Kopieren, Zurücksetzen und Wechsel im Dropdown klappen auch in der ETS5.
6. Übersteht die Auswahl ein Update der Applikation?
   **Ja (ETS6, 2026-12-28).** Dropdown und Werte sind erhalten geblieben.
7. Zeigt nach einem Update jedes Gerät noch seine eigene URL, wenn ein neuer Eintrag die Nummern der URL-Felder verschiebt?
   **Ja (2026-12-29).** Der Producer nummeriert die Felder nach der Position im JSON. Im Test kam ein Gerät an den Anfang, Plus 1 bekam damit die
   Nummer, die vorher der 2PM Gen3 hatte. Beide Geräte zeigten trotzdem ihre eigene URL. Feste Nummern sind also nicht nötig.
8. Kann das Skript auch Texte, Kommazahlen und Farben setzen?
   **Ja (2026-12-29).** Geprüft mit der Beschreibung eines Binäreingangs, dem Breitengrad und einer RGB-Farbe. Ein zweites Übernehmen ändert 0 Werte.
9. Funktioniert die Seite in zwei Schritten („Vom Gerät lesen“ wählt nur aus)?
   **Ja (ETS5 und ETS6, 2026-12-29).** Geprüft mit einem REG1-Base: lesen, übernehmen, Rückfrage verneinen, unbekannte Firmware-Variante. Auswahl und
   Werte überstehen auch das Update von der vorigen Version (ETS6).

Nebenbei geklärt: `progress` gibt es nur bei Knöpfen mit `EventHandlerOnline`. Ohne Verbindung zum Gerät ist es undefiniert, das gemeinsame
Skript muss das prüfen.

## Prüfung am Ende

- **Producer:** OAM-Shelly ohne JSON vor und nach der Änderung bauen, `Shelly.debug.xml` muss gleich sein. Jeden Fehler und jede Warnung mit
  einem absichtlich falschen JSON auslösen. Zweiter Lauf mit übernommenem Vorschlag ändert nichts mehr.
- **Build:** Beta und Release von OAM-Shelly liefern dieselben Dateinamen wie heute.
- **ETS:** „Alles“ zeigt dasselbe wie heute. Je Gerät stimmen sichtbare Module und Kanäle mit der Tabelle in `OAM-Shelly/README.md` überein.
  Update von einer alten Applikation, Hardwarewechsel mit verknüpften KOs, gelöschtes Gerät.
- **Gerät:** „Vom Gerät lesen“ an einem Shelly, später bei OAM-Meter mit und ohne `WIFI`.

## Für die Zukunft

- Fehlt `url`, könnte der Producer den Wiki-Link aus der Device-Registry nehmen: `links.wiki`, sonst `https://device.openknx.de/<id>`. Das ist
  noch mit dem Team abzustimmen.
- HW-Werte wie die Relaiszahl beim Build gegen `hardware.h` prüfen.
- ConfigTransfer und Hardwareauswahl abstimmen. Sichtbare HW-Werte wie `SHC_VisibleChannels` überträgt er vorerst weiter. Ein Import von
  anderer Hardware kann sie überschreiben, ohne dass der Hinweis erscheint.

## Verworfen

- **`ParameterCalculation` statt Knopf:** Sie müsste alle beteiligten Parameter aufzählen, auch die nicht markierten aus dem JSON. Dazu führt die
  ETS Berechnungen, die sich einen Parameter teilen, laut Kommentar in OFM-SwitchActuator nicht aus.
- **Werte aus der Firmware lesen:** zu viele Daten für KNX.
- **`<Assign>` je Gerät im XML:** nutzt IDs statt Namen, das JavaScript kann dasselbe mit Namen.
- **Eigene Nummer je Firmware:** überflüssig, `info` genügt.
- **„Alles“ im JSON:** verwirrt, weil die Defaults dann an zwei Stellen stünden.
- **Generator im Branch `ec/feat-hw-profiler`** (OGM-HardwareConfig): Die Einstiegshürde ist für das Verfahren zu hoch. Seine Messungen zur ETS nutzen
  wir weiter.
