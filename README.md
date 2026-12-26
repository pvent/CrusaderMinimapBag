# CrusaderMinimapBag

Collects addon buttons around the minimap into a single popup container for the TBC 2.5.3 client. Styled to match CrusaderRaidTools, and works on its own.

## What it does

- **One minimap button:** Left-click opens or closes the popup, right-click opens options, and dragging moves the button around the minimap edge.
- **Real addon buttons:** The popup holds each addon's own button, so clicks, right-clicks, and tooltips continue to work as expected.
- **Editable container:** Click **Edit** in the title bar to drag icons into a new order. Right-click an icon to return it to the minimap, or Shift-right-click to hide it.
- **Free or anchored placement:** Opens next to the minimap button by default, or drag the title bar to place it anywhere on screen.
- **Configurable look:** Adjust icons per row, icon size, spacing, scale, background opacity, flat square vs. round icons, and optional addon name labels (1 icon per row with labels creates a classic menu).
- **Behaviour options:** Open on click or mouse-over, auto-close on outside click or after clicking a button, and lock the minimap button.
- **Optional Blizzard button cleanup:** Optionally hide the default zoom (enabling mouse-wheel zoom), world map, day/night, and tracking buttons. New mail and battleground queue buttons always remain visible.

## Commands

| Command | Does |
|---|---|
| `/cmb` | Open or close the popup |
| `/cmb options` | Open options |
| `/cmb edit` | Toggle edit mode |
| `/cmb list` | List detected addon buttons and their current placement |
| `/cmb reset` | Reset saved settings and reload UI |
| `/cmb help` | Show available commands |

## Install

Copy the `CrusaderMinimapBag` folder from this repository into `Interface/AddOns/CrusaderMinimapBag` in your WoW client folder.
