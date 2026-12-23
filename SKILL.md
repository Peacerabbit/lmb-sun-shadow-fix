---
name: larp-shadow-fix
description: >-
  Applies and rebuilds the verified pop-in-free Cascaded Shadow Map (CSM) sun
  shadow fix, nighttime local shadow bubble/atlas fix, and live F10 Graphics
  sliders (RR Firefly Clamp, Local Shadow Bubble, Sun Cascade Lambda) for
  LarpMoreBetter (LMB) + GTA VI (retail build 1.0.2.1). Use this skill when the
  user installs or upgrades to a new LarpMoreBetter build, mentions blurry or
  low-res sun/local shadows, screen-edge shadow drops, local shadow bubbles,
  object/texture pop-in, white specular sparkles/blotches on wood/metal under
  Beer RR, or asks to reapply their custom larp-znver5.exe patches.
---

# LarpMoreBetter Pop-In-Free Sun Shadow, Local Shadow & Beer RR Fix

Restores razor-sharp, pop-in-free, edge-to-edge Cascaded Shadow Map (CSM) sun
shadows, crisp wide-radius nighttime local-light shadows (at `medium` light
cost), and live per-pixel Beer RR specular firefly clamping on LarpMoreBetter
(LMB) for GTA VI retail build `1.0.2.1` (BLAKE3
`b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93`).

All patches are **strictly opt-in runtime hooks/shaders inside LMB**;
`game_scarlett_master.exe` is **never** modified on disk.

## Root Causes Solved

1. **Stock `high` CSM resolution (`2048×8192`) vs broken `ultra` (`4096×16384`):**
   `ComputeDirectionalShadowRes` (`+0x01CE8BB0`) reads `.rdata` table at
   `+0x063DEFF8` (`[low=1536, medium=1280, high=2048, ultra=4096]`). Stock
   `ultra` (`4096×16384`) hits D3D12's 16,384 height ceiling and heavy GPU cost.
   Patching the `high` slot (`+0x063DF000`) to `3072` (`3072×12288`) gives
   **2.25× more pixels** with clean HiZ mip divisibility.
2. **Short daytime Cascade 0 distance (`~6.4 m` stock):** `ApplyPSSMSplits(lambda: f32)`
   (`+0x00CC1690`) receives `lambda = 0.90..0.96`. Detouring `+0x00CC1690` with a
   live `F10` → `Graphics` slider (**`Sun Cascade Lambda`**, `LARP_CSM_LAMBDA`,
   recommended `0.78` or `0.65`) extends Cascade 0 to **`10.3–18 m`** in real
   time.
3. **Random mid-gameplay low-res sun shadow drops (POP-IN-FREE):**
   `ShouldUseHalfResShadows` (`+0x03282450`, sole caller `+0x0146E483`) returns
   `1` to flip `g_useHalfResShadowMap` (`0x084DDA01`). Detouring **ONLY**
   `+0x03282450` to return `0` keeps CSM permanently on the full-res depth
   target with **zero pop-in**.
   - **CRITICAL:** **NEVER** write to `[0x0AB7F990]` (`mgr+0x184/0x18D/0x1A6`)
     and **NEVER** detour `0x00980830` (`GetDynamicShadowConfig`, 14 callers).
     `[0x0AB7F990]` is a global dynamic-quality singleton read by 47 engine
     sites (`InstanceCulling`, entity culling, LOD distance scaling); mutating
     it or forcing Tier 4 in `0x00980830` spikes draws/frame by +3,000–5,500
     and causes severe object/prop/texture pop-in.
   - **CRITICAL:** **Do NOT set `LARP_OCCLUSION_AVX512 = "0"`** — keep LMB's
     AVX-512/AVX2 `CPreScanGraph` software occlusion rasterizer active (`~20 ms`
     CPU instead of `~29 ms`).
4. **Screen-edge / looking-away low-res sun shadow drops:** Inside cascade
   bounds builder `+0x00980CB0`, for Cascade 0 only (`R14D == 0`), `call 0x002EE0F0`
   at `+0x0098142E` shrinks Cascade 0 into a tight character bubble. Patching
   those 5 bytes to `xor eax, eax; nop; nop; nop` (`LARP_CSM_FULL_FRUSTUM = "1"`)
   uses the engine's built-in full-frustum path.
