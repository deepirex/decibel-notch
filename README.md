# Decibel

A small Mac app that shows how loud your surroundings are, right beside the notch. It works much like the Noise app on Apple Watch, with the reading always in view.

**[Download Decibel](https://github.com/deepirex/decibel-notch/releases/latest)** for macOS 14 or later. It's free, and the [install steps](#install) take about a minute.

![Decibel showing the sound level beside the MacBook notch](docs/notch.png)

## See it in use

[![Watch the 35-second video: Decibel for parents, students, remote workers, teachers, musicians and creators](docs/promo-poster.jpg)](https://github.com/deepirex/decibel-notch/raw/main/docs/promo.mp4)

A 35-second look at Decibel in a nursery, a library, a café, a classroom, a drum room and a podcast studio. Click the picture to download the video and watch it.

## What you see

**Beside the notch**, five level bars and the live reading, for example `42 dB`, sit just to its left. The bars stay green below 80 dB, turn amber from 80 to 90 dB and red above 90 dB. These are the same levels the Apple Watch uses for its noise warnings.

**In the menu bar**, clicking the waveform icon opens a panel with:

- a large live reading and a plain label: Quiet, OK, Loud or Very loud
- a chart of the last five minutes, with a dotted line at 80 dB
- today's average and today's peak
- settings for showing the notch display, opening at login, and calibration
- Pause, which turns the microphone off, and Quit

On a Mac without a notch, the display appears as a small tab at the top centre of the screen.

**On your desktop**, a widget in three sizes shows the reading, the last hour as one bar per minute, and today's average and peak. The glow and the bars take the colour of the current zone. To add it, right-click the desktop, choose **Edit Widgets…** and search for Decibel.

![The Decibel widget in small, medium and large sizes](docs/widget.png)

The widget updates every 5 seconds, which is as often as macOS redraws a widget at its app's request. It shows the average of those 5 seconds, so it can differ by a few dB from the notch, which updates many times a second. If you pause Decibel the widget shows Off, and if the app isn't running it says Not updating.

## Install

Decibel needs macOS 14 or later. It runs on Apple silicon and Intel Macs.

### Download the app

1. Download **Decibel.zip** from the [latest release](https://github.com/deepirex/decibel-notch/releases/latest) and double-click it to unzip.
2. Drag **Decibel** into your Applications folder.
3. Open Decibel. macOS will say it can't check the app for malicious software, because Decibel isn't notarized by Apple. Click **Done**.
4. Open **System Settings → Privacy & Security**, scroll down to the message about Decibel, and click **Open Anyway**. Enter your Mac password if asked.
5. Decibel opens and asks for the microphone. Click **Allow**.

You only do steps 3 and 4 once. Notarization needs a paid Apple developer account, so this project skips it for now. If you'd rather not approve an app this way, building it yourself works just as well, and the full source is here to read.

### Or build it on your Mac

An app you build yourself opens without the warning. You need Apple's Command Line Tools (`xcode-select --install`). Then run:

```bash
curl -fsSL https://raw.githubusercontent.com/deepirex/decibel-notch/main/install.sh | bash
```

This downloads the source, builds it, installs it to `~/Applications` and opens it. If you'd rather do it by hand:

```bash
git clone https://github.com/deepirex/decibel-notch.git
cd decibel-notch
./build.sh --install
open ~/Applications/Decibel.app
```

Each new build has a new signature, so macOS may ask for microphone access again after an update.

## How it measures

1. The microphone delivers sound as a steady stream of samples, tens of thousands per second.
2. Each sample passes through an A-weighting filter (IEC 61672). This turns down low sounds such as fan, fridge and air-conditioner hum, the way human hearing does. The Apple Watch reports A-weighted levels too, which is why its readings are labelled dBA.
3. About twelve times a second, the app takes the RMS (the average strength) of the latest samples and converts it to decibels.
4. A fixed offset turns the microphone's scale into everyday sound levels: around 30 to 40 dB for a quiet room and around 60 dB for conversation.
5. Readings are averaged over about one second, the "Slow" setting on sound level meters, so short sounds such as a cough nudge the number without making it jump.

The filter matches the A-weighting standard within 0.7 dB from 31 Hz to 8 kHz.

## Calibration

The offset was tuned on a 16-inch MacBook Pro against an Apple Watch Series 8. Microphones differ between Mac models, so your Mac may read a few dB high or low.

To match your Watch:

1. Open the Noise app on your Watch and place it next to your Mac.
2. In a room with steady sound, compare the two readings for about 30 seconds.
3. Open Decibel's menu bar panel and use the Calibration buttons until the numbers match.
4. Check again with louder steady sound, such as music at a normal volume. If the two now differ, choose a value between the two settings.

A difference of 2 to 3 dB between any two meters is normal, partly because of where each microphone sits.

## Privacy

Sound is measured on your Mac and immediately discarded. No audio is ever recorded, saved or sent anywhere, and the app makes no network connections. The panel's chart keeps the numbers for the last ten minutes in memory.

For the widget, Decibel saves one small file of numbers, `~/Library/Application Support/Decibel/widget.json`: the current level, today's average and peak, and one average per minute for the last hour. The widget runs in Apple's sandbox and can read only that file.

## Good to know

- While Decibel is listening, macOS shows its orange microphone indicator in the menu bar. Pause turns the microphone off, and the indicator goes away.
- The notch display takes about 90 points of menu bar to the left of the notch. The right side stays clear, because macOS shows its microphone indicator there. In an app with many menus, the last one may sit behind the display.
- Readings are estimates from a laptop microphone. Decibel is not a certified sound level meter, so please don't rely on it for workplace safety or medical decisions.

## Licence

MIT. See [LICENSE](LICENSE).
