# 2. Architektur und Verbindungsaufbau

Dieses Kapitel betrachtet die internen Bausteine. Zentral ist die Trennung zwischen **Control Plane** und **Data Plane**.

## 2.1 Control Plane und Data Plane

### Control Plane – die Steuerungsebene

Die Control Plane organisiert das Netzwerk. Dazu gehören unter anderem:

- Anmeldung und Geräteidentität,
- Registrierung und Verteilung öffentlicher Schlüssel,
- Austausch von Geräte- und Endpunktinformationen,
- Verteilung von Netzwerkregeln und Zugriffsrichtlinien,
- Verteilung der DERP-Serverliste,
- Unterstützung bei der Geräteerkennung und beim NAT-Traversal.

Der Tailscale-Koordinationsdienst ist zentral. Das ist aber nicht gleichbedeutend damit, dass alle Datenpakete über diesen Dienst laufen.

### Data Plane – die Datenebene

Die Data Plane transportiert die eigentlichen IP-Pakete zwischen den Geräten. Sie basiert auf WireGuard und verwendet bevorzugt direkte Verbindungen. Wenn das nicht möglich ist, können verschlüsselte Pakete über ein Relay weitergeleitet werden.

```mermaid
flowchart TB
    subgraph CONTROL["Control Plane – Steuerung"]
        AUTH["Identity Provider<br/>Authentifizierung"]
        CTRL["Tailscale Coordination Service"]
        POLICY["Geräteinformationen<br/>Public Keys / Policies / Endpunkte"]
        AUTH --> CTRL --> POLICY
    end

    subgraph DATA["Data Plane – Nutzdaten"]
        A["Gerät A<br/>Tailscale Client"]
        B["Gerät B<br/>Tailscale Client"]
        A <-->|"WireGuard – direkt"| B
        A -.->|"Fallback"| RELAY["DERP Relay"]
        RELAY -.-> B
    end

    A <-->|"Steuerungsinformationen"| CTRL
    B <-->|"Steuerungsinformationen"| CTRL
```

**Einfach gesagt:** Die Zentrale tauscht gewissermaßen Adressbücher und Regeln aus. Das Gespräch selbst führen die Geräte normalerweise direkt miteinander.

## 2.2 Geräteidentität und Schlüssel

Bei der Registrierung erhält jedes Gerät eine kryptografische Identität. Für die WireGuard-Kommunikation werden Schlüsselpaare verwendet:

- **Private Key:** bleibt auf dem jeweiligen Gerät und darf es nicht verlassen.
- **Public Key:** kann anderen Geräten zur Verfügung gestellt werden.
- **Peer-Konfiguration:** enthält unter anderem den öffentlichen Schlüssel des Gegenübers und Informationen, wie es erreichbar sein könnte.

Der private Schlüssel ist nicht mit einem Benutzerpasswort gleichzusetzen. Er ist kryptografisches Schlüsselmaterial, das für die Identität und den Aufbau verschlüsselter Verbindungen verwendet wird.

Der Koordinationsdienst verteilt die Informationen, die Peers für die Kommunikation benötigen. Er muss dafür nicht den privaten Schlüssel eines Geräts kennen.

### Vereinfachter Schlüssel- und Konfigurationsfluss

```mermaid
sequenceDiagram
    participant A as Gerät A
    participant C as Coordination Service
    participant B as Gerät B
    A->>A: Schlüsselpaar lokal erzeugen/verwenden
    B->>B: Schlüsselpaar lokal erzeugen/verwenden
    A->>C: Anmeldung und Public Key / Endpunktinformationen
    B->>C: Anmeldung und Public Key / Endpunktinformationen
    C-->>A: Geräteinformationen und Public Key von B
    C-->>B: Geräteinformationen und Public Key von A
    A->>B: Direkte Verbindungsversuche
    B->>A: Antwort / WireGuard-Handshake
    Note over A,B: Nutzdaten anschließend verschlüsselt zwischen den Peers
```

Das ist ein vereinfachtes Modell. Der tatsächliche Ablauf umfasst zusätzliche Protokollnachrichten, Schlüsselrotation, Gerätezustände und Richtlinien.

## 2.3 Warum NAT ein Problem ist

NAT-Router übersetzen private IP-Adressen und Ports in öffentliche IP-Adressen und Ports. Bei einer ausgehenden Verbindung legt der Router typischerweise einen temporären Zustand an, damit Antwortpakete zurück zum richtigen internen Gerät finden.

Eine eingehende Verbindung ohne passenden Zustand wird dagegen oft verworfen.

Zwei Geräte hinter unterschiedlichen NAT-Routern kennen ihre jeweils von außen sichtbaren IP-/Port-Kombinationen zunächst nicht zuverlässig. Selbst wenn sie diese kennen, kann die jeweilige NAT-Implementierung eingehende UDP-Pakete unterschiedlich behandeln.

## 2.4 STUN und NAT-Traversal

Tailscale verwendet Techniken zur Erkennung öffentlicher Endpunkte und zum NAT-Traversal. STUN ist ein bekanntes Verfahren, mit dem ein Client feststellen kann, unter welcher öffentlichen IP-Adresse und welchem Port er bei einem externen Server ankommt.

Vereinfacht:

1. Gerät A sendet eine UDP-Anfrage an einen externen STUN-Dienst.
2. Der Dienst sieht die öffentliche Quell-IP und den Quell-Port.
3. Gerät A erhält diese Information zurück.
4. Gerät B führt einen ähnlichen Vorgang aus.
5. Die Geräte tauschen über den Koordinationsmechanismus ihre möglichen Endpunkte aus.
6. Beide Geräte senden gezielt UDP-Pakete zueinander. Dieses koordinierte Vorgehen wird häufig als UDP Hole Punching bezeichnet.

