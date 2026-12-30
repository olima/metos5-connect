# ADR-0006: UI based on the METOS design language

- **Status:** accepted
- **Date:** 2026-12-29
- **Related requirements:** FR-01, FR-02, FR-04, FR-05, FR-11, NFR-01

## Context

The UI of v0.2.0 was carried over from the BLE prototype. The first tests on a real device showed its limits: mixed styles, long IDs that break in the middle of a word, red used for a normal action (STOP), and main actions in floating buttons that cover content. NFR-01 asks for a GUI that a technician understands without a manual and can read outdoors.

Pessl Instruments has a design language for its mobile apps (FieldClimate). It is an internal company document and is not part of this repository; the values the app uses are in `lib/app/theme.dart`.

## Options considered

1. **Keep the prototype UI and fix single problems** – least work, but the app keeps its own look and every screen its own rules.
2. **Standard Material 3 theme with the METOS green** – quick and consistent, but it does not look like the other METOS apps and has no rules for states such as "weak signal" or "device closed the connection".
3. **METOS design language on top of Flutter's Material widgets** – more work at the start; users find the same colors, cards and wording as in FieldClimate.

## Decision

Option 3, in three steps: clickable prototypes of all screens first, then shared tokens and widgets, then the screens.

- **Tokens:** colors, radii and text styles are defined once in `lib/app/theme.dart`, for light and dark mode. Screens do not define their own colors.
- **Color has one meaning:** green for brand, selection and OK; orange for attention (weak signal, low battery); blue for information; red only for errors and destructive actions.
- **Dark mode uses neutral charcoal surfaces.** The first version had green surfaces; in the review the selected device could not be told apart, because everything was green.
- **Inter is bundled** with the app (SIL Open Font License), because the app must look the same offline (NFR-06).
- **One main action per screen**, at least 44 px high. IDs and values without spaces stay on one line.
- **The radar shows distance only.** Bluetooth gives no direction, so the angle of a device is fixed and has no meaning; the screen says so.
- **"Device" instead of "station"** in every visible text, as in the other METOS apps. The code and the requirements keep the word "station".

## Consequences

- New screens are built from the widgets in `lib/ui/common/common_widgets.dart`.
- The font files add about 2 MB to the source; the built app is compressed.
- Calculated contrast: body text reaches at least 4.5:1 in both modes. The weakest text level (hints) reaches 4.0:1 in dark mode, which is below WCAG AA for small text; it is not used for values or errors. To be improved.
- The usability target of NFR-01 (≤ 5 minutes) is not proven by this decision. It still has to be tested with users.
