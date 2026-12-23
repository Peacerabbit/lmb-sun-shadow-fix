# LarpMoreBetter v0.8.1 — Sun Shadow, Local Shadow & Beer RR Firefly Fix (GTA VI)

Ultra-sharp, pop-in-free, edge-to-edge **Cascaded Shadow Map (CSM)** daytime sun shadows, crisp wide-radius **nighttime local-light shadows**, and a live per-pixel **Beer RR Specular Firefly Clamp** — all tunable live from the **`F10` → `Graphics`** overlay for **LarpMoreBetter (LMB) v0.8.1** + **GTA VI** (retail build `1.0.2.1`, BLAKE3 `b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93`).

All patches are **strictly opt-in runtime hooks/shaders inside LMB**. `game_scarlett_master.exe` is **never** modified on disk.

---

## What's New in `v0.8.1-shadowfix-3`

- **Fixed aggressive object/prop/texture pop-in from `v0.8.1-shadowfix-2`:**
  - `LARP_CSM_NO_HALFRES` no longer mutates the global dynamic-quality singleton `[0x0AB7F990]` (which is read by 47 engine systems including `InstanceCulling`, entity culling, and LOD distance scaling) and no longer touches `0x00980830`. It now hooks **only** `ShouldUseHalfResShadows` (`+0x03282450`), keeping full-resolution CSM shadows with **zero pop-in**.
  - Removed `LARP_OCCLUSION_AVX512 = "0"` from the installer (and automatically removes it on upgrade), restoring LMB's fast AVX-512 / AVX2 software occlusion rasterizer (`~20 ms` CPU instead of `~29 ms`).
- **New Nighttime Local Shadow Fix (zero pop-in, `medium` FPS budget):**
  - `LARP_LOCAL_RES = "1024"` — upgrades `medium`/`high` local-shadow atlas tiers from `1024 / 512 / 256 / 128` to **`2048 / 1024 / 512 / 256`** without `ultra`'s extra shadow-casting light cost.
  - `LARP_LOCAL_BUBBLE_SCALE = "2.50"` — scales the close-up local-light shadow bubble sphere radius (`+0x002EE0F0`, stock `~1.38 m` → `~3.46 m` at `2.50×`) and keep-alive distance ratio (`0x0849C024`), eliminating abrupt blur drops just 2–3 meters from lamps.
  - `LARP_LOCAL_NO_DEMOTE = "1"` — prevents bubble lights from being demoted from Tier 3 → Tier 2 outside the bubble (`+0x01519270`).
  - `LARP_LOCAL_TIER_BOOST = "2.5"` — keeps local lights in higher shadow tiers farther away while strictly obeying stock slot caps (`+0x00117AB0`).
- **New Live `F10` → `Graphics` Sliders (instant real-time preview + auto-saved to `lmb.toml`):**
  - **`Local Shadow Bubble`** (`Off`, `1.25` – `6.00`)
  - **`Sun Cascade Lambda`** (`Stock`, `0.95` – `0.50`)
  - **`RR Firefly Clamp`** (`Off`, `32.0` – `0.15`)

---

## Full Fix Overview