5. **Nighttime local-light shadow bubble & early blur drop (POP-IN-FREE):**
   - Local shadow resolution table `.rdata` at `+0x063DEF88`
     (`[low=384, medium=512, high=512, ultra=1024]`) allocates tiers
     `res*2 / res / res/2 / res/4`. `LARP_LOCAL_RES = "1024"` upgrades
     `medium`/`high` to `2048 / 1024 / 512 / 256` without `ultra`'s extra
     shadow-casting light cost.
   - `ComputeBubbleSphere` (`+0x002EE0F0`, solely called by `+0x0098142E` [NOPped]
     and local bubble callers `+0x002EE0A3` / `+0x0010DB97`) computes a tiny
     `~1.38 m` radius sphere (`out_sphere[3]`, clamped by `[0x084DDD60]`), and
     `0x0849C024` (`2.25f`) drops lights out of the bubble after 2–3 meters.
     Detouring `+0x002EE0F0` to scale `out_sphere[3] *= scale` and updating
     writable `[base + 0x0849C024] = 2.25 * scale` live via the **`Local Shadow
     Bubble`** slider in `F10` → `Graphics` (`LARP_LOCAL_BUBBLE_SCALE = "2.50"`)
     enlarges the crisp local shadow zone without disabling the bubble system.
   - `cmovne ecx, edx` at `+0x01519270` (`LARP_LOCAL_NO_DEMOTE = "1"`) stops
     bubble lights from being demoted from Tier 3 → Tier 2 outside the bubble.
   - `ComputeLocalShadowTier` (`+0x00117AB0`, `LARP_LOCAL_TIER_BOOST = "2.5"`)
     scales the light proximity score `xmm1` while strictly respecting stock
     per-tier slot caps (`0x084A59FE/FC/FA`).
   - **CRITICAL:** **NEVER** disable `g_localShadowBubbleEnabled` (`0x0327BF80=0`)
     or patch `0x002EE0A3` / `0x002EE0AC` — disabling the local bubble system
     triggers object/prop pop-in at night.
6. **White specular firefly blotches on wood & corrugated metal under Beer RR:**
   Per-pixel exposure-normalized HDR soft-knee clamp in
   `crates/larp-gpu/src/rrraw/energy.rs`, wired to the live `F10` → `Graphics`
   slider **`RR Firefly Clamp`** (`LARP_RR_FIREFLY_CLAMP = "2.0"`).

---

## Verified Retail Offsets & Signatures (`b99f876b...`)

| Switch | RVA | Stock Bytes | Action |
|---|---|---|---|
| `LARP_CSM_RES` | `0x063D_EFF8` | `00 06 00 00  00 05 00 00  00 08 00 00  00 10 00 00` | Patch slot 2 (`+8..+12`, `high=2048`) to `res` (`1024..=4096`, multiple of 256, e.g. `3072`) |
| `LARP_CSM_LAMBDA` *(live F10)* | `0x00CC_1690` | `41 56 56 57 53 48 81 EC C8 01 00 00` (12 B) | Detour `extern "system" fn(f32)` reading `larp_hle::settings::csm_lambda()` live (`0.0` = pass-through) |
| `LARP_CSM_NO_HALFRES` | `0x0328_2450` | `56 57 48 83 EC 58` (6 B) | Detour `extern "system" fn(*const c_void) -> u8`: call original, return `0` (**do NOT touch `mgr` or `0x00980830`**) |
| `LARP_CSM_FULL_FRUSTUM` | `0x0098_142E` | `E8 BD CC 96 FF` (`call 0x002EE0F0`) | Patch to `31 C0 90 90 90` (`xor eax, eax; nop; nop; nop`) |
| `LARP_LOCAL_RES` | `0x063D_EF88` | `80 01 00 00  00 02 00 00  00 02 00 00  00 04 00 00` | Patch slots 1 & 2 (`medium`/`high=512`) to `lres` (`256..=1024`, multiple of 128, e.g. `1024`) |
| `LARP_LOCAL_BUBBLE_SCALE` *(live F10)* | `0x002E_E0F0` | `56 57 53 48 81 EC E0 00 00 00` (10 B) | Detour `ComputeBubbleSphere(*mut [f32;4], f32, f32) -> u8` reading `larp_hle::settings::local_bubble_scale()` live: scales `out_sphere[3] *= scale` and updates `[base+0x0849C024] = 2.25 * scale` |
| `LARP_LOCAL_NO_DEMOTE` | `0x0151_9270` | `0F 45 CA` (`cmovne ecx, edx`) | Patch to `90 90 90` (prevents Tier 3 → Tier 2 demotion of bubble lights) |
| `LARP_LOCAL_TIER_BOOST` | `0x0011_7AB0` | `41 56 56 57 55 53 48 83 EC 30` (10 B) | Detour `ComputeLocalShadowTier(u32, f32, u32, u8) -> u8`: multiplies `xmm1` score by `boost` (`1.0..=10.0`, e.g. `2.5`) |

