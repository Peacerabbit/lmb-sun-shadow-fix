---
name: larp-shadow-fix
description: >-
  Applies and rebuilds the verified ultra-sharp, flicker-free Cascaded Shadow
  Map (CSM) sun shadow fix AND the live per-pixel Beer RR specular firefly
  clamp (F10 slider) for LarpMoreBetter (LMB) + GTA VI (retail build 1.0.2.1).
  Use this skill when the user installs or upgrades to a new LarpMoreBetter
  build, mentions flickering or low-res/blurry sun shadows, screen-edge shadow
  drops, white specular sparkles/blotches on wood/metal under Beer RR, or asks
  to reapply their custom larp-znver5.exe patches.
---

# LarpMoreBetter Sharp & Flicker-Free CSM Sun Shadow Fix

Restores razor-sharp, flicker-free, edge-to-edge Cascaded Shadow Map (CSM) sun
shadows (both indoors and outdoors, with ~3× better FPS than RT sun shadows and
zero RT foliage dot/smear artifacts) on LarpMoreBetter (LMB) for GTA VI retail
build `1.0.2.1` (BLAKE3 `b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93`).

All patches are **strictly opt-in runtime hooks/memory patches inside LMB**
(`apps/larp/src/hooks.rs` + `apps/larp/src/run.rs`); `game_scarlett_master.exe`
is **never** modified on disk.

## Root Causes Solved

1. **Indoor CSM shadow flickering (Zen 5):** Caused by LMB's AVX-512 software
   occlusion culling override (`LARP_OCCLUSION_AVX512`). Setting
   `LARP_OCCLUSION_AVX512 = "0"` eliminates indoor CSM flickering while keeping
   crisp rasterized shadows.
2. **Stock `high` CSM resolution (`2048×8192`) vs broken `ultra` (`4096×16384`):**
   `ComputeDirectionalShadowRes` (`+0x01CE8BB0`) reads `.rdata` table at
   `+0x063DEFF8` (`[low=1536, medium=1280, high=2048, ultra=4096]`). Stock
   `ultra` (`4096×16384`) hits D3D12's 16,384 height ceiling and heavy GPU cost.
   Patching the `high` slot (`+0x063DF000`) to `3072` (`3072×12288`) gives
   **2.25× more pixels** with clean HiZ mip divisibility (`384→192→96→48→24→12→6→3`,
   same factor-of-3 family as stock `low=1536`).
3. **Short Cascade 0 distance (`~6.4 m` stock):** `ApplyPSSMSplits(lambda: f32)`
   (`+0x00CC1690`) receives `lambda = 0.90..0.96`, ending Cascade 0 around
   `5–6.4 m`. Overriding `lambda` to `0.78` extends Cascade 0 to **`10.3–11.5 m`**
   (and Cascade 1 to `~24–27 m`).
4. **Random mid-gameplay low-res shadow drops:** GTA VI's Xbox Series X dynamic
   shadow scaler (`CDynamicShadowQuality` singleton `[0xAB7F990]`,
   `ShouldUseHalfResShadows` at `+0x03282450`) constantly trips on PC and:
   - flips `0x084DDA01` (`g_useHalfResShadowMap`) to switch from full-res
     `0x084DCBF0` to half-res `0x084DCBF8`, and
   - drops `[mgr + 0x184]` (`tier`) from `4 → 3/2`, causing `0x00980830`
     (14 callers) to drop active cascades (`4 → 3/2`) and engage the blurry
     `0x84DDF38 = 30.0` fallback.
   Detouring `+0x03282450` to return `0` and locking `tier = 4`, `enabled = 0`
   (`[mgr + 0x18D]`), and `force_half = 0` (`[mgr + 0x1A6]`) permanently keeps
   full-resolution 4-cascade shadows.
5. **Nearby screen-edge / looking-away low-res drops:** Inside cascade bounds
   builder `+0x00980CB0`, for Cascade 0 only (`R14D == 0`), the call
   `call 0x002EE0F0` at `+0x0098142E` shrinks Cascade 0 from its full-screen
   frustum sphere into a tiny tight bubble around the character/screen center
   (forcing Cascade 1 to stretch back to `0.05 m` to catch the screen edges).
   Patching those 5 bytes to `xor eax, eax; nop; nop; nop` takes the engine's
   own built-in full-frustum path so Cascade 0 stays razor-sharp edge-to-edge.