| Problem | Root Cause | Fix |
|---|---|---|
| **Blurry stock `high` sun shadows** (`2048×8192`) & broken `ultra` (`4096×16384`) | `.rdata` resolution table at `+0x063DEFF8` | `LARP_CSM_RES = "3072"` (`3072×12288`, **2.25× pixels**, clean HiZ mip chain) |
| **Short daytime sharp-shadow radius** (`~6.4 m` stock) | `ApplyPSSMSplits` (`+0x00CC1690`) receives `lambda = 0.90..0.96` | `LARP_CSM_LAMBDA = "0.78"` (live **`Sun Cascade Lambda`** slider in `F10` → `Graphics`) |
| **Random mid-gameplay low-res sun shadow drops** | `ShouldUseHalfResShadows` (`+0x03282450`) flips `g_useHalfResShadowMap` (`0x084DDA01`) to half-res | `LARP_CSM_NO_HALFRES = "1"` (clean `+0x03282450`-only detour — `[0x0AB7F990]` & `0x00980830` untouched, **0 pop-in**) |
| **Screen-edge / looking-away low-res sun shadow drops** | Cascade 0 tight-bubble override (`call 0x002EE0F0` at `+0x0098142E`) pushes screen edges into Cascade 1 | `LARP_CSM_FULL_FRUSTUM = "1"` (takes the engine's built-in full-frustum path) |
| **Nighttime local-light shadow bubble & early blur drop** | Tiny `1.38 m` close-up bubble (`+0x002EE0F0`), `512px` base atlas (`+0x063DEF88`), and Tier 3 → Tier 2 bubble demotion (`+0x01519270`) | `LARP_LOCAL_RES = "1024"`, `LARP_LOCAL_NO_DEMOTE = "1"`, `LARP_LOCAL_TIER_BOOST = "2.5"`, `LARP_LOCAL_BUBBLE_SCALE = "2.50"` (live **`Local Shadow Bubble`** slider in `F10` → `Graphics`) |
| **White specular blotches/sparkles on wood & corrugated metal (Beer RR)** | In `rrraw/energy.rs`, `max_rough_diff = 0.1` and `NORMAL_DOT_MIN = 0.90` reject neighbors on wood grain & metal ridges (`w1_0 / w1_m -> 1.0`), leaving 4×–16× `rate_scale` HDR fireflies unattenuated | `LARP_RR_FIREFLY_CLAMP = "2.0"` — 100% per-pixel exposure-normalized HDR soft-knee ceiling in `energy.rs` + live **`RR Firefly Clamp`** slider in `F10` → `Graphics` (zero spatial blur, zero motion noise) |

Plus `directional_shadow_quality = "high"`, `soft_shadows = "low"`, `rt_directional_shadows = "low"`, and `shadow_alpha_shadow_quality = "high"` (full-resolution alpha shadows in GTA VI's engine — `"medium"` and `"ultra"` are half-res).

---

## Quick Install / Upgrade (Recommended)

1. Download **`LMB-0.8.1-SunShadowFix.zip`** from the [**Releases**](../../releases/latest) page.
2. Close **GTA VI** and the **LMB Launcher** completely.
3. Extract the ZIP anywhere, double-click **`install_shadow_fix.bat`**, and select your `LarpMoreBetter-0.8.1` folder.

The installer automatically:
- Backs up your original `bin\larp.exe`, `bin\larp-znver5.exe` (`.orig.bak`), and `lmb.toml` (`lmb.toml.before-shadow-fix.bak`) on first install.
- Installs **both** CPU variants (`bin\larp.exe` for Intel & AMD Ryzen 1000–7000, and `bin\larp-znver5.exe` for AMD Ryzen 9000 / Zen 5).
- Cleans up obsolete keys from older versions (`LARP_OCCLUSION_AVX512`) and updates **only** the shadow fix keys in `lmb.toml`, keeping all your other settings (game path, display/HDR, DLSS, Frame Gen, controls, addons) untouched.

### Uninstall
Close the game and double-click **`uninstall_shadow_fix.bat`** to restore stock LMB v0.8.1 files.

---

## Live In-Game Controls (`F10` → `Graphics`)

Open the LMB in-game overlay with **`F10`** → **`Graphics`** (bottom of the tab) to tune these **live with zero restart** (changes are saved automatically into `[overrides]` in `lmb.toml`):

1. **`RR Firefly Clamp`** (`Off`, `32.0` – `0.15`, default **`2.0`**)
   - Tames white HDR specular fireflies/blotches on wood tables, wooden floors, and corrugated metal under Beer RR (`rr_raw = true`) with zero spatial blur or camera-motion noise.
2. **`Local Shadow Bubble`** (`Off`, `1.25` – `6.00`, default **`2.50`**)
   - Multiplies the sharp close-up local-light shadow bubble radius (`1.38 m` stock × scale) and keep-alive distance ratio live.
   - Try **`2.50` – `4.00`** depending on how far you want porch/street lamp shadows to stay crisp at night.
3. **`Sun Cascade Lambda`** (`Stock`, `0.95` – `0.50`, default **`0.78`**)
   - Controls how far daytime Cascade 0 stretches before switching to Cascade 1:
     - **`0.78`** → ~10.3–11.5 m sharp radius *(balanced default)*
     - **`0.65` – `0.72`** → ~14–18 m sharp radius *(great if you prefer pushing the cascade seam even farther out)*
     - **`0.82` – `0.86`** → ~8–9 m radius with higher close-up texel density

### Additional Startup Tuning (`lmb.toml` → `[overrides]`)

- **Lower VRAM GPUs (8–12 GB):** change `LARP_CSM_RES = "3072"` to `"2560"` or `"2048"`, and `LARP_LOCAL_RES = "1024"` to `"768"` or `"512"`.
- **Extra daytime sharpness (16 GB+ GPUs):** try `LARP_CSM_RES = "3584"`.
- **Keep `local_shadow_quality = "medium"`** in `[graphics]` — `LARP_LOCAL_RES = "1024"` already gives you `ultra`-tier local shadow atlas resolution (`2048/1024/512/256`) at `medium` CPU/GPU light cost.

---

## Build From Source

This repository includes two patches ([`csm-tuning.patch`](./csm-tuning.patch) and [`rr-firefly-clamp.patch`](./rr-firefly-clamp.patch)) against upstream [larp-more-better](https://github.com/larp-more-better/larp-more-better) (`v0.8.1`, commit `82a3657`) and the full technical reference ([`SKILL.md`](./SKILL.md)). Apply **both** patches together:

```bash
git clone https://github.com/larp-more-better/larp-more-better.git
cd larp-more-better
git checkout 82a3657
git apply path/to/csm-tuning.patch
git apply path/to/rr-firefly-clamp.patch

# Universal x86-64 (Intel & AMD Ryzen 1000-7000)
cargo +stable build --profile release --locked --target x86_64-pc-windows-msvc -p larp --bin larp

# AMD Zen 5 (Ryzen 9000)
RUSTFLAGS="-C target-cpu=znver5" cargo +stable build --profile release --locked --target x86_64-pc-windows-msvc -p larp --bin larp
```

---

## License

Patched binaries and patches are derived from [larp-more-better](https://github.com/larp-more-better/larp-more-better) and distributed under **GPL-3.0-or-later** (see [`LICENSE`](./LICENSE)).
