# Pacta app icon

`pacta-foreground.svg` is the editable Scheme A “Geometric Covenant Anchor”
brand mark (ADR 0015): a full-bleed royal cobalt `#0B57D0` field, a white
geometric anchor silhouette centered inside the Android adaptive 66% safe zone,
and a warm gold `#F5C451` focus dot. Every element is a pure filled `<path>`
(circles and rounded rectangles are expressed with `A…Z` arcs); the file has no
bitmap, gradient, `<rect>` or `<circle>`.

Regenerate native assets from the repository root:

```powershell
python -m venv build/icon-tools-venv
build/icon-tools-venv/Scripts/python -m pip install pillow==13.0.0 resvg-py==0.5.0
build/icon-tools-venv/Scripts/python scripts/generate_app_icons.py
```

Commit the SVG, generated Android XML/PNG, Windows ICO and `pacta-icon.png`
together. The script only accepts filled paths, so the Android VectorDrawable
and raster exports share identical geometry. `pacta-icon.png` is also the
in-app brand mark rendered by `PactaSplashGate` and 《关于 Pacta》.

## Platform behavior

- Android 26+: adaptive icon. The 1024 canvas maps onto the full 108dp layer,
  so the cobalt field is full-bleed and the centered mark sits at 26.4–81.6dp,
  inside the 66% safe zone (18–90dp). Launcher masks never crop the anchor.
- Android 13+ monochrome: `pacta_launcher_monochrome.xml` keeps the mark only
  (the field path is dropped). Android tints every monochrome path with one
  color, so keeping the field would paint over the anchor instead of masking it.
- Android 31+ and earlier fallbacks: the adaptive background is the brand
  cobalt `#0B57D0` (dark `#082C6C`), matching the field so parallax never shows
  a foreign color. Pre-adaptive launchers use the static PNGs.
- Windows: rounded tile from the prototype, 16, 20, 24, 32, 40, 48, 64, 128 and
  256px ICO sizes, shared by the window, executable and existing tray code.
- Display names are `Pacta`. Package IDs, Dart package name, executable filename
  and internal identifiers remain unchanged to preserve installation identity.

Android behavior reference: [Adaptive icons](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive).
