# XM5

Alfred 6 workflow that controls Sony WH-1000XM5 headphones from your Mac, in a native Alfred UI panel. No phone and no background app.

Type `xm5` to open the panel.

| Control | Shortcut |
|---|---|
| Noise cancelling, Ambient, Off | ⌘1, ⌘2, ⌘3 |
| Ambient level, Focus on voice | buttons |
| Speak-to-Chat | ⌘S |
| DSEE Extreme | ⌘D |
| EQ preset, Clear Bass and five bands | menu and + / − buttons |
| Apply the EQ | ⌘↩ |
| Refresh | ⌘R |

The panel also shows the battery level and the current codec.

EQ changes stay in the panel until you press **Apply EQ**. Applying them overwrites the **Manual** preset in the headphones. **Load suggested EQ** is a starting point based on [AutoEq](https://github.com/jaakkopasanen/AutoEq)'s correction for the WH-1000XM5, reduced to the bands Sony offers. Adjust it by ear.

## Requirements

- Alfred 6 with the Powerpack
- macOS 13 or later (tested on macOS 27, Apple silicon)
- Python 3 at `/usr/bin/python3`, from Apple's Command Line Tools (`xcode-select --install`)
- WH-1000XM5 paired and connected to the Mac (tested with firmware 2.5.1)

Other Sony models are not supported.

## Install

Download `XM5.alfredworkflow` from [Releases](https://github.com/aliafshany/alfred-xm5/releases/latest) and open it. The first time you open the panel, macOS asks whether **XM5 Helper** can use Bluetooth. Click **Allow**. If you missed it, turn it on in **System Settings > Privacy & Security > Bluetooth** and press ⌘R.

The helper is not notarised, so macOS may block the downloaded copy. You can build it yourself instead, which needs only the Command Line Tools:

```bash
git clone https://github.com/aliafshany/alfred-xm5.git
cd alfred-xm5
./build.sh
open dist/XM5.alfredworkflow
```

## How it works

`xm5.swift` opens Sony's Bluetooth control channel, reads or changes the settings, and closes it again, which takes about 1.5 seconds. It makes no network connections. Alfred has no Bluetooth permission to pass on to the tools it runs, so the helper is packaged as a small app with its own.

It also reads the headphones while [Blue Bloom](https://github.com/jonathanlu98/bluebloom) streams LDAC to them.

If another app holds the control channel, such as Sony's app on a connected phone, the panel may report that it could not open it. This case is untested.

## Credits

The protocol code is ported from [Sound Connect](https://github.com/aecca/sound-connect) (MIT), which builds on [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge) and [SonyHeadphonesClient](https://github.com/mos9527/SonyHeadphonesClient).

Not affiliated with or endorsed by Sony. MIT License.
