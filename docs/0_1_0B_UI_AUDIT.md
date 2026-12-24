# Build 0.1.0b UI audit

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0b`  
**Checkpoint:** `checkpoint/pre-0.1.0b` at `28aadce`

## Findings

- The gameplay HUD used fixed labels for health, experience, equipment, and ammunition. There was no hotbar, health bar, or experience bar.
- Interaction prompts and the construction readout used fixed pixel positions.
- Chat used fixed positions and a short history box.
- Inventory, production, and trade already shared `UiTheme`, but buttons, panels, and progress bars were only partly centralized.
- Inventory actions were exposed as buttons. The requested presentation is hotkey text, which is now on the inventory panel.
- Debug identity text stays behind F3. Normal gameplay should not show peer ids or long keybinding strings.
- Production already has bag, station, and recipe columns, with tabs on narrow windows. Recipe cards already show icons, duration, and missing ingredients.
- Canvas layers: HUD 15, hints 16, construction 18, inventory 20, trade 22, chat 24, production 25, menu 30. The order is usable if prompts move onto the HUD.

## Plan

1. Centralize industrial panel, button, bar, and slot styles in `scenes/ui/ui_theme.gd`.
2. Replace the text HUD with health, level, experience, hotbar, ammunition, prompts, and notifications.
3. Keep the Tetris inventory and show hotkeys as labeled keys.
4. Keep production authority and make queue time remaining visible.
5. Keep trade authority and show both offers, credits, and ready state.
6. Present construction selection, costs, validity, and rotation in a themed panel.
7. Anchor chat, keep character names, and keep typing from triggering gameplay.
8. Add Disconnect to the Esc menu and keep the menu inside the viewport.
9. Validate with regression tests, a two-client session, exported builds, and screenshots.