6. **White specular firefly blotches on wood grain & corrugated metal under Beer
   RR (`rr_raw = true`, DLSS RR Preset F):** In Beer RR's
   `crates/larp-gpu/src/rrraw/energy.rs`, Karis firefly damping
   `(w1_0 / w1_m) * (w2_0 / w2_m)` rejects neighbor pixels whenever
   `abs(rough_n - rough_0) > 0.1` (`max_rough_diff`) or
   `dot(normal_n, normal_0) < 0.90` (`NORMAL_DOT_MIN`). On high-frequency wood
   grain (tables, wooden floors, booth edges) and corrugated metal ridges,
   nearly all neighbors are rejected (`cnt -> 1`), collapsing `w1_0 / w1_m` to
   `1.0` (0% firefly damping) while `rate_scale` boosts the single raw ray by
   4×–16×. Adding a **100% per-pixel, exposure-normalized HDR soft-knee clamp**
   (`ev_luma = (dot(rgb, LUMA) / out_scale) * exp_v`, `knee = ceil * 0.5`,
   `compressed = knee + (excess * knee) / (excess + knee)`) right before
   `store_sample()` in `energy.rs`, wired to a live `F10` (`Graphics` tab)
   slider **`RR Firefly Clamp`** (`LARP_RR_FIREFLY_CLAMP = "2.0"`), eliminates
   white blotches everywhere with **zero spatial blur** (no camera-motion noise)
   and **zero dark-floor distortion** (no red/white speckles).

---

## Verified Retail Offsets & Signatures (`b99f876b...`)

| Switch | RVA | Stock Bytes | Action |
|---|---|---|---|
| `LARP_CSM_RES` | `0x063D_EFF8` | `00 06 00 00  00 05 00 00  00 08 00 00  00 10 00 00` | Patch slot 2 (`+8..+12`, `high=2048`) to `res` (multiple of 256 in `1024..=4096`, e.g. `3072`) |
| `LARP_CSM_LAMBDA` | `0x00CC_1690` | `41 56 56 57 53 48 81 EC C8 01 00 00` (12 B, no RIP-rel) | Detour `extern "system" fn(f32)`: if `stock > 0.0`, call original with `override_lambda` (`0.10..=0.99`, e.g. `0.78`); logs splits at `+0x084D_DB40` |
| `LARP_CSM_NO_HALFRES` | `0x0328_2450` | `56 57 48 83 EC 58` (6 B, no RIP-rel) | Detour `extern "system" fn(*const c_void) -> u8`: call original, lock `[mgr+0x184]=4`, `[mgr+0x18D]=0`, `[mgr+0x1A6]=0`, return `0` |
| `LARP_CSM_FULL_FRUSTUM` | `0x0098_142E` | `E8 BD CC 96 FF` (`call 0x002EE0F0`) | Patch to `31 C0 90 90 90` (`xor eax, eax; nop; nop; nop`) |

---

## Procedure for a New LarpMoreBetter Build

### Step 1 — Safety Checks
1. Locate the new LMB directory (e.g. `D:\games\LarpMoreBetter-<version>`).
2. Confirm `<LMB_DIR>\lmb.toml.running` does **not** exist (never edit
   `lmb.toml` or replace `bin\larp-znver5.exe` while the game is running).
