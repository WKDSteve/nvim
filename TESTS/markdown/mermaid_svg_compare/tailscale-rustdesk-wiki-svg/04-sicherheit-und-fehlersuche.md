# 4. Sicherheit, Grenzen und Fehlersuche

## 4.1 Zwei Verschlüsselungsebenen können zusammenwirken

Bei RustDesk über eine Tailscale-IP können zwei unabhängige Sicherheitsmechanismen beteiligt sein:

1. **Tailscale/WireGuard:** verschlüsselt den Netzwerkverkehr zwischen den Tailscale-Endgeräten.
2. **RustDesk:** implementiert zusätzlich seine eigenen Sitzungs- und Authentifizierungsmechanismen.

Die Tailscale-Verschlüsselung schützt den IP-Verkehr auf dem Weg zwischen den Geräten. Sie ersetzt nicht die RustDesk-Anmeldung und die Berechtigungen für die Fernsteuerung.

Bei einem DERP-Fallback bleibt der WireGuard-Verkehr Ende-zu-Ende verschlüsselt. Das Relay leitet verschlüsselte Pakete weiter.

## 4.2 Zugriffskontrolle: Tailnet ist nicht automatisch „alle dürfen alles“

Die Tatsache, dass zwei Geräte im selben Tailnet angemeldet sind, sollte nicht als ausreichende Sicherheitsregel verstanden werden. Tailscale bietet Zugriffskontrollregeln (ACLs beziehungsweise Grants), mit denen festgelegt wird, welche Identitäten und Geräte welche Ziele und Ports erreichen dürfen.

Sinnvolle Grundsätze:

- Nur benötigte Geräte und Benutzer in das Tailnet aufnehmen.
- Zugriffsregeln möglichst restriktiv definieren.
- Für RustDesk nur den benötigten Zielport freigeben, soweit das Regelmodell dies erlaubt.
- Nicht benötigte Geräte entfernen oder deaktivieren.
- Geräte und Clients aktuell halten.
- RustDesk-Zugangsdaten und Bestätigungsmechanismen sorgfältig konfigurieren.

## 4.3 Was ein DERP-Relay sehen kann

Ein DERP-Relay ist Teil des Transportwegs, wenn keine direkte Verbindung möglich ist. Es kann technische Verbindungsmetadaten verarbeiten und Pakete weiterleiten. Die eigentlichen WireGuard-Nutzdaten sind bereits verschlüsselt.

Daher ist die Aussage „DERP transportiert den Verkehr“ richtig. Die Aussage „DERP kann den Inhalt der Tailscale-Nutzdaten lesen“ ist dagegen im normalen WireGuard-Datenpfad falsch.

## 4.4 Diagnose mit Tailscale

Auf unterstützten Desktop-Systemen helfen insbesondere diese Befehle:

```bash
# Show the current Tailscale status and peer connection information.
tailscale status

# Inspect the local network environment and NAT traversal capabilities.
tailscale netcheck

# Display the Tailscale IPv4/IPv6 addresses assigned to this device.
tailscale ip

# Test connectivity to a specific peer by its Tailscale IP or name.
tailscale ping 100.80.20.10
```

Die Beispiel-IP ist zu ersetzen. `tailscale ping` liefert Hinweise darauf, ob der Peer direkt oder über ein Relay erreicht wird. Die genaue Ausgabe hängt von der Client-Version ab.

### Typische Beobachtungen

| Beobachtung | Mögliche Erklärung |
|---|---|
| Peer ist in `tailscale status` sichtbar | Peer-Informationen sind bekannt; das allein beweist noch nicht, dass jede Anwendung erreichbar ist |
| `tailscale ping` meldet direct | Direkter Pfad zwischen den Tailscale-Endpunkten |
| `tailscale ping` meldet DERP | Kommunikation läuft über ein Tailscale-Relay |
| Peer ist offline | Gerät aus, Client beendet, Netzwerkproblem oder Anmeldung ungültig |
| Tailscale-Ping klappt, RustDesk nicht | RustDesk Direct IP Access, Port, lokaler Dienst oder Firewall prüfen |
| RustDesk über ID klappt, Tailscale-IP nicht | RustDesk-ID-Weg funktioniert unabhängig; Tailscale-Routing oder Direct IP Access untersuchen |

