# LarpMoreBetter v0.8.1 — Sun Shadow & Beer RR Firefly Fix (GTA VI)

Ultra-sharp, flicker-free, edge-to-edge Cascaded Shadow Map (CSM) sun shadows **plus** a live per-pixel **Beer RR Specular Firefly Clamp** (`F10` slider) for **LarpMoreBetter (LMB) v0.8.1** + **GTA VI** (retail build `1.0.2.1`, BLAKE3 `b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93`).

All patches are **strictly opt-in runtime hooks/shaders inside LMB**. `game_scarlett_master.exe` is **never** modified on disk.

---

## What This Fixes

| Problem | Root Cause | Fix |
|---|---|---|
| **Indoor CSM shadow flickering** (AMD Zen 5) | AVX-512 software occlusion culling override | `LARP_OCCLUSION_AVX512 = "0"` |
| **Blurry stock `high` shadows** (`2048×8192`) & broken `ultra` (`4096×16384`) | `.rdata` resolution table at `+0x063DEFF8` | `LARP_CSM_RES = "3072"` (`3072×12288`, **2.25× pixels**, clean HiZ mip chain) |
| **Short sharp-shadow radius** (`~6.4 m` stock) | `ApplyPSSMSplits` (`+0x00CC1690`) receives `lambda = 0.90..0.96` | `LARP_CSM_LAMBDA = "0.78"` (extends Cascade 0 to **`10.3–11.5 m`**) |
| **Random mid-gameplay low-res shadow drops** | Xbox Series X `CDynamicShadowQuality` (`+0x03282450`) trips on PC, flipping half-res & dropping cascades `4 → 3/2` | `LARP_CSM_NO_HALFRES = "1"` (returns `0` & locks `tier=4`, `enabled=0`, `force_half=0`) |
| **Screen-edge / looking-away low-res drops** | Cascade 0 tight-bubble override (`call 0x002EE0F0` at `+0x0098142E`) pushes screen edges into Cascade 1 | `LARP_CSM_FULL_FRUSTUM = "1"` (takes the engine's built-in full-frustum path) |
| **White specular blotches/sparkles on wood & corrugated metal (Beer RR)** | In `rrraw/energy.rs`, `max_rough_diff = 0.1` and `NORMAL_DOT_MIN = 0.90` reject neighbors on wood grain & metal ridges (`w1_0 / w1_m -> 1.0`), leaving 4×–16× `rate_scale` HDR fireflies unattenuated | `LARP_RR_FIREFLY_CLAMP = "2.0"` — 100% per-pixel exposure-normalized HDR soft-knee ceiling in `energy.rs` + live **`RR Firefly Clamp`** slider in `F10` → `Graphics` (zero spatial blur, zero motion noise) |

Plus `directional_shadow_quality = "high"`, `soft_shadows = "low"`, `rt_directional_shadows = "low"`, and `shadow_alpha_shadow_quality = "high"` (full-resolution alpha shadows in GTA VI's engine — `"medium"` and `"ultra"` are half-res).

---

## Quick Install (Recommended)

1. Download **`LMB-0.8.1-SunShadowFix.zip`** from the [**Releases**](../../releases/latest) page.
2. Close **GTA VI** and the **LMB Launcher** completely.
3. Extract the ZIP anywhere, double-click **`install_shadow_fix.bat`**, and select your `LarpMoreBetter-0.8.1` folder.

The installer automatically:
- Backs up your original `bin\larp.exe`, `bin\larp-znver5.exe` (`.orig.bak`), and `lmb.toml` (`lmb.toml.before-shadow-fix.bak`).
- Installs **both** CPU variants (`bin\larp.exe` for Intel & AMD Ryzen 1000–7000, and `bin\larp-znver5.exe` for AMD Ryzen 9000 / Zen 5).
- Updates **only** the shadow fix keys in `lmb.toml`, keeping all your existing settings (game path, display/HDR, DLSS, Frame Gen, controls, addons) untouched.

### Uninstall
Close the game and double-click **`uninstall_shadow_fix.bat`** to restore stock LMB v0.8.1 files.

---

## Optional Tuning (`lmb.toml` → `[overrides]`)

- **Lower VRAM GPUs (8–12 GB):** change `LARP_CSM_RES = "3072"` to `"2560"` or `"2048"` (all flicker, half-res, and screen-edge fixes remain active).
- **Extra sharpness (16 GB+ GPUs):** try `LARP_CSM_RES = "3584"`.
- **Cascade 0 distance:**
  - `"0.72"` → ~14.5 m sharp radius (slightly softer very close up)
  - `"0.78"` → ~10.3–11.5 m sharp radius *(recommended default)*
  - `"0.84"` → ~8.5 m sharp radius (extra close-up density)
- **Beer RR Specular Firefly Clamp (`F10` → `Graphics` → `RR Firefly Clamp`, live):**
  - `"Off"` → stock Beer RR behavior
  - `"2.0"` → *(recommended default)* eliminates white specular firefly blotches on wood tables, wooden floors, and corrugated metal without adding spatial blur or motion noise
  - Adjust live anywhere from `"32.0"` down to `"0.15"` in the `F10` overlay (persists automatically to `LARP_RR_FIREFLY_CLAMP` in `[overrides]`).

---

## Build From Source

This repository includes two standalone patches ([`csm-tuning.patch`](./csm-tuning.patch) and [`rr-firefly-clamp.patch`](./rr-firefly-clamp.patch)) against upstream [larp-more-better](https://github.com/larp-more-better/larp-more-better) (`v0.8.1`, commit `82a3657`) and the full technical reference ([`SKILL.md`](./SKILL.md)):

```bash
git clone https://github.com/larp-more-better/larp-more-better.git
cd larp-more-better
git checkout 82a3657
git apply path/to/csm-tuning.patch
git apply path/to/rr-firefly-clamp.patch

# Universal x86-64 (Intel & AMD Ryzen 1000-7000)
cargo +stable build --profile release --locked -p larp

# AMD Zen 5 (Ryzen 9000)
RUSTFLAGS="-C target-cpu=znver5" cargo +stable build --profile release --locked --target x86_64-pc-windows-msvc -p larp
```

---

## License

Patched binaries and `csm-tuning.patch` are derived from [larp-more-better](https://github.com/larp-more-better/larp-more-better) and distributed under **GPL-3.0-or-later** (see [`LICENSE`](./LICENSE)).
