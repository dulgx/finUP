# FinUP — Design System v1.5

**Product:** FinUP — mobile lending app (formerly SENDUP; Xcode project, target and folders keep the `SENDUP` name)  
**Platform:** iOS 26.0+ (iPhone)  
**UI technology:** SwiftUI  
**Visual direction:** Modern Minimal Fintech · Bold Editorial · Friendly Digital Banking (Art Direction v1.0)  
**Primary layout language:** Bento Grid  
**Localization:** Mongolian (₮, mn-MN)  
**Themes:** Light + Dark (both first-class)  
**Related:** [Functional requirements](functional-requirements.md) · [Logo](brand/sendup-logo.png)

---

## 0. Changelog

### v1.5 — 6 December 2026 · Rename to FinUP + editorial refresh

| # | Area | Change | Reason |
|---|---|---|---|
| 1 | Brand | Product name **SENDUP → FinUP** (home-screen name, Face ID text, receipts, consent copy). The "UP" app icon and green/navy palette are unchanged. Xcode project, target, bundle ID and folders keep `SENDUP`. | Product decision. Trademark/App Store clearance still to be confirmed (A-01). |
| 2 | Typography | All navigation titles heavy italic (UIKit appearance); `metric` and `sectionTitle` bold italic. | Art Direction "Bold Editorial" was only visible on the Home greeting and hero amount. |
| 3 | Icons | Tab icons unified: `house`, `wallet.bifold`, `arrow.left.arrow.right.circle`, `bell`, `person.crop.circle`. | Mixed glyph weight and dated `banknote`. |
| 4 | Home / Loans | Compact header, discreet toggle on the balance card, full-width primary pay CTA, richer progress, dated recent activity; product discovery moved into the Зээл tab. | UX review. |

### v1.4 — 6 December 2026 · Art Direction v1.0 + Phase 03

| # | Area | Change | Reason |
|---|---|---|---|
| 1 | Buttons | Height 50 → **54 pt** (tertiary 44 pt); radius `control` (12) → **`button` = `lg` 16**. Press: scale 0.97 + `AppMotion.press` (120 ms). | Art Direction: buttons 52–56 pt, radius 14–16, press 100–150 ms. |
| 2 | Cards | Cards get a **1 pt `hairline` border**; shadow only on `.featured` (hero) cards (`AppElevation.sm`), standard cards are flat. Radius stays `xl` 20. | Art Direction: radius 20, subtle border, minimal shadow. |
| 3 | Typography | `display` = largeTitle **heavy italic**; new `heroTitle` = title heavy italic (greeting name, brand lines). Hero amounts use `display`. | Art Direction: "Bold Editorial" — bold italic for amounts and headings. |
| 4 | Motion | New `AppMotion.press` (0.12 s) and `AppMotion.countUp` (0.5 s smooth); hero amounts count up on change. | Art Direction: press 100–150 ms, count-up 400–600 ms. |
| 5 | Color | Ratio fixed at **70 / 20 / 10** (neutral surfaces / navy text / green accent). No full-green backgrounds, no colorful cards; gradient only on the single brand promo card. | Art Direction. |
| 6 | Home | Phase 03 Home dashboard and loan details implemented (§6.9). | Roadmap Phase 03. |

### v1.3 — 6 December 2026 · SENDUP brand

| # | Area | Change | Reason |
|---|---|---|---|
| 1 | Color | Brand moved from indigo `#635BEE` to **SENDUP green `#00E878` + navy `#11182B`** (SENDUP Tokens v1.0). Primitive and semantic tokens are now separate (§2.1, §2.2). | New brand identity and logo. |
| 2 | Color | Green is a **fill-only** color. Text on it is always navy (`textOnPrimary`, 10.8:1). Green-as-text uses `primaryText` `#007F42` (light). | `#00E878` is 1.64:1 against white; white text on green fails WCAG. |
| 3 | Color | Brand status colors (`#16A36A`, `#F5A623`, `#E5484D`, `#4285E8`) become the `decor` role; `text`/`fill` roles derived from them reach ≥ 4.7:1. `textSecondary` `#667085` → `#60697D`. | Brand values are 2.0–3.9:1 as text on white. |
| 4 | Color | Dark theme uses a neutral near-black ink scale (v1.6): `ink-950` `#0A0A0B` background, `ink-900` `#161618` surface, `ink-800` `#1F1F22` elevated. Not pure `#000`. Navy stays the text color on green. | Green mastheads read stronger on neutral black than on navy; pure black smears on OLED while scrolling. |
| 5 | Shape | Radius scale renamed to match Figma: `sm 8 · md 12 · lg 16 · xl 20 · 2xl 24`. | Tokens v1.0 principle: Figma variables and code share names. |
| 6 | Elevation | Shadows `sm / md / lg` from brand tokens. | Brand tokens. |
| 7 | Brand | Mint → green 110° gradient (`AppGradient.brand`) for brand highlights only. | Brand tokens §6. |
| 8 | Typography | **SF Pro confirmed** as the app typeface; the brand proposal (Inter + Noto Sans) is not used in the iOS app (§3). | Native Cyrillic coverage, automatic Dynamic Type, no bundled fonts, Apple-native feel. |

### v1.2 — 6 December 2026

| # | Area | Change | Reason |
|---|---|---|---|
| 1 | Color | Every semantic color now has three roles: `fill`, `text`, `tint`. Text roles were darkened (light) / lightened (dark) to reach ≥ 4.7:1. | v1.1 status colors were 2.0–3.5:1 on white and failed WCAG AA for text. |
| 2 | Color | `Text Secondary` changed from `#81899C` to `#636B7E` (light) / `#9AA0AF` (dark). | `#81899C` was 3.3–3.5:1 on light surfaces. |
| 3 | Color | Full Dark palette added; colors are defined in the Asset Catalog with Any / Dark appearances. | v1.1 defined only two dark colors, and `static let` colors did not adapt to the theme. |
| 4 | Platform | Minimum deployment target fixed at **iOS 26.0**. | Liquid Glass APIs (`glassEffect`, `.glass`, `.glassProminent`) are iOS 26+. One target removes the need for parallel fallback UI. |
| 5 | Typography | Every style maps to a Dynamic Type text style. SF Pro Rounded is used only for hero amounts. | Fixed point sizes conflicted with Dynamic Type; v1.1 text and example disagreed on rounded vs default design. |
| 6 | Tokens | Spacing and radius tables and Swift code now match one-to-one; semantic layout tokens added. | v1.1 table had 9 spacing values, code had 6 with different names. |
| 7 | Bento | `LazyVGrid` + `gridCellColumns` example replaced with a working `BentoRow` layout. | `gridCellColumns` only works inside `Grid`; in `LazyVGrid` it is ignored. |
| 8 | Money | Single `MoneyFormat` rule: `Decimal` storage, 0 fraction digits, `10,000,000 ₮`. | `.currency(code: "MNT")` output depends on locale and shows 2 decimals. |
| 9 | Components | Added `AmountProvenance` (estimated / indicative / confirmed), `MaskedAmount` (discreet mode), overdue dashboard state, Neutral status color. | Required by the Definition of Done and Part II but previously undefined. |
| 10 | Tokens | Added elevation, separator, icon size, touch target, motion, and haptics tokens. | Missing in v1.1. |

---

## 1. Product vision

Build a complete mobile lending experience that feels native to iOS, communicates financial information clearly, and makes important actions fast and predictable.

### Design principles

1. **Bento-first composition** — organize the home dashboard and feature landing pages into modular, responsive cards.
2. **Apple-native interaction** — use familiar iOS navigation, gestures, controls, typography, and accessibility behavior.
3. **Selective Liquid Glass** — reserve glass materials for navigation, toolbars, floating controls, and transient overlays.
4. **Financial clarity** — prioritize loan balance, available limit, next payment, fees, and total repayment.
5. **Fast task completion** — keep common tasks such as applying, repaying, and checking a schedule easy to reach.
6. **Trust and security** — make consent, confirmation, transaction status, and audit history explicit.
7. **Modular architecture** — add new loan products and services without redesigning the entire application.

---

## 2. Visual identity

### 2.1 Primitive tokens

Raw brand values. **Never used directly in feature code** — only semantic tokens (§2.2) reference them.

| Token | HEX | Notes |
|---|---|---|
| `green-400` (Mint) | `#A8F5D1` | Gradient start, soft accent |
| `green-500` | `#00E878` | Brand primary |
| `green-600` | `#00C967` | Pressed state |
| `green-700` | `#009E52` | |
| `navy-950` | `#11182B` | Brand navy, text, text on green |
| `navy-900` | `#19233A` | Reserved (was dark surface) |
| `navy-800` | `#27344F` | Reserved (was dark elevated surface) |
| `ink-950` | `#0A0A0B` | Dark background |
| `ink-900` | `#161618` | Dark surface |
| `ink-800` | `#1F1F22` | Dark elevated surface |
| `lavender-300` | `#C8C5FF` | Secondary accent |
| `white` | `#FFFFFF` | |
| `surface` | `#F6F7FB` | Light background |

### 2.2 Semantic color tokens

All colors are **Color Sets in `Assets.xcassets`** with *Any* and *Dark* appearances. Code never uses raw HEX.

The Color Sets are generated by `scripts/generate_colors.py`, which holds the primitive and semantic tables and fails if any text pair drops below 4.5:1. To change a color, edit the script and this section together, then re-run the script.

#### Surfaces and text

| Token | Light | Dark | Usage |
|---|---|---|---|
| `background` | `#F6F7FB` | `#0A0A0B` | Screen background |
| `surface` | `#FFFFFF` | `#161618` | Cards, inputs |
| `surfaceElevated` | `#FFFFFF` | `#1F1F22` | Sheets, cards on cards, popovers |
| `hairline` | `#E6E9F0` | `#2A2A2E` | Dividers, card borders (decorative) |
| `textPrimary` | `#11182B` | `#F3F4FA` | Main content |
| `textSecondary` | `#60697D` | `#9A9AA2` | Supporting content |
| `textOnFill` | `#FFFFFF` | `#FFFFFF` | Text on **status** fills |

#### Brand

| Token | Light | Dark | Usage |
|---|---|---|---|
| `primaryFill` | `#00E878` | `#00E878` | Primary button, selected control, nav accent |
| `primaryFillPressed` | `#00C967` | `#00C967` | Pressed primary button |
| `textOnPrimary` | `#11182B` | `#11182B` | Text and icons on `primaryFill`, `mint`, `lavender`, gradient |
| `primaryText` | `#007F42` | `#00E878` | Links, tinted labels, icons on surfaces; also the app `AccentColor` |
| `primarySoft` | `#E0FCEF` | `#0E2E21` | Selected surfaces, subtle emphasis |
| `mint` | `#A8F5D1` | `#A8F5D1` | Brand accent, gradient start (asset `BrandMint` — `Mint` clashes with system `Color.mint`) |
| `lavender` | `#C8C5FF` | `#C8C5FF` | Secondary accent |

