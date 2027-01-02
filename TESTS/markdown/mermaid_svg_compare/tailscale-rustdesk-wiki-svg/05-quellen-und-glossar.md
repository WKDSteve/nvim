# 5. Quellen und Glossar

## 5.1 Primärquellen: Tailscale

Die folgenden Quellen stammen aus der offiziellen Tailscale-Dokumentation beziehungsweise dem offiziellen Tailscale-Blog.

| Thema | Quelle | Nutzen |
|---|---|---|
| Gesamtarchitektur | [How Tailscale works](https://tailscale.com/blog/how-tailscale-works) | Historisch grundlegende Erklärung von Data Plane, Control Plane, WireGuard, Koordination und DERP |
| NAT-Traversal | [How NAT traversal works](https://tailscale.com/blog/how-nat-traversal-works) | Technische Erklärung zu NAT, UDP Hole Punching und Relay-Fallback |
| Control Plane / Data Plane | [Control and data planes](https://tailscale.com/docs/concepts/control-data-planes) | Aktuelle konzeptionelle Trennung und Aufgaben des Koordinationsdienstes |
| Verbindungsarten | [Connection types](https://tailscale.com/docs/reference/connection-types) | Direct, DERP und Peer Relay |
| DERP | [DERP servers](https://tailscale.com/docs/reference/derp-servers) | Rolle der DERP-Server und Relay-Verhalten |
| WireGuard | [About WireGuard](https://tailscale.com/docs/concepts/wireguard) | Verhältnis zwischen WireGuard und Tailscale |
| STUN | [What is STUN?](https://tailscale.com/docs/reference/stun-protocol) | Ermittlung öffentlicher IP-/Port-Kombinationen |
| Datenverkehr | [Is my traffic routed through your servers?](https://tailscale.com/docs/concepts/traffic-routing-through-tailscale) | Erklärung, wann Verkehr direkt und wann über Relays läuft |
| Grundkonzept | [What is Tailscale?](https://tailscale.com/docs/concepts/what-is-tailscale) | Überblick über Tailnet und Mesh-Netzwerk |

## 5.2 Primärquellen: RustDesk

| Thema | Quelle | Nutzen |
|---|---|---|
| Self-Hosting und Architektur | [RustDesk – Self-host](https://rustdesk.com/docs/en/self-host/index.html) | `hbbs`, `hbbr`, Rendezvous, Hole Punching und Relay-Fallback |
| Client-Konfiguration | [RustDesk – Client Configuration](https://rustdesk.com/docs/en/self-host/client-configuration/) | ID-Server, Relay-Server und Schlüsselkonfiguration |
| Direkter IP-Zugriff | [RustDesk – Advanced Settings](https://rustdesk.com/docs/en/self-host/client-configuration/advanced-settings/) | `direct-server` und `direct-access-port` |
| Client-Bedienung | [RustDesk – Client](https://rustdesk.com/docs/en/client/) | RustDesk-ID, Passwort und grundlegende Client-Funktionen |

## 5.3 Technische Einordnung und Aktualität

Tailscale und RustDesk entwickeln ihre Clients und Netzwerkmechanismen kontinuierlich weiter. Die Diagramme in dieser Dokumentation zeigen die logischen Abläufe und nicht jedes interne Paket oder jede versionsspezifische Implementierungsentscheidung.

Insbesondere NAT-Traversal ist von der konkreten Kombination aus Routern, Mobilfunknetz, Firewall und Internetanbieter abhängig. Eine direkte Verbindung ist häufig möglich, aber nicht garantiert. DERP beziehungsweise RustDesk-Relays sind die vorgesehenen Ausweichmechanismen.

Die RustDesk-Abschnitte unterscheiden bewusst zwischen dem ID-basierten Verbindungsmodus und Direct IP Access. Die genaue Sicherheits- und Verschlüsselungseigenschaft ist anhand der verwendeten RustDesk-Version und der offiziellen Dokumentation zu prüfen.

## 5.4 Glossar

| Begriff | Erklärung |
|---|---|
| ACL | Access Control List; Regelwerk, das festlegt, welche Geräte/Identitäten auf welche Ziele zugreifen dürfen |
| Control Plane | Steuerungsebene für Identität, Konfiguration, Schlüsselverteilung und Koordination |
| Data Plane | Ebene, über die die eigentlichen Nutzdaten übertragen werden |
| DERP | Designated Encrypted Relay for Packets; Tailscale-Relay für verschlüsselte Pakete und Verbindungsaufbau |
| Direct IP Access | RustDesk-Funktion, mit der ein Ziel direkt über seine IP-Adresse angesprochen werden kann |
| Endpoint | Netzwerkadresse und Port, unter denen ein Gerät erreichbar sein kann |
| Hole Punching | Koordinierter Verbindungsversuch, um NAT-Zustände für eine direkte Kommunikation zu öffnen |
| Identity Provider | Externer Dienst zur Benutzeranmeldung, beispielsweise über OIDC oder SAML |
| Mesh | Netzwerkstruktur, in der Knoten möglichst direkt miteinander kommunizieren |
| NAT | Network Address Translation; Übersetzung privater und öffentlicher IP-Adressen/Ports |
| Netmap | Lokale Tailscale-Netzwerkkonfiguration mit bekannten Geräten, Schlüsseln, Routen und Richtlinien |
| Peer | Gegenstelle in einer Netzwerkverbindung |
| Relay | Zwischenstation, die Datenpakete zwischen zwei Endpunkten weiterleitet |
| STUN | Session Traversal Utilities for NAT; Verfahren zur Ermittlung der von außen sichtbaren Adresse |
| Tailnet | Privates Tailscale-Netzwerk einer Organisation oder eines Kontos |
| UDP | Verbindungsloses Transportprotokoll, das für NAT-Traversal besonders geeignet ist |
| VPN | Virtual Private Network; logisch privates Netzwerk über einer bestehenden Infrastruktur |
| WireGuard | Schlankes VPN-Protokoll zur verschlüsselten Kommunikation zwischen Peers |

## 5.5 Merksätze

- Tailscale ist ein Mesh-VPN auf Basis von WireGuard.
- Der Koordinationsdienst verteilt Informationen; er ist normalerweise nicht der Datenpfad.
- Direkte Verbindungen werden bevorzugt, DERP ist ein verschlüsselter Fallback.
- NAT-Traversal macht in vielen Fällen manuelle Portweiterleitungen überflüssig.
- RustDesk ist die Fernwartungsanwendung; Tailscale ist der Netzwerkpfad.
- RustDesk über Tailscale-IP und RustDesk über ID sind zwei unterschiedliche Verbindungswege.
