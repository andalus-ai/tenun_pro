# Repository guidance

## Purpose and ownership
- This repository owns commercial Tenun chart implementations and commercial-only capabilities.
- Reuse Apache-tier chart APIs and shared contracts from `tenun` and `tenun_core`.
- Do not copy core chart implementations into Pro.
- Keep each commercial section independently discoverable through focused entrypoints and registration bundles.

## Dependency and licensing rules
- Allowed dependencies: `tenun` and `tenun_core`.
- Pro must never be a dependency of either package.
- Do not commit local path dependency overrides; published consumers must resolve package dependencies normally.
- Client-side entitlement checks are product gating, not a security boundary for protected server resources.
- Keep license validation, entitlement resolution, and chart registration responsibilities separated.

## API and compatibility
- Keep the broad Pro entrypoint and focused section entrypoints documented.
- Commercial APIs must not leak into the Apache core entrypoint.
- Maintain a single source of truth for sections, chart types, entitlements, and entrypoints.
- Preserve compatibility or document migration for breaking changes.

## Implementation quality
- Add tests for package boundaries, entrypoints, entitlement policy, and chart registration.
- Run `dart format --output=none --set-exit-if-changed .`, `dart analyze --fatal-infos`, and `flutter test`.
- Do not claim validation passed unless the commands were actually run.


## Pro Bar Race animation performance
- Build the category-key union and interpolation buffers only when chart data changes.
- Keep per-frame interpolation in a fixed render buffer; do not allocate maps, sets, entry lists, or top-N lists during animation ticks.
- Drive `_BarRacePainter` with `CustomPainter(repaint: animation)`; do not rebuild the widget tree for each transition tick.
- Sorting the reusable entry buffer is expected because ranking order changes continuously; keep the buffer and entry objects stable.
- Widget state rebuilds are reserved for discrete frame/control/marker changes, not animation progress.


## Pro reduced-motion and animation lifecycle
- Animated Pro charts must honor `MediaQueryData.disableAnimations` through the shared `ChartAnimationPolicy` from `tenun_core`.
- Reduced motion must not allocate transition or autoplay controllers; render the final transition geometry immediately.
- Disable automatic playback in reduced-motion mode while retaining accessible manual frame navigation with immediate state changes.
- Re-evaluate inherited accessibility and `TickerMode` settings in `didChangeDependencies`; dispose/recreate controllers only when the effective motion policy changes.
- Pause both transition and autoplay controllers with `stop(canceled: false)` when `TickerMode` is disabled, then resume from their current progress when enabled. Never let muted tickers accumulate elapsed time offscreen.
- Do not duplicate the shared animation policy inside Pro.


## Host-controlled Pro Bar Race visibility
- `BarRaceChartWidget` accepts an optional host-owned `ValueListenable<bool>` visibility signal; pass it when a dashboard, tab, sliver, or viewport knows whether the chart is visible.
- Host visibility and `TickerMode` are independent gates. Resume transition and autoplay only when both are active and reduced motion permits animation.
- Pause both controllers with `stop(canceled: false)` so hidden time is not consumed and current progress is preserved.
- Subscribe to host visibility only while motion is enabled; detach when reduced motion disables animation, when the notifier changes, and during disposal.
- Keep the signal optional: static/reduced-motion charts must not allocate animation controllers or subscribe to visibility notifications.
- The host owns the notifier lifecycle. Do not dispose a notifier supplied by the caller.