> **Rule:** never put white text on green. In SwiftUI this includes `.buttonStyle(.borderedProminent)` / `.glassProminent` tinted green — set `.foregroundStyle(AppColors.textOnPrimary)` explicitly.

#### Status — four roles per color

- **`fill`** — solid background with `textOnFill` (destructive button, strong badges).
- **`text`** — text and icons on `surface`, `background`, or its own `tint`.
- **`tint`** — soft background for badges and notice cards.
- **`decor`** — the brand value; charts, progress bars, illustration only. **Never text.**

| Status | `fill` (both) | `text` Light | `text` Dark | `tint` Light | `tint` Dark | `decor` |
|---|---|---|---|---|---|---|
| Success | `#107A4F` | `#107A4F` | `#19BB7A` | `#E3F4ED` | `#10291E` | `#16A36A` |
| Warning | `#986107` | `#986107` | `#F5A623` | `#FEF4E5` | `#33281A` | `#F5A623` |
| Danger | `#CE1D23` | `#CE1D23` | `#ED7F83` | `#FCE9EA` | `#36191C` | `#E5484D` |
| Info | `#1A65D5` | `#1A65D5` | `#73A5EE` | `#E8F0FC` | `#15233A` | `#4285E8` |
| Neutral | `#60697D` | `#60697D` | `#9A9AA2` | `#EDEEF0` | `#26262A` | — |

### 2.3 Verified contrast

Calculated with the WCAG 2.x relative-luminance formula by `scripts/generate_colors.py` (80 pairs, both themes). Every text pair is ≥ 4.5:1 (AA); the design target is ≥ 4.7:1.

| Pair | Ratio |
|---|---:|
| `textOnPrimary` (navy) on `primaryFill` (green) | 10.77:1 |
| `textOnPrimary` on `primaryFillPressed` | 8.03:1 |
| `textOnPrimary` on `mint` | 14.0:1 |
| `textPrimary` on `surface` (dark) | 14.25:1 |
| `textPrimary` on `surfaceElevated` (dark) | 11.32:1 |
| `primaryText` on light surfaces and `primarySoft` (worst case) | ≥ 4.7:1 |
| `textSecondary` on all surfaces and tints (worst case, both themes) | ≥ 4.7:1 |
| Status `text` on its own `tint` and all surfaces (worst case, both themes) | ≥ 4.7:1 |
| `textOnFill` on status fills | ≥ 5.1:1 |
| ❌ White on `#00E878` (not allowed) | 1.64:1 |
| ❌ `#00E878` as text on white (not allowed) | 1.64:1 |

### 2.4 Color usage rules

- Use semantic tokens only; never reference HEX in feature code.
- Green is for **actions and brand accents**, not for large data surfaces. Keep financial content on neutral surfaces.
- Text on green, mint, lavender, or the brand gradient is always navy (`textOnPrimary`).
- Never communicate a financial status by color alone; pair it with a label and an icon (§6.6).
- Green `primaryFill` is not a "success" color. Paid / approved states use `success`, so brand accents are not mistaken for status.
- Any new color pair must be added to `generate_colors.py` `CONTRAST_PAIRS`.

### 2.5 Brand gradient

`AppGradient.brand`: `#A8F5D1 → #00E878`, 110°.

- Use for brand highlights, promotional banners, and selected states only.
- Never on every button or card; never behind financial figures or dense text.
- Text on it is navy.
- Not shown on overdue or declined states (Part II §20C).

### 2.6 Logo

[`brand/sendup-logo.png`](brand/sendup-logo.png) — navy italic wordmark with a mint→green gradient plate behind **UP**. The supplied file is on a white background; a transparent version and a dark-mode variant (white wordmark) are needed before it is used on navy surfaces.

**App icon (placeholder):** the logo's "UP" mark — navy field, mint→green sheared plate, navy heavy-italic "UP" — rendered by `scripts/render_app_icon.swift` into `AppIcon.appiconset` (1024 px, opaque, no alpha). Replace with the designer's final icon when available; iOS 26 dark and tinted icon variants are still to be designed.

---

## 3. Typography

Use **SF Pro** (system font) for all text. Use **SF Pro Rounded** only for `display` amounts. Every style is bound to a Dynamic Type text style so it scales with the user's setting.

> **Decision (v1.3):** the iOS app uses **SF Pro**, not the brand proposal of Inter + Noto Sans. SF Pro covers Mongolian Cyrillic natively, scales with Dynamic Type without custom code, and keeps the app Apple-native. Inter may still be used in marketing materials and the logo context; the logo is an image asset and is unaffected. Figma files for the iOS app should use SF Pro so designs match the build.

| Token | Text style | Default size | Weight | Design | Typical use |
|---|---|---:|---|---|---|
| `display` | `.largeTitle` | 34 pt | Bold | Rounded | Hero balance / limit |
| `pageTitle` | `.title` | 28 pt | Bold | Default | Screen title (when not using navigation large title) |
| `sectionTitle` | `.title2` | 22 pt | Semibold | Default | Bento section heading |
| `cardTitle` | `.headline` | 17 pt | Semibold | Default | Card heading |
| `metric` | `.title3` | 20 pt | Semibold | Default | Amount inside a metric card |
| `body` | `.callout` | 16 pt | Regular | Default | Main content |
| `supporting` | `.subheadline` | 15 pt | Regular | Default | Supporting information |
| `footnote` | `.footnote` | 13 pt | Regular | Default | Disclosures, helper text |
| `caption` | `.caption` | 12 pt | Regular | Default | Metadata, timestamps |

### Financial typography

- Apply `.monospacedDigit()` to every balance, rate, date, and amount that can update.
- Right-align amounts in lists so digits line up.
- Always display `₮` (see §3.1).
- Never truncate a key financial value. Use `.lineLimit(nil)` or allow wrapping; `.minimumScaleFactor(0.8)` is allowed for `display` only.
- At accessibility text sizes, stack label and amount vertically instead of side by side.

```swift
import SwiftUI

enum AppTypography {
    static let display      = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let pageTitle    = Font.system(.title, weight: .bold)
    static let sectionTitle = Font.system(.title2, weight: .semibold)
    static let cardTitle    = Font.system(.headline)          // semibold by default
    static let metric       = Font.system(.title3, weight: .semibold)
    static let body         = Font.system(.callout)
    static let supporting   = Font.system(.subheadline)
    static let footnote     = Font.system(.footnote)
    static let caption      = Font.system(.caption)
}
```

### 3.1 Money format

One rule for the entire app:

| Rule | Value |
|---|---|
| Storage type | `Decimal` (never `Double`) |
| Fraction digits | 0 |
| Grouping separator | `,` |
| Symbol | `₮` after the number, separated by a non-breaking space |
| Sign | Shown only in transaction lists: `+5,000,000 ₮` / `−450,000 ₮` (U+2212 minus) |
| Rounding | Display only; the server value is the source of truth |
| VoiceOver | “450,000 төгрөг” (the symbol is spoken as a word) |

```swift
import Foundation

enum MoneyFormat {
    // Fixed locale so output does not change with the device's region settings.
    private static let number = Decimal.FormatStyle
        .number
        .locale(Locale(identifier: "en_US"))
        .grouping(.automatic)
        .precision(.fractionLength(0))
        .rounded(rule: .toNearestOrAwayFromZero)

    /// "10,000,000 ₮"
    static func amount(_ value: Decimal) -> String {
        "\(value.formatted(number))\u{00A0}₮"
    }

    /// "+5,000,000 ₮" / "−450,000 ₮"
    static func signed(_ value: Decimal) -> String {
        if value == 0 { return amount(0) }               // no sign on zero
        let sign = value < 0 ? "\u{2212}" : "+"
        return sign + amount(value.magnitude)
    }

    /// Spoken form for VoiceOver.
    static func spoken(_ value: Decimal) -> String {
        "\(value.formatted(number)) төгрөг"
    }
}
```

> The `en_US` locale is used only to pin `,` grouping and digits; it does not affect app language. CLDR `mn_MN` formatting may use a different separator, which is why it is not used here. Cover `MoneyFormat` with unit tests (0, 999, 1,000, 10,000,000, negative, fractional input) before using it in UI.

---

## 4. Spacing, grid, shape, elevation

### 4.1 Spacing scale

4-point base, 8-point primary rhythm. Table and code use the same names.

| Token | Value |
|---|---:|
| `AppSpacing.xxs` | 4 |
| `AppSpacing.xs` | 8 |
| `AppSpacing.sm` | 12 |
| `AppSpacing.md` | 16 |
| `AppSpacing.lg` | 20 |
| `AppSpacing.xl` | 24 |
| `AppSpacing.xxl` | 32 |
| `AppSpacing.xxxl` | 40 |
| `AppSpacing.huge` | 48 |

**Semantic layout tokens**

| Token | Value | Usage |
|---|---:|---|
| `screenMargin` | 16 | Outer horizontal margin |
| `cardGap` | 12 | Gap between bento cards |
| `cardPadding` | 16 | Standard card inner padding |
| `featuredPadding` | 20 | Hero / featured card inner padding |
| `sectionGap` | 24 | Space between bento sections |

### 4.2 Corner radius

All rounded rectangles use `style: .continuous` (Apple squircle).

| Token | Value | Usage |
|---|---:|---|
| `AppRadius.sm` (`radius-sm`) | 8 | Chips, small badges |
| `AppRadius.md` (`radius-md`) | 12 | Inputs and buttons — alias `control` |
| `AppRadius.lg` (`radius-lg`) | 16 | Small cards, shortcut tiles |
| `AppRadius.xl` (`radius-xl`) | 20 | Standard bento cards — alias `card` |
| `AppRadius.xxl` (`radius-2xl`) | 24 | Hero cards, modals, sheets — aliases `feature`, `sheet` |
| `radius-full` | `Capsule()` / `Circle()` | Pills, avatars (no numeric token) |

### 4.3 Elevation and borders

Calm, flat surfaces. Depth comes from surface color, not heavy shadows.

| Level | Light | Dark | Usage |
|---|---|---|---|
| `flat` | `surface`, no shadow | `surface`, no shadow | Default card on `surface` |
| `sm` (`shadow-sm`) | `0 1 2` navy @ 5% | `surface`, no shadow | Cards on `background` |
| `md` (`shadow-md`) | `0 4 12` navy @ 6% | `surfaceElevated`, no shadow | Hero card, floating tiles |
| `lg` (`shadow-lg`) | `0 12 32` navy @ 10% | `surfaceElevated`, no shadow | Custom popovers |
| overlay | System sheet / glass | System sheet / glass | Sheets, menus, floating controls |

CSS blur values are halved for SwiftUI `.shadow(radius:)`.

- Optional hairline: 0.5 pt `hairline` stroke on cards when a card sits directly on `surface`.
- Dark mode never uses shadows for elevation; use `surfaceElevated`.

### 4.4 Icons and touch targets

| Token | Value | Usage |
|---|---:|---|
| `icon.sm` | 16 | Inline with caption / footnote |
| `icon.md` | 20 | Rows, badges |
| `icon.lg` | 24 | Shortcut tiles, toolbar |
| `icon.xl` | 28 | Empty / success states |
| Minimum touch target | 44 × 44 pt | Every tappable element |

