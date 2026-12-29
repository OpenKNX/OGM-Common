### Hardware

Diese Seite gibt es nur, wenn die Applikation für mehrere Geräte gemacht ist. Hier wählt man das Gerät aus, das man verwendet. Danach zeigt die ETS nur noch die Module und Kanäle, die dieses Gerät hat.

Das geht in zwei Schritten:

**1. Gerät bestimmen**

Am einfachsten geht das mit dem Knopf **Vom Gerät lesen**. Die ETS fragt das angeschlossene Gerät und stellt die Auswahl darunter passend ein. Dafür gilt:

* Die ETS muss das Gerät erreichen können, über den KNX-Bus oder das Netzwerk.
* Es muss die physikalische Adresse haben, die im Projekt eingetragen ist. Bei einem neuen Gerät programmiert man vorher nur die physikalische Adresse. Mit dieser Applikation muss es noch nicht programmiert sein.
* Es braucht eine aktuelle Firmware.

Klappt das Lesen nicht, steht der Grund unter **Letztes Ergebnis**, und nichts ändert sich.

Man kann das Gerät auch **selbst auswählen**. Dabei prüft die ETS nicht, ob die Auswahl zum angeschlossenen Gerät passt. "Alles" bedeutet, dass kein bestimmtes Gerät ausgewählt ist. Dann gelten die Voreinstellungen der Applikation.

**2. Hardware-Werte setzen**

**Werte der gewählten Hardware übernehmen** drücken. Erst dadurch ändern sich die Einstellungen, der erste Schritt allein bewirkt nichts.

* Der Knopf überschreibt alle Werte, die von der Hardware abhängen, auch wenn man sie selbst geändert hat. Dazu gehören z.B. die Anzahl der Kanäle oder die Häkchen auf der Seite "Module". Andere Einstellungen ändert er nicht.
* Hat das Gerät weniger Module oder Kanäle, verschwinden deren Kommunikationsobjekte. Die ETS entfernt dann auch die Gruppenadressen, die damit verknüpft sind. Die ETS6 fragt vorher nach. Antwortet man mit "Nein", bleiben die Einstellungen, wie sie waren, und die Auswahl geht auf das vorige Gerät zurück. Die ETS5 fragt nicht.

**Letztes Ergebnis** zeigt, ob das Lesen oder Übernehmen geklappt hat und wie viele Werte sich geändert haben.

**Aktuelles Gerät**

Hier steht das Gerät, dessen Werte übernommen sind. Solange sie das nicht sind, erscheinen ein Hinweis und im Baum "Hardware (nicht übernommen)". Der Hinweis kann auch nach einem Update der Applikation erscheinen, wenn sich die Werte des Gerätes geändert haben. Dann einfach den zweiten Schritt wiederholen.

Bei manchen Geräten steht unter **Weitere Informationen** eine URL. Man kann sie kopieren und im Browser einfügen. Ändern kann man sie nicht, die ETS stellt sie sofort wieder her.

