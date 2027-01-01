# 3. Tailscale mit RustDesk verwenden

Dieses Kapitel erklärt, warum RustDesk über Tailscale funktionieren kann und warum es wichtig ist, zwischen einer Tailscale-IP-Verbindung und einer RustDesk-ID-Verbindung zu unterscheiden.

## 3.1 Zwei eigenständige Produkte

Tailscale und RustDesk lösen unterschiedliche Probleme:

| Komponente | Aufgabe |
|---|---|
| Tailscale | Stellt ein privates, verschlüsseltes IP-Netzwerk zwischen Geräten her |
| RustDesk | Stellt Bildschirmübertragung, Eingabe, Zwischenablage und Fernsteuerung bereit |

Tailscale ist also nicht die Fernwartungssoftware. RustDesk ist nicht automatisch das VPN. Tailscale stellt den Netzwerkpfad bereit, den RustDesk verwenden kann.

## 3.2 Der gezielte Weg: RustDesk über die Tailscale-IP

Angenommen, ein PC zu Hause und ein Smartphone im Mobilfunknetz sind im selben Tailnet angemeldet.

1. Auf beiden Geräten läuft Tailscale.
2. Beide Geräte sind im selben Tailnet sichtbar und dürfen laut Policy miteinander kommunizieren.
3. Der PC besitzt eine Tailscale-IP, beispielsweise `100.80.20.10`.
4. Auf dem PC wird in RustDesk **Direct IP Access** aktiviert.
5. Auf dem Smartphone wird in RustDesk die Tailscale-IP des PCs als Ziel eingegeben.
6. RustDesk baut die Sitzung über die IP-Verbindung auf, die das Betriebssystem über Tailscale routet.

Die Beispieladresse ist nur eine Dokumentationsadresse. Die tatsächliche Tailscale-IP wird in der Tailscale-App beziehungsweise im Admin-Interface angezeigt.

```mermaid
flowchart TB
    subgraph PHONE["Smartphone – Mobilfunk"]
        R1["RustDesk Client"]
        T1["Tailscale Client"]
        V1["Virtuelles Tailscale-Interface"]
        R1 -->|"Ziel: 100.x.y.z"| V1
        T1 --- V1
    end

    subgraph PC["PC – Heimnetz"]
        V2["Virtuelles Tailscale-Interface"]
        T2["Tailscale Client"]
        R2["RustDesk Host<br/>Direct IP Access"]
        V2 --> R2
        T2 --- V2
    end

    V1 <-->|"WireGuard-geschützter IP-Pfad<br/>direkt oder DERP"| V2
```

Wichtig: Die Anwendung RustDesk muss nicht wissen, ob die IP-Pakete über WLAN, Mobilfunk, Ethernet oder das Tailscale-Interface laufen. Das Routing übernimmt das Betriebssystem zusammen mit dem Tailscale-Client.

**Einfach gesagt:** RustDesk verbindet sich mit einer IP-Adresse. Tailscale sorgt dafür, dass diese IP-Adresse auch über das Internet hinweg privat erreichbar ist.

## 3.3 Der Paketweg im Detail

```mermaid
sequenceDiagram
    participant U as Benutzer
    participant RA as RustDesk auf Smartphone
    participant OS1 as Netzwerkstack / Tailscale auf Smartphone
    participant NET as Internet / Tailscale-Pfad
    participant OS2 as Netzwerkstack / Tailscale auf PC
    participant RB as RustDesk auf PC

    U->>RA: Tailscale-IP des PCs eingeben
    RA->>OS1: TCP/IP-Verbindung zur Ziel-IP
    OS1->>OS1: Routing über Tailscale-Interface
    OS1->>NET: WireGuard-verschlüsseltes Paket
    NET->>OS2: Paket direkt oder über DERP
    OS2->>OS2: WireGuard entschlüsselt und routet Paket
    OS2->>RB: Verbindung am RustDesk-Port
    RB-->>RA: RustDesk-Sitzung / Bildschirmdaten
```

Die Darstellung ist bewusst vereinfacht. Der genaue lokale Port und die Protokollschritte hängen von RustDesk-Version und Konfiguration ab. Der zentrale Punkt ist die Schichtung: RustDesk erzeugt normale Netzwerkkommunikation; Tailscale kapselt den IP-Verkehr in einen verschlüsselten WireGuard-Pfad.

## 3.4 RustDesk über ID ist ein anderer Verbindungsweg

RustDesk kennt einen ID-basierten Verbindungsmodus. Dabei verwenden die Clients eine RustDesk-ID und kontaktieren die konfigurierte RustDesk-Infrastruktur. Bei selbst gehosteter Infrastruktur sind die zentralen Komponenten:

- `hbbs`: ID-, Rendezvous- und Signaling-Server
- `hbbr`: Relay-Server für Sitzungen, wenn eine direkte Verbindung nicht gelingt

