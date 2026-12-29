### Hardware

Diese Seite gibt es nur, wenn die Applikation für mehrere Geräte gemacht ist. Hier wählt man das Gerät aus, das man verwendet. Danach zeigt die ETS nur noch die Module und Kanäle, die dieses Gerät hat.

Am schnellsten geht es mit dem Knopf **Vom Gerät lesen**. Die ETS fragt das angeschlossene Gerät, stellt **Gerätetyp** passend ein und übernimmt die Einstellungen. Dafür gilt:

* Die ETS muss das Gerät erreichen können, über den KNX-Bus oder das Netzwerk.
* Es muss die physikalische Adresse haben, die im Projekt eingetragen ist. Bei einem neuen Gerät programmiert man vorher nur die physikalische Adresse. Mit dieser Applikation muss es noch nicht programmiert sein.
* Es braucht eine aktuelle Firmware.

Klappt das Lesen nicht, steht der Grund unter **Letztes Ergebnis**, und nichts ändert sich.

Man kann das Gerät auch von Hand auswählen:

1. Unter **Gerätetyp** das Gerät auswählen. "Alles" bedeutet, dass kein bestimmtes Gerät ausgewählt ist. Dann gelten die Voreinstellungen der Applikation.
2. **Werte aus gewählter Hardware übernehmen** drücken. Erst dadurch ändern sich die Einstellungen, die Auswahl allein bewirkt nichts.

Solange die Werte noch nicht übernommen sind, steht auf der Seite ein Hinweis und im Baum "Hardware (nicht übernommen)". Der Hinweis kann auch nach einem Update der Applikation erscheinen, wenn sich die Werte des Gerätes geändert haben. Dann einfach **Werte aus gewählter Hardware übernehmen** noch einmal drücken.

**Wichtig:**

* Beide Knöpfe überschreiben alle Werte, die von der Hardware abhängen, auch wenn man sie selbst geändert hat. Dazu gehören z.B. die Anzahl der Kanäle oder die Häkchen auf der Seite "Module". Andere Einstellungen ändern sie nicht.
* Hat das Gerät weniger Module oder Kanäle, verschwinden deren Kommunikationsobjekte. Die ETS entfernt dann auch die Gruppenadressen, die damit verknüpft sind. Die ETS6 fragt vorher nach. Antwortet man mit "Nein", bleibt alles wie vorher, auch der Gerätetyp. Die ETS5 fragt nicht.
* Bei der Auswahl von Hand prüft die ETS nicht, ob sie zum angeschlossenen Gerät passt.

**Letztes Ergebnis** zeigt, ob das Übernehmen oder Lesen geklappt hat und wie viele Werte sich geändert haben.

Bei manchen Geräten steht unter **Weitere Informationen** eine URL. Man kann sie kopieren und im Browser einfügen. Ändern kann man sie nicht, die ETS stellt sie sofort wieder her.

