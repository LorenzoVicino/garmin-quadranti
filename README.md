# Quadranti per Garmin Forerunner 165

Tre quadranti Connect IQ fatti in casa per il **Forerunner 165** (schermo AMOLED rotondo 390×390):
**Modulare**, **Anelli** e **Curve**. Sono gratuiti, non sono sullo store Garmin: si copiano
sull'orologio con il cavo USB.

| Modulare | Anelli | Curve |
|---|---|---|
| ![Modulare](anteprime/modulare.png) | ![Anelli](anteprime/anelli.png) | ![Curve nei dieci colori](anteprime/curve.png) |

Le immagini sono anteprime del disegno: sull'orologio i dettagli possono cambiare un po'.

## I quadranti

- **Modulare**: data e batteria in alto, ora grande, riquadro con meteo e calorie, tre anelli per
  passi, Body Battery e stress.
- **Anelli**: tre archi grandi attorno all'ora per passi, Body Battery e stress, con meteo, calorie e
  batteria al centro.
- **Curve**: tre barre che scendono da sinistra e piegano verso i valori (calorie di oggi, Body
  Battery, passi; la barra delle calorie è piena alla media degli ultimi sette giorni). Ore
  inclinate e sfumate, minuti in bianco, secondi piccoli, data, meteo e batteria. Il colore si
  sceglie sull'orologio fra dieci coppie: viola e arancio, ciano e verde, rosso e giallo, blu e
  rosa, bosco e oliva, fondente e cacao, bianco e argento, navy e azzurro, bordeaux e rosso, oro e
  bronzo.

In tutti e tre:

- **Tocco prolungato**: tenendo premuto un dato si apre la schermata Garmin collegata (passi, Body
  Battery, meteo, batteria...). Il tocco semplice sui quadranti non è disponibile alle app esterne.
- **Sempre acceso**: si vede solo l'ora a contorno grigio, spostata di qualche pixel ogni minuto per
  non rovinare lo schermo AMOLED. Su Curve l'ora è grande, con le ore sopra i minuti, e sotto ci
  sono data, temperatura e batteria.

## Installarli sull'orologio

1. Scarica i file `.prg` dalla pagina **Releases** di questo repository: `MODULARE.prg`,
   `ANELLI.prg`, `CURVE.prg` (anche uno solo).
2. Collega l'orologio al computer con il cavo USB.
3. In Esplora file apri **Forerunner 165 → Memoria interna → GARMIN → Apps** e copia lì i file.
4. Scollega l'orologio. Sul quadrante tieni premuto **SU**, vai su **Quadrante** e scegli quello che
   vuoi.

Su Curve il colore si cambia dalle impostazioni del quadrante, nello stesso menu.

Funzionano solo sul **Forerunner 165**: non sono compilati per altri modelli (nemmeno per il 165
Music, che per Garmin è un dispositivo diverso).

## Per chi vuole modificarli

Serve il kit Connect IQ di Garmin (SDK 9.3 o più recente, con il dispositivo Forerunner 165)
installato con l'SDK Manager, più Java e [uv](https://docs.astral.sh/uv/) per gli script Python.
I comandi sono per WSL con l'SDK installato su Windows; da Linux o Mac cambia solo il percorso.

```bash
# ~/.Garmin/ConnectIQ deve puntare alla cartella dell'SDK Manager (%APPDATA%\Garmin\ConnectIQ)
S=$(ls -d ~/.Garmin/ConnectIQ/Sdks/connectiq-sdk-win-* | sort | tail -1)
```

**Chiave sviluppatore**: ogni `.prg` va firmato. Generane una tua (non è nel repository) e tienila:
per aggiornare un quadrante già installato serve la stessa chiave.

```bash
mkdir -p keys
openssl genrsa -out keys/developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in keys/developer_key.pem -out keys/developer_key.der -nocrypt
```

**Compilare** (dalla cartella del quadrante):

```bash
java -Dfile.encoding=UTF-8 -jar "$S/bin/monkeybrains.jar" -o bin/modulare.prg -f monkey.jungle -y keys/developer_key.der -d fr165
cd anelli && java -Dfile.encoding=UTF-8 -jar "$S/bin/monkeybrains.jar" -o bin/anelli.prg -f monkey.jungle -y ../keys/developer_key.der -d fr165
cd curve && java -Dfile.encoding=UTF-8 -jar "$S/bin/monkeybrains.jar" -o bin/curve.prg -f monkey.jungle -y ../keys/developer_key.der -d fr165
```

**Provare nel simulatore**: avvia `simulator.exe` dalla cartella `bin` dell'SDK su Windows, poi da
WSL `tools/carica-simulatore.sh <file.prg>` (resta attivo finché il quadrante gira). Lo script
trova l'SDK da `~/.Garmin/ConnectIQ`; in alternativa imposta `CIQ_HOME` e `CIQ_SDK`.

### Come sono fatti

- Modulare è nella radice, Anelli in `anelli/`, Curve in `curve/`, ognuno con un suo id: possono
  stare tutti sull'orologio insieme.
- I font sono bitmap generati dal font Inter con `tools/make_fonts.py` (Modulare e Anelli:
  `tools/make_fonts.py fonts-src resources/fonts` oppure `... anelli/resources/fonts anelli`) e
  `tools/make_fonts_curve.py`. I file `.ttf` di Inter vanno messi in `fonts-src/`
  (`Inter-Bold.ttf`, `Inter-SemiBold.ttf`).
- Curve usa immagini già pronte per le barre piene e per le cifre delle ore, una serie per colore,
  con la sfumatura retinata sui colori a 16 bit dello schermo. La parte vuota delle barre la disegna
  l'orologio sopra l'immagine, con un unico poligono per pezzo.
- L'orologio taglia ogni carattere al suo spazio, e le cifre inclinate sporgono. Per questo i font
  di Curve danno a ogni cifra più spazio, e le distanze vere stanno in `curve/metrics.json` e
  `curve/source/CurveGlyphs.mc` (generato).
- Le misure di Curve stanno solo in `tools/curve_geom.py` (con `S` si ingrandisce tutto il disegno):
  `make_bitmaps_curve.py` le scrive in `curve/source/CurveLayout.mc` per l'orologio. Dopo una
  modifica vanno rilanciati tutti e quattro i comandi qui sotto.

```bash
uv run --with pillow python tools/make_fonts_curve.py fonts-src curve/resources/fonts
uv run --with pillow python tools/make_icons_curve.py curve/resources/drawables
uv run --with pillow python tools/make_bitmaps_curve.py
uv run --with pillow python tools/preview_curve.py      # anteprima in design/proposta-curve.png
```

## Licenza

Il codice è sotto licenza MIT (`LICENSE`). I font bitmap sono ricavati da
[Inter](https://github.com/rsms/inter), distribuito con la SIL Open Font License 1.1
(`LICENSE-INTER.txt`).

Progetto personale, non collegato a Garmin. Garmin, Forerunner e Connect IQ sono marchi di Garmin.
