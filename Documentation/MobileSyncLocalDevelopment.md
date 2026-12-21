# Mobile Sync Local Development

This project keeps the mobile sync integration behind the `QURAN_SYNC` compilation flag.

## Enable the feature

### Build flags

Package targets read `QURAN_SYNC` from the process environment in `Package.swift`. Any non-empty value other than `0` enables package sync support. Use `1` by convention:

```bash
QURAN_SYNC=1
```

Use an empty, unset, or `0` value for the no-sync path:

```bash
QURAN_SYNC=
# or
QURAN_SYNC=0
```

The environment value only affects Swift Package evaluation. To compile app or project code guarded by `#if QURAN_SYNC`, add `QURAN_SYNC` to the target's `SWIFT_ACTIVE_COMPILATION_CONDITIONS` / "Active Compilation Conditions" build setting, or pass `-D QURAN_SYNC` through `OTHER_SWIFT_FLAGS`.

When switching modes outside the Makefile, use separate DerivedData paths or **Product > Clean Build Folder** so Xcode does not reuse build products from the other mode.

### From the command line

Use the Makefile targets for local verification:

```bash
make build-example-no-sync
make build-example-sync
make run-example-no-sync
make run-example-sync
```

These targets use separate DerivedData paths under `.build/DerivedData/no-sync` and `.build/DerivedData/sync`, so switching sync modes does not reuse stale build products and each mode still gets incremental builds. The run targets build, boot their configured simulator, install, and launch the Example app. No package-cache reset is needed.

The sync target sets `QURAN_SYNC` for `Package.swift` and passes `-D QURAN_SYNC` only to the Example app target:

```bash
QURAN_SYNC=1 xcrun xcodebuild \
  -derivedDataPath .build/DerivedData/sync \
  build \
  -project Example/QuranEngineApp.xcodeproj \
  -scheme QuranEngineApp \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS' \
  'OTHER_SWIFT_FLAGS=$(inherited) -D QURAN_SYNC'
```

## Build against a local mobile-core checkout

To change `mobile-core` and QuranEngine together, keep both repositories under the same workspace. `mobile-core` holds the Kotlin code and the Swift package, whose `Package.swift` is at its root:

```text
Quran/
├── mobile-core/
└── quran-ios/
```

The Makefile derives the workspace from Git's common directory. This works from both the primary `quran-ios` checkout and Git worktrees, whose immediate parent does not contain the sibling repositories.

```sh
# Build the KMP debug XCFramework, then build the MobileCore Swift package against it
make build-mobile-core

# Build or test QuranEngine against the local mobile-core
make build-sync-local-debug
make test-sync-local-debug

# Build or launch the example app against the local mobile-core
make build-example-sync-local-debug
make run-example-sync-local-debug QURAN_OAUTH_CLIENT_ID=<client-id>
```

`MOBILE_CORE_PATH` selects the local `mobile-core` package, while `MOBILE_CORE_XCFRAMEWORK_PATH` selects the local KMP binary. The Makefile sets both from `MOBILE_CORE_DIR`, which defaults to the sibling checkout. Override it when using another layout:

```sh
make build-sync-local-debug \
  MOBILE_CORE_DIR=/path/to/mobile-core \
  MOBILE_CORE_XCFRAMEWORK_PATH=relative/path/to/Shared.xcframework
```

`MOBILE_CORE_XCFRAMEWORK_PATH` is relative to the `mobile-core` root, as required by Swift Package Manager binary targets. Swift Package Manager names a local package after its folder, so the checkout's folder must be named `mobile-core`.

## Logs

Mobile Sync logs go to swift-log under the `mobile-sync` label, with the component, such as `NotesSyncAdapter` or `SyncHttp`, as the log source (the Example app's stderr output omits sources). The app passes the level its swift-log handlers use to `MobileSyncLogBridge.install(level:)`. Each HTTP request and response logs a summary line at info level; a call that fails without a response logs it at warning. At debug level, the full request and response follow, with headers and text bodies. Mobile Sync logs bodies whole; the Quran app's log files cap long entries in release builds, and debug builds keep them whole. Authentication and cookie headers are always masked.

The Example app logs at debug level, so it always includes HTTP details. The Quran app logs at debug level in debug builds and in sync release builds whose environment is explicitly set to prelive, such as a prelive TestFlight beta. Other release builds follow **Settings › Diagnostics › Enable debug logging** after the next launch.

## Required runtime environment variables

For the sync path, provide:

- `QURAN_OAUTH_CLIENT_ID`. Without it, the Example app still uses Mobile Sync for local data, but sign-in is unavailable.

Optional:

- `QURAN_OAUTH_ENVIRONMENT`
- `QURAN_OAUTH_CLIENT_SECRET`

`QURAN_OAUTH_ENVIRONMENT` selects the Mobile Sync OAuth and API environment:

- unset, `production`, or any value other than `prelive`: production
- `prelive`: prelive

`QURAN_OAUTH_CLIENT_SECRET` is only needed when the configured OAuth client is registered as a confidential client. If the environment supports a public PKCE client, leave the secret unset.

`Container` passes the environment to Mobile Sync as an `AppEnvironment`. Mobile Sync defines each environment's auth and sync server URLs, the `com.quran.oauth://callback` redirect URI, and the requested scopes.

## Expected behavior

When `QURAN_SYNC` is enabled:

- Settings shows the Quran.com login/logout action.
- Saving a new note or creating a collection while signed out shows a sign-in toast, at most twice and a week apart.
- Page bookmarks are stored through `mobile-core` instead of Core Data.

When the flag is disabled:

- the app falls back to the existing Core Data page bookmarks
- Settings shows Quran.com sign-in as unavailable

## Manual verification

1. Sign in from Settings.
2. Add a page bookmark.
3. Restart the app and confirm the bookmark still appears.
4. Remove the bookmark and confirm it disappears locally.
5. If another client is available on the same account, verify the bookmark syncs across devices.
