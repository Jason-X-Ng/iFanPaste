# iFanPaste

A macOS menu bar clipboard manager with a classic Mac OS X Aqua look, local encryption, and optional iCloud sync.

<p align="center">
  <img src="docs/screenshots/popover-light-graphite.png" alt="iFanPaste Light Aqua" width="360" />
  <img src="docs/screenshots/popover-dark-jade.png" alt="iFanPaste Dark Aqua" width="360" />
</p>

## Installation

Requires **macOS 12.0 (Monterey)** or later (Apple Silicon & Intel).

1. Download the latest `.dmg` from the [Releases](../../releases) page.
2. Open the `.dmg` and drag **iFanPaste** into **Applications**.
3. Open **iFanPaste** — it runs quietly in your menu bar.
   - *First launch note:* If macOS warns about an unidentified developer, right-click **iFanPaste.app** → **Open** (or allow it in **System Settings → Privacy & Security**).

## How to Use

- **Open your clipboard history:** Click the clipboard icon in the menu bar, or press **`⌘⇧V`** anywhere to open the floating panel near your cursor.
- **Copy or paste an item:** Click any clip (or press `↩`) to copy it back to your clipboard. Copied images can be pasted directly into apps or into **Finder** as `.png` files.
- **Search & filter:** Type to search across text, links, code, hex colors, files, and source apps, or switch tabs (`All`, `Pinned`, `Text`, `Images`, `Links`, `Files`).
- **Quick preview:** Hover over a clip to preview long text, images, or colors, or click the eye icon to inspect it in full.
- **Pin & pause:** Pin clips you reuse often so they stay at the top and never expire. Click the pause button in the header whenever you want to temporarily stop recording.

### Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘⇧V` | Toggle floating panel *(customizable in Preferences)* |
| `↑` / `↓` | Move selection |
| `↩` | Copy selected item (and auto-paste if enabled) |
| `⇧↩` | Copy as plain text |
| `⌘1` – `⌘9` | Copy one of the top 9 items |
| `⌘P` | Pin / unpin selected item |
| `⌘⌫` | Delete selected item |
| `⌘,` | Open Preferences |
| `Esc` | Close preview or dismiss panel |

## Preferences

Open **Preferences** (`⌘,`) to configure:

- **General:** Launch at login, history size & auto-expiration, image capture, and optional **Auto-Paste** (requires Accessibility permission).
- **Aqua Theme:** Switch between System / Light / Dark mode, choose from 6 gel tints, and toggle classic pinstripes.
- **Security:** History is encrypted locally on disk, and password managers (1Password, Apple Passwords, Keychain, Bitwarden, etc.) are ignored automatically. You can also require Touch ID / password unlock or add more ignored apps.
- **iCloud Sync:** Optionally sync your encrypted history across Macs via **iCloud Drive** by setting the same sync passphrase on each Mac.

## Build from Source

```bash
swift test
./scripts/build-app.sh
```

## License

Released under the [GNU General Public License v3.0 (GPLv3)](LICENSE).
