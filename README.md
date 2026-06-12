# PitWall 🏁

> Luister als een F1 race engineer — stuur elke app naar z'n eigen oor.

## ⬇️ Installeren (voor gebruikers)

1. Ga naar de [Releases-pagina](../../releases/latest)
2. Download **PitWall.dmg**
3. Open de DMG en sleep PitWall naar je Programma's-map
4. Start PitWall — het vlaggetje 🏁 verschijnt in je menu bar

> **Eerste keer openen:** macOS blokkeert de app omdat die niet via de App Store is
> geïnstalleerd. Oplossing: ga naar **Systeeminstellingen → Privacy & Beveiliging**,
> scroll naar beneden en klik op **Toch openen**. Dit is eenmalig.

---

## Wat kan PitWall?

- **Per-app audio routing** — stuur bijv. Spotify naar links en een call naar rechts, met eigen volumeslider per app
- **Now Playing** — artwork, tracknaam en artiest voor Spotify en Apple Music, met play/pauze en skip
- **Spotify-extra's** — playlist-snelkoppelingen en ±15 sec springen (handig bij podcasts)
- **Auto-mute** — vallen je AirPods weg, gaat je Mac slapen of vergrendelt je scherm? Alles pauzeert vanzelf
- **Pomodoro timer** — tikt mee in de menu bar, met notificaties
- **To-do lijst** — altijd één klik weg, bewaard tussen herstarts
- **Onboarding** — bij de eerste start legt PitWall de wetenschap achter ruimtelijk luisteren uit (ook terug te vinden via het ?-icoon)

Vereist **macOS 14.4 of nieuwer**.

---

## Eerlijke beperkingen

| Feature | Beperking |
|---|---|
| Track-info & artwork | Alleen Spotify en Apple Music |
| Echte pauze | Spotify, Music, VLC, QuickTime, TV, Podcasts — browsers worden gemute |
| Playlists | Handmatig een link toevoegen (Spotify's lokale API kan geen bibliotheek uitlezen) |
| Afspeelsnelheid | Alleen QuickTime |
| Eén AirPod uit je oor | Niet detecteerbaar — auto-mute reageert op volledige disconnect, slaap en lock |

---

## Voor ontwikkelaars

<details>
<summary>Bouwen vanuit broncode</summary>

Vereist macOS 14.4+ en de gratis Command Line Tools (geen Xcode):

```bash
xcode-select --install   # eenmalig
cd PitWall
chmod +x scripts/*.sh
./scripts/build.sh
open dist/PitWall.app
```

Snel updaten tijdens ontwikkelen:

```bash
./scripts/update.sh
```

### Release uitbrengen

```bash
git tag v1.1
git push origin v1.1
```

GitHub bouwt automatisch de DMG en publiceert de release via Actions.

</details>
