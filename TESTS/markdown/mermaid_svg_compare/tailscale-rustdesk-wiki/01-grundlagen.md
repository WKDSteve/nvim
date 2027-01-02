# 1. Grundlagen: Was Tailscale eigentlich ist

## 1.1 Das Problem ohne Tailscale

Ein Smartphone befindet sich vielleicht im Mobilfunknetz, während der PC zu Hause hinter einem WLAN-Router steht. Beide Geräte haben in der Regel private IP-Adressen. Die Router übersetzen diese privaten Adressen beim Zugriff auf das Internet in öffentliche Adressen. Dieser Vorgang heißt **Network Address Translation (NAT)**.

Von außen kann man einen PC hinter einem Router normalerweise nicht einfach über seine private Adresse erreichen. Zusätzlich blockieren Firewalls häufig unerwartete eingehende Verbindungen.

```mermaid
flowchart LR
    subgraph MOBILE["Mobilfunknetz"]
        P["Smartphone<br/>192.168.x.x"]
        PN["Mobilfunk-NAT"]
        P --> PN
    end
    NET(("Internet"))
    subgraph HOME["Heimnetz"]
        HN["Heimrouter / NAT"]
        PC["PC<br/>192.168.1.20"]
        HN --> PC
    end
    PN <--> NET
    NET <--> HN
```

Die privaten Adressen sind nicht global eindeutig und werden im öffentlichen Internet nicht direkt geroutet. Die Router kennen zwar ausgehende Verbindungen, lassen aber nicht automatisch beliebige eingehende Verbindungen zu.

**Einfach gesagt:** Beide Geräte können normalerweise ins Internet hinaus telefonieren. Ein fremdes Gerät kann aber nicht ohne Weiteres von außen bei ihnen anrufen.

## 1.2 VPN: der Oberbegriff

Ein Virtual Private Network (VPN) stellt über ein vorhandenes Netzwerk – meist das Internet – einen logisch privaten Kommunikationsweg her. Die übertragenen Daten werden dabei typischerweise verschlüsselt.

Der Begriff VPN beschreibt zunächst das Konzept und nicht eine einzige Architektur.

### Klassisches Client-to-Site-VPN

Bei vielen klassischen VPN-Lösungen baut jedes Gerät einen Tunnel zu einem zentralen VPN-Gateway auf. Das Gateway ist der Zugangspunkt zum privaten Netz.

```mermaid
flowchart TB
    LAPTOP["Laptop"]
    PHONE["Smartphone"]
    GW["Zentrales VPN-Gateway"]
    LAN["Privates Firmennetz"]
    LAPTOP -->|"VPN-Tunnel"| GW
    PHONE -->|"VPN-Tunnel"| GW
    GW --> LAN
```

Das ist ein Hub-and-Spoke-Modell: Das Gateway bildet den Hub, die Clients sind die Spokes. Es ist einfach zu verwalten, kann aber zum Leistungsengpass werden. Der Datenverkehr zwischen zwei Clients kann über das Gateway laufen, auch wenn sie sich direkt erreichen könnten.

## 1.3 Tailscale: ein identitätsbasiertes Mesh-VPN

Tailscale nutzt ebenfalls VPN-Technik, insbesondere WireGuard. Die Netzwerktopologie ist jedoch typischerweise ein **Mesh**: Geräte kommunizieren möglichst direkt miteinander, statt ihren gesamten Verkehr durch einen zentralen VPN-Server zu schicken.

Das private Netzwerk der Geräte heißt **Tailnet**.

```mermaid
flowchart TB
    subgraph TAILNET["Ein Tailnet"]
        A["PC"]
        B["Smartphone"]
        C["Laptop"]
        D["NAS"]
        A <--> B
        A <--> C
        A <--> D
        B <--> C
        B <--> D
        C <--> D
    end
```

Das Diagramm zeigt die logische Erreichbarkeit. Es bedeutet nicht, dass dauerhaft zwischen jedem Gerätepaar ein eigener, ständig aktiver Tunnel bestehen muss. Tailscale baut Verbindungen bedarfsgerecht auf und verwaltet deren Zustand.

Jedes Gerät erhält eine stabile Tailscale-Adresse. Diese Adresse gehört zum virtuellen Tailscale-Netzwerk und bleibt normalerweise auch dann gleich, wenn das Gerät zwischen WLAN, Ethernet und Mobilfunk wechselt.

**Einfach gesagt:** Tailscale macht aus räumlich getrennten Geräten ein gemeinsames privates Netzwerk. Eine Anwendung kann die Geräte dann so ansprechen, als wären sie über ein privates IP-Netz verbunden.

## 1.4 Die drei entscheidenden Eigenschaften

1. **Identität statt IP-Konfiguration:** Geräte werden über ihre Tailscale-Identität und kryptografische Schlüssel verwaltet. Die Anmeldung erfolgt typischerweise über einen Identity Provider.
2. **Automatische Netzwerkerkennung:** Tailscale ermittelt erreichbare Endpunkte und versucht, NAT- und Firewall-Hürden automatisch zu überwinden.
3. **Verschlüsselte Kommunikation:** Der Datenverkehr zwischen Tailnet-Geräten wird mit WireGuard Ende-zu-Ende verschlüsselt.

## 1.5 Ist Tailscale ein VPN oder nicht?

Beides – abhängig davon, wie man den Begriff verwendet.

- Technisch verwendet Tailscale VPN-Technologie: WireGuard-Tunnel und virtuelle Netzwerkschnittstellen.
- Architektonisch ist es meist kein klassisches VPN-Gateway-Modell.
- Tailscale kann zusätzlich wie ein klassisches VPN verwendet werden, etwa mit einem **Exit Node**, über den der Internetverkehr eines Geräts geleitet wird.

Der Normalfall ist jedoch: Nur Verkehr zu anderen Tailnet-Geräten oder freigegebenen Netzen wird über Tailscale geroutet. Der gewöhnliche Internetverkehr bleibt auf dem normalen Internetpfad.

## 1.6 Zusammenfassung

Tailscale ist ein verwaltetes Mesh-VPN auf Basis von WireGuard. Es verbindet Geräte über ein privates, verschlüsseltes IP-Netzwerk. Die zentrale Infrastruktur organisiert die Geräte und hilft beim Verbindungsaufbau; die Nutzdaten laufen nach Möglichkeit direkt zwischen den Endgeräten.
