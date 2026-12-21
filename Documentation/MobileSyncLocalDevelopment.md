# Mobile Sync Local Development

Every build includes Mobile Sync through the [mobile-core](https://github.com/quran/mobile-core) Swift package, which `Package.swift` resolves from GitHub unless `MOBILE_CORE_PATH` points at a local checkout.

## Build and run the Example app

```bash
make build-example
make run-example
```

These targets build into `.build/DerivedData/default`. The run target builds, boots its configured simulator, installs, and launches the Example app.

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
make build-local-debug
make test-local-debug

# Build or launch the example app against the local mobile-core
make build-example-local-debug
make run-example-local-debug QURAN_OAUTH_CLIENT_ID=<client-id>
```

`MOBILE_CORE_PATH` selects the local `mobile-core` package, while `MOBILE_CORE_XCFRAMEWORK_PATH` selects the local KMP binary. The Makefile sets both from `MOBILE_CORE_DIR`, which defaults to the sibling checkout. Override it when using another layout:

```sh
make build-local-debug \
  MOBILE_CORE_DIR=/path/to/mobile-core \
  MOBILE_CORE_XCFRAMEWORK_PATH=relative/path/to/Shared.xcframework
```

`MOBILE_CORE_XCFRAMEWORK_PATH` is relative to the `mobile-core` root, as required by Swift Package Manager binary targets. Swift Package Manager names a local package after its folder, so the checkout's folder must be named `mobile-core`.

The `*-local-debug` targets build into `.build/DerivedData/local-debug`, apart from the `.build/DerivedData/default` the other targets use.

## Logs

Mobile Sync logs go to swift-log under the `mobile-sync` label, with the component, such as `NotesSyncAdapter` or `SyncHttp`, as the log source (the Example app's stderr output omits sources). The app passes the level its swift-log handlers use to `MobileSyncLogBridge.install(level:)`. Each HTTP request and response logs a summary line at info level; a call that fails without a response logs it at warning. At debug level, the full request and response follow, with headers and text bodies. Mobile Sync logs bodies whole, and the Quran app's log files keep every entry whole. Authentication and cookie headers are always masked.

The Example app logs at debug level, so it always includes HTTP details. The Quran app logs at debug level in debug builds and in release builds whose environment is explicitly set to prelive, such as a prelive TestFlight beta. Other release builds follow **Settings › Diagnostics › Enable debug logging** after the next launch.

## Required runtime environment variables

Provide:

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

- Settings shows the Quran.com login/logout action.
- Saving a new note or creating a collection while signed out shows a sign-in toast, at most twice and a week apart.
- Bookmarks, notes, highlights, and collections are stored through `mobile-core`. Their legacy Core Data records are only read, by the import that runs on upgrade; the last pages stay in Core Data.

## Manual verification

1. Sign in from Settings.
2. Add a page bookmark.
3. Restart the app and confirm the bookmark still appears.
4. Remove the bookmark and confirm it disappears locally.
5. If another client is available on the same account, verify the bookmark syncs across devices.
