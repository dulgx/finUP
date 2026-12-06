#!/usr/bin/env python3
"""Generate Color Sets in Assets.xcassets from the SENDUP token table (docs/design-system.md §2).

Edit TOKENS below, then run:  python3 scripts/generate_colors.py
Also verifies WCAG contrast for every text/background pair listed in CONTRAST_PAIRS.
"""
import json, os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "SENDUP", "Resources", "Assets.xcassets")
COLORS_DIR = os.path.join(CATALOG, "Colors")

# Primitive brand tokens (SENDUP Tokens v1.0). Semantic tokens below reference these values.
GREEN_400 = "#A8F5D1"   # mint
GREEN_500 = "#00E878"   # brand primary
GREEN_600 = "#00C967"   # pressed
GREEN_700 = "#009E52"
NAVY_950 = "#11182B"
NAVY_900 = "#19233A"
NAVY_800 = "#27344F"
# Dark mode: neutral near-black, not navy and not pure #000 (pure black smears on OLED while
# scrolling and makes card edges harsh). Navy stays the text color on brand green.
INK_950 = "#0A0A0B"
INK_900 = "#161618"
INK_800 = "#1F1F22"
LAVENDER_300 = "#C8C5FF"
WHITE = "#FFFFFF"
SURFACE = "#F6F7FB"

# Semantic tokens — name: (light, dark)
TOKENS = {
    # Surfaces & text
    "Background":      (SURFACE,   INK_950),
    "Surface":         (WHITE,     INK_900),
    "SurfaceElevated": (WHITE,     INK_800),
    "Hairline":        ("#E6E9F0", "#2A2A2E"),
    "TextPrimary":     (NAVY_950,  "#F3F4FA"),
    "TextSecondary":   ("#60697D", "#9A9AA2"),   # brand #667085 darkened for AA on tints
    "TextOnFill":      (WHITE,     WHITE),       # on status fills
    # Brand — green is a FILL color; text on it is always navy
    "PrimaryFill":        (GREEN_500, GREEN_500),
    "PrimaryFillPressed": (GREEN_600, GREEN_600),
    "TextOnPrimary":      (NAVY_950,  NAVY_950),
    "PrimaryText":        ("#007F42", GREEN_500),   # links / tinted text; brand green fails as text on white
    "PrimarySoft":        ("#E0FCEF", "#0E2E21"),
    "BrandMint":          (GREEN_400, GREEN_400),   # not "Mint": clashes with system Color.mint
    "Lavender":           (LAVENDER_300, LAVENDER_300),
    # Status: fill / text / tint
    "SuccessFill": ("#107A4F", "#107A4F"), "SuccessText": ("#107A4F", "#19BB7A"), "SuccessTint": ("#E3F4ED", "#10291E"),
    "WarningFill": ("#986107", "#986107"), "WarningText": ("#986107", "#F5A623"), "WarningTint": ("#FEF4E5", "#33281A"),
    "DangerFill":  ("#CE1D23", "#CE1D23"), "DangerText":  ("#CE1D23", "#ED7F83"), "DangerTint":  ("#FCE9EA", "#36191C"),
    "InfoFill":    ("#1A65D5", "#1A65D5"), "InfoText":    ("#1A65D5", "#73A5EE"), "InfoTint":    ("#E8F0FC", "#15233A"),
    "NeutralFill": ("#60697D", "#60697D"), "NeutralText": ("#60697D", "#9A9AA2"), "NeutralTint": ("#EDEEF0", "#26262A"),
    # Secondary text on brand-green surfaces (masthead): navy family, quieter than TextOnPrimary.
    "TextOnPrimaryMuted": ("#1E3D31", "#1E3D31"),
    # Decorative (charts, progress) — brand semantic values, never for text
    "SuccessDecor": ("#16A36A", "#16A36A"),
    "WarningDecor": ("#F5A623", "#F5A623"),
    "DangerDecor":  ("#E5484D", "#E5484D"),
    "InfoDecor":    ("#4285E8", "#4285E8"),
}

SURFACES = ["Background", "Surface", "SurfaceElevated"]
CONTRAST_PAIRS = (
    [(t, s) for t in ["TextPrimary", "TextSecondary", "PrimaryText"] for s in SURFACES]
    + [("TextSecondary", "NeutralTint")]
    + [(f"{k}Text", s) for k in ["Success", "Warning", "Danger", "Info", "Neutral"] for s in SURFACES + [f"{k}Tint"]]
    + [("TextOnFill", f"{k}Fill") for k in ["Success", "Warning", "Danger", "Info", "Neutral"]]
    + [("TextOnPrimary", "PrimaryFill"), ("TextOnPrimary", "PrimaryFillPressed"), ("TextOnPrimary", "BrandMint"),
       ("PrimaryText", "PrimarySoft"), ("TextPrimary", "PrimarySoft"),
       ("TextOnPrimaryMuted", "PrimaryFill"), ("TextOnPrimaryMuted", "PrimaryFillPressed"),
       ("TextOnPrimaryMuted", "BrandMint")]
)
MIN_RATIO = 4.5


def rgb(hex_):
    h = hex_.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def luminance(hex_):
    def ch(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb(hex_))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    hi, lo = sorted((luminance(a), luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def component(hex_):
    r, g, b = rgb(hex_)
    return {"color-space": "srgb",
            "components": {"alpha": "1.000", "red": f"0x{r:02X}", "green": f"0x{g:02X}", "blue": f"0x{b:02X}"}}


def colorset(light, dark):
    return {
        "colors": [
            {"idiom": "universal", "color": component(light)},
            {"idiom": "universal", "color": component(dark),
             "appearances": [{"appearance": "luminosity", "value": "dark"}]},
        ],
        "info": {"author": "xcode", "version": 1},
    }


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def main():
    failures = []
    for text, bg in CONTRAST_PAIRS:
        for mode in (0, 1):
            r = contrast(TOKENS[text][mode], TOKENS[bg][mode])
            if r < MIN_RATIO:
                failures.append(f"{text} on {bg} ({'dark' if mode else 'light'}): {r:.2f}:1")
    if failures:
        print("Contrast check FAILED:\n  " + "\n  ".join(failures))
        sys.exit(1)
    print(f"Contrast OK: {len(CONTRAST_PAIRS) * 2} pairs ≥ {MIN_RATIO}:1")

    info = {"info": {"author": "xcode", "version": 1}}
    write(os.path.join(CATALOG, "Contents.json"), info)
    shutil.rmtree(COLORS_DIR, ignore_errors=True)
    write(os.path.join(COLORS_DIR, "Contents.json"), {**info, "properties": {"provides-namespace": False}})
    for name, (light, dark) in TOKENS.items():
        write(os.path.join(COLORS_DIR, f"{name}.colorset", "Contents.json"), colorset(light, dark))
    # Global accent = PrimaryText: system tints it as TEXT (links, toggles), so it must pass contrast
    write(os.path.join(CATALOG, "AccentColor.colorset", "Contents.json"), colorset(*TOKENS["PrimaryText"]))
    # AppIcon is owned by scripts/render_app_icon.swift — not touched here.
    print(f"Wrote {len(TOKENS)} color sets to {os.path.relpath(COLORS_DIR, ROOT)}")


if __name__ == "__main__":
    main()