---

## Procedure for a New LarpMoreBetter Build

### Step 1 — Safety Checks
1. Locate the new LMB directory (e.g. `D:\games\LarpMoreBetter-<version>`).
2. Confirm `<LMB_DIR>\lmb.toml.running` does **not** exist.
3. Back up stock binaries once before replacing (`bin\larp-znver5.exe.orig.bak`, `bin\larp.exe.orig.bak`).

### Step 2 — Apply Patches to Upstream Source
Apply both bundled patches next to this skill to the exact upstream commit of the installed LMB build:
```powershell
git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\csm-tuning.patch
git -C C:\Users\dck11\.gemini\antigravity\scratch\larp-more-better apply C:\Users\dck11\.gemini\config\skills\larp-shadow-fix\rr-firefly-clamp.patch
```

### Step 3 — Compile Both Binaries
Inside VS 2022 Build Tools x64 (`vcvars64.bat`) with `cargo +stable --offline --locked`:
- **Zen 5 (`bin\larp-znver5.exe`):**
  ```cmd
  set "RUSTFLAGS=-C target-cpu=znver5"
  cargo +stable --offline --locked test -p larp-ingame-ui --lib
  cargo +stable --offline --locked build --release -p larp --bin larp
  ```
- **Universal x86-64 (`bin\larp.exe`):**
  ```cmd
  set "CARGO_TARGET_DIR=target-generic"
  set "RUSTFLAGS="
  cargo +stable --offline --locked build --release --target x86_64-pc-windows-msvc -p larp --bin larp
  ```

### Step 4 — Configure `lmb.toml`
Under `[graphics]`:
```toml
directional_shadow_quality = "high"
local_shadow_quality = "medium"
soft_shadows = "low"
```
Under `[raw_block]`:
```toml
rt_directional_shadows = "low"
shadow_alpha_shadow_quality = "high"
```
Under `[overrides]` (make sure `LARP_OCCLUSION_AVX512` is **NOT** set to `"0"`):
```toml
[overrides]
LARP_ALLOW_CUSTOM_EXE = "1"
LARP_CSM_FULL_FRUSTUM = "1"
LARP_CSM_LAMBDA = "0.78"
LARP_CSM_NO_HALFRES = "1"
LARP_CSM_RES = "3072"
LARP_LOCAL_BUBBLE_SCALE = "2.50"
LARP_LOCAL_NO_DEMOTE = "1"
LARP_LOCAL_RES = "1024"
LARP_LOCAL_TIER_BOOST = "2.5"
LARP_RR_FIREFLY_CLAMP = "2.0"
```

### Step 5 — Verify After Launch
Check `<LMB_DIR>\logs\play.log.err`:
- `hook: CSM high resolution patched: 2048 -> 3072 (3072x12288)`
- `hook: CSM PSSM lambda live F10 detour installed (0x00CC1690)`
- `hook: CSM dynamic half-res fallback disabled (LARP_CSM_NO_HALFRES=1; 0x03282450 only, mgr/0x00980830 untouched)`
- `hook: CSM Cascade 0 tight-bubble shrink disabled (LARP_CSM_FULL_FRUSTUM=1; full-screen C0)`
- `hook: local shadow Tier 3 -> Tier 2 bubble demotion disabled (LARP_LOCAL_NO_DEMOTE=1; 0x01519270)`
- `hook: local shadow tier distance boost installed (LARP_LOCAL_TIER_BOOST=2.50; 0x00117AB0)`
- `hook: local shadow bubble sphere live F10 detour installed (0x002EE0F0)`
- `hook: local shadow medium/high base resolution patched: 512 -> 1024 (tiers: 2048/1024/512/256)`
- `surgical recomp [occlusion]: active ... replaced=4 isa="avx512f"`
- All 3 live sliders (**RR Firefly Clamp**, **Local Shadow Bubble**, **Sun Cascade Lambda**) appear in `F10` → `Graphics`.
