# boox-app/: fuglene på Android og lesebrett

Android-utgaven av [`../iphone-app/`](../iphone-app/), med de samme tre fanene:
**Veggen** viser bildet på rammen, **Fugler** viser fuglene med lyd, og
**Statistikk** viser måneden. Øverst i Veggen og Fugler velger du dag, felles
for begge. Trykk på en fugl for større bilde og de siste opptakene. Lyden
settes på pause når du bytter fane eller forlater appen.

Den virker på Android 12 og nyere. Trykk på tannhjulet for å legge inn
adressen til webappen (`tools/frame_server.py`) og `FRAME_TOKEN`. Telefonen må
nå serveren: hjemme på WiFi, ellers gjennom VPN. Tokenet gir også lov til å
lage nye bilder og sende dem til rammen, så ikke gi det videre.

**Dele appen:** sett `FRAME_LESETOKEN` på serveren, og kopier
`lokal.example.properties` til `lokal.properties` med adressen og lesetokenet.
Da er begge deler med i APK-en, og den andre trenger ikke legge inn noe.
Lesetokenet kan leses ut av APK-en, men kan bare se fugler, lyd og bildearkivet.

## På et Boox-brett

Appen er først laget for Onyx Boox Go Color 7. Bare der setter den også bilder
på brettet. De hentes åpent fra nettsiden og repoet, uten serveren:

| Når | Bilde | Byttes |
|---|---|---|
| Hjem-skjerm | Dagens fugleplansje som bakgrunn | når det kommer en ny |
| Hvile | En tilfeldig fugl som er hørt siste måned | hvert døgn |
| Avslått | Den mest hørte fuglen siste uke | hvert døgn |

En fast jobb ser etter nytt hver tredje time når det er nett. Åpner du
appen, henter den med en gang og trekker en ny fugl. Bare arter med egen
tegning på nettsiden kan vises i hvile og avslått.

## Kjøre

Krever JDK 17 og Android SDK, som `../kamera-app/`. Fra denne mappen, med
telefonen eller brettet på USB:

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
./gradlew assembleRelease
$ANDROID_HOME/platform-tools/adb install -r app/build/outputs/apk/release/app-release.apk
```

Åpne appen én gang etterpå. På Boox planlegges den faste jobben da.

## Verdt å vite

- **Nøkkelen** er debug-nøkkelen på maskinen som bygger. Bygges appen på en
  annen maskin, må den gamle avinstalleres først.
- **targetSdk 36 med vilje.** Fra 37 krever Android 17 en egen tillatelse for
  å nå serveren på hjemmenettet.
- **App Freeze:** Boox slår av nyinstallerte apper. «Dagens fugl» må unntas
  under Apps, App Management, App Freeze.
- **Hvile og avslått** settes med signalet `onyx.action.SCREENSAVER`, som
  Boox sin startskjerm (`com.onyx`) tar imot. Det er ikke dokumentert. Vi
  fant det i firmware 4.2, og en oppdatering kan fjerne det.
- **Ett filnavn per art i hvile:** Boox kopierer hvilebildet én gang per
  filnavn. Med samme navn hver gang ble den første fuglen stående
  (22. desember 2026). Endres utseendet på bildene, må filnavnet også endres.
