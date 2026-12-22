# iphone-app/: fuglene på iPhone

En iPhone-app med en widget i tre størrelser. Den viser fuglene som er hørt
i dag, med bilde, klokkeslett og når de ble hørt sist før det. Spill av-knappen
spiller opptaket fuglen ble hørt i, rett fra widgeten. Liten widget viser den
siste fuglen, middels to og stor fem.

Appen har tre faner: **Veggen** viser bildet på rammen, **Fugler** viser alle
fuglene med lyd, og **Statistikk** viser månedens arter, nye arter og når på
døgnet de høres. Trykk på bildet for full skjerm med zoom og deling, og på en
fugl for større bilde, når på døgnet den høres og opptakene av den.

Øverst i Veggen og Fugler velger du dag, felles for begge. Veggen viser da det siste bildet fra den
dagen, og Fugler det som ble hørt.

Før morgenens første fugl vises gårsdagen, med «i går» i overskriften.

## Hvor dataene kommer fra

Alt leses fra webappen på serveren (`tools/frame_server.py`): `/api/fugler`,
`/plansje/<art>.png`, `/lyd/<opptak>.wav`, `/api/images` og `/arkiv/<bilde>.png`. Bare treff med minst 50 %
sikkerhet er med, samme grense som dagsoversikten. Serveren sletter lyden
etter 21 dager, og arter uten tegning får et fuglemerke.

Adressen og `FRAME_TOKEN` legges inn i appen. Tokenet ligger i nøkkelringen
på telefonen. Telefonen må nå serveren: hjemme på WiFi, eller hvor som helst
med Tailscale og adressen `server.tailnettet.ts.net:8090`.

## Kjøre

Krever Xcode og `brew install xcodegen`. Fra denne mappen:

```bash
cp Lokal.example.xcconfig Lokal.xcconfig   # legg inn ditt eget team
xcodegen generate
open Fugler.xcodeproj
```

Bygg-ID-ene `no.fugleramme.fugler` og gruppen `group.no.fugleramme.fugler`
hører til ett Apple-team. Bygger du med et annet, må de byttes i
`project.yml` og `Felles/Oppsett.swift`.

I simulatoren viser startargumentet `-widgeter` alle tre størrelsene i appen,
og `-spill` prøver avspillingen. `-fugler`, `-detalj`, `-statistikk`, `-fullskjerm` og `-bunn` åpner
de andre sidene, `-lyd` spiller første fugl, og `-dato 2026-12-15` velger dag
(alle bare i Debug-bygg).

## Verdt å vite

- **Lyden spilles av appen, ikke widgeten.** `AudioPlaybackIntent` vekker
  appen i bakgrunnen. Derfor har den bakgrunnsmodusen `audio`. Startes lyden i
  appen, settes den på pause når du bytter fane eller forlater appen.
- **iOS bestemmer når widgeten henter nytt.** Den ber om hver halvtime. Å
  åpne appen henter med en gang.
- **Ikonet** er dompapen fra `plates/fugler/pyrrhula-pyrrhula.png`, beskåret
  og lagt på lys grønn bunn.
- **Veggen viser det nyeste bildet i arkivet.** Serveren sier ikke fra hvilket
  bilde som henger der. Sendes et gammelt bilde på nytt fra galleriet, viser
  appen fortsatt det nyeste.
