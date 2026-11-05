# PhantomCam

**PhantomCam** is an original jailbreak tweak that replaces your iPhone's camera
feed — in every app — with a video from your gallery, a still photo with subtle
"hand-held" motion, or a **live stream from your Windows PC**. It is my own
implementation with the same feature set as LordVCAM (it is **not** a copy of
that closed-source product, and it contains none of its code).

Built and packaged for: **iOS 17.0.x · Dopamine 3.x (rootful) · arm64**
(Dopamine 2.x rootless on iOS 15–16 is also supported — see "Building from source").

## v1.1.0 — what's new

- **Round bubble, always there** — an AssistiveTouch-style neon camera bubble
  sits on the right edge of every app. Drag it vertically; tap it to open the
  full settings panel without leaving the app.
- **Framing controls** — move the feed with **arrow buttons** (← ↑ → ↓, tap ⌂
  to recenter), **zoom** 1.0x–3.0x, and a **Mirror ⇄** switch to flip the image.
- **Filters** — **brightness − / +** steppers, contrast and color (saturation)
  sliders. Changes apply live, in every app at once.
- **Hand-held shake** — toggleable realistic wobble + strength slider.
- **Camera realism engine** — real iPhone camera output carries sensor noise
  and tone processing that clean video files lack. The realism slider adds:
  - per-frame **luma grain** (changes every frame, like real sensor readout),
  - faint **chroma noise**,
  - a fixed **PRNU-like pattern** layer (same every frame, like pixel
    non-uniformity),
  - an optional **Smart HDR-style tone curve** (lifted shadows, soft highlight
    rolloff) plus a subtle lens vignette.
  Together these make a gallery clip or a PC stream look like it was captured
  live by the phone's own camera instead of pasted in.

---

## What you get

| Piece | Installed to | What it does |
|---|---|---|
| `PhantomCam.dylib` | `/Library/MobileSubstrate/DynamicLibraries/` | The camera hook — injected into every app, swaps the camera frames |
| `PhantomCam.app` | `/Applications/` | Controller app on your home screen (pick video/photo, all settings) |
| `PhantomCamHelper` | `/usr/bin/` + LaunchDaemon | Root helper that stores the config and tells every running app instantly |
| config storage | `/var/mobile/Library/PhantomCam/` | Your clip, photo and settings |

Everything ships in **one .deb** — installing it adds all of the above and resprings.

---

## Install

1. Get `PhantomCam_1.1.0_iphoneos-arm.deb` onto the phone (iCloud Drive, Safari
   download, `scp`, or a USB file transfer).
2. Open **Filza**, navigate to the .deb, tap it → **Install**.
   (Or in Sileo/Zebra: *Files* tab → open the deb.)
3. The device resprings when done. You'll find **PhantomCam** on your home
   screen (may take one more respring/uicache to appear).
4. **Relaunch any app you want it active in** — apps only get the tweak's hook
   on their next launch after installation.

### Requirements
- iPhone with A12 chip or newer, jailbroken with **Dopamine** (iOS 17.0–17.5.x rootful)
- Tweak needs `mobilesubstrate`/ElleKit — already present on Dopamine
- For PC streaming: phone and PC on the same Wi-Fi network

---

## Quick start (gallery video)