Use SF Symbols; scale them with `.imageScale` or `.font` so they follow Dynamic Type.

### 4.5 Bento grid — primary layout system

Bento Grid is the main composition pattern for the dashboard and module landing pages. It should create a clear hierarchy, not a decorative collage.

**Core rules**

- Outer margin: `screenMargin` (16 pt). Card gap: `cardGap` (12 pt).
- Two columns on all iPhone widths at standard text sizes.
- **Collapse to one column when Dynamic Type is an accessibility size** (`AX1`–`AX5`), preserving priority order.
- One dominant hero card per screen section.
- One card = one clear purpose, one primary metric, one action.
- Keep related information together; do not split one financial concept across unrelated cards.
- Cards in the same row have equal height and equal width.
- Avoid nested cards. A card inside a card should be rare.
- Do not use masonry; it makes financial information harder to scan.

**Card types**

| Card type | Span | Purpose |
|---|---|---|
| Hero balance | 2 | Main loan balance or available limit |
| Featured action | 1–2 | Apply, repay, or continue application |
| Metric card | 1 | Next payment, interest, remaining term |
| Progress card | 2 | Repayment progress |
| Activity card | 2 | Recent transactions |
| Shortcut tile | 1 | Frequently used action |
| Notice card | 2 | Important alerts and reminders |
| Product card | 1–2 | Loan product discovery |

**Illustrative dashboard (active loan)**

```text
┌──────────────────────────────────┐
│ Сайн байна уу, Бат      👁  ◯    │
├──────────────────────────────────┤
│  ҮЛДЭГДЭЛ                        │
│  6,500,000 ₮                     │
│  ● Хэвийн           Дэлгэрэнгүй →│
├──────────────────┬───────────────┤
│ ДАРААГИЙН ТӨЛӨЛТ │ ТӨЛӨХ ӨДӨР    │
│ 450,000 ₮        │ 12-р сарын 15 │
│                  │ 9 хоног үлдсэн│
├──────────────────┴───────────────┤
│ ТӨЛӨЛТИЙН ЯВЦ                    │
│ ███████████░░░░░  65%            │
│ Төлсөн үндсэн зээл / Нийт         │
├──────────────────┬───────────────┤
│ Төлөлт хийх      │ Нэмэлт төлөлт │
├──────────────────┴───────────────┤
│ СҮҮЛИЙН ГҮЙЛГЭЭ                  │
│ Төлөлт                −450,000 ₮ │
│ Зээл олгосон        +5,000,000 ₮ │
└──────────────────────────────────┘
```

### 4.6 SwiftUI Bento implementation

`LazyVGrid` does not support column spans (`gridCellColumns` only works inside `Grid`). A dashboard has fewer than ~10 cards, so laziness is unnecessary. Use a vertical stack of full-width cards and `BentoRow` pairs.

```swift
import SwiftUI

/// Two cards side by side with equal width and height.
/// Collapses to a vertical stack at accessibility text sizes.
struct BentoRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.cardGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppSpacing.cardGap))

        layout { content }
            .fixedSize(horizontal: false, vertical: true) // lets children share the tallest height
    }
}

enum CardEmphasis { case standard, featured }

struct BentoCardStyle: ViewModifier {
    var emphasis: CardEmphasis = .standard

    func body(content: Content) -> some View {
        let featured = emphasis == .featured
        content
            .padding(featured ? AppSpacing.featuredPadding : AppSpacing.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                AppColors.surface,
                in: RoundedRectangle(
                    cornerRadius: featured ? AppRadius.feature : AppRadius.card,
                    style: .continuous
                )
            )
    }
}

extension View {
    func bentoCard(_ emphasis: CardEmphasis = .standard) -> some View {
        modifier(BentoCardStyle(emphasis: emphasis))
    }
}

struct BentoDashboard: View {
    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.cardGap) {
                OutstandingBalanceCard()           // span 2, featured

                BentoRow {
                    NextPaymentCard()
                    DueDateCard()
                }

                RepaymentProgressCard()            // span 2

                BentoRow {
                    QuickActionCard(title: "Төлөлт хийх", systemImage: "arrow.left.arrow.right")
                    QuickActionCard(title: "Нэмэлт төлөлт", systemImage: "plus.circle")
                }

                RecentActivityCard()               // span 2
            }
            .padding(.horizontal, AppSpacing.screenMargin)
        }
        .background(AppColors.background)
    }
}
```

---

## 5. Apple Liquid Glass

Liquid Glass is a material for the **interface control layer**, not a background for content. Minimum target is iOS 26, so native glass APIs are used directly without fallback code.

### Where to use it

| Component | Treatment |
|---|---|
| Tab bar | Native `TabView` (system Liquid Glass) |
| Navigation toolbar | Native toolbar (system glass) |
| Floating primary action | `.buttonStyle(.glassProminent)` |
| Floating secondary controls | `.buttonStyle(.glass)` or `.glassEffect()` |
| Sheets and menus | System presentation (automatic material) |
| Loan summary, balances | **Solid surface** |
| Transaction rows | **Solid surface** |
| Forms and input fields | **Solid surface** |
| Financial charts | **Solid surface** |

### Rules

- Never put amounts, tables, disclosures, or contract text on glass.
- Prefer system components; they get glass, Reduce Transparency, and Increase Contrast behavior for free.
- Group adjacent glass controls in a `GlassEffectContainer` so they blend and morph correctly.
- Test every glass control with **Reduce Transparency** and **Increase Contrast** enabled.

```swift
Button {
    // Present the loan application flow
} label: {
    Label("Зээл авах", systemImage: "plus")
}
.buttonStyle(.glassProminent)
.tint(AppColors.primaryFill)
.foregroundStyle(AppColors.textOnPrimary)   // navy on green — never white
```

```swift
GlassEffectContainer {
    HStack(spacing: AppSpacing.xs) {
        Button("Шүүлтүүр", systemImage: "line.3.horizontal.decrease") { }
        Button("Хайх", systemImage: "magnifyingglass") { }
    }
    .buttonStyle(.glass)
}
```

---

## 6. Component library

Every component ships with these states where applicable: **default, pressed, disabled, loading, error**, plus Light / Dark and accessibility-size previews.

### 6.1 Buttons

| Variant | Fill | Text | Notes |
|---|---|---|---|
| Primary | `primaryFill` → `primaryFillPressed` | `textOnPrimary` (navy) | One per screen section |
| Secondary | `surface` + 1 pt `hairline` | `textPrimary` (navy) | Brand: white background, navy text |
| Tertiary | none | `primaryText` | Text-only |
| Destructive | `danger.fill` | `textOnFill` | Always followed by a confirmation |
| Icon button | none / `primarySoft` | `primaryText` | 44 × 44 pt minimum |
| Glass button | system glass | system | Floating controls only (§5) |
| Loading | same as variant | `ProgressView` replaces label | Width does not change; tap disabled |
| Disabled | 40% opacity of variant | | Still readable; add hint text explaining why |

Height: 54 pt (primary / secondary / destructive), 44 pt (tertiary); radius `AppRadius.button` (16). Press state: scale 0.97 + `AppMotion.press` (120 ms).

### 6.2 Inputs

- Amount input (numeric keypad, live `MoneyFormat`, min/max helper text)
- Text input
- Phone number input (`+976`, 8 digits)
- OTP input (6 cells, `.textContentType(.oneTimeCode)`, paste support)
- Search field
- Date picker
- Select / picker
- Checkbox
- Radio group
- Toggle
- Numeric keypad

Input states: default (`surface` + 1 pt `hairline`), focused (`primaryFill` border + 3 pt focus ring at 20% opacity), filled, error (`danger.text` border + message below + icon), disabled.

### 6.3 Financial components

- `LoanSummaryCard`
- `AvailableLimitCard`
- `RepaymentCard`
- `InstallmentTimeline`
- `LoanProgressCard`
- `InterestRateBadge`
- `LoanCalculator`
- `TransactionRow`
- `TransactionDetail`
- `BankAccountCard`
- `FeeBreakdown`
- `RepaymentBreakdown`
- `AmountView` — renders a `Decimal` with `MoneyFormat`, provenance, and masking (§6.4, §6.5)

### 6.0 Implementation (Phase 02)

| Component | File |
|---|---|
| `BentoRow`, `.bentoCard()`, `BentoCardHeader` | `DesignSystem/Components/BentoGrid/Bento.swift` |
| `AppButton`, `AppButtonStyle` (`.app(_:)`), `AppIconButton` | `DesignSystem/Components/Buttons/AppButton.swift` |
| `StatusBadge`, `StatusTone`, domain → badge mapping | `DesignSystem/Components/Feedback/StatusBadge.swift` |
| `AmountView`, `AmountDisplay`, `AmountProvenance`, `DiscreetModeToggle` | `DesignSystem/Components/Amount/AmountView.swift` |
| `EmptyStateView`, `ErrorStateView`, `OfflineBanner`, `AsOfLabel`, `.skeleton(_:)` | `DesignSystem/Components/Feedback/FeedbackStates.swift` |
| `ApplicationStatus`, `LoanStatus`, `PaymentStatus` | `Domain/Models/Statuses.swift` |

- Status enums decode unknown API values to `.unknown` (neutral "Тодорхойгүй" badge) so a new backend state never breaks a screen.
- Only `PaymentStatus.succeeded` uses the success tone; `processing` and `pending` never look paid (FR-141, enforced by a unit test).
- `AsOfLabel` dates are built from calendar components (`12-р сарын 5, 09:05`) because the `mn_MN` locale renders months as Roman numerals (`XII/05`).
- `LoanStatus.writtenOff` shows a placeholder label until Compliance supplies approved wording (FR §9.2).

### 6.9 Implementation (Phase 03) — Home and loan overview

| Piece | File |
|---|---|
| `Loan`, `Installment`, `OverdueInfo`, `ApplicationSummary`, `Eligibility`, `LoanProduct`, `ActivityItem`, `DashboardSnapshot` | `Domain/Models/Dashboard.swift` |
| `DashboardRepository`, `RepositoryError` | `Domain/Repositories/DashboardRepository.swift` |
| `MockDashboardRepository`, `MockScenario` | `Data/Mock/MockDashboardRepository.swift` |
| `HomeLayout`, `HomeHero`, `DueCountdown` (pure, unit-tested) | `Features/Home/HomeLayout.swift` |
| `HomeViewModel` (`loading / loaded / failed`) | `Features/Home/HomeViewModel.swift` |
| Home cards (balance, next payment, due date, progress, overdue hero, limit, promo, products, application stepper, completed, activity, shortcuts) | `Features/Home/HomeCards.swift` |
| `HomeView` | `Features/Home/HomeView.swift` |
| `LoanDetailView`, `InstallmentTimeline` | `Features/Loans/LoanDetailView.swift` |
| `RootTabView`, `LoansView` | `Features/Shell/RootTabView.swift` |