## 4.5 Schichtweise Fehlersuche

Bei Problemen sollte man von unten nach oben prüfen:

1. **Tailscale-Status:** Sind beide Geräte online und im richtigen Tailnet?
2. **Geräteerreichbarkeit:** Kann das Smartphone den PC per Tailscale-Ping erreichen?
3. **Policy:** Erlauben ACLs/Grants die Kommunikation?
4. **RustDesk-Dienst:** Läuft RustDesk auf dem PC und ist Direct IP Access aktiviert?
5. **Port:** Stimmt der konfigurierte Direct-IP-Port?
6. **Firewall:** Erlaubt die lokale Firewall eingehende Verbindungen über Tailscale?
7. **RustDesk-Berechtigung:** Werden Passwort, Bestätigung und Berechtigungen korrekt behandelt?

## 4.6 Häufige Missverständnisse

### „Tailscale leitet meinen gesamten Internetverkehr über einen Server.“

Normalerweise nicht. Tailscale routet standardmäßig Verkehr zu Tailnet-Geräten und freigegebenen Netzen. Für den gesamten Internetverkehr kann ein Exit Node verwendet werden.

### „Der Tailscale-Server verbindet die Geräte dauerhaft miteinander.“

Der Koordinationsdienst hilft beim Austausch von Informationen und bei der Konfiguration. Die Nutzdaten laufen im Regelfall direkt zwischen den Geräten oder bei Bedarf über ein Relay.

### „Wenn beide Geräte Tailscale installiert haben, ist jede Anwendung automatisch erreichbar.“

Nein. Tailscale stellt IP-Konnektivität bereit, aber die Anwendung muss auf dem Ziel lauschen, die Firewall muss den Verkehr erlauben und die Tailscale-Zugriffsregeln müssen passen.

### „RustDesk verwendet automatisch Tailscale, sobald Tailscale aktiv ist.“

Nein. Für den gezielten Tailscale-Weg muss RustDesk mit der Tailscale-IP beziehungsweise dem Tailscale-Namen des Zielgeräts verbunden werden. Eine ID-Verbindung kann einen anderen Pfad nehmen.

### „DERP entschlüsselt meinen Datenverkehr.“

DERP leitet WireGuard-verschlüsselte Pakete weiter. Die Ende-zu-Ende-Verschlüsselung zwischen den Tailnet-Geräten bleibt bestehen.

## 4.7 Sicherheitsgrenze bei Direct IP Access

Direct IP Access ist eine RustDesk-Funktion, die einen direkten Verbindungsaufbau über eine IP-Adresse ermöglicht. Sie sollte bewusst aktiviert und durch Firewall- und Tailscale-Regeln eingeschränkt werden. Die Tailscale-Netzwerkverschlüsselung ist nicht gleichbedeutend mit einer vollständigen RustDesk-Sitzungsautorisierung.

Der direkte IP-Zugriff ist außerdem vom ID-basierten RustDesk-Verbindungsmodus zu unterscheiden. Die RustDesk-Dokumentation weist darauf hin, dass Direct IP Access andere Sicherheitseigenschaften als ID-basierte Verbindungen haben kann. Daher sollten die jeweils aktuelle RustDesk-Dokumentation und die verwendete Version geprüft werden.

## 4.8 Zusammenfassung

Bei der Fehlersuche muss man Netzwerk und Anwendung getrennt betrachten. Zuerst wird geprüft, ob Tailscale den PC erreicht. Danach folgen Tailscale-Policy, RustDesk-Dienst, Port und Firewall. Tailscale-Verschlüsselung schützt den Netzwerkpfad, ersetzt aber keine Anwendungsauthentifizierung.