```mermaid
sequenceDiagram
    participant A as Gerät A hinter NAT A
    participant S as STUN / Discovery
    participant C as Koordination
    participant B as Gerät B hinter NAT B
    A->>S: UDP-Probe
    S-->>A: Sichtbare IP:Port-Kombination A
    B->>S: UDP-Probe
    S-->>B: Sichtbare IP:Port-Kombination B
    A->>C: Endpunkt A bekannt machen
    B->>C: Endpunkt B bekannt machen
    C-->>A: Mögliche Endpunkte von B
    C-->>B: Mögliche Endpunkte von A
    par Gleichzeitige Verbindungsversuche
        A->>B: UDP-Probe
    and
        B->>A: UDP-Probe
    end
    Note over A,B: Wenn NAT und Firewall es erlauben: direkter Pfad
```

Das funktioniert, weil viele NAT-Geräte ausgehende UDP-Kommunikation erlauben und dazu passende Rückpakete akzeptieren. Durch die koordinierten Pakete entstehen auf beiden Seiten passende NAT-Zustände.

Es ist jedoch keine Garantie: Symmetrische NAT-Verfahren, restriktive Firewalls, Carrier-Grade NAT oder UDP-Sperren können direkte Verbindungen verhindern.

## 2.5 DERP: das Relay als Rückfallebene

Wenn kein direkter Pfad zustande kommt, kann Tailscale DERP einsetzen. DERP steht für **Designated Encrypted Relay for Packets**.

Die Geräte bauen ausgehende Verbindungen zu einem erreichbaren DERP-Server auf. Dieser leitet verschlüsselte WireGuard-Pakete zwischen den Geräten weiter.

```mermaid
flowchart LR
    A["Gerät A"] -->|"Verschlüsselte Pakete"| R["DERP-Relay"]
    R -->|"Dieselben verschlüsselten Pakete"| B["Gerät B"]
    A -.->|"Kein direkter Pfad möglich"| B
```

DERP ist nicht der Ort, an dem die WireGuard-Verbindung entschlüsselt wird. Das Relay transportiert die bereits verschlüsselten Pakete. Es kann dadurch zwar Metadaten wie Verbindungsinformationen erkennen, aber nicht einfach den Inhalt der WireGuard-Nutzdaten lesen.

Tailscale kann zunächst einen Relay-Pfad nutzen und parallel versuchen, eine direkte Verbindung herzustellen. Gelingt das, kann die Verbindung auf den direkteren Pfad wechseln. Das kann ohne erneute Benutzeraktion geschehen.

## 2.6 Welche Verbindung wird tatsächlich verwendet?

Tailscale kennt mehrere Verbindungstypen:

| Typ | Datenpfad | Typische Eigenschaft |
|---|---|---|
| Direct | Gerät A ↔ Gerät B | Meist geringste Latenz und höchste mögliche Bandbreite |
| DERP relay | Gerät A ↔ DERP ↔ Gerät B | Funktioniert auch bei schwierigen NAT-/Firewall-Situationen, meist langsamer |
| Peer relay | Gerät A ↔ anderes Tailnet-Gerät ↔ Gerät B | Alternative Relay-Variante, wenn entsprechend konfiguriert |

Alle diese Pfade verwenden weiterhin Ende-zu-Ende-Verschlüsselung zwischen den Tailnet-Endgeräten.

## 2.7 Warum keine Portweiterleitung nötig ist

Bei klassischem Fernzugriff müsste man häufig einen Port am Heimrouter öffnen und an den PC weiterleiten. Das macht einen Dienst aus dem Internet direkt erreichbar und erfordert sorgfältige Absicherung.

Tailscale vermeidet dies in vielen Fällen, indem die Geräte ausgehende Verbindungen aufbauen und NAT-Traversal verwenden. Die direkte Verbindung entsteht über die bereits vorhandenen NAT-/Firewall-Zustände.

Das bedeutet nicht, dass jede Firewall-Konfiguration automatisch funktioniert. Ausgehende Verbindungen müssen weiterhin möglich sein, und restriktive Netzwerke können einen direkten Pfad verhindern. DERP bietet dafür häufig einen alternativen Weg über ausgehendes HTTPS.

## 2.8 Was passiert, wenn der Koordinationsdienst ausfällt?

Ein bereits laufender Tailscale-Client besitzt eine lokale Netzwerkkarte beziehungsweise Netzwerkkonfiguration (Netmap) mit bekannten Peers und deren Informationen. Deshalb kann bestehende Kommunikation unter Umständen weiterlaufen, wenn der Koordinationsdienst vorübergehend nicht erreichbar ist.

Neue Geräte, neue Konfigurationen oder Änderungen an Richtlinien können in dieser Situation jedoch nicht zuverlässig verteilt werden. Das Verhalten nach einem Neustart hängt unter anderem von lokalem Cache und Client-/Policy-Konfiguration ab.

## 2.9 Zusammenfassung

Die Zentrale vermittelt Informationen, nicht normalerweise die Nutzdaten. Tailscale verwendet WireGuard für Verschlüsselung, STUN-/NAT-Traversal-Techniken für direkte Verbindungen und DERP als Relay-Fallback. Dadurch kann eine Verbindung häufig ohne manuelle Portfreigaben entstehen.