**Hero priority** (one hero per customer, derived in `HomeLayout.make`): overdue → active loan → application in progress → completed loan → new customer.

| State | Cards, in order |
|---|---|
| Overdue | Overdue hero (danger tint, amount, days, Pay now + Help) · balance · activity · help |
| Active loan | Balance (featured) · next payment + due date · repayment progress · Pay / Extra payment · activity · help |
| Application | Application card with 5-step stepper (Илгээсэн → Шалгаж байна → Шийдвэр → Гэрээ → Олголт) · products · help |
| Completed | Closure record (contract, history) · available limit (secondary) · activity · help |
| New customer | Available limit (indicative) · brand promo · products · help |
| Load failure | Error card with reference code + Retry · help |

Rules enforced in code and tests:
- No product promotion while a loan is overdue or open (§20C).
- The app never shows an invented penalty amount; it shows only `confirmedCharges` from the server, otherwise an explanatory line (FR §8.5).
- A failed pull-to-refresh keeps the data already on screen (FR-195).
- Loading shows a skeleton with the same shape as the active-loan dashboard so nothing jumps when data arrives.
- Due dates: `Өнөөдөр`, `Маргааш`, `N хоног үлдсэн`, `N хоног хэтэрсэн`; dates as `12-р сарын 15`.
- Installment rows show principal / interest split and a labelled status badge (not color alone, FR-128).
- DEBUG builds have a ladybug menu on Home to switch `MockScenario`; release builds never include it.

### 6.10 Implementation (Phase 04) — Loan application and verification

| Piece | File |
|---|---|
| `ApplicationSetup`, `CustomerProfile`, `ConsentDocument` / `ConsentRecord`, `DocumentSide`, `IdentityVerificationResult`, `IncomeSource`, `ApplicationSubmission`, `ApplicationReceipt`, `ApplicationMilestone`, `ApplicationDetail` | `Domain/Models/Application.swift` |
| `ApplicationRepository`, `Error.isConnectivityError` | `Domain/Repositories/ApplicationRepository.swift` |
| `MockApplicationRepository` (actor, idempotent submit), `ApplicationMockScenario` | `Data/Mock/MockApplicationRepository.swift` |
| `LoanCalculator`, `LoanEstimate`, `CalculatorRules`, `PercentFormat` (pure, unit-tested) | `Features/Application/LoanCalculator.swift` |
| `ApplicationStep`, `ApplicationRoute`, `ApplicationDraft`, `ApplicationValidator`, `ApplicationSubmissionBuilder`, `ApplicationProgress` (pure, unit-tested) | `Features/Application/ApplicationDraft.swift` |
| `LoanApplicationViewModel`, `ApplicationTrackingViewModel` | `Features/Application/LoanApplicationViewModel.swift` |
| `LoanApplicationFlow` (entry point), `ApplicationStepScaffold`, `ApplicationStepIndicator` | `Features/Application/LoanApplicationFlow.swift` |
| Product, calculator steps | `Features/Application/ProductAndCalculatorSteps.swift` |
| Consent (`ConsentCard`), identity (`DocumentCaptureTile`), income steps | `Features/Application/VerificationSteps.swift` |
| Review, `ApplicationReceiptView`, `ApplicationTrackingView` | `Features/Application/ReviewAndResultViews.swift` |
| `BreakdownRow`, `SummaryRow`, `NoticeCard`, `EditableSectionHeader`, `EstimateDisclaimer` | `Features/Application/ApplicationComponents.swift` |
| **Shared inputs (§6.2):** `AppTextField`, `InputFieldLayout`, `InputMessage`, `.inputChrome(_:)`, `InputFieldState` | `DesignSystem/Components/Inputs/AppTextField.swift` |
| `AppAmountField`, `AmountInputFormatter` | `DesignSystem/Components/Inputs/AppAmountField.swift` |
| `.toggleStyle(.appCheckbox)`, `AppRadioGroup`, `AppStepper` | `DesignSystem/Components/Inputs/SelectionControls.swift` |

**Entry point:** `LoanApplicationFlow(repository: any ApplicationRepository, product: LoanProduct? = nil, onFinish: (ApplicationSummary?) -> Void)`, presented as a sheet or full-screen cover; it owns its `NavigationStack`. `onFinish` receives the submitted application's summary, or `nil` when the customer leaves without submitting. `ApplicationTrackingView(repository:applicationID:)` can also be pushed from any other stack.

**Flow:** Product → Хэмжээ ба хугацаа → Зөвшөөрөл → Хувийн мэдээлэл (ID + document photos + verification) → Орлого → Хянах → Илгээгдлээ → Хүсэлтийн явц. With a preselected product the product step is skipped (5 steps). Every step shows `Алхам n / N` with a segmented bar and pins one primary `AppButton` at the bottom on a solid background.

**Calculator method — equal principal** (matches the mock loan system schedule; a unit test checks they agree):
- Monthly principal = `round(P ÷ n)`; the last installment absorbs the remainder, so principal parts always sum to `P`.
- Monthly interest = `round(remaining × monthly nominal rate)`; rate shown as monthly and annual nominal (`× 12`), never as effective.
- Fee = `round(P × fee%)`, once. Rounding: half up to whole ₮ on every line (`NSDecimalRound .plain`), all `Decimal`.
- One calendar month per period; no day count, holidays, or partial first period — the backend offer is authoritative.
- Every calculator output uses `AmountProvenance.estimated` (≈, secondary color, "Тооцоолсон дүн"), with the non-binding disclaimer and a "Тооцоолсон: HH:mm" timestamp.

**Input components (§6.2):** label above, helper or error below; focused = `primaryFill` 1.5 pt border + 3 pt ring at 20%; error = `danger.text` border + icon in the field + icon and message below; disabled = `neutral.tint` fill, `textSecondary` text. Errors are announced as the field's accessibility hint. `AppAmountField` groups digits live (same format as `MoneyFormat`, `₮` as a suffix), updates its binding on every keystroke, and calls `onEditingEnded` so callers can clamp / snap without fighting the typing. Checkbox, radio, and stepper rows are ≥ 44 pt; the stepper is a VoiceOver adjustable element.

Rules enforced in code and tests:
- Validation errors are shown only after the customer tries to continue from a step; a blocked continue plays the error haptic.
- Required consents are never preselected and each is recorded with kind, version, timestamp, and outcome; marketing is optional and separate (FR-033, FR-034, BR-014).
- Identity: both ID sides must be captured; the backend verification result (not a client callback) unlocks the next step. Changing the register number or a photo clears the result (AC-02).
- All entered data lives in one view model for the whole flow; back navigation and "Засах" on the review step never lose data.
- Submit: one idempotency key per draft, reused on every retry; the button shows a loader and ignores taps while in flight; the mock backend returns the original application for a replayed key (FR-064, FR-194, AC-04).
- After submission the stack is replaced by the receipt (reference, timestamp, status) and back navigation is hidden.
- Offline: a connectivity error shows `OfflineBanner` and keeps the draft; setup failures show `ErrorStateView` with a reference and Retry.
- DEBUG builds label the simulated document capture; no camera or liveness SDK is integrated yet.

### 6.11 Implementation (Phase 05) — Offer, contract, disbursement

| Piece | File |
|---|---|
| `LoanOffer`, `OfferFee`, `MaterialTerm`, `OfferCostSummary`, `OfferMath`, `OfferAcceptance`, `LoanContract`, `ContractConsent`, `SigningChallenge`, `SignatureResult`, `SignedContract`, `BankAccount`, `DisbursementStatus`, `Disbursement` | `Domain/Models/Offer.swift` |
| `OfferRepository`, `OfferFlowError` | `Domain/Repositories/OfferRepository.swift` |
| `MockOfferRepository` (actor), `OfferMockScenario` | `Data/Mock/MockOfferRepository.swift` |
| `OfferExpiry`, `OTPCode`, `ResendTimer`, `ContractSigningGate`, `DisbursementProgress`, status → badge/message (pure, unit-tested) | `Features/Offer/OfferLogic.swift` |
| `OfferFlow` — public entry point, own `NavigationStack` | `Features/Offer/OfferFlow.swift` |
| `OfferView`, `OfferExpiryBanner`, `OfferViewModel` | `Features/Offer/Offer/` |
| `ContractView`, `ContractSignedView`, `SigningSheet` (+ private `OTPCodeField`), `ContractViewModel` | `Features/Offer/Contract/` |
| `DisbursementView`, `DisbursementViewModel` | `Features/Offer/Disbursement/` |
| Feature-local building blocks (`OfferAmountRow`, `OfferTermTile`, `ConsentCheckboxRow`, `OfferResultHeader`, `OfferNotice`, `OfferInfoRow`) | `Features/Offer/OfferComponents.swift` |

```swift
OfferFlow(repository: MockOfferRepository(), applicationReference: "SND-2026-004812") { disbursed in … }
```

Route: offer → contract → signed → disbursement (account → confirm → tracking → result). `onFinish(true)` only after a backend-confirmed `disbursed`.

Rules enforced in code and tests:
- Offer values are `confirmed` (§6.4): hero amount carries the Баталгаажсан badge; nothing on these screens is `estimated`.
- Everything in §8 Financial disclosure is on the offer screen itself: amount, term, monthly nominal rate, effective annual rate (fees included), fees, installment, first payment date, total repayable, total cost, net amount received, full schedule (`InstallmentTimeline`), material terms.
- `OfferCostSummary` is pure `Decimal`: total repayable = installments + fees added to repayment; net received = principal − upfront fees. If the schedule does not add up to the principal the offer cannot be accepted.
- Acceptance sends the exact `version` shown (FR-098). Expired offers are blocked locally and by the backend (AC-05); a newer version shows "Санал шинэчлэгдсэн" and requires review again (FR-099).
- Accept → alert restating amount and total; Decline → destructive confirmation dialog with warning haptic.
- Expiry countdown ticks once per second with `TimelineView`; info tone, warning in the last hour, neutral when expired. VoiceOver reads minutes, not ticking seconds.
- Contract: signing requires the end-of-document marker to scroll into view (or explicit "Гэрээг уншиж танилцсан") **and** every required consent. Marketing consent is in a separate card and never blocks signing (FR-102).
- OTP: one real `TextField` (`.oneTimeCode`, number pad, paste) under six visual cells; digits sanitized; auto-submits on the 6th digit; resend unlocks from a date (`ResendTimer`), no running `Timer`. Wrong code → attempts left; 3 wrong → locked. Server failure → nothing is signed, retry requests a new code.
- Disbursement: unverified accounts are listed but disabled; account numbers masked `•••• 4821`; confirmation alert states amount + bank + masked number. The idempotency key is reused for every retry of the same request and replaced only after a backend-confirmed failure (FR-113). A failed status refresh keeps the last known status with a stale notice — a network error is never shown as a failed disbursement, and only `disbursed` is shown as success (AC-07).
- Success screens: `checkmark` symbol bounce (off with Reduce Motion) + success haptic. Signed contract share via `ShareLink`; PDF and receipt downloads are placeholders until the API exists.
- DEBUG builds show the mock code (`123456`) on the signing sheet.

