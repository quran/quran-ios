# QuranEngine

## Make commands

- Package: `make build`, `make test`
- Example app: `make build-example`, `make run-example`, `make run-example-whats-new`
- Local mobile-core: `make build-mobile-core`, `make build-local-debug`, `make test-local-debug`, `make build-example-local-debug`, `make run-example-local-debug`
- SwiftFormat: `make format-lint`

Package build targets honor `TARGET` as a scheme override, such as `make build TARGET=NoorUI`. Package test targets always use the `QuranEngine-Package` scheme. Omit `TARGET` to run its full test plan, or set a production or test target to filter the run, such as `make test TARGET=AyahMenuFeature` or `make test TARGET=AyahMenuFeatureTests`. Keep every package test target in `QuranEngine-Package.xctestplan`.

Hangs fail fast: the test plan gives each test 60 s (a test may raise its `executionTimeAllowance` up to 300 s; XCTest then kills it with a spindump and runs the rest), and `make test` and `make test-local-debug` kill the whole xcodebuild process group after `TEST_TIMEOUT` minutes (default 40, build included), such as `make test TEST_TIMEOUT=60`.

Never overlap two package test runs on one simulator. Their test processes share its UserDefaults and Documents, so one run's resets break the other's preference tests. Give each concurrent run its own simulator through `PACKAGE_DESTINATION`, or run them one after the other. `TEST_WORKERS=<n>` runs test bundles in parallel, such as `make test TEST_WORKERS=2`; each worker runs on its own clone of the destination simulator.

Local mobile-core targets expect `quran-ios` and `mobile-core` under one workspace. The Makefile finds that workspace through `git rev-parse --git-common-dir`, so the defaults work from both the primary checkout and Git worktrees. Do not derive sibling repositories from `../` relative to a worktree. `MOBILE_CORE_DIR` locates the mobile-core checkout, which holds both the Gradle build and the Swift package; the Makefile passes it as `MOBILE_CORE_PATH` to select the local package and passes `MOBILE_CORE_XCFRAMEWORK_PATH` to select its local binary; path presence is the local/remote switch. The Makefile must supply and validate these paths. Keep the XCFramework path relative to the `mobile-core` root because SwiftPM binary target paths must be relative.

Keeping these commands green locally should keep the CI workflow green as well.

## Architecture

- Respect target layers: `Core`/`Model` stay foundational, `Data` owns persistence/network implementations, `Domain` owns business services, `Features` own UI workflows, and `Example` wires concrete dependencies.
- Avoid dependency direction reversals. Lower layers should not import feature/app targets.
- Add new modules through the `Package.swift` target helpers and keep dependencies explicit.
- Prefer extending existing services/builders over creating parallel abstractions.
- Keep feature entry points in `*Builder` types; dependency wiring belongs in builders/container, not views.
- Pass dependencies directly to view-model initializers; do not introduce nested `Deps` or dependency-bag types.

## UI and features

