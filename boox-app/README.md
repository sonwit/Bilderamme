# boox-app/: fuglene på et lesebrett

En liten Android-app for Onyx Boox Go Color 7. Den henter bildene som
allerede ligger åpent på nettsiden og i repoet, og setter dem på brettet:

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
brettet på USB:

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
./gradlew assembleDebug
$ANDROID_HOME/platform-tools/adb install -r app/build/outputs/apk/debug/app-debug.apk
```

Åpne appen én gang etterpå, så den faste jobben blir planlagt.

## Verdt å vite

- **App Freeze:** Boox slår av nyinstallerte apper. «Dagens fugl» må unntas
  under Apps, App Management, App Freeze.
- **Hvile og avslått** settes med signalet `onyx.action.SCREENSAVER`, som
  Boox sin startskjerm (`com.onyx`) tar imot. Det er ikke dokumentert. Vi
  fant det i firmware 4.2, og en oppdatering kan fjerne det.
- **Ett filnavn per art i hvile:** Boox kopierer hvilebildet én gang per
  filnavn. Med samme navn hver gang ble den første fuglen stående
  (22. desember 2026). Endres utseendet på bildene, må filnavnet også endres.
