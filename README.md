# Mission Bunyan Marsoos

A first-person shooting range and mission game for Android and Windows, made with Godot 4.7.

**Developer:** syedtechdeveloper — syedhunainshah120@gmail.com
**Website, Privacy Policy, Terms:** https://syedhunainshah233.github.io/Mission-Bunyan-Marsoos/
(turn on GitHub Pages once: repo **Settings → Pages → Branch: `main`, folder: `/docs`**)

## What is in the game

- **Main menu** with player level, mission select, settings and controls pages.
- **Training ground** — shooting range with steel plates, targets and soldiers who fight back.
- **Mission 1: Operation Red Dusk** — sneak into an outpost at sunset, download the data, blow up the radar with C4, reach the helicopter. Mini map, objectives and stars.
- **10 guns** (original designs): P-9 Pistol, Sher .50, Shaheen SMG, Khamosh SD, Jawan AR, Fateh BR, Toofan LMG, Ghazi 12G, Nishana SR (scope), Garaj RL (rockets).
- **First-person arms** in Pakistan camo with draw, fire, reload, bolt / pump, run and aim motion for every gun type.
- **Enemy soldiers** in red uniform (a fictional force) who patrol, spot you, shoulder their rifles, fire, take cover and fall.
- **Touch controls** for phones (joystick, look, fire, aim, reload, jump, run, gun switch, use) and keyboard + mouse on PC.

Everything — models, animations, textures, effects and code — is made for this game.
**Sounds are not included:** put your own `.wav` files in `sounds/` using the names in
[`sounds/SOUNDS.txt`](sounds/SOUNDS.txt). Missing sounds are simply silent.

## Controls (PC)

| Key | Action |
|---|---|
| Mouse / left click | aim / fire |
| Right click | aim, or sniper scope (wheel = zoom) |
| W A S D, Shift, Space | move, run, jump |
| R / B | reload / single–auto |
| 1–0, mouse wheel | change gun |
| E | use (in the mission) |
| M | start / leave the mission |
| Esc | pause menu |

## Building

**Automatic (recommended):** every push to `main` runs the **Build game** workflow (Actions tab).
It produces `Mission-Bunyan-Marsoos.aab` (for Google Play), an `.apk` for testing on a phone and a Windows `.exe`
— download them from the run's **Artifacts**.

For Google Play the AAB must be signed with **your own upload key**. Create one once on your PC
(needs Java / Android Studio):

```
keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

Keep `upload.keystore` and its password safe and **never commit it**. Then add three repository secrets
(Settings → Secrets and variables → Actions):

- `ANDROID_KEYSTORE_BASE64` — the keystore file in base64 (`certutil -encode upload.keystore out.txt` on Windows, take the text between the header lines)
- `ANDROID_KEYSTORE_PASSWORD` — its password
- `ANDROID_KEY_ALIAS` — `upload`

**By hand:** open the folder in Godot 4.7.2, install export templates, then *Project → Export*.

## Project layout

| Path | What |
|---|---|
| `main.gd` | game: player, guns, shooting, range, HUD, tests |
| `viewmodel.gd` | first-person arms and gun animation |
| `enemy.gd` | enemy soldier body, animation and AI |
| `mission.gd` | Operation Red Dusk |
| `ui.gd`, `home.gd`, `touch.gd` | menus, main menu screens, touch controls |
| `gunmat.gd`, `flashfx.gd` | gun materials, muzzle flash shaders |
| `models/guns/` | gun models — rebuild with `python3 tools/make_guns.py` |
| `weapons.json` | gun stats |
| `docs/` | website, privacy policy (`privacy-policy.html`), terms |

## Tests

```
godot --path . -- --deeptest     # every gun, reloads, enemies, mission
godot --path . -- --uitest       # menus, settings, touch controls
```

© 2026 syedtechdeveloper. All rights reserved. Built with the Godot Engine (MIT licence).