3. Back up the stock binary once before replacing it:
   ```powershell
   Copy-Item '<LMB_DIR>\bin\larp-znver5.exe' '<LMB_DIR>\bin\larp-znver5.exe.orig.bak'
   ```
   *(On non-Zen 5 CPUs, check `<LMB_DIR>\bin\` for the active binary name and
   matching `cpu-variant`.)*

### Step 2 — Clone / Update Upstream Source & Apply Patch
1. Check the new LMB release tag/commit (e.g. from `<LMB_DIR>\logs\session.json`
   or GitHub `larp-more-better`).
2. Clone or update the repo in `C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better`
   to the exact tag/commit of the installed LMB build.
3. Apply the two bundled patches stored next to this skill:
   - `C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\csm-tuning.patch` (CSM sun shadow hooks)
   - `C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\rr-firefly-clamp.patch` (Beer RR per-pixel soft-knee clamp + live `F10` slider)
   ```powershell
   git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply --check C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\csm-tuning.patch
   git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\csm-tuning.patch
   git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply --check C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\rr-firefly-clamp.patch
   git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\rr-firefly-clamp.patch
   ```
   - If upstream refactored `apps/larp/src/hooks.rs` or `apps/larp/src/run.rs`
     and `git apply` conflicts, manually add `pub fn csm_tuning(blake3_hex: &str, base: usize)`
     to `apps/larp/src/hooks.rs` and call `crate::hooks::csm_tuning(&hash, image.base());`
     right after `crate::hooks::constant_uploads(&hash, image.base());` in
     `apps/larp/src/run.rs`.
   - Confirm `RETAIL_BUILD` in `apps/larp/src/hooks.rs` still equals
     `"b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93"`. (If
     GTA VI itself received a title update, re-verify the 4 RVAs/signatures
     before enabling.)

### Step 3 — Compile the Patched Zen 5 Binary
Run inside the VS 2022 Build Tools x64 environment (`vcvars64.bat`) with
`cargo +stable`:
- **Fast release build (~1–2 min, great for testing):**
  ```cmd
  cmd /c "call `"C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat`" && cd /d C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better && set RUSTFLAGS=-C target-cpu=znver5 && cargo +stable test --offline --locked -p larp csm_env_parsers_validate_bounds && cargo +stable test --offline --locked -p larp-ingame-ui && cargo +stable test --offline --locked -p larp-gpu --lib rrraw_energy_firefly_clamp_parses_and_compiles && cargo +stable build --offline --profile release --locked --target x86_64-pc-windows-msvc -p larp && target\x86_64-pc-windows-msvc\release\larp.exe cpu-variant"
  ```
- **Optional final Fat-LTO build (maximum perf, slower link):**
  Replace `--profile release` with `--profile release-znver5` (output at
  `target\x86_64-pc-windows-msvc\release-znver5\larp.exe`).
- Confirm `larp.exe cpu-variant` prints `znver5`.
- Copy the built `larp.exe` over `<LMB_DIR>\bin\larp-znver5.exe`.

### Step 4 — Configure `lmb.toml`
Ensure these exact settings in `<LMB_DIR>\lmb.toml` (preserve the user's
display/HDR/RenoDX/DLSS/controls/addons settings):

- Under `[graphics]`:
  ```toml
  directional_shadow_quality = "high"
  soft_shadows = "low"
  ```
- Under `[raw_block]`:
  ```toml
  rt_directional_shadows = "low"
  shadow_alpha_shadow_quality = "high"
  ```
  *(Note: in GTA VI's engine, `shadow_alpha_shadow_quality = "high"` is FULL
  resolution, whereas `"medium"` and `"ultra"` are HALF resolution.)*
- Under `[overrides]`:
  ```toml
  [overrides]
  LARP_ALLOW_CUSTOM_EXE = "1"
  LARP_CSM_FULL_FRUSTUM = "1"
  LARP_CSM_LAMBDA = "0.78"
  LARP_CSM_NO_HALFRES = "1"
  LARP_CSM_RES = "3072"
  LARP_OCCLUSION_AVX512 = "0"
  LARP_RR_FIREFLY_CLAMP = "2.0"
  ```

### Step 5 — Verify After Launch
Check `<LMB_DIR>\logs\play.log.err` for all four startup confirmations:
```text
hook: CSM high resolution patched: 2048 -> 3072 (3072x12288)
hook: CSM PSSM lambda override installed (stock 0.90 -> 0.780)
hook: CSM dynamic half-res fallback disabled (LARP_CSM_NO_HALFRES=1)
hook: CSM Cascade 0 tight-bubble shrink disabled (LARP_CSM_FULL_FRUSTUM=1; full-screen C0)
```
And once in-game:
```text
hook: CSM cascade splits updated ... c0=10.335 ...
hook: CSM dynamic shadow throttling suppressed (locked tier=4, enabled=0, full-res)
Beer RR: specular firefly clamp active (LARP_RR_FIREFLY_CLAMP) firefly_clamp=2.0
```
The `RR Firefly Clamp` slider is also live-adjustable at any time in the `F10`
overlay (`Graphics` tab, bottom).

---

## Tuning & Ruled-Out Notes

- **Fine-tuning options:**
  - `LARP_CSM_RES`: `"2560"` (lighter VRAM), `"3072"` (recommended sweet spot),
    `"3584"` (extra sharp, still below 16384 ceiling).
  - `LARP_CSM_LAMBDA`: `"0.72"` (~14.5 m C0), `"0.78"` (~10.3–11.5 m C0,
    recommended), `"0.84"` (~8.5 m C0, higher near texel density).
  - `LARP_RR_FIREFLY_CLAMP`: `"2.0"` (verified sweet spot — clears white wood
    & corrugated metal blotches completely with zero motion noise or floor
    artifacts); live-tunable in `F10` (`Off`, `32.0`..`0.15`).
- **Do NOT use:**
  - Spatial 3×3 RGB blurring or `top3` hard-clamping in `rrraw/energy.rs`:
    spatial blurring breaks DLSS RR's uncorrelated 1-spp white-noise assumption
    (noisy camera motion everywhere), and hard `top3` clamping causes red/white
    speckles on dark floors.
  - Remapping roughness in `rrdecode.rs` (`pow(rough, x)`): only alters DLSS RR's
    metadata guide, not `InColor`, so it has zero effect on Beer RR wood blotches.
  - `LARP_DLSS_RR_MASK = "off"`: no effect on Beer RR wood/metal blotches.
  - `rt_directional_shadows = "ultra"`: 1-spp binary leaf alpha testing forces
    an inherent tradeoff between 1-pixel polka-dot pinpricks and cloudy/smeared
    denoiser blobs (even with custom `LARP_SUN_PENUMBRA`/`BLUR` shader edits).
  - `directional_shadow_quality = "ultra"` (`4096×16384`) without
    `LARP_CSM_NO_HALFRES`: vibrates and trips dynamic half-res fallback.
  - `soft_shadows = "high"` on CSM: reintroduces PCSS blur/smearing.
  - `LARP_OCCLUSION_AVX512 = "1"` (Zen 5 default): causes indoor CSM shadow
    flickering.
