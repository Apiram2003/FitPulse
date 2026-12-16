# FitPulse design system

M04.4 applies both Material 3 themes with Inter, Provider switching and
local persistence. See [theme implementation](theme_implementation.md).
Essential outlines use secondary text colours. Dark error messages use
amber with explicit text to preserve contrast. The palette below is unchanged.

## Contrast and usage

For each sRGB channel divide the byte by 255. Linearise values up to
0.04045 by dividing by 12.92, otherwise use ((value + 0.055)/1.055)^2.4.
Relative luminance is 0.2126R + 0.7152G + 0.0722B in linear RGB.
Ratios below are (lighter + 0.05)/(darker + 0.05), rounded to two decimals,
relative to 1. Use unrounded values for decisions.

| Light foreground | Background | Surface |
| --- | --- | --- |
| lightPrimaryText | 16.96 | 17.74 |
| lightSecondaryText | 7.24 | 7.58 |
| lightButton | 5.24 | 5.48 |
| lightBorder | 1.18 | 1.23 |

The light button label on its fill measures 5.48:1.

| Dark foreground | Background | Surface |
| --- | --- | --- |
| darkPrimaryText | 16.98 | 14.05 |
| darkSecondaryText | 6.92 | 5.72 |
| darkButton | 6.99 | 5.79 |
| darkBorder | 1.72 | 1.42 |

The dark button label on its fill measures 6.99:1.

Target 4.5 for normal text and 3 for large text and essential UI graphics.
Below 4.5, use the appropriate theme primary or secondary text instead.
Below 3, restrict accents and borders to decoration or add an independently
distinguishable outline or icon using primary text colour. Pair status with
words or symbols. Contrast checks alone cannot establish WCAG compliance.

### Brand

| Token | Hex | Light bg | Light surface | Dark bg | Dark surface |
| --- | --- | --- | --- | --- | --- |
| emerald | #10B981 | 2.42 | 2.54 | 6.99 | 5.79 |
| green | #059669 | 3.60 | 3.77 | 4.71 | 3.90 |
| amber | #F59E0B | 2.05 | 2.15 | 8.26 | 6.83 |
| charcoal | #111827 | 16.96 | 17.74 | 1.00 | 1.21 |
| offWhite | #F8FAFC | 1.00 | 1.05 | 16.96 | 14.03 |

### Light

| Token | Hex |
| --- | --- |
| lightBackground | #F8FAFC |
| lightSurface | #FFFFFF |
| lightPrimaryText | #111827 |
| lightSecondaryText | #475569 |
| lightButton | #047857 |
| lightButtonText | #FFFFFF |
| lightBorder | #E2E8F0 |

### Dark

| Token | Hex |
| --- | --- |
| darkBackground | #111827 |
| darkSurface | #1F2937 |
| darkPrimaryText | #F9FAFB |
| darkSecondaryText | #94A3B8 |
| darkButton | #10B981 |
| darkButtonText | #111827 |
| darkBorder | #374151 |

### Modules

| Token | Hex | Light bg | Light surface | Dark bg | Dark surface |
| --- | --- | --- | --- | --- | --- |
| workout | #10B981 | 2.42 | 2.54 | 6.99 | 5.79 |
| nutrition | #F97316 | 2.68 | 2.80 | 6.33 | 5.24 |
| weightAndBmi | #8B5CF6 | 4.05 | 4.23 | 4.19 | 3.47 |
| hydration | #0EA5E9 | 2.65 | 2.77 | 6.40 | 5.30 |
| sleep | #6366F1 | 4.27 | 4.47 | 3.97 | 3.29 |
| fitnessGoals | #F59E0B | 2.05 | 2.15 | 8.26 | 6.83 |
| analytics | #14B8A6 | 2.38 | 2.49 | 7.13 | 5.90 |

### Status

| Token | Hex | Light bg | Light surface | Dark bg | Dark surface |
| --- | --- | --- | --- | --- | --- |
| success | #16A34A | 3.15 | 3.30 | 5.38 | 4.45 |
| error | #DC2626 | 4.62 | 4.83 | 3.67 | 3.04 |
| warning | #D97706 | 3.04 | 3.19 | 5.57 | 4.61 |
| information | #2563EB | 4.94 | 5.17 | 3.43 | 2.84 |

No module accent reaches 4.5 on either light base. Weight and sleep also
fall short on both dark bases. Error and information work for normal text
on light bases. Warning works on both dark bases. Success falls short on
dark surface, and information there misses even the non-text target.

## Typography

Bundled Inter uses regular 400, medium 500, semibold 600 and bold 700.
Medium is available for future use. The seven roles inherit colour and
respect system scaling. Line heights below are at the default scale.

| Role | Material slot | Size (sp) | Weight | Line height |
| --- | --- | --- | --- | --- |
| displayHeading | displaySmall | 32 | 700 | 40 |
| pageHeading | headlineMedium | 24 | 700 | 32 |
| sectionHeading | headlineSmall | 20 | 600 | 28 |
| cardHeading | titleLarge | 18 | 600 | 24 |
| body | bodyLarge | 16 | 400 | 24 |
| secondary | bodyMedium | 14 | 400 | 20 |
| caption | bodySmall | 12 | 400 | 16 |

## Dimensions

Spacing in logical pixels is 4, 8, 12, 16, 24, 32 and 48.
Minimum sizes leave room for controls to grow with content.

| Component | dp |
| --- | --- |
| screenPadding | 16 |
| cardPadding | 16 |
| cardGap | 12 |
| fieldGap | 16 |
| sectionGap | 24 |
| iconGap | 8 |
| buttonRadius | 12 |
| cardRadius | 16 |
| dialogRadius | 24 |
| smallRadius | 8 |
| minButtonHeight | 48 |
| minTouchTarget | 48 |
