# The ZAD design system

ZAD looks like paper and ink: warm bone type on near-black, one accent colour at
a time, no gradients in the UI, no decoration that does not carry meaning. The
direction is inspired by [Ryoku](https://ryoku.dev/); the implementation is
XFCE, so the surface is different, but the rules are the same.

## Tokens

`overlay/usr/share/themes/ZAD/gtk-3.0/gtk.css` defines these colours:

| Token | Value | Role |
|---|---|---|
| `zad_bg` | `#0a0a0a` | window background, panel |
| `zad_bg_soft` | `#141210` | menus, tooltips |
| `zad_fg` | `#e8e0d4` | body text (warm bone) |
| `zad_muted` | `#8a8070` | secondary text |
| `zad_rule` | `#2a2620` | borders, scrollbar |
| `zad_hover` | `#1a1814` | hover fill |
| `zad_sel` | `#2a2418` | checked fill |
| `zad_accent` | per mood | selection fill, focus ring, progress, underline |
| `zad_accent_text` | per mood | the accent lifted to ≥4.5:1 — links, checked labels, wallpaper wordmark |

Two accent tokens, not one. A colour deep enough to be a quiet fill on near-black
is too dark to be small text: Teal `#1b5a55` is 2.49:1 against the background,
Red August `#e2342a` is 4.49:1. Both keep their fill value and carry a separate
readable value for text (`#568581` and `#e43f35`, 4.78:1 and 4.77:1). The same
rule applies to selection: bone text *on* an accent is 1.7–2.7:1, so selection
uses ink on the accent fill, never bone.

Type: Inter for the UI, Noto Sans as the fallback, DejaVu Serif for the
wallpaper wordmark, JetBrains Mono when a terminal asks for a monospace face.

The theme is selected through `overlay/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml`
(`Net/ThemeName=ZAD`, Papirus-Dark icons, Inter 10). Without that channel XFCE
falls back to Adwaita and the installed theme is never used. `ThemeName=ZAD`
resolves because `overlay/usr/share/themes/ZAD/index.theme` exists — without it
GTK silently ignored the name and drew Adwaita with ZAD's CSS half-applied.
Window frames use Arc-Dark, set in `xfwm4.xml`, because ZAD ships a GTK theme
and not a full xfwm4 pixmap theme.

## Accents

`overlay/usr/share/zad/accents.conf` is the single source of truth:

```ini
[Blue Hour]
accent=#c9a96e
accent-text=#c9a96e
wallpaper=blue-hour.svg
description=Warm gold on black, the stock ZAD mood
```

`accent` is the fill; `accent-text` is the readable variant used for text. They
are stored explicitly rather than computed at runtime, so the value can be
reviewed in the file and checked by `make test` — a hand-edited palette cannot
ship a mood that fails WCAG AA. `make wallpapers` refuses to write art whose
text token is below 4.5:1, and `tests/run.sh` asserts the ratio per profile.

`zad accent <name>`:

1. resolves the name (case-insensitive, spaces or slugs);
2. writes `~/.config/zad/accent`;
3. regenerates `~/.config/zad/gtk-accent.css` with the accent-dependent rules;
4. ensures `~/.config/gtk-3.0/gtk.css` imports that file;
5. sets the matching wallpaper on every monitor xfconf reports;
6. restarts the panel so the new selection colour is visible immediately.

Nothing under `/usr/share` is written, so a system update cannot clobber the
user's mood, and the packaged theme stays byte-identical to the repository.

## Wallpapers

`scripts/gen-wallpapers.sh` renders one 1920×1080 SVG per profile from the
palette: a deep ink field, one warm accent glow offset to the upper right so type
never sits on it, four thin concentric arcs plus one faint outer ring, the `ZAD`
wordmark in serif at 268 px on a single left margin, a fading rule, and the
subtitle in letterspaced serif using the readable accent token. The mood's own
name sits small in the bottom right. There is no version number on the art.

Generation is atomic: each SVG is written to a staging directory, checked for a
closing `</svg>` and a non-empty body, and only then moved into
`overlay/usr/share/backgrounds/zad/`. A failed or interrupted run therefore
cannot leave a truncated file that the session would try to display.

The script is deterministic, and `make test` regenerates the SVGs into a
temporary directory and diffs them against the committed files, so the palette
and the art cannot drift.

The PNG at `/usr/share/backgrounds/zad-wallpaper.png` is a fallback asset used
by `zad wallpaper` if the SVG set is ever missing. The session, the greeter and
the desktop channel all start on `blue-hour.svg`, so no version number is baked
into the first frame.

## Panel

The panel is one 32 px rail at the top: applications menu, launchers (browser,
files, terminal, settings), window list, a flexible gap, volume, tray, power and
clock. `overlay/etc/xdg/xfce4/panel/default.xml` is an xfconf channel document —
a `<config>` root makes xfce4-panel abort, which is exactly what happened in
0.2.0.

## Voice

`zad` prints lower-case labels and no exclamation marks. `zad status` is a short
readout, not a dashboard. `zad doctor` says `ok` or `FAIL` and counts the
failures; it does not hide them behind a green summary.
