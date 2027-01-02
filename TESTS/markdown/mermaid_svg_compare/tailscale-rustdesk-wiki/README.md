# Tailscale und RustDesk – Architektur und Zusammenspiel

Diese Dokumentation erklärt, wie Tailscale Geräte über unterschiedliche Netzwerke hinweg in einem privaten Netzwerk verbindet und wie RustDesk diesen Netzwerkpfad für Fernzugriff nutzen kann.

## Dokumentenübersicht

| Datei | Inhalt |
|---|---|
| [01 – Grundlagen](01-grundlagen.md) | VPN-Begriff, Tailnet, Mesh-Netzwerk und die grundlegenden Bausteine |
| [02 – Architektur und Verbindungsaufbau](02-architektur-und-verbindungsaufbau.md) | Control Plane, Data Plane, WireGuard, Schlüssel, NAT-Traversal und DERP |
| [03 – Tailscale mit RustDesk](03-tailscale-mit-rustdesk.md) | Konkreter Verbindungsablauf, direkte IP-Verbindung und Abgrenzung zur RustDesk-ID |
| [04 – Sicherheit und Fehlersuche](04-sicherheit-und-fehlersuche.md) | Sicherheitsmodell, Grenzen, Diagnose und typische Fehlerbilder |
| [05 – Quellen und Glossar](05-quellen-und-glossar.md) | Primärquellen, Referenzen und Fachbegriffe |

## Das Wichtigste in 60 Sekunden

Tailscale baut auf WireGuard auf. Jedes angemeldete Gerät erhält eine kryptografische Identität und eine stabile Adresse im privaten Tailscale-Netzwerk, dem sogenannten **Tailnet**. Ein zentraler Koordinationsdienst verteilt öffentliche Schlüssel, Geräteinformationen und Netzwerkregeln. Er transportiert normalerweise nicht die eigentlichen Nutzdaten.

Die Geräte versuchen anschließend, einen direkten verschlüsselten UDP-Pfad zueinander aufzubauen. Dafür nutzen sie unter anderem NAT-Traversal-Techniken. Scheitert eine direkte Verbindung, kann ein DERP-Relay die bereits verschlüsselten Pakete weiterleiten.

RustDesk ist eine separate Fernwartungsanwendung. Wird in RustDesk die Tailscale-IP des entfernten Geräts als Ziel verwendet und Direct IP Access aktiviert, kann RustDesk seine Sitzung über das virtuelle Tailscale-Netzwerk aufbauen. Eine Verbindung über eine RustDesk-ID ist dagegen ein anderer Verbindungsweg und kann die RustDesk-eigene Vermittlungsinfrastruktur nutzen.

## Architektur auf einen Blick

```mermaid
flowchart TB
    subgraph CP["Tailscale Control Plane"]
        IDP["Identity Provider<br/>Login / SSO"]
        COORD["Coordination Service<br/>Schlüssel, Geräteinfos, Policies"]
        DERPMAP["DERP-Map"]
        IDP --> COORD
        COORD --> DERPMAP
    end

    subgraph DEVICES["Eigene Geräte im Tailnet"]
        PHONE["Smartphone<br/>Tailscale + WireGuard"]
        PC["PC<br/>Tailscale + WireGuard"]
        APP1["RustDesk Client"]
        APP2["RustDesk Host"]
        APP1 --> PHONE
        APP2 --> PC
    end

    PHONE <-->|"Direkter, verschlüsselter Pfad<br/>oder DERP-Fallback"| PC
    PHONE <-->|"Control / Koordination"| COORD
    PC <-->|"Control / Koordination"| COORD
```

> Die Grafik zeigt die logische Trennung. Der Koordinationsdienst hilft den Geräten, einander zu finden und eine Verbindung auszuhandeln. Der eigentliche Datenverkehr fließt anschließend möglichst direkt zwischen den Endgeräten.

## Voraussetzungen und Annahmen

- Beide Geräte sind bei demselben Tailnet angemeldet oder durch passende Freigaben miteinander verbunden.
- Die Tailscale-Clients laufen und haben eine gültige Netzwerkkonfiguration.
- Die Tailscale-Policy erlaubt die Kommunikation zwischen den Geräten.
- Für RustDesk über Tailscale wird die Tailscale-IP beziehungsweise der MagicDNS-Name des Zielgeräts verwendet.
- RustDesk erlaubt auf dem Zielgerät Direct IP Access; die konkrete Einstellung kann je nach Plattform und Version leicht abweichen.

## Quellen

Die technischen Aussagen stützen sich primär auf die offizielle Dokumentation von Tailscale und RustDesk. Eine kommentierte Linkliste befindet sich in [05 – Quellen und Glossar](05-quellen-und-glossar.md).
