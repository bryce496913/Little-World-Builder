# Pass 072F — Performance optimization

Written by Claude on top of `main` after PR #82. There's no Mac or iPhone here, so these are the two findings from
`BuilderPerformanceBaseline.md` that are safe to fix from code alone. Nothing was measured, and no improvement
is claimed until the baseline traces are run before and after.

1. **Thumbnail decoding (finding 2).** `Model.loadThumbnail` decoded every full 800–1254 px PNG for a 92 pt card.
   At full size that's about 262 MiB of pixels for the whole catalog. It now uses ImageIO
   `CGImageSourceCreateThumbnailAtIndex`, which decodes straight to at most 300 px (about 92 pt @3x), roughly
   24 MiB for the catalog. The PNG files are unchanged and no cache is added. The test checks that every shipped
   thumbnail decodes at 276–300 px.
2. **Builder exit (finding 1).** Leaving the builder now cancels the `SceneEvents.Update` subscription, which
   retained the AR view and ran per-frame placement/lighting work, and pauses that view's AR session. Re-entry
   already builds a new view, session and subscription in `makeUIView`.

Not changed: collision preparation, restore cancellation and playback teardown. These need Instruments traces
first, per the baseline.

## iPhone checks
- Browse every category. Thumbnails look sharp, and Allocations/footprint while browsing should be lower than on
  the previous build.
- Leave and re-enter the builder six times. Placement, lighting, the Debug localized lights and Pause All still
  work after each re-entry. The memory graph should show no growing number of `CustomARView`/`ARSession`
  instances, and the camera stops (the indicator goes off) when outside the builder.
