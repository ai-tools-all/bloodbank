# Proposal: Automated Deterministic Simulation Testing (DST) via `apksim-blood`

> **Status:** Future Proposal (Post-v1 Distribution)  
> **Related Local Project:** `apksim-blood` (deterministic Android / APK simulator in Blood)

## Vision

Today (v1), **Blood Bank** focuses on trustworthy F-Droid-style distribution for Blood Android apps: Ed25519-signed repository indexes, publisher key pinning (TOFU), monotonic `versionCode` enforcement, SHA-256 APK verification, and transparent `package.blood` capability auditing.

Beyond v1, Blood Bank aims to become **Expo + Automated Verification for Blood apps**. Because submitted apps are written in Blood (which supports deterministic services, explicit host capabilities, and pure state/message/view architectures) and we have `apksim-blood` as our local deterministic simulator, Blood Bank can run **automated Deterministic Simulation Testing (DST)** on every submitted app before publishing it to users.

## Proposed Pipeline

1. **App Submission (`POST /v1/publish` or Source Submission)**
   - Developer uploads either a signed Blood Android APK or a Blood source bundle (`package.blood`, `package.lock`, sources, and `bloodbank.json`).
   - Blood Bank performs static checks: manifest schema validation, capability audit (`Fs`, `Net`, `Process`, `FFI`), publisher signature check, and 16 KB page-alignment validation.

2. **Deterministic Simulation Gate (`apksim-blood`)**
   - Blood Bank hands the submitted APK (or compiled Blood app) to an `apksim-blood` worker with seeded deterministic execution (`--seed`).
   - `apksim-blood` explores reachable UI states and lifecycle transitions deterministically:
     - Random/guided UI event wandering (taps, text entry, scrolling, tab switching, back presses, rapid double-taps)
     - Activity recreation / configuration changes / state-snapshot restore checks
     - Fault injection (offline/flaky network responses, slow I/O, low-memory kills, clock jumps, timer races)
     - Invariant assertions: zero native traps (`101`), zero unhandled exceptions, no deadlocks/hangs, bounded frame budgets, and layout/insets sanity checks.

3. **Reproducible Failure Artifacts & Replay**
   - If DST finds a crash, trap, or invariant violation, Blood Bank rejects (or flags) the submission and returns the **exact failing seed + shrunk event trace** so the developer can reproduce the failure locally in one command.

4. **DST Verified Badge in the Blood Bank Store**
   - Releases that pass N seeded DST runs earn a signed **DST Verified** attestation in `index.json` (recording `apksim-blood` version, seed count, explored states, and zero-trap guarantee).
   - Users see both the **Blood Capability Audit** and the **DST Verified** badge directly on the app's Blood Bank store page before installing.

## Open Questions for Future Implementation
- **Source vs. APK-only DST:** Running `apksim-blood` directly on submitted APKs works for all binaries, while optional source-level DST (using Blood's `provide` layers + `bone.Test` / `verify`) enables even deeper state-space coverage and faster shrinking.
- **Resource & Sandboxing Budget:** Cap CPU time, memory, and seed count per submission; run workers in isolated sandboxes.
- **Deterministic Replay Format:** Standardize a compact JSON/binary trace schema shared between `blood_bank_server`, `blood_bank_cli`, and `apksim-blood`.