1. Record a clip of yourself with the real camera first (front camera, the
   framing you'd normally have on a call). Keep it 10–60 s.
2. Open **PhantomCam** → *Feed source: Video* → **Choose video from Photos…**
   → pick the clip. The app copies it to `/var/mobile/Library/PhantomCam/`.
3. Flip the big switch **ON**.
4. Open FaceTime / WhatsApp / Zoom / Instagram / TikTok / any camera app →
   your video plays, seamlessly looped, in place of the real camera.
5. Tap the **round bubble** on the right edge (or press **Vol ↑ then Vol ↓
   within 1 s**) to open the quick menu — position arrows, zoom, mirror,
   brightness −/+, filters, grain — without leaving the app.

### Modes
- **Video** — gallery clip, seamless loop, full GPU pipeline (Metal/CoreImage).
- **Photo** — a still photo with *Live Motion* wobble so it reads as "live".
- **Stream** — live feed from your PC over Wi-Fi (see below).

---

## PC streaming (Windows)

PhantomCam receives a standard **MJPEG stream** — all you need on the PC is one
`ffmpeg` command (no OBS plugin, no extra software).

**1. Find your PC's IP address:** `ipconfig` → *IPv4 Address* (e.g. `192.168.1.50`).

**2. Pick one:**

```bat
:: stream your webcam (list device names with: ffmpeg -list_devices true -f dshow -i dummy)
ffmpeg -re -f dshow -i video="Integrated Webcam" -vf scale=1280:-2 -q:v 4 -f mpjpeg -listen 1 http://0.0.0.0:47789/stream

:: stream any video file from your PC
ffmpeg -re -i C:\videos\me_talking.mp4 -vf scale=1280:-2 -q:v 4 -f mpjpeg -listen 1 http://0.0.0.0:47789/stream

:: stream your PC screen
ffmpeg -re -f gdigrab -framerate 30 -i desktop -vf scale=1280:-2 -q:v 4 -f mpjpeg -listen 1 http://0.0.0.0:47789/stream
```

**3. On the iPhone:** PhantomCam (or the quick menu) → *Stream* →
`http://192.168.1.50:47789/stream` → **Connect PC stream**.
The tweak auto-reconnects if the stream drops.

*Windows Firewall may ask for permission the first time — allow it on private
networks. First run needs ffmpeg installed (`winget install ffmpeg`).*

---

## How it works (for the curious)

- The tweak is injected into every app (`com.apple.UIKit` filter). It hooks
  `-[AVCaptureVideoDataOutput setSampleBufferDelegate:queue:]` and swaps in a
  proxy that renders a decoded frame **into the camera's own pixel buffer**
  (BGRA direct on GPU, or BGRA→NV12 via vImage for YCbCr buffers), so apps
  receive perfectly normal sample buffers — same resolution, same timestamps,
  same color format.
- All framing/filtering/realism effects run as one Metal-accelerated
  CoreImage chain per frame (transform → CIColorControls → tone curve →
  noise layers → vignette).
- The config lives outside app sandboxes, so a small root daemon
  (`PhantomCamHelper`) owns `/var/mobile/Library/PhantomCam/config.plist`,
  serves it on `127.0.0.1:47777` (loopback only — nothing is reachable from
  your network), and broadcasts a Darwin notification so every app reloads
  settings instantly.
- Still-photo capture (taking a photo in the Camera app) and a few apps that
  use fully private camera pipelines are **not** replaced in this version —
  live video feeds are.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| Bubble / menu doesn't appear | Relaunch the app after install/respring. Use Vol ↑ ↓ or the PhantomCam app as fallback. |
| App banner "Helper not reachable" | `launchctl load /Library/LaunchDaemons/com.phantomcam.helper.plist` via SSH, or reinstall the deb. |
| Video doesn't play | Use a plain MP4 (H.264/HEVC) recorded by the Camera app; re-pick it in the app. |
| Image edges visible when panning | Panning is clamped to the overscan margin; press ⌂ to recenter. |
| Only some apps show the feed | Apps must be relaunched after coverage changes; a few apps use private camera stacks. |
| Stream won't connect | Same Wi-Fi? Firewall? Test the URL in phone Safari — you should see a raw image stream. |
| Disable everything | Big switch OFF in the app or quick menu. Uninstall removes all components. |

---

## Building from source

```bash
# Linux or macOS with Theos (https://theos.dev)
git clone --recursive https://github.com/forgames115/PhantomCam
cd PhantomCam
export THEOS=~/theos
make package FINALPACKAGE=1
# -> packages/com.phantomcam.phantomcam_1.1.0_iphoneos-arm.deb
```

- Target: `iphone:clang:16.5:15.0`, `ARCHS=arm64`, rootful layout.
- **Rootless** (Dopamine 2.x, iOS 15–16, `/var/jb` builds):
  `THEOS_PACKAGE_SCHEME=rootless make package FINALPACKAGE=1`.

Project layout:

```
PhantomCam/
├── control                     Debian package metadata
├── layout/                     files copied verbatim (LaunchDaemon, DEBIAN scripts)
├── tweak/                      the tweak: hooks, frame engine, filters, bubble, panel, gesture, IPC
├── helper/                     root daemon (config store + loopback JSON API)
├── app/                        controller app (UIKit, code-only UI, PHPicker)
└── shared/                     PCConfig / PCIPC shared by all three targets
```

---

## Honest notes & responsible use

- This was **built and packaged in a clean cross-toolchain environment, but not
  tested on physical hardware**. If a hook needs adjusting for a specific app,
  the source is small and annotated; the main hook lives in `tweak/Tweak.x`
  and `tweak/PCFrameInjector.m`.
- Use PhantomCam only where a virtual camera is appropriate: content creation,
  privacy, fun. Don't use it to deceive people in ways that harm them, and
  never to bypass identity verification, exams, or security checks — that's
  fraud in most jurisdictions. The realism grain is a cosmetic feature that
  makes feeds look natural on camera; it is not a forensic evasion tool.
- Battery: the pipeline runs only while an app is actively requesting camera
  frames, and it's hardware-accelerated, but expect somewhat more battery use
  during long calls, same as any camera-heavy use.
