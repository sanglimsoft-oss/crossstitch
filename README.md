# Cross Stitch Log

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: 십자수 도안 진행표

Open a cross stitch chart you own (PDF or image), line a grid up with it, and mark the stitches you have finished. No account, no network, no ads.

| Charts | Stitching | Threads |
|---|---|---|
| <img src="docs/home.png" width="240" alt="Charts with stitching progress"> | <img src="docs/work.png" width="240" alt="Chart with finished stitches marked"> | <img src="docs/threads.png" width="240" alt="Thread list with owned flags"> |

## Features

- Import a PDF page or an image; very large images are scaled down to 4096 px
- Align the grid by dragging four corners and entering the stitch counts (up to 1000 by 1000)
- Mark stitches by tapping or dragging, with undo and redo; pinch to zoom
- Row and column guides, an "up to here" pin, jump to the next stitch
- Progress, work time and a finish estimate from your own pace
- A map of 10 by 10 sections shaded by progress; tap one to jump there
- Thread list with number, name, screen color and an owned flag
- Keeps the screen on while you stitch; everything is stored on the device
- A small built-in sample chart; English and Korean

Symbols in a chart are not recognised automatically, and no thread brand color tables are included.

- `lib/` — the Flutter app
- `packages/crossstitch_core/` — the logic, in pure Dart

## Build

```sh
flutter pub get
flutter run
```

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.