### 6.12 Implementation (Phase 06)

Repayment flow and transaction history.

| Piece | File |
|---|---|
| `RepaymentPurpose`, `PaymentMethod`, `RepaymentOptions`, `SettlementQuote`, `PaymentNextAction`, `BankTransferDetails`, `PaymentRequest`, `PaymentIntent` | `Domain/Models/Payment.swift` |
| `Transaction` | `Domain/Models/Transaction.swift` |
| `PaymentRepository` (idempotency contract), `TransactionRepository` | `Domain/Repositories/` |
| `MockPaymentRepository` (actor; `MockPaymentOutcome`), `MockTransactionRepository` (`MockTransactionScenario`) | `Data/Mock/` |
| Pure logic: `RepaymentAmountValidator`, `RepaymentAmountResolver`, `PaymentPhase`, `PaymentRetryPolicy`, `PaymentAttemptKey`, `PaymentPollPolicy` | `Features/Repayment/RepaymentLogic.swift` |
| `RepaymentFlowModel`; `RepaymentFlow` (entry), amount / method / review / status screens | `Features/Repayment/` |
| Feature-local components: `DetailRow`, `CopyableValueRow`, `SelectableCard`, `InlineNotice`, private amount field | `Features/Repayment/RepaymentComponents.swift`, `RepaymentFlow.swift` |
| `TransactionFilter`, `TransactionGrouping` (pure); `TransactionsViewModel`; `TransactionsView` (Гүйлгээ tab), `TransactionRow`, `TransactionDetailView`, `StatementRequestSheet` | `Features/Transactions/` |

**Entry points:** `RepaymentFlow(loan:repository:onFinish:)` — sheet with its own `NavigationStack`; `onFinish` gets the last backend `PaymentStatus` (`nil` = nothing submitted). `TransactionsView(repository:)` — tab root with its own `NavigationStack`.

**Flow:** Amount → Method → Review → Status.

| Step | Content |
|---|---|
| Amount | Loan header (outstanding + `AsOfLabel`) · radio cards: overdue (first, when present) · next installment · custom amount (min/max helper, inline error after Continue) · full settlement (server quote with principal / interest / fees and "valid until"; expired quote → Refresh) · allocation note |
| Method | Radio cards: bank app (QPay-style deep links) · bank transfer · saved card (disabled, "Удахгүй" badge) · fee line |
| Review | Featured amount · loan, contract, recipient, method, fee · "counts as paid only after the loan system confirms" notice · primary "Баталгаажуулж төлөх" with lock icon |
| Status | Hero (icon + `StatusBadge` + title + amount + message) · required action card · receipt / payment details with copyable reference · last-checked `AsOfLabel` |

**Status screen mapping (`PaymentPhase`)** — only `.succeeded` uses success color, the check symbol effect, and the success haptic:

| Backend | Phase | Screen |
|---|---|---|
| `created` / `pending` + next action | `requiresAction` | Bank list (open app) or transfer details (copy rows + reference warning) · "Төлбөрөө шалгах" |
| `created` / `pending` / `processing` | `processing` | Spinner, "Боловсруулж байна", auto-poll · after `maxAttempts`: "Хариу удаж байна", **no retry**, "Дахин шалгах" |
| `succeeded` | `succeeded` | Success tint, receipt, "Дуусгах" |
| `failed` / `expired` | `failed` | Danger tint, backend message, "Дахин оролдох" (new attempt) |
| `reversed` / `refunded` | `reversed` | Warning icon, backend message |
| unknown value | `unresolved` | Neutral, "Дахин шалгах", reference for support |

**Duplicate-payment rules** (FR-142, FR-143, AC-10):
- The model generates one idempotency key per attempt (`PaymentAttemptKey`). A submit that fails without an answer keeps the key; "Дахин оролдох" resubmits it and the backend returns the existing intent. The review screen says the retry cannot double-charge.
- Only a known `failed` / `expired` starts a new attempt with a new key, after going back through Review.
- The confirm button uses `AppButton(isLoading:)`; back, cancel, and swipe-to-dismiss are disabled while submitting and once an intent exists.
- Returning to the app from a bank app (`scenePhase == .active`) triggers a status check; the app never infers success from the bank app.

**Transactions:** segmented filter (Бүгд · Төлөлт · Олголт · Шимтгэл; refunds sit under Төлөлт) · month sections `2026 оны 12-р сар` (built from components, newest first) · rows: kind icon, title, date-time, badge for any status other than `succeeded`, signed `AmountView` · skeleton loading in list shape · filter-specific empty state with "Бүгдийг харах" · error with reference · pull-to-refresh keeps data on failure. Detail: featured signed amount + badge, status explanation for non-final states, copyable reference, date, type, method, contract; **Share receipt** (`ShareLink`, plain text) only for `succeeded`. Statement (toolbar `doc.text`) is a placeholder sheet.

**Copy to clipboard:** `CopyableValueRow` — 44 pt icon button, `doc.on.doc` → `checkmark` symbol replace, success haptic, VoiceOver announcement "… хуулагдлаа". Account numbers are copied without spaces.

### 6.13 Implementation (Phase 07)

Profile, notifications, and support (FR §7.19–7.21).

| Piece | File |
|---|---|
| `CustomerProfile`, `VerificationStatus`, `TrustedDevice`, `NotificationPreference(Kind)`, `LegalDocument`, `ProfileSnapshot`, `PhoneMasking` | `Domain/Models/Profile.swift` |
| `AppNotification`, `NotificationCategory`, `NotificationRoute`, `NotificationGroup`, `NotificationInbox` (pure) | `Domain/Models/AppNotification.swift` |
| `FAQItem`, `FAQSearch` (pure), `SupportContact`, `ComplaintDraft`, `ComplaintValidation` (pure), `SupportTicket` | `Domain/Models/Support.swift` |
| `ProfileRepository`, `NotificationRepository`, `SupportRepository` | `Domain/Repositories/` |
| `MockProfileRepository`, `MockNotificationRepository`, `MockSupportRepository`, `MockFeatureOutcome` (`loaded / empty / failure`) | `Data/Mock/` |
| `ProfileView` (tab root), `ProfileViewModel`, `BiometricClient`, personal info, devices, notification preferences, legal document | `Features/Profile/` |
| `NotificationsView` (tab root), `NotificationsViewModel`, `NotificationPermissionClient`, `NotificationRow` | `Features/Notifications/` |
| `SupportView`, `FAQView`, `ContactView` (pushable, no own stack), `ComplaintFormView` (sheet), `SupportLoader<Value>` | `Features/Support/` |

Entry points: `ProfileView(repository:supportRepository:onSignOut:)`, `NotificationsView(repository:onRoute:onUnreadCountChange:)`, `SupportView(repository:)`, `FAQView(repository:)`, `ContactView(repository:)`. The trailing closures are optional; `onRoute` emits a `NotificationRoute` and the shell owns navigation.

Rules enforced in code and tests:
- Phone numbers are always masked: `+976 99•• ••33`; unknown formats show at most the last two digits. VoiceOver reads only the last two digits.
- Inbox groups: `Өнөөдөр` · `Өчигдөр` · `Өмнөх`, newest first, empty groups omitted. Unread = dot **and** semibold title **and** “Уншаагүй” for VoiceOver. Mark-all-read is optimistic and reverts on failure.
- Notification amounts go through `MoneyFormat.amount(_:hidden:)`, so discreet mode covers them.
- The push-permission card appears only for `notDetermined` (system prompt on tap) or `denied` (opens Settings). The app never requests permission on launch or in an initializer.
- FAQ search is case- and diacritic-insensitive and folds `ө → о`, `ү → у`, `ё → е`, `й → и`, so Russian-layout typing still matches. Every query word must match; question matches rank first.
- Complaint form: category, subject (3–80), description (20–1000, live counter, hard cap), attachment placeholder. Errors appear only after the first submit. One idempotency key per form session (FR-194); the reference number is shown on success with a copy action. Cancelling a non-empty draft asks for confirmation.
- Device sign-out, account sign-out, and discarding a complaint draft are confirmed with a destructive `confirmationDialog`. The current device cannot be signed out from the list.
- Biometric sign-in can only be turned on after a successful biometric check; without enrolled biometrics (or without `NSFaceIDUsageDescription`) the row explains why it is unavailable.
- Servicing notification categories (payment reminders, application status, transactions) are shown as mandatory and cannot be turned off.
- Profile load failure replaces only the identity sections; preferences, support, and sign-out stay usable.

### 6.14 Editorial primitives (v1.5)

Code: `SENDUP/DesignSystem/Components/Editorial/Editorial.swift`. These carry the "Bold Editorial" half of the art direction. They stay loud only because they are rare.

| Primitive | Use | Rule |
|---|---|---|
| `mastheadCard()` | The masthead: Home balance (or the available limit for a new customer), Loans lead loan, Transactions month total, Profile header. Brand gradient `BrandMint → PrimaryFill → PrimaryFillPressed`, soft top-left light, deterministic film grain (`GrainNoise`, seeded so it never shimmers), "UP" watermark, green glow | **One per screen.** Sets `onBrandSurface`, so shared components switch to navy `TextOnPrimary` / `TextOnPrimaryMuted` in light and dark mode — never white on green. Pairs are contrast-checked in `generate_colors.py` |
| Masthead figure | `MastheadFont`, 54 pt heavy italic, tracking −1.5, scales with Dynamic Type (capped) | Masthead amount, calendar day, progress percent only |
| `Kicker` / `BentoCardHeader` | 14×3 pt green rule + tracked uppercase label | Must fit on one line in a half-width card; shorten the copy rather than wrap |
| `EditorialSectionHeader` | "01  Төлөлт ······ Бүгд →" with a hairline rule above | Numbered sections on the page background, not inside cards |
| `SegmentedProgress` | One segment per installment; next one outlined | Shows how many installments, not only a ratio |
| `Dateline` | "Ням · 12-р сарын 6" header kicker | Built from components (mn_MN gives Roman-numeral months) |

Lists of past activity sit flat on the page background with hairline rules (editorial table) rather than inside a card.

### 6.4 Amount provenance — estimated vs confirmed

Every amount shown before contract signing carries a provenance. The three kinds must never look the same.

| Provenance | When | Visual treatment | Label |
|---|---|---|---|
| `estimated` | Client-side calculator | `≈` prefix · `textSecondary` amount color · Info badge | Тооцоолсон дүн |
| `indicative` | Pre-assessed limit from server, not yet approved | Info badge · footnote explaining it is not guaranteed | Урьдчилсан дүн |
| `confirmed` | Server-approved offer or contract value | `textPrimary` · `checkmark.seal.fill` icon · Success badge | Баталгаажсан |

```swift
enum AmountProvenance {
    case estimated
    case indicative
    case confirmed
}
```

Never show a `confirmed` badge on a value that came from the client calculator.

### 6.5 Discreet mode — `MaskedAmount`

Optional privacy control (reference: KBC, Part II §17.5).

