# Changelog

All notable changes to `discourse-user-cosmetics-store` are documented here.

Release notes for 2.1.4.

## [2.1.4] - 2026-12-27

### Fixed

- Preserved Discourse semantic text colors for `.btn-primary`, `.btn-danger`, `.btn-success`, `.ok`, and `.cancel` buttons inside the storefront instead of forcing `var(--primary)`; fixes dark button labels on colored buttons in light themes.

## [2.1.3] - 2026-12-26

### Fixed

- Increased admin settings/table font sizes and contrast so task names, descriptions, status badges and headings are readable; fixed nested admin table cell styling and mission icon layout.

## [2.1.2] - 2026-12-26

### Fixed

- Wallet refunds use net lifetime semantics with idempotency conflict protection; Store degrades safely when Core is unavailable.
- Workflows Orbs actions guard disabled Store and localize errors; removed Turkish locales and hardcoded theme colors.

## [2.1.1] - 2026-12-24

### Fixed

- Keep custom CTA labels readable in visited, hover, focus, and active link states.

## [2.1.0] - 2026-12-24

### Added

- Native Workflows Orbs adjustment action with debit, credit, idempotency, and penalty notifications.

## [2.0.0] - 2026-12-23

### Added

- Inventory and Collections surfaces backed by the existing Store/Base ownership model.
- Saved cosmetic Loadout Manager using the Base public loadout contract.
- Live Preview Studio for composing all four cosmetic slots locally and applying the complete selection atomically.
- Limited and seasonal storefront presentation with rarity, upcoming/active/ended availability states, badges, countdown copy, and acquisition-safe filtering.
- Filterable Favorites Center with search, cosmetic/product type, rarity, availability, tags, affordability, ownership, and sorting controls.
- Inventory Quick Equip actions backed by the Base public selection contract.
- Private Store Activity Center covering purchases, sent/received gifts, Orb activity, and wallet summary without exposing other users' financial state.
- Private purchase/gift history surface.
- Native in-app gift notifications with best-effort post-commit delivery.
- Read-only Admin System Health diagnostics for Store/Base readiness, public capabilities, catalog consistency, availability windows, and configured payment-provider counts.
- Native Store admin audit log using Discourse staff history with whitelist-only metadata.
- Version-aware `BaseContract` adapter that consumes Base Integration Contract v1 and preserves legacy fallback only when no manifest exists.
- Simplified Chinese (zh_CN) client and server locales.

### Changed

- Gift notification clicks now open the unified `/store/activity` center.
- Store previews and interactive controls respect reduced-motion preferences and expose visible keyboard focus states.
- Mobile Store layouts, dialogs, previews, navigation, and narrow-screen overflow handling were hardened while preserving desktop behavior.
- Browse dropdown layering and hover behavior were corrected and retained through the final release merge.
- Cross-plugin Integration Runtime CI now runs for every pull request targeting `main` and again on `main` pushes, checking out the exact Store revision being validated.

### Fixed

- Recalculated wallet lifetime counters from the ledger, made ledger entries read-only, deduplicated admin adjustments, and added daily wallet reconciliation.
- Fail closed with a localized 503 when the base cosmetics contract is unavailable.
- Deduplicated seeded default missions after the mission-key migration.

### Safety and compatibility

- Store remains dependent on `discourse-user-cosmetics`; the Base plugin does not depend on Store.
- Wallet, ledger, purchase, gift, payment, fulfillment, and refund authority remain server-side.
- Gift notifications run only after the gift transaction commits and cannot roll back a completed financial action if notification persistence fails.
- Unsupported or malformed Base contract manifests fail closed; older Base installations without a manifest retain explicit legacy public-method probing.
- No release tag or semantic-version bump is implied by this Unreleased section.
