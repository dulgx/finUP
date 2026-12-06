#!/usr/bin/env python3
"""Generate Color Sets in Assets.xcassets from the SENDUP v1.2 token table (docs/design-system.md §2.2).

Edit TOKENS below, then run:  python3 scripts/generate_colors.py
Also verifies WCAG contrast for every text/background pair listed in CONTRAST_PAIRS.
"""
import json, os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "SENDUP", "Resources", "Assets.xcassets")
COLORS_DIR = os.path.join(CATALOG, "Colors")

# name: (light, dark)
TOKENS = {
    # Surfaces & text
    "Background":      ("#F6F7FB", "#10172B"),
    "Surface":         ("#FFFFFF", "#171F38"),
    "SurfaceElevated": ("#FFFFFF", "#202A48"),
    "Hairline":        ("#E4E6EE", "#2A3352"),
    "TextPrimary":     ("#171F38", "#F3F4FA"),
    "TextSecondary":   ("#636B7E", "#9AA0AF"),
    "TextOnFill":      ("#FFFFFF", "#FFFFFF"),
    # Brand
    "PrimaryFill":     ("#635BEE", "#635BEE"),
    "PrimaryText":     ("#5850ED", "#948FF3"),
    "PrimarySoft":     ("#EEEDFF", "#2B2F63"),
    "Lavender":        ("#9A91FF", "#9A91FF"),
    # Status: fill / text / tint
    "SuccessFill": ("#157A5B", "#157A5B"), "SuccessText": ("#157A5B", "#20BC8B"), "SuccessTint": ("#E4F7F1", "#193E48"),
    "WarningFill": ("#9C600A", "#9C600A"), "WarningText": ("#9C600A", "#F3A83B"), "WarningTint": ("#FEF5E7", "#433A39"),
    "DangerFill":  ("#CF1E2E", "#CF1E2E"), "DangerText":  ("#CF1E2E", "#EC7C86"), "DangerTint":  ("#FCEBED", "#412B42"),
    "InfoFill":    ("#186DBE", "#186DBE"), "InfoText":    ("#186DBE", "#61A8EB"), "InfoTint":    ("#E9F3FC", "#21375B"),
    "NeutralFill": ("#636B7E", "#636B7E"), "NeutralText": ("#636B7E", "#9AA0AF"), "NeutralTint": ("#F0F1F3", "#2C344C"),
    # Decorative (charts, progress) — never for text
    "SuccessDecor": ("#20B989", "#20B989"),
    "WarningDecor": ("#F3A83B", "#F3A83B"),
    "DangerDecor":  ("#E75C68", "#E75C68"),
    "InfoDecor":    ("#4799E8", "#4799E8"),
}

SURFACES = ["Background", "Surface", "SurfaceElevated"]
CONTRAST_PAIRS = (
    [(t, s) for t in ["TextPrimary", "TextSecondary", "PrimaryText"] for s in SURFACES]
    + [("TextSecondary", "NeutralTint")]
    + [(f"{k}Text", s) for k in ["Success", "Warning", "Danger", "Info", "Neutral"] for s in SURFACES + [f"{k}Tint"]]
    + [("TextOnFill", f"{k}Fill") for k in ["Primary", "Success", "Warning", "Danger", "Info", "Neutral"]]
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
    # Global accent color = brand primary
    write(os.path.join(CATALOG, "AccentColor.colorset", "Contents.json"), colorset("#635BEE", "#948FF3"))
    # Empty single-size app icon placeholder
    write(os.path.join(CATALOG, "AppIcon.appiconset", "Contents.json"),
          {"images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024"}], **info})
    print(f"Wrote {len(TOKENS)} color sets to {os.path.relpath(COLORS_DIR, ROOT)}")


if __name__ == "__main__":
    main()