- Eye toggle (`eye` / `eye.slash`) in the Home toolbar; preference stored in `@AppStorage("hideBalances")`.
- Masked form: `••••• ₮`. VoiceOver reads “Дүн нуугдсан”.
- **Status labels are never hidden.** An overdue loan still shows “Хугацаа хэтэрсэн” with its badge; only the number is masked.
- Tap and hold on a masked amount reveals it for 3 seconds.
- Independently of discreet mode, the app shows a privacy cover (logo on `background`) when `scenePhase != .active`, so balances do not appear in the app switcher.

### 6.6 Status system

| Status | Color role | Icon (SF Symbol) | Label |
|---|---|---|---|
| Approved | Success | `checkmark.circle.fill` | Батлагдсан |
| Paid | Success | `checkmark.circle.fill` | Төлөгдсөн |
| Pending | Warning | `clock.fill` | Хүлээгдэж буй |
| Reviewing | Info | `magnifyingglass.circle.fill` | Шалгаж байна |
| Overdue | Danger | `exclamationmark.triangle.fill` | Хугацаа хэтэрсэн |
| Rejected | Danger | `xmark.circle.fill` | Татгалзсан |
| Failed | Danger | `exclamationmark.circle.fill` | Амжилтгүй |
| Draft | Neutral | `doc.fill` | Ноорог |

`StatusBadge` = `tint` background + `text` color icon and label, `Capsule()`, `caption` weight semibold. Icon is `accessibilityHidden(true)`; the label carries the meaning.

### 6.7 Verification and document components

- `IdentityVerificationCard`
- `OTPVerificationView`
- `IncomeVerificationCard`
- `DocumentUploadCard`
- `ConsentCard`
- `DigitalContractCard`
- `BiometricAuthButton`

### 6.8 System components

- `NotificationCard`
- `StatusBadge`
- `EmptyState`
- `ErrorState`
- `LoadingSkeleton` (uses `.redacted(reason: .placeholder)`)
- `ConfirmationSheet`
- `SuccessState`
- `OfflineBanner`
- `MaintenanceNotice`
- `PrivacyCover`

---

## 7. Information architecture

Five primary destinations in a native `TabView`:

1. **Нүүр** (`house`) — dashboard and quick actions.
2. **Зээл** (`banknote`) — products, applications, active loans, loan details.
3. **Гүйлгээ** (`list.bullet.rectangle`) — payment history, disbursements, statements.
4. **Мэдэгдэл** (`bell`) — reminders, status changes, system messages. Shows an unread badge.
5. **Профайл** (`person.crop.circle`) — identity, accounts, security, preferences, support.

### Module: Home

The home screen composition depends on the customer state (full detail in Part II §20).

| State | Hero card (span 2) | Then |
|---|---|---|
| New customer | Available borrowing capacity (`indicative`) | Products → Calculator → Application status → Help |
| Active loan | Outstanding balance | Next payment + Due date → Progress → Pay now + Extra payment → Activity → Notice (only if needed) |
| **Overdue** | **Overdue notice card** (see below) | Outstanding balance → Pay now + Support → Activity |
| Completed | Loan closed + settlement summary | Contract & history → New loan (secondary) |

**Overdue hero card**

- `danger.tint` background, `danger.text` icon + label “Хугацаа хэтэрсэн”.
- Content: overdue amount (`metric`), days overdue (“12 хоног хэтэрсэн”), charges only if confirmed by the loan system.
- Actions: primary “Одоо төлөх”, secondary “Тусламж авах”.
- No promotional cards, product offers, or celebratory graphics on this screen state.

### Module: Loans

- Loan products
- Eligibility / available limit
- Loan calculator
- New loan application
- Active loans
- Loan details
- Repayment schedule
- Principal balance
- Interest and fees
- Extension request
- Additional repayment
- Full settlement
- Loan history
- Application tracking

### Module: Transactions

- All transactions
- Loan disbursements
- Repayments
- Additional repayments
- Fees and charges
- Refunds
- Transaction details
- Date and type filters
- Receipt download
- PDF statement

### Module: Notifications

- Application status changes
- Approval / rejection
- Repayment reminders
- Overdue notices
- Successful transactions
- Contract and document notices
- Read / unread state
- Notification preferences
- Lock-screen content hides amounts by default

### Module: Profile

- Personal information
- Identity verification
- Phone and email
- Bank accounts
- Cards, where supported
- Income information
- Consent management
- Password and biometric settings
- Discreet mode (hide balances)
- Trusted devices / sessions
- Privacy and security
- Terms and conditions
- FAQ and support
- Complaints and feedback
- Sign out

---

## 8. Loan application journey

```text
Choose product
    ↓
Loan calculator                         ← amounts are `estimated`
    ↓
Identity verification
    ↓
Income verification
    ↓
Credit information consent and check
    ↓
Risk assessment
    ↓
Loan offer and full cost disclosure     ← amounts become `confirmed`
    ↓
Digital contract and signature
    ↓
Disbursement account selection
    ↓
Final confirmation                      ← step-up auth (Face ID / OTP)
    ↓
Disbursement result
```

### Required screens

1. Product selection
2. Loan amount and term
3. Repayment estimate
4. Personal information confirmation
5. OTP verification
6. Identity verification result
7. Income verification
8. Credit information consent
9. Credit assessment status
10. Loan decision
11. Offer details
12. Fee and interest breakdown
13. Contract preview
14. Digital signature
15. Bank account selection
16. Disbursement confirmation
17. Success / failure result

Show a step indicator (“3 / 9”) on every step and allow the user to leave and resume a draft application.

### Financial disclosure

Before the user accepts an offer, clearly show:

- Principal amount
- Nominal interest rate
- Effective annual rate where applicable
- Fees and commissions
- Repayment frequency
- Installment amount
- Total repayment amount
- Due dates
- Late-payment consequences
- Early repayment terms
- Relevant contract conditions

All of these are visible **on the offer screen itself**, not only behind a link. The calculator is an estimate until the server returns the approved offer (§6.4).

---

## 9. Loan calculator

The calculator supports:

