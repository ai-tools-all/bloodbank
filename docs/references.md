# Blood Bank References

Curated ecosystem references for Blood Bank (distribution, native Android runtime, bundling, and UI).

## Core Language & Ecosystem
- **Blood Language** — https://github.com/anomalyco/blood
  - Pinned to `v0.0.25`. Uses built-in `sql` + `sql.sqlite` (`bsqlite`), `http`, `fuzzy`, `semver`, `verify`, `std.crypto`, `ui`, and `ui.android`.
- **Build With Blood** — https://buildwithblood.com/
  - Community showcase of apps, runtimes, and tools built in Blood.

## Durable Execution
- **Notation Durable for Blood** — https://notation.dev/durable/blood/core/introduction
  - Workflow and state library for Blood on SQLite (pre-alpha, Blood 0.0.23+). Local copy: `docs/notation-durable-blood-introduction.md`.

## Mobile Runtimes & Expo-Style Architecture
- **Bone Native** — https://github.com/tuancookiez-hub/bone-native (MIT)
  - Pure-Blood native Android & iOS UI runtime with zero Java/Kotlin/Node/JS files, pure-Blood DEX generator (`classes.blood`), 16 KB page-size verifier, live reload, and signed OTA updates. Vendored directly under `runtime/` (not imported as an external library).
- **Blood Native** — https://github.com/erkamyaman/blood-native (MIT)
  - Reference Expo/Fabric mobile architecture for Blood apps (studied for Expo-style DX; Blood Bank deliberately avoids Node.js and uses pure Blood instead, or Psychoscript if any TypeScript tooling is ever needed).

## Bundling & UI Design Systems
- **Bloodpack** — https://github.com/ananjaemin/bloodpack (MIT)
  - Standalone React Native / mobile bundler written in 100% pure Blood (2.4 MB native binary, zero Node.js, zero C/C++). Reference for future zero-Node Expo-for-Blood dev/bundling workflows.
- **BloodHeroUI** — https://github.com/Porabuild/BloodHeroUI
  - HeroUI v3 design system built on Blood `pkg/ui` (74 typed controls, 245 Lucide icons, shared light/dark themes). Reference for desktop/web/GPU UI surfaces and component patterns.
