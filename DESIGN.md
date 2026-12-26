# Copiary Clipboard design

A quiet native macOS utility. The owner's fixed, centered selection panel and simple
icon define the direction; system interaction conventions take priority over decoration.

- System light/dark appearance, SF system typography, a restrained teal accent.
- 560 × 520 point panel, centered on the display containing the pointer, no dragging.
- Search first, above a compact list: pinned clips, then recent ones. The branded header
  appears only before history starts. Selected row is tinted and outlined.
- Rows show content and a type icon; no changing time label. Pin and delete appear on hover.
- Clear All acts immediately, unless there are pinned clips to keep or clear.
- The initial selection is the newest copy, not the first pinned clip.
- Main commands stay visible in the footer with their keys, and can be clicked.
- Native localization, wrapping text, and right-to-left layout for Arabic.
- One click, Return, or ⌘1–9 copies; arrows navigate; Escape dismisses; original app regains focus.
- Native controls, visible keyboard focus, VoiceOver labels, no custom motion or dependency.
- Empty, paused, permission-denied, storage-error, and no-results states explain the next action.

The app icon is a teal tile with two ivory sheets. The generated source and prompt live
in `Artwork/`; the asset catalog contains the complete macOS icon size set.