- Amount selection (slider + direct input, stepped to the product's increment)
- Term selection
- Interest rate display (state whether nominal / effective, monthly / annual)
- Repayment frequency
- Estimated installment
- Total interest
- Total repayment
- Fees and charges
- Amortization schedule preview

### Calculation requirements

- The backend is the source of truth and uses decimal-safe arithmetic.
- The client calculator uses `Decimal` and the product's configured repayment method (annuity / equal principal).
- Account for rounding rules and payment dates.
- Every calculator output is rendered with `AmountProvenance.estimated`.

---

## 10. Motion, interaction, haptics

| Interaction | Behavior |
|---|---|
| Button tap | Scale 0.97, `AppMotion.micro` |
| Card selection | Subtle highlight / scale 0.98 |
| Tab switching | Native transition |
| Bottom sheet | Native sheet spring |
| Repayment progress | Animate once on first appearance, `AppMotion.standard` |
| Success | Checkmark symbol effect + success haptic |
| Amount update | `.contentTransition(.numericText())` |
| Pull to refresh | Native `.refreshable` |
| Swipe action | Contextual actions; destructive actions require confirmation |
| Loading | Skeleton placeholder |

### Motion tokens

```swift
enum AppMotion {
    static let micro    = Animation.easeOut(duration: 0.18)                // 150–200 ms
    static let standard = Animation.spring(duration: 0.30, bounce: 0.12)   // 250–350 ms
    static let emphasis = Animation.spring(duration: 0.35, bounce: 0.18)
}
```

### Haptics

| Event | Feedback |
|---|---|
| Payment / disbursement success | `.sensoryFeedback(.success, trigger:)` |
| Validation error, failed payment | `.sensoryFeedback(.error, trigger:)` |
| Slider step, picker change | `.sensoryFeedback(.selection, trigger:)` |
| Destructive confirmation | `.sensoryFeedback(.warning, trigger:)` |

### Guidelines

- Do not animate every card when a screen appears.
- With **Reduce Motion**, replace scale/spring with opacity cross-fades (`@Environment(\.accessibilityReduceMotion)`).
- Never delay a financial confirmation or result to finish an animation.

---

## 11. SwiftUI architecture

### Recommended project structure

```text
SENDUP/
├── App/
│   ├── SENDUPApp.swift
│   ├── AppRouter.swift
│   └── AppConfiguration.swift
├── DesignSystem/
│   ├── Tokens/
│   │   ├── AppColors.swift
│   │   ├── AppTypography.swift
│   │   ├── AppSpacing.swift
│   │   ├── AppRadius.swift
│   │   ├── AppElevation.swift
│   │   ├── AppGradient.swift
│   │   ├── AppMotion.swift
│   │   └── MoneyFormat.swift
│   ├── Components/
│   │   ├── Buttons/
│   │   ├── Cards/
│   │   ├── BentoGrid/
│   │   ├── Inputs/
│   │   ├── Navigation/
│   │   ├── Feedback/
│   │   └── Glass/
│   └── Modifiers/
├── Features/
│   ├── Home/
│   ├── Loans/
│   ├── LoanApplication/
│   ├── Verification/
│   ├── Repayments/
│   ├── Transactions/
│   ├── Notifications/
│   ├── Profile/
│   └── Support/
├── Core/
│   ├── Networking/
│   ├── Authentication/
│   ├── Security/
│   ├── Analytics/
│   └── Localization/
├── Domain/
│   ├── Models/
│   ├── UseCases/
│   └── Repositories/
├── Data/
│   ├── DTOs/
│   ├── API/
│   └── Persistence/
└── Resources/
    ├── Assets.xcassets          ← all Color Sets (§2.2)
    └── Localizable.xcstrings
```

### Technology recommendations

| Layer | Technology |
|---|---|
| Minimum OS | iOS 26.0 |
| UI | SwiftUI |
| Design | Apple HIG + Liquid Glass |
| Architecture | Feature-based MVVM |
| Navigation | `NavigationStack` |
| State | Observation / `@Observable` |
| Networking | URLSession + async/await |
| Money | `Decimal` + `MoneyFormat` |
| Secure storage | Keychain |
| Local persistence | SwiftData where appropriate |
| Authentication | Face ID / Touch ID / OTP |
| Push notifications | APNs |
| Localization | String Catalog |

### Design token starter

Tokens are implemented in `SENDUP/DesignSystem/Tokens/` and are the source of truth for code; this document is the source of truth for intent. They are not duplicated here to avoid drift.

| File | Contents |
|---|---|
| `AppColors.swift` | Semantic colors (wraps generated `ColorResource` symbols) |
| `AppGradient.swift` | Brand gradient |
| `AppTypography.swift` | Type scale + `financialFont(_:)` |
| `AppSpacing.swift` | Spacing, `AppIconSize`, `AppHitTarget` |
| `AppRadius.swift` | Radius scale (Figma names) + semantic aliases |
| `AppElevation.swift` | Shadow levels |
| `AppMotion.swift` | Animation tokens |
| `MoneyFormat.swift` | Money formatting (§3.1) |

> Color Set names are PascalCase (`Background`, `SuccessText`, …); Xcode generates the camelCase `ColorResource` symbols. The border color is named `Hairline` rather than `Separator` to avoid confusion with the system separator color.

---

## 12. Accessibility, privacy, and reliability

| Requirement | Expected behavior |
|---|---|
| Dynamic Type | All text uses §3 tokens; bento collapses to one column at AX sizes |
| VoiceOver | Semantic labels; amounts read via `MoneyFormat.spoken`; logical reading order per card (`.accessibilityElement(children: .combine)`) |
| Contrast | Every text pair ≥ 4.5:1 (target 4.7:1), recorded in §2.3 |
| Increase Contrast / Reduce Transparency | Tested on all glass controls |
| Color | Never rely on color alone for status (§6.6) |
| Touch targets | ≥ 44 × 44 pt |
| Privacy | Discreet mode (§6.5); privacy cover in app switcher; no amounts on lock screen by default |
| Authentication | Step-up verification (Face ID / OTP) for disbursement, payment, and account changes |
| Consent | Separate, explicit consent for each relevant purpose |
| Network errors | Explain the issue and provide a safe retry |
| Duplicate actions | Idempotency key per payment / submission; button disabled while in flight |
| Audit history | Preserve transaction and application history |
| Offline state | `OfflineBanner`; disable unavailable actions; show “last updated” time on stale data |
| Localization | Mongolian language and §3.1 money format |

---

## 13. Delivery roadmap

| Phase | Deliverable |
|---|---|
| 01 | Design tokens: Color Sets, typography, spacing, radius, motion, `MoneyFormat` + tests |
| 02 | Core components and Bento primitives (`BentoRow`, `bentoCard`, `StatusBadge`, `AmountView`, buttons, feedback states) — see §6.0 |
| 03 | Home dashboard (all four customer states) and loan overview |
| 04 | Loan application and verification |
| 05 | Offer, contract, and disbursement |
| 06 | Repayment and transaction history |
| 07 | Profile, notification, and support |
| 08 | Accessibility, motion, and QA hardening |

Dark mode and accessibility are built in from Phase 01, not deferred to Phase 08.

### Definition of done

- Every component has default, pressed, disabled, loading, and error states where applicable.
- Every component has SwiftUI previews for Light, Dark, and an accessibility text size.
- Bento cards adapt to all supported iPhone sizes without clipping key financial values.
- All financial values use `MoneyFormat`.
- Estimated, indicative, and confirmed values use the §6.4 treatments.
- Loading, empty, error, offline, and success states are designed.
- VoiceOver, Dynamic Type (incl. AX5), Reduce Motion, Reduce Transparency, and Increase Contrast are tested.
- Sensitive actions have clear confirmation and result states.
- New color pairs are added to §2.3 with a measured ratio.

---

## 14. Final art direction

**FinUP should feel like a premium iOS banking app, not a generic loan form.**

- Bento Grid is the dominant dashboard composition.
- Solid, calm surfaces carry financial information.
- Liquid Glass is selective and reserved for the control layer.
- FinUP green is the signature accent, always paired with navy; it marks actions, not data.
- Typography and spacing establish hierarchy before decoration.
- Every card has a clear information purpose or action.
- Financial transparency and user trust take priority over visual effects.

**Recommended design balance:** 70% clean solid surfaces and structured Bento Grid, 20% typography / data visualization, 10% Liquid Glass and decorative effects.

**Art Direction v1.0 (v1.4):** Modern Minimal Fintech + Bold Editorial + Friendly Digital Banking.
- Color ratio 70 / 20 / 10: neutral surfaces, navy text, green accent.
- Bold italic (heavy) for hero amounts, names, and brand lines; everything else regular SF Pro.
- Buttons 54 pt, radius 16; cards radius 20 with a hairline border; shadow only on hero cards.
- Press feedback 120 ms; hero amounts count up in 500 ms.
- Avoid: heavy gradients, glassmorphism on content, colorful cards, full-green backgrounds.
- Components are product-neutral (amount, status, card, button), so FinUP can grow from lending into a broader financial platform without a redesign.

---

# Part II — Global Fintech UI/UX Research (2026)

**Research date:** 6 December 2026  
**Purpose:** Identify strong international fintech and banking app patterns that can inform the product, interaction, and service design of a modern Mongolian lending app.  
**Scope note:** This is a qualitative product-design benchmark supported by published industry research and official product documentation. It is not a new independent usability test, and it does not claim that one app is objectively the best in every UX category.

## 15. Executive summary

There is no single app that is best at every part of fintech UX. Different products are useful benchmarks for different jobs:

- **KBC Mobile** — broad mobile-banking capability and customizable home experience.
- **Revolut** — visual hierarchy, everyday usability, financial analytics, and flexible money tools.
- **BoursoBank** — digital consumer-credit discovery and an increasingly complete mobile loan journey.
- **Nubank** — straightforward loan simulation, clear cost information, and loan servicing patterns.
- **Monzo** — personal finance organization, account activity, Pots, and home-screen customization.
- **Klarna** — payment schedule visibility, early payment, and payment support in one place.

For a loan-focused app, the recommended direction is a **hybrid**: Revolut-like dashboard clarity, Nubank-like loan simplicity, BoursoBank-like end-to-end digital lending, Monzo-like personalization, and Klarna-like repayment visibility. Use KBC as a reference for the breadth and customization of a mature mobile-banking experience.

## 16. International benchmark: Sia Partners 2026

Sia Partners' *2026 International Mobile Banking Benchmark*, published on 1 October 2026, reviews **146 banking apps across 20 countries** in EMEA, North America, Asia, and Australia. It assesses more than 100 criteria through functionality, user experience, and app-store ratings.

### Published methodology

| Evaluation pillar | Weight | What it covers |
|---|---:|---|
| Functionality | 50% | Daily banking, personal financial management, support, investments, insurance, credit, open and beyond banking |
| User experience | 40% | Convenience and ergonomics, security and anti-fraud, design and look & feel |
| App-store ratings | 10% | Average Google Play and Apple App Store ratings |

The study uses a four-point scale, with criteria adapted to each capability. This means the overall result is **not a pure visual-design ranking**: features, journeys, trust, and external app ratings contribute to the final score.

### Published 2026 overall top three

| Position | App | What the result illustrates |
|---:|---|---|
| 1 | KBC Mobile | Completeness of everyday banking, digital product journeys, and a broad service ecosystem |
| 2 | Revolut | Strong design and everyday usability, with a broad neobank proposition |
| 3 | BoursoBank | High maturity in end-to-end product journeys, including consumer credit, mortgages, and investments |

**Interpretation:** Use this as a current international mobile-banking benchmark, not as proof that KBC is the best specialist lending app or that Revolut is the winner on every individual UX criterion. The report describes three different routes to digital leadership: ecosystem breadth, everyday experience, and complete product journeys.

## 17. App case studies

### 17.1 Revolut — financial overview and analytics

**Best used as a reference for:** dashboard information hierarchy, self-service financial analytics, and context-rich account views.

Observed product patterns from Revolut's official help documentation:

- Spending and income values are summarized for the selected period.
- Users can compare the current period with a previous period.
- Analytics include bar, pie, and line chart views.
- On supported iOS experiences, data can be sorted by category, merchant, country, currency, or card.
- Users can choose preset or custom reporting periods and manage categories.

**Design lessons for the lending app**

1. Put the most decision-relevant amount first: outstanding principal, amount due, or available borrowing capacity depending on the customer's state.
2. Let users move from a summary metric into the transactions or schedule behind it.
3. Offer meaningful filters for repayment history: date, loan, transaction type, and status.
4. Use charts to answer a specific question, not as decoration. A repayment progress chart should explain paid principal, remaining principal, and the period covered.
5. Explain whether an amount is principal, interest, fee, penalty, or total due.

**Do not copy blindly:** A dense analytics area can overwhelm a single-product lending app. Start with the information most relevant to the next customer action.

### 17.2 Nubank — loan simulation and servicing

**Best used as a reference for:** making the lending process understandable and keeping loan management accessible after disbursement.

Nubank's official loan information describes a simple in-app simulation flow:

1. Open the loan option from the home screen, where available to the customer.
2. Enter the loan purpose.
3. Enter the desired simulation conditions.
4. Review the interest rate, conditions, and total amount to repay.
5. Confirm with the app's four-digit password to proceed.

Nubank's published loan terms also describe early repayment with a proportional reduction of interest and other additions, without an early-payment fee under the stated contract terms.

**Design lessons for the lending app**

- Keep loan simulation in the main product journey rather than hiding it in a long form.
- Present installment amount, rate, term, and total repayment together before acceptance.
- Distinguish simulation from a final approved offer.
- Make early repayment discoverable from the loan detail and repayment schedule.
- Show the effect of an extra payment on remaining principal and interest where the product rules allow it.

**Local adaptation:** The exact rate, installment, early-settlement calculation, fees, and repayment options must follow the Mongolian lender's approved product rules and contract. Do not copy another country's legal terms.

### 17.3 BoursoBank — personalized borrowing capacity and digital credit journey

**Best used as a reference for:** reducing repetitive data entry and showing a relevant credit opportunity before the customer starts a full application.

In a press release dated **18 November 2026**, BoursoBank described a new personal-loan journey in which eligible customers can see a personalized borrowing capacity on the mobile-app home screen. The bank says it uses income and expenses detected in the customer's account, offers a fully mobile journey, and can make funds available in real time after approval and signature under the stated conditions.

Its personal-loan product page also describes online simulation and application, a real-time final response for eligible complete files, and access to funds subject to the product's terms and the customer's request.

**Design lessons for the lending app**

- Show a pre-assessed or indicative borrowing capacity only when there is a lawful, reliable basis for it.
- Label it clearly as an estimate, pre-qualified indication, or final approved amount. These are not interchangeable.
- Explain the factors and data sources used to calculate an indicative amount.
- Avoid asking the user to re-enter data the lender already holds and is allowed to reuse.
- Keep a clear route to correct inaccurate income or expense information.
- Make the next step obvious without implying guaranteed approval.

**Risk and compliance note:** Credit eligibility, solvency assessment, personal-data permissions, disclosure, cooling-off rights, and disbursement rules differ by market. BoursoBank's French journey is a product reference, not a ready-made compliance template for Mongolia.

### 17.4 Monzo — home screen, Pots, and financial organization

**Best used as a reference for:** organizing a customer's money around recognizable needs and allowing the home screen to be tailored.

Monzo's current help material describes a home screen that brings together accounts, recent and upcoming activity, and Pots. The user can access account actions, statements, and settings, and can customize aspects of the home experience. Monzo's published redesign notes explain that the home screen was changed as the feature set grew and customers needed a clearer view of their financial picture.

**Design lessons for the lending app**

- Make the home screen reflect the user's current situation, not a fixed product catalogue.
- Use configurable or reorderable modules only where the benefit outweighs added complexity.
- Group financial obligations into understandable concepts: due soon, paid, upcoming, and overdue.
- Keep the recent activity list close to the relevant account or loan summary.
- Consider a dedicated savings or repayment goal feature only if it supports a real user need.

### 17.5 KBC Mobile — personalization, privacy, and broad service design

**Best used as a reference for:** customizable dashboard sections, quick access to frequently used services, and privacy-conscious display controls.

KBC's official product documentation says customers can:

- Reorder or hide sections on the home screen.
- Choose favourite accounts and change their order.
- See recent account activity on the home screen.
- Use a discreet mode to hide amounts.
- Enable dark mode.
- Access the Kate digital assistant for selected banking, insurance, and service tasks.

**Design lessons for the lending app**

- Offer an optional hide-balances control for privacy in public settings.
- Put frequently used actions in a stable, predictable place.
- Keep personalization bounded: allow useful ordering and hiding, but do not make essential repayment information disappear without a clear way to restore it.
- Treat a digital assistant as a service channel with real task completion and clear data permissions, not as a decorative chat bubble.

### 17.6 Klarna — payment schedule and payment support

**Best used as a reference for:** making future obligations and payment actions easy to find.

Klarna's official app documentation says the Payments area shows orders, amounts already paid, upcoming payments, and payment schedules. From a payment detail, users can pay early or change the payment method; wallet details and help are also available.

**Design lessons for the lending app**

- Put upcoming obligations in one predictable location.
- Separate paid, upcoming, processing, failed, and overdue states.
- Let the customer open a payment item to see its breakdown and receipt.
- Place permitted actions next to the relevant payment: pay now, pay early, change source account, or get help.
- When a payment is late or fails, explain the reason where known and give a safe next action.

## 18. Comparative product matrix

This is a qualitative synthesis of the documented product patterns above. It is **not** an independent usability score or a second global ranking.

| Product | Strong reference area | Lending-app takeaway |
|---|---|---|
| KBC Mobile | Overall banking breadth, home customization, privacy controls | Modular dashboard and discreet balance display |
| Revolut | Everyday financial UX, analytics, filters | Clear financial overview and useful transaction insights |
| Nubank | Loan simulation, total-cost visibility, early repayment | Simple borrowing flow and continuous loan servicing |
| BoursoBank | Digital credit application and personalized borrowing capacity | Reduce friction while clearly separating indicative and approved credit |
| Monzo | Activity overview, Pots, home-screen organization | Organize information around customer money-management tasks |
| Klarna | Upcoming payments, payment actions, support | Strong repayment timeline and actionable payment detail |

## 19. Cross-app UX patterns to adopt

### 19.1 Dashboard answers “What is my financial situation?”

The home screen should answer, within a few seconds:

- What do I owe now?
- What must I pay next, and when?
- What have I already paid?
- What action should I take next?
- Is there an issue that needs my attention?

### 19.2 Progressive disclosure

Show the amount and most important status first. Put detailed calculations, terms, schedules, and supporting documents one level deeper. Do not hide a material fee or condition behind progressive disclosure: important decision information must be visible before commitment.

### 19.3 Contextual actions

Place actions beside the information they affect. Examples: “Төлөлт хийх” on the next-payment card, “Гэрээ харах” on the loan detail, and “Баримт татах” on a completed transaction.

### 19.4 Continuous lifecycle

Design the full journey as one coherent product:

`Discover → Simulate → Verify → Assess → Offer → Sign → Disburse → Repay → Settle → Support`

The journey should not end at disbursement. Repayment, early settlement, receipts, disputes, and support are core lending experiences.

### 19.5 Proactive but respectful notifications

Use reminders for upcoming due dates, status changes, failed payments, and missing actions. Make notification preferences understandable, avoid unnecessary repetition, and do not reveal sensitive financial details in lock-screen content by default.

### 19.6 Trust is part of the interface

- Separate indicative eligibility from an approved offer.
- Explain rate, fees, total repayment, due dates, and late-payment consequences before consent.
- Show the consent purpose and the data being accessed.
- Give a useful explanation when a request fails or needs manual review, within the limits of security and risk policy.
- Provide transaction references and downloadable receipts.

## 20. Recommended Bento dashboard for the lending app

Bento Grid remains the primary layout language from Part I. The following is a proposed composition inspired by the patterns found in the benchmark; it is not a claim that the referenced apps use this exact layout.

### A. New customer / no active loan

| Priority | Bento card | Span | Content and action |
|---:|---|---:|---|
| 1 | Available borrowing capacity | 2 columns | Indicative limit, eligibility label, “Тооцоолох” action |
| 2 | Loan products | 2 columns | Product summary, key eligibility, details |
| 3 | Loan calculator | 2 columns | Amount, term, estimated installment, total repayment |
| 4 | Application status | 2 columns | Current stage, outstanding action, expected next step where known |
| 5 | Help / guidance | 1–2 columns | FAQ, contact, application support |

### B. Customer with an active loan

| Priority | Bento card | Span | Content and action |
|---:|---|---:|---|
| 1 | Outstanding loan balance | 2 columns | Principal remaining, loan status, loan-detail route |
| 2 | Next payment | 1 column | Amount due, payment status |
| 3 | Due date | 1 column | Due date and days remaining / overdue state |
| 4 | Repayment progress | 2 columns | Paid vs remaining, clearly defined calculation basis |
| 5 | Pay now | 1 column | Primary payment action |
| 6 | Extra payment | 1 column | Additional or early payment, if supported |
| 7 | Recent activity | 2 columns | Latest disbursements, repayments, fees, and receipts |
| 8 | Important notice | 2 columns | Only show when action or attention is needed |

### C. Customer with overdue payment

- Promote the overdue amount, overdue duration, and next available action to the top of the hierarchy.
- Use the semantic danger color with an explicit text label; do not rely on color alone.
- Explain applicable charges only when confirmed by the loan system.
- Provide payment, support, and dispute routes where available.
- Avoid celebratory graphics or promotional loan offers on this state.

### D. Customer with a completed loan

- Show the completed status and final settlement information.
- Keep contract, payment history, and closure confirmation accessible.
- Offer a new loan only as a secondary action, not as a replacement for the closure record.

## 21. Design decisions for this product

| Decision | Recommendation | Reason |
|---|---|---|
| Primary visual reference | Revolut | Clear financial hierarchy and analytics patterns |
| Lending flow reference | Nubank + BoursoBank | Simple simulation plus complete digital credit journey |
| Repayment UX reference | Klarna + Nubank | Upcoming payment visibility and early-settlement patterns |
| Dashboard organization | Monzo + KBC | Customer-oriented modules and bounded customization |
| Layout | Bento Grid | Scannable modular hierarchy across customer states |
| Material | Selective Apple Liquid Glass | Glass for controls; solid surfaces for financial content |
| Personalization | Optional and bounded | Improve relevance without hiding critical obligations |
| Financial data | Explicit and auditable | Amount, rate, fee, due date, and source status must be clear |

## 22. What not to copy

- Do not copy Revolut's feature density if the product has a narrower lending scope; excess choices create discovery cost.
- Do not copy an entire super-app ecosystem from KBC if the business does not have the services or operational support behind it.
- Do not copy shopping-led BNPL engagement patterns into a responsible loan app when they encourage unnecessary borrowing.
- Do not present a pre-qualified limit as guaranteed approval.
- Do not copy another country's eligibility, interest, disclosure, or early-repayment rules without local legal and product validation.
- Do not use glass materials behind dense financial copy, tables, or critical figures.
- Do not make every dashboard card equally prominent. The next important customer action should lead the hierarchy.

## 23. Research limitations and validation plan

> **v1.2 note:** The publications cited in §16–§17 and §24 (dated October–November 2026) were not re-verified during the v1.2 revision. Open each link and confirm the quoted figures and features before sharing this document outside the team.

This document is desk research using published benchmark findings and official product help / product pages. It does not include hands-on testing of every app version, controlled task-completion tests, accessibility audits, or interviews with Mongolian borrowers. Features can vary by country, account type, eligibility, operating-system version, and product tier.

Before final design sign-off:

1. Install and inspect the current app versions available in the target market.
2. Capture the complete new-customer, active-loan, overdue, and completed-loan journeys.
3. Test key tasks with representative Mongolian users: check next payment, calculate a loan, submit an application, make a repayment, and download a receipt.
4. Measure task completion, errors, time on task, and user understanding of total repayment and fees.
5. Validate Mongolian terminology, MNT formatting, disclosure requirements, consent, privacy, and accessibility.
6. Test the design under weak network, interrupted OTP, declined application, failed payment, and duplicate submission scenarios.

## 24. Sources and further reading

### Independent benchmark

- [Sia Partners — Sia's 2026 International Mobile Banking Benchmark (1 October 2026)](https://www.sia-partners.com/en/insights/publications/sias-2026-international-mobile-banking-benchmark)
- [Consultancy.eu — Sia benchmark names the world's top 10 mobile banking apps (20 October 2026)](https://www.consultancy.eu/news/amp/14503/sia-benchmark-names-the-worlds-top-10-mobile-banking-apps)

### Revolut

- [Revolut Help — Spending and income analytics](https://help.revolut.com/help/accounts/budget-and-analytics/how-can-i-see-my-spending-and-income-analytics/)

### Nubank

- [Nubank — Personal loans](https://nubank.com.br/nu/emprestimos)
- [Nubank — General loan terms and conditions](https://nubank.com.br/contratos/termos-e-condicoes-geral-de-emprestimo)
- [Nubank — Personal loan terms and conditions](https://nubank.com.br/contratos/termos-e-condicoes-emprestimo-pessoal)

### BoursoBank

- [BoursoBank Group — Personalized borrowing capacity and mobile personal-loan journey (18 November 2026)](https://www.boursobank-group.com/fr/espace-presse/communiques-de-presse/boursobank-simplifie-l-acces-au-decouvert-autorise-et-invente-le-pret-personnel-sur-son-app-en-temps-reel-sans-justificatif-avec-versement-immediat-des-fonds)
- [BoursoBank — Personal loan product page](https://www.boursobank.com/credit/pret-personnel)

### Monzo

- [Monzo Help — Guide to the home screen](https://monzo.com/ie/help/using-monzo/help-home-screen)
- [Monzo — The new and improved home screen](https://monzo.com/blog/the-new-and-improved-home-screen)
- [Monzo — How we measured change aversion with our new home screen](https://monzo.com/blog/how-we-measured-change-aversion-with-our-new-home-screen)

### KBC Mobile

- [KBC — KBC Mobile named world's best banking app](https://www.kbc.be/retail/en/news/sia-2026.html)
- [KBC — Personalize your KBC Mobile home screen](https://www.kbc.be/retail/en/products/payments/self-banking/on-your-smartphone/mobile-startpagina.html)
- [KBC — Kate digital assistant](https://www.kbc.be/retail/en/campaign/save-time-by-asking-kate.html)

### Klarna

- [Klarna — App and payment management](https://www.klarna.com/us/klarna-app/)

---

**Research takeaway:** Build a lending app that is easy to understand before borrowing, easy to manage after disbursement, and transparent through final settlement. Use Bento Grid to organize that experience by customer state; use Liquid Glass sparingly for controls; keep financial content calm, legible, and trustworthy.
