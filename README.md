# YoloControl Ultra — Android LAN Controller for YoloBox Ultra

Modern, responsive Android remote-control app for the **YoloLiv YoloBox Ultra** video switcher over your local Wi-Fi / LAN network.

## Download APK
Download the latest compiled Android APK directly from the **[GitHub Releases](../../releases/latest)** page (`YoloControl-Ultra-v1.0.0-release.apk`).

## Features
- **Dual-Engine Local Network Protocol**:
  - **Control WebSocket API (Port `8889`)**: Real-time state sync (`/subscriber`), low-latency action dispatch (`/`), heartbeat keepalive (`/heartbeat`), device specification discovery (`/specification`), and auto-reconnect probing (`/test`).
  - **Web Control WebSocket & HTTP API (Ports `8887` & `8080`)**: Session cookie authentication, live scene thumbnails, individual audio mixer faders, and live device health telemetry.
- **LAN Auto-Discovery**: Scans your local Wi-Fi subnet automatically to find YoloBox Ultra devices on ports `8889` & `8887`, plus manual IP entry and saved device history.
- **Built-in Demo / Simulator Mode**: Test every switcher pad, tally indicator, fader, scoreboard, and telemetry metric without hardware attached.
- **Complete Switcher Control**:
  - **Video Switcher & Director Mode**: 10 video source pads with 4-state tally (`PGM` Red, `PVW` Blue, `MULTI` Green), `TAKE (PVW → PGM)`, Switch Mode (`PVW → PGM` / `Direct Cut`), Director Take FX (`Cut`/`Fade`/`Wipe`), `Program Max`.
  - **Transitions & Outputs**: `FTB` (Fade to Black), 11 transition effects, 6 duration presets (`0.2s`–`2.0s`), `Auto Switch`, `VFA`, and `HDMI OUT 1` / `HDMI OUT 2` mode selectors.
  - **Stream & Record**: Persistent `GO LIVE` (with running timer & accidental-stop confirmation) and `REC` controls.
  - **Audio Mixer & BGM**: Program Audio mute, Audio Fade, PGM & Monitor volume controls, per-channel Audio Mixer faders (`0–100%`, `ON/MUTE`, `AFV`), and full BGM Music Deck.
  - **Overlays, Scoreboard & Comments**: 10 overlay toggles, full Sports Scoreboard (`+1/+2/+3`, `-1/-2/-3`, timer show/start/pause), and Live Comments (`Feature` / `Hide`).
  - **Production Tools**: Multicam Replay 2.0 (`Start/Stop`, `Capture`, `Play Last`, `Mark In/Out`), PTZ Presets (`P1–P5`), Local Video / PDF / Image slide controls, and YoloBox screen tab switcher.
- **Modern Responsive UI**: Broadcast dark theme with tactile haptic feedback, adapting seamlessly between Android phones (Bottom Navigation Bar) and tablets/landscape (Navigation Rail + multi-column studio grids).

## Build from Source
```bash
flutter pub get
flutter test
flutter build apk --release
```