- `ViewModel`, builder, and UIKit/SwiftUI presentation code should be `@MainActor` when touching UI state.
- Keep navigation through listener/navigator protocols already used by the feature.
- Do not introduce new listener or delegate patterns unless extending an existing one; prefer closure-based callbacks for new interaction seams.
- Views should stay mostly declarative; business logic belongs in view models/interactors/services.
- Reuse NoorUI/UIx components before adding one-off controls.
- Put new reusable UI components in NoorUI; avoid feature-local component duplicates.
- Prefer `NoorAnimation.standard` for SwiftUI animations and `NoorAnimation.animate` for UIKit animations unless there is a clear reason for different behavior. Preserve Reduce Motion handling and intentional animation suppression.
- Do not add a NoorUI dependency to lower-level modules such as UIx.
- Use NoorUI navigation-action components instead of constructing feature-local buttons.
- Name SF Symbols through `NoorSystemImage`, never string literals: `.image` in SwiftUI, `.uiImage` in UIKit. Add cases named by meaning; when the glyph already has a case with another meaning, add a `static var` alias. Prefer an SF Symbol to a new bundled image, and use `NoorImage` only for custom assets with no SF Symbol equivalent. `make format-lint` enforces this outside UIx, tests and `#Preview`.
- Keep Edit, Close, overflow, and secondary navigation-bar actions neutral. Reserve the app tint for Done and primary actions.
- `NoorListIcon`/`NoorListItem` leading icons take the app tint by default. Pass an explicit color for icons that carry meaning (bookmark and collection colors) or state (unselected selection circles), and secondary label for search-suggestion and recents glyphs.
- Use Done only to commit or finish an editing/confirmation flow. Use a leading Close × for dismissal-only modals, with localized accessibility text.
- Let pushed screens use the standard Back button; do not add Close or Done solely to pop them.
- Match established layouts in analogous features before introducing a new visual pattern.
- Render Quran Arabic with NoorUI's Quran text APIs and Quran font; never use a system font.
- Render sura names with NoorUI's `MultipartText` sura interpolations (`sura:`, `ayah:`, `suras:`, `ayahRange:`/`ayahRanges:`), which show the plain localized name outside Arabic locales and the decorated name in Arabic locales. Reserve `nameStyle: .decorated` (localized plus decorated outside Arabic) for the home Surahs and Juz' lists, the Quran page header (which falls back when it doesn't fit), and the translation sura banner; `.text` keeps plain Arabic and is only for the reading-bookmark menu row.
- Prefer native `UINavigationItem` title, subtitle, and attributed-title APIs; use a custom `titleView` only when native APIs cannot meet the requirement. For pre-iOS 26 fallback, combine title and subtitle as `Title (Subtitle)`.
- Inject concrete data services through builders and view models; do not wrap them in closure-based adapters.
- Use `@ScaledMetric` for explicit UI dimensions that should scale with Dynamic Type; avoid fixed numeric layout metrics.
- Prefer default `.padding()` spacing; specify edges or values only when the design requires custom spacing.
- Always use `#Preview` for SwiftUI previews; do not use `PreviewProvider`.
- Preserve localized strings; do not hardcode user-facing text unless existing nearby code does.

## Localization

- When adding or removing a supported language, update `supportedLocalizations` in `Core/Localization/Tests/LocalizationCatalogTests.swift`.
- Add UI strings to every `Localizable.strings` or `Localizable.stringsdict`. Only `Suras.strings` and `Readers.strings` are imported from Android.
- `Localizable` tables sync with Lokalise through `Tools/lokalise.py`. Add a new string in English and every language (AI translated if no translator is at hand); reviewers correct translations on Lokalise.
- A merge to main that changes a `Localizable` table runs the Lokalise workflow's push: English replaces Lokalise's, keys English dropped are deleted, and translations the repo added or changed upload, unless Lokalise's changed too and the English didn't. On weekdays it also pulls Lokalise's translations into one pull request; fix translations on Lokalise, not in that pull request. A pull edits translation files entry by entry and never writes English; a key's Lokalise description is the English comment directly above it, and only an added translation copies it.
- Before a release, run the Lokalise workflow by hand to pull. A push that would delete more than 20 keys stops; once the deletions are intended, run the workflow by hand with a higher `max_deletions`. A push with no base to merge from (no `lokalise-pushed` tag, or one outside main's history) stops, and skips that run's pull, if any translation differs between the repo and Lokalise; run the workflow by hand with `since` set to the commit Lokalise was last synced with. A re-run of a run given `since` stops, since `since` may be stale by then; run the workflow again instead. Any warning, such as a translation changed both here and on Lokalise, fails the Lokalise run once the sync finishes; the run's summary and the pull request list the warnings. A translation changed both here and on Lokalise keeps Lokalise's; until the pull brings it into main, each pull request warns that it replaces the repo's.
- Run `make test TARGET=LocalizationTests` after localization catalog changes.
- Format user-facing numbers with `NumberFormatter.shared`, `lFormat`, or `MultipartText`, or give the formatter `Locale.fixedCurrentLocaleNumbers`, so every screen uses the same digits. Do not use `.formatted()`, `Locale.current`, or `.autoupdatingCurrent` for displayed numbers. A number passed to `lFormat` as `%@` must already be formatted one of these ways.

## Help center

- `Help/` is the help center: one Markdown topic per task in `Help/content/topics`, built into a static site with Bun. `Help/README.md` has the topic format, the wording rules and the commands.
- Keep the topics true to the app. A change a user can see belongs in the same pull request as its help text: a renamed or removed string, a moved button, a changed step or a changed limit. Search `Help/content/topics` for the label or the feature's name. Bold text in a topic is the app's exact English label.
- A new feature that a user has to find or learn gets a new topic: add the file, list it in a section in `Help/content/site.json`, and add the questions a user would type to `Help/test/questions.json`. Mark it `draft: true` until the steps were followed on a running app.
- A feature that changed for existing users is explained in a "what changed" topic (`type: changed`), such as `bookmarks-in-3-1`, which says where each old thing went.
- When a feature is removed, remove its topic, its entry in `site.json`, and the links and `related` lines that point to it. The build fails while one is left. If the topic's link was shared with users, say so in the pull request, because that address stops working.
- Run `bun run check` in `Help` after changing a topic or an English string that topics quote. It fails when a bold label is no longer in `Core/Localization/Sources/Resources/en.lproj`.
- Pictures and clips are not in git. They are files in a GitHub Release, listed in `Help/media.json`. When a screen a picture shows has changed, say so in the pull request; do not commit pictures.

## Concurrency

- Prefer `Sendable` on models/services crossing concurrency boundaries.
- Avoid detached tasks unless there is a clear lifecycle reason.
- Prefer structured async flows; keep `Task {}` usage close to UI/event boundaries.
- Be careful with shared mutable state; use existing `Locking`, actors, or `ManagedCriticalState` patterns.

## Persistence and data

- Use existing persistence boundaries (`CoreDataPersistence`, GRDB persistence targets, test support) instead of ad hoc file/database access.
- Keep mapping between external SDK/data models and QuranEngine models in domain/data services, not features.
- Treat migrations and sync mapping as user-data-sensitive; add narrow regression coverage when changing them.

## Mobile Sync

- Use only MobileCore's Swift API. Never `import Shared` or name its Kotlin types; add missing wrappers to `mobile-core`. `make format-lint` enforces this.

## Style

- Follow local `// MARK:` organization and existing access-control style.
- Prefer small files/types; split when a file grows into several responsibilities.
- Keep public API minimal; default to internal/private.
- Avoid drive-by cleanup in unrelated modules.
- Use SwiftFormat; do not hand-format around it.

## Pull requests

- Do not add PR screenshots to git. Upload them directly to GitHub and reference the attachment URLs in the PR description.
- Use the Codex in-app browser to upload PR screenshots to GitHub.
- When uploading a screenshot to a PR description, edit its width to around 300 px and remove the height.

## Dependencies

- New third-party dependencies need a quick health check and should be added only when they remove meaningful complexity.
- Prefer existing packages/utilities already in the repo.

## Testing guidance

- Keep tests in their owning module's `Tests` target. `AllTargetsTests` exists only to link otherwise-untested targets for coverage; do not add behavioral tests there without explicit confirmation.
- Prefer real objects whenever practical. Use real model types, services, persistence stacks, parsers, mappers, builders, and value objects instead of test doubles.
- Use fakes only at process or platform boundaries: filesystem, network/session, clock/time, bundle/resources, keychain, OAuth/auth SDK, external SDKs, UIKit navigation/presentation seams.
- For sync persistence behavior, always use the real MobileSync database through `MobileSyncTestDatabase` from mobile-core's `MobileCoreTestSupport` product; never fake `MobileSyncDataService`, `MobileSyncNoteService`, or another sync persistence service.
- Use `Domain/AnnotationsService/Tests/MobileSyncNoteServiceTests.swift` as the reference pattern: `override func setUp() async throws { try await database.reset() }` (and the same reset in `tearDown`), then exercise the production service and assert database-observable state.
- Do not add mocks or a mocking framework. Avoid generated mocks.
- Do not introduce protocols only to make something mockable. Protocols should represent real architectural boundaries already useful in production.
- If a fake is reused across modules, put it in a dedicated `*Fake` target next to the boundary module, like `SystemDependenciesFake`, `NetworkSupportFake`, or `AuthenticationClientFake`.
- If a double is test-local and single-purpose, keep it private in that test file.
- Name test doubles by role: `Fake` for behavior/state simulation, `Spy` only when recording calls is the assertion, `Unavailable...` or `Noop...` for null behavior. Avoid `Mock`.
- Prefer asserting observable state/output over call order. Interaction assertions should be rare and mostly for delegates, navigation, analytics, or boundary effects.
- Fakes should be deterministic, small, and behavior-oriented. Do not reimplement the full production dependency.
- For persistence behavior, prefer real in-memory/temp persistence or repo test support over fakes when feasible.
- Bug fixes should include a regression test when the behavior is reachable without excessive scaffolding.
- Keep tests focused: one behavior per test, explicit setup, no hidden dependence on ambient env.
