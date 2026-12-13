"""Generate native icons from the editable SVG; pip install pillow resvg-py."""

from io import BytesIO
from pathlib import Path
import xml.etree.ElementTree as ET

from PIL import Image
import resvg_py


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/branding/pacta-foreground.svg"
RES = ROOT / "android/app/src/main/res"
# Adaptive background colors behind the foreground mark: brand cobalt and its
# dark-mode variant. The foreground XML omits the full-bleed field path so the
# adaptive <background> resource remains active, while legacy/Windows tiles still
# render the full-bleed rounded icon.
LIGHT = "#0B57D0"
DARK = "#082C6C"
# Map the 1024 source canvas onto Android's nominal 72dp visible viewport
# (18..90dp on the 108dp adaptive canvas). At 1.0x scale, the anchor spans
# ~45dp (~62% of the visible icon), staying well inside the 66dp safe zone
# with clean breathing room matching peer launcher icons.
PORTRAIT_SCALE = 1.0
PORTRAIT_X = 0
PORTRAIT_Y = 0
# The first path is the full-bleed brand field. Adaptive foreground & monochrome
# layers drop it so the background color and launcher mask/tinting work cleanly.
BACKGROUND_FIELD = "M0 0H1024V1024H0Z"


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def main():
    svg = ET.parse(SOURCE).getroot()
    paths = list(svg)
    if any(p.tag != "{http://www.w3.org/2000/svg}path" for p in paths):
        raise ValueError("The source must contain only filled paths")
    if any(set(p.attrib) != {"fill", "d"} for p in paths):
        raise ValueError("Paths must use explicit fill and d attributes only")

    # Map the same composition into Android's nominal 72dp visible area.
    # The launcher applies its own mask; the full-bleed field may be cropped by
    # design, while the centered mark stays inside the 66% safe zone.
    unit = 72 / 1024
    vector = ['<vector xmlns:android="http://schemas.android.com/apk/res/android"',
              '    android:width="108dp" android:height="108dp"',
              '    android:viewportWidth="108" android:viewportHeight="108">',
              f'    <group android:scaleX="{PORTRAIT_SCALE * unit}" android:scaleY="{PORTRAIT_SCALE * unit}"',
              f'        android:translateX="{18 + PORTRAIT_X * unit}" android:translateY="{18 + PORTRAIT_Y * unit}">']
    for path in paths:
        if path.attrib["d"] == BACKGROUND_FIELD:
            continue
        vector.append(f'        <path android:fillColor="{path.attrib["fill"]}" '
                      f'android:pathData="{path.attrib["d"]}" />')
    vector += ['    </group>', '</vector>', '']
    write(RES / "drawable/pacta_launcher_foreground.xml", "\n".join(vector))
    # The monochrome layer is tinted with a single color, so it keeps the mark
    # only: a full-bleed field path would erase the anchor instead of masking it.
    monochrome = ['<vector xmlns:android="http://schemas.android.com/apk/res/android"',
                  '    android:width="108dp" android:height="108dp"',
                  '    android:viewportWidth="108" android:viewportHeight="108">',
                  f'    <group android:scaleX="{PORTRAIT_SCALE * unit}" android:scaleY="{PORTRAIT_SCALE * unit}"',
                  f'        android:translateX="{18 + PORTRAIT_X * unit}" android:translateY="{18 + PORTRAIT_Y * unit}">']
    for path in paths:
        if path.attrib["d"] == BACKGROUND_FIELD:
            continue
        monochrome.append(f'        <path android:fillColor="#FFFFFF" '
                          f'android:pathData="{path.attrib["d"]}" />')
    monochrome += ['    </group>', '</vector>', '']
    write(RES / "drawable/pacta_launcher_monochrome.xml", "\n".join(monochrome))
    write(RES / "mipmap-anydpi-v26/ic_launcher.xml", '''<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/pacta_launcher_background" />
    <foreground android:drawable="@drawable/pacta_launcher_foreground" />
    <monochrome android:drawable="@drawable/pacta_launcher_monochrome" />
</adaptive-icon>
''')
    for qualifier, color in [("values", LIGHT), ("values-night", DARK),
                             ("values-v31", LIGHT),
                             ("values-night-v31", DARK)]:
        write(RES / qualifier / "launcher_colors.xml",
              f'<resources>\n    <color name="pacta_launcher_background">{color}</color>\n</resources>\n')

    # Legacy/Windows surfaces have no adaptive mask: use the rounded tile from
    # the prototype, with the source's own full-canvas composition.
    body = "".join(ET.tostring(p, encoding="unicode") for p in paths)
    tile = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs><clipPath id="tile"><rect width="1024" height="1024" rx="224"/></clipPath></defs>
<g clip-path="url(#tile)">{body}</g></svg>'''
    rendered = Image.open(BytesIO(resvg_py.svg_to_bytes(svg_string=tile))).convert("RGBA")
    for density, size in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)]:
        rendered.resize((size, size), Image.Resampling.LANCZOS).save(
            RES / f"mipmap-{density}/ic_launcher.png")
    rendered.save(ROOT / "windows/runner/resources/app_icon.ico", format="ICO",
                  sizes=[(n, n) for n in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
    rendered.save(ROOT / "assets/branding/pacta-icon.png")


if __name__ == "__main__":
    main()
