# crossstitch_core

Pure Dart logic for tracking progress on a cross stitch chart.

- Align a grid with a photo of your chart from its four corners, and convert
  between stitches, image points and a zoomed, panned screen.
- Mark stitches by tap, drag or rectangle, with undo and redo.
- Progress overall, per 10 x 10 section and per row, an "up to here" pin and
  the next stitch to make.
- Work sessions, stitches per day and an estimated finish date.
- A thread list you fill in yourself, and finished and cut fabric sizes.

## Usage

```dart
final calibration = GridCalibration(
  topLeft: const Point2(32, 40),
  topRight: const Point2(980, 52),
  bottomRight: const Point2(964, 1310),
  bottomLeft: const Point2(20, 1296),
  columns: 120,
  rows: 160,
);
var grid = DoneGrid(120, 160);
final cell = calibration.cellAtScreen(const Point2(200, 300), ViewTransform());
if (cell != null) grid = grid.mark([cell]);
final progress = ChartProgress(grid, pin: cell);
print('${progress.overall.percent}% done, next ${progress.nextCell()}');
final saved = jsonEncode(progress.toJson());
```

## Limits

- Charts are at most 2000 x 2000 stitches.
- The four corners must form a convex quadrilateral. Lens distortion and
  curled paper are not corrected.
- No image processing or file access: the app supplies those.
- No thread maker color charts are included.
- Every stitch is one full cross; partial stitches are not tracked.
- A session that runs past midnight counts on the day it started.

## License

Apache-2.0. See `LICENSE` and `NOTICE`.