Der ID-Server hilft den Clients, einander zu finden und eine direkte Verbindung aufzubauen. Scheitert das, kann der Relay-Server den Verkehr weiterleiten.

```mermaid
flowchart TB
    A["RustDesk auf Gerät A"]
    B["RustDesk auf Gerät B"]
    ID["RustDesk hbbs<br/>ID / Rendezvous"]
    RELAY["RustDesk hbbr<br/>Relay"]

    A <-->|"Registrierung / Vermittlung"| ID
    B <-->|"Registrierung / Vermittlung"| ID
    A <-->|"Direkte RustDesk-Verbindung<br/>wenn möglich"| B
    A -.->|"Fallback"| RELAY
    RELAY -.-> B
```

Bei den öffentlichen RustDesk-Servern wird die entsprechende öffentliche Infrastruktur verwendet. Bei selbst gehostetem RustDesk werden die eigenen `hbbs`- und `hbbr`-Server konfiguriert.

Wenn RustDesk über eine ID verbunden wird, ist damit nicht automatisch garantiert, dass die Sitzung den Tailscale-Pfad verwendet. RustDesk kann seine eigene direkte NAT-Traversal-Verbindung versuchen oder den eigenen Relay-Weg nutzen.

## 3.5 Vergleich der beiden Wege

| Merkmal | RustDesk über Tailscale-IP | RustDesk über ID |
|---|---|---|
| Geräteadressierung | Tailscale-IP oder MagicDNS | RustDesk-ID |
| Netzwerkpfad | Tailscale-Netzwerk | RustDesk-Verbindungsmechanismus |
| Vermittlung | Tailscale Control Plane | RustDesk ID-/Rendezvous-Dienst |
| Relay-Fallback | Tailscale DERP/Peer Relay | RustDesk Relay (`hbbr` bei Self-Hosting) |
| Voraussetzung | Tailnet-Mitgliedschaft/Freigabe und Direct IP Access | RustDesk-ID-Dienst erreichbar |
| Typischer Zweck | Private, gezielte Verbindung eigener Geräte | ID-basierter Fernzugriff, auch ohne gemeinsames Tailnet |

## 3.6 Praktische Einrichtung

### Auf dem PC

1. Tailscale installieren und anmelden.
2. Sicherstellen, dass der PC im Tailnet als verbunden angezeigt wird.
3. Tailscale-IP des PCs ermitteln.
4. RustDesk öffnen.
5. In den Sicherheitseinstellungen den direkten IP-Zugriff aktivieren.
6. Den eingestellten Direct-IP-Port prüfen. Die RustDesk-Dokumentation nennt standardmäßig `21118`; Plattform und Version können abweichen.
7. Die lokale Firewall so konfigurieren, dass eingehende Verbindungen über das Tailscale-Interface beziehungsweise aus dem Tailnet zum RustDesk-Port erlaubt sind.

### Auf dem Smartphone

1. Tailscale installieren und mit demselben Tailnet anmelden.
2. Prüfen, ob der PC in der Geräteliste erscheint.
3. RustDesk öffnen.
4. Die Tailscale-IP des PCs als Zieladresse eingeben.
5. Verbindung aufbauen und die RustDesk-Berechtigungs-/Authentifizierungsabfragen bestätigen.

### Welche IP-Adresse ist gemeint?

Nicht die lokale Heimnetzadresse wie `192.168.1.20` und normalerweise auch nicht die öffentliche IP-Adresse des Routers, sondern die Tailscale-IP des PCs, typischerweise aus dem Bereich `100.64.0.0/10` (CGNAT-Adressbereich) oder eine Tailscale-IPv6-Adresse.

## 3.7 Warum fühlt sich das wie Magie an?

Weil mehrere komplexe Vorgänge automatisch ablaufen:

- Anmeldung und Gerätezuordnung,
- Schlüsselaustausch und Verteilung der Peer-Informationen,
- Ermittlung möglicher Netzwerkendpunkte,
- NAT-Traversal und UDP Hole Punching,
- Aufbau eines WireGuard-Tunnels,
- Routing der Anwendungspakete über das virtuelle Interface,
- Fallback auf ein Relay, wenn direkte Kommunikation nicht möglich ist.

Man muss dafür normalerweise weder die öffentliche IP des Heimanschlusses kennen noch Ports am Heimrouter weiterleiten.

## 3.8 Zusammenfassung

Tailscale stellt den privaten Netzwerkpfad bereit. RustDesk nutzt diesen Pfad, wenn es mit der Tailscale-IP des Zielgeräts angesprochen wird und Direct IP Access aktiviert ist. Eine RustDesk-ID-Verbindung ist davon zu unterscheiden: Sie verwendet RustDesks eigene Vermittlungslogik und kann unabhängig von Tailscale funktionieren.
