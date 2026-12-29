# Visual and accessibility review

The comparison uses the Stitch screenshots and the palette in
`designs/suvarna_luxe/DESIGN.md`.

| Screen | Comparison and remaining differences |
|---|---|
| Gold, Silver and Platinum Home | Keeps the hero, secondary cards, sparkline and floating dock. The chart uses recorded days and leaves gaps. The local markup row takes the place of the sponsored card. There are no profile, alert or carousel controls. |
| Gold, Silver and Platinum Calculator | Keeps the jewellery valuation card, metal choices and estimate card. The result uses approved conversion modes and optional saved markup. The export's diamonds, GST, making charges and verified claim are outside this calculator. |
| Gold, Silver and Platinum History | Keeps the period choices, rate card, chart and observed statistics. Only 1 Week and 1 Month are offered. Source labels follow published data. Empty or sparse ranges omit unsupported statistics. The drill-down screen uses its back button in place of the dock, share and profile controls. |
| Tools | Links to Price Calculator and the three rate histories in two groups. The exported loan and exchange tools and alerts remain postponed. |
| Markup sheet | The exports provide a Home markup row, rather than a separate editor reference. The editor uses the shared card and input styles, with a labelled close button. |

The Gold Loan EMI designs and Old Gold Exchange design describe postponed
screens. Step 9 does not add them.

## Colour choices

The Gold exports and design prose use warm gold `#B8892E` prominently.
The design tokens also define `#7D5700` as primary. White on warm gold is
about 3.16:1, which is too low for the small karat labels. Options are:

- **Applied:** Use deep gold `#7D5700` for metal names, prices, chart
  points, actions and selected controls, with white text on selected
  controls. Use warm gold only for decorative trim and tinted borders.
- **Warmer controls:** Keep `#B8892E` as the selected fill and use dark
  charcoal text. This retains more of the exports' brighter fill.
- **One exact shade:** Use deep gold for the border too. This keeps every
  mark the same colour and gives cards a heavier outline.

Silver uses `#475569`; Platinum uses `#334155`. Both have their own
subtle outlines and design-system surface tints. Price figures retain
the previously approved bold Manrope. Playfair remains for metal titles.

## Verification

From `app`:

```powershell
flutter test --reporter expanded
flutter run -d chrome --web-port=8080 --dart-define-from-file=.env.home.json
```

The journey tests exercise 320 × 568 dp at 200% text and 900 × 1050 dp at
160%, both calculator directions, saved markup, the metal and history
controls, and loading, offline, stale and server error states. The colour
tests check themed foreground/background pairs against 4.5:1.

The before/after captures use the same fixture data and viewport and are
stored in `app/build/step9`. The timing check used real hosted prices in a
local release web build. Three cold Chrome navigations reached the Home
rate and “Last checked” accessibility label in 1,729, 1,212 and 1,290 ms.
This does not measure Android cold startup or real-device screen readers.
