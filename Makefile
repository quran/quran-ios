SHELL=/bin/bash

BUILD_TOOLS_DIR=./BuildTools

PACKAGE_SCHEME ?= QuranEngine-Package
PACKAGE_SDK ?= iphonesimulator
PACKAGE_DESTINATION ?= name=iPhone 17e,OS=latest
EXAMPLE_PROJECT ?= Example/QuranEngineApp.xcodeproj
EXAMPLE_SCHEME ?= QuranEngineApp
EXAMPLE_SDK ?= iphonesimulator
EXAMPLE_DESTINATION ?= generic/platform=iOS
EXAMPLE_BUNDLE_IDENTIFIER ?= com.quran.QuranEngineApp
EXAMPLE_RESOURCES_DIR ?= Example/QuranEngineApp/Resources
# simctl needs a concrete runtime version when locating the device to launch.
LATEST_IOS_SIMULATOR_OS = $(shell xcrun simctl list runtimes | sed -nE 's/^iOS ([0-9.]+) .* - com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9-]+$$/\1/p' | sort -V | tail -n 1)
EXAMPLE_NO_SYNC_SIMULATOR ?= iPhone 17e,$(LATEST_IOS_SIMULATOR_OS)
EXAMPLE_SYNC_SIMULATOR ?= iPhone 17 Pro Max,$(LATEST_IOS_SIMULATOR_OS)
DERIVED_DATA_DIR ?= .build/DerivedData
GIT_COMMON_DIR := $(shell git rev-parse --path-format=absolute --git-common-dir)
QURAN_WORKSPACE_DIR := $(abspath $(GIT_COMMON_DIR)/../..)
MOBILE_SYNC_DIR ?= $(QURAN_WORKSPACE_DIR)/mobile-sync
MOBILE_SYNC_SPM_PATH ?= $(QURAN_WORKSPACE_DIR)/mobile-sync-spm
MOBILE_SYNC_CONFIGURATION ?= debug
MOBILE_SYNC_XCFRAMEWORK_PATH ?= ../mobile-sync/umbrella/build/XCFrameworks/$(MOBILE_SYNC_CONFIGURATION)/Shared.xcframework
MOBILE_SYNC_XCFRAMEWORK_OUTPUT ?= $(MOBILE_SYNC_DIR)/umbrella/build/XCFrameworks/$(MOBILE_SYNC_CONFIGURATION)/Shared.xcframework
MOBILE_SYNC_SPM_SCHEME ?= MobileSync
MOBILE_SYNC_SPM_SDK ?= iphonesimulator
MOBILE_SYNC_SPM_DESTINATION ?= generic/platform=iOS Simulator
MOBILE_SYNC_SPM_DERIVED_DATA ?= .build/DerivedData/local-$(MOBILE_SYNC_CONFIGURATION)
QURAN_OAUTH_CLIENT_ID ?=
# Minutes a package test command, its build included, may run before its process group is killed.
TEST_TIMEOUT ?= 40
# xcodebuild actions of the package test targets. CI runs build-for-testing and then
# test-without-building, so CI can wait for its simulator's boot between the build and the tests.
TEST_ACTION ?= build test
# A file that also gets the test command's raw xcodebuild output, with its build timing summary,
# which xcbeautify drops. Each line is prefixed with its wall-clock time, HH:MM:SS.mmm.
BUILD_TIMING_LOG ?=
# Parallel test workers, each on its own clone of the destination simulator; empty runs tests serially.
TEST_WORKERS ?=
# Package test targets to run, separated by spaces, such as TEST_TARGETS="UtilitiesTests PreferencesTests".
# It adds to TARGET: the run covers TARGET's tests and every target listed. With both empty, the whole test
# plan runs.
TEST_TARGETS ?=
# Where the package test command writes its result bundle, which must not exist yet. Concurrent runs that
# share a DerivedData folder need one each, so their bundles can't collide.
RESULT_BUNDLE_PATH ?=
# An .xctestrun file from build-for-testing, for TEST_ACTION=test-without-building: the tests run from it
# instead of the scheme, which skips resolving packages and loading the project. It carries the test plan's
# settings.
XCTESTRUN ?=
# Simulator test bundles need no signature beyond the linker's, the package has no App Intents, and the
# OS ships the Swift libraries the bundles use, so skip signing, App Intents extraction and the Swift
# library copy: each ran once per test bundle, and package targets relink into every bundle.
PACKAGE_TEST_SETTINGS ?= CODE_SIGNING_ALLOWED=NO LM_SKIP_METADATA_EXTRACTION=YES DONT_RUN_SWIFT_STDLIB_TOOL=YES
# Package tests collect code coverage by default, but nothing reads it from these commands, and its
# instrumentation slows building and running the tests. Tests run from Xcode are unaffected.
PACKAGE_TEST_FLAGS ?= -enableCodeCoverage NO

SWIFT_FORMAT_REPO=https://github.com/nicklockwood/SwiftFormat
SWIFT_FORMAT_VERSION=0.62.1
SWIFT_FORMAT_DIR=$(BUILD_TOOLS_DIR)/SwiftFormat
SWIFT_FORMAT_BIN=$(SWIFT_FORMAT_DIR)/.build/release/swiftformat
SWIFT_FORMAT_VERSION_FILE=$(abspath $(SWIFT_FORMAT_DIR))/.swiftformat-version

BUILD_SCHEME=$(if $(TARGET),$(TARGET),$(PACKAGE_SCHEME))
TEST_TARGET=$(if $(TARGET),$(if $(filter %Tests,$(TARGET)),$(TARGET),$(TARGET)Tests))
TEST_FILTER=$(addprefix -only-testing:,$(TEST_TARGET) $(TEST_TARGETS))
RESULT_BUNDLE_FLAGS=$(if $(RESULT_BUNDLE_PATH),-resultBundlePath "$(RESULT_BUNDLE_PATH)")
TEST_RUN_FLAGS=$(strip $(TEST_FILTER) $(RESULT_BUNDLE_FLAGS))
TEST_SOURCE_FLAGS=$(if $(XCTESTRUN),-xctestrun "$(XCTESTRUN)",-scheme "$(PACKAGE_SCHEME)")
BUILD_TIMING_FLAGS=$(if $(BUILD_TIMING_LOG),-showBuildTimingSummary)
# Passes each line to stdout unchanged and writes it to BUILD_TIMING_LOG after the time it arrived.
BUILD_TIMING_FILTER=perl -MPOSIX=strftime -MTime::HiRes=time -e 'open(my $$log, ">", $$ARGV[0]) or die "$$ARGV[0]: $$!\n"; $$log->autoflush(1); STDOUT->autoflush(1); while (<STDIN>) { my $$now = time; print; printf $$log "%s.%03d %s", strftime("%H:%M:%S", localtime $$now), ($$now - int $$now) * 1000, $$_ }' "$(BUILD_TIMING_LOG)"
BUILD_TIMING_TEE=$(if $(BUILD_TIMING_LOG),| $(BUILD_TIMING_FILTER))
TEST_PARALLEL_FLAGS=$(if $(TEST_WORKERS),-parallel-testing-enabled YES -parallel-testing-worker-count $(TEST_WORKERS))
WITH_TEST_TIMEOUT=perl Tools/run-with-timeout.pl $(TEST_TIMEOUT)
# Xcode mounts the Metal toolchain at a path that changes on every boot and puts it in every link's
# environment, so builds reach it through a link at this fixed path instead; see Tools/link-metal-toolchain.sh.
STABLE_TOOLCHAINS_DIR ?= $(abspath .build/Toolchains)
WITH_STABLE_TOOLCHAINS=Tools/link-metal-toolchain.sh "$(STABLE_TOOLCHAINS_DIR)" && env EXTERNAL_TOOLCHAINS_DIR="$(STABLE_TOOLCHAINS_DIR)"
WITHOUT_QURAN_SYNC=set -o pipefail; $(WITH_STABLE_TOOLCHAINS) QURAN_SYNC=
WITH_QURAN_SYNC=set -o pipefail; $(WITH_STABLE_TOOLCHAINS) QURAN_SYNC=QURAN_SYNC
WITH_LOCAL_MOBILE_SYNC=set -o pipefail; env MOBILE_SYNC_XCFRAMEWORK_PATH="$(MOBILE_SYNC_XCFRAMEWORK_PATH)"
WITH_LOCAL_QURAN_SYNC=set -o pipefail; $(WITH_STABLE_TOOLCHAINS) QURAN_SYNC=QURAN_SYNC MOBILE_SYNC_SPM_PATH="$(MOBILE_SYNC_SPM_PATH)" MOBILE_SYNC_XCFRAMEWORK_PATH="$(MOBILE_SYNC_XCFRAMEWORK_PATH)"
WITHOUT_QURAN_SYNC_DERIVED_DATA=$(DERIVED_DATA_DIR)/no-sync
WITH_QURAN_SYNC_DERIVED_DATA=$(DERIVED_DATA_DIR)/sync
WITH_LOCAL_QURAN_SYNC_DERIVED_DATA=$(DERIVED_DATA_DIR)/sync-local-$(MOBILE_SYNC_CONFIGURATION)
WITH_QURAN_SYNC_APP_SWIFT_FLAGS='OTHER_SWIFT_FLAGS=$$(inherited) -D QURAN_SYNC'
WHATS_NEW_LAUNCH_ARGUMENTS=-whats-new.seen-version 0
LOCAL_SYNC_SIMULATOR_ENV=env $(if $(QURAN_OAUTH_CLIENT_ID),SIMCTL_CHILD_QURAN_OAUTH_CLIENT_ID="$(QURAN_OAUTH_CLIENT_ID)")
comma := ,
simulator-os = $(lastword $(subst $(comma), ,$(1)))
simulator-name = $(subst $(comma)$(call simulator-os,$(1)),,$(1))
simulator-destination = platform=iOS Simulator,name=$(call simulator-name,$(1)),OS=$(call simulator-os,$(1))

define run-example-app
	@simulator="$$(xcrun simctl list devices "iOS $(call simulator-os,$(1))" | grep -F "    $(call simulator-name,$(1)) (" | sed -nE 's/.*\(([[:xdigit:]-]{36})\).*/\1/p' | head -n 1)"; \
	if [ -z "$$simulator" ]; then \
		echo "$(call simulator-name,$(1)) with iOS $(call simulator-os,$(1)) is not available." >&2; \
		exit 1; \
	fi; \
	if ! xcrun simctl list devices booted | grep -Fq "$$simulator"; then \
		xcrun simctl boot "$$simulator"; \
	fi; \
	open -a Simulator --args -CurrentDeviceUDID "$$simulator"; \
	xcrun simctl bootstatus "$$simulator" -b; \
	xcrun simctl install "$$simulator" "$(2)/Build/Products/Debug-iphonesimulator/$(EXAMPLE_SCHEME).app"; \
	if [ -n "$(strip $(3))" ]; then \
		xcrun simctl terminate "$$simulator" "$(EXAMPLE_BUNDLE_IDENTIFIER)" >/dev/null 2>&1 || true; \
	fi; \
	$(4) xcrun simctl launch "$$simulator" "$(EXAMPLE_BUNDLE_IDENTIFIER)" $(3)
endef

.PHONY: test-no-sync test-sync
.PHONY: build-no-sync build-sync
.PHONY: build-example-no-sync build-example-sync
.PHONY: run-example-no-sync run-example-sync run-example-no-sync-whats-new run-example-sync-whats-new
.PHONY: build-mobile-sync-spm build-sync-local-debug test-sync-local-debug
.PHONY: build-example-sync-local-debug run-example-sync-local-debug
.PHONY: clone-swiftformat build-swiftformat force-build-swiftformat clean-swiftformat format-lint format-autocorrect lint-no-kotlin-interop lint-system-symbols
.PHONY: install-swiftlint build-for-analyzer swiftlint-analyzer
.PHONY: preview test-preview-tools
.PHONY: lokalise-pull lokalise-push test-lokalise-tools
.PHONY: export-example-app-icon-images

test-no-sync:
	$(WITHOUT_QURAN_SYNC) $(WITH_TEST_TIMEOUT) xcrun xcodebuild -derivedDataPath "$(WITHOUT_QURAN_SYNC_DERIVED_DATA)" $(TEST_ACTION) $(TEST_SOURCE_FLAGS) $(TEST_RUN_FLAGS) $(PACKAGE_TEST_FLAGS) $(PACKAGE_TEST_SETTINGS) -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" $(TEST_PARALLEL_FLAGS) $(BUILD_TIMING_FLAGS) 2>&1 $(BUILD_TIMING_TEE) | xcbeautify --renderer github-actions

test-sync:
	$(WITH_QURAN_SYNC) $(WITH_TEST_TIMEOUT) xcrun xcodebuild -derivedDataPath "$(WITH_QURAN_SYNC_DERIVED_DATA)" $(TEST_ACTION) $(TEST_SOURCE_FLAGS) $(TEST_RUN_FLAGS) $(PACKAGE_TEST_FLAGS) $(PACKAGE_TEST_SETTINGS) -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" $(TEST_PARALLEL_FLAGS) $(BUILD_TIMING_FLAGS) 2>&1 $(BUILD_TIMING_TEE) | xcbeautify --renderer github-actions

build-no-sync:
	$(WITHOUT_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITHOUT_QURAN_SYNC_DERIVED_DATA)" build -scheme "$(BUILD_SCHEME)" -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" 2>&1 | xcbeautify --renderer github-actions

build-sync:
	$(WITH_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITH_QURAN_SYNC_DERIVED_DATA)" build -scheme "$(BUILD_SCHEME)" -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" 2>&1 | xcbeautify --renderer github-actions

build-mobile-sync-spm:
	@test -d "$(MOBILE_SYNC_DIR)" || { echo "mobile-sync not found at $(MOBILE_SYNC_DIR)" >&2; exit 1; }
	@test -n "$(MOBILE_SYNC_SPM_PATH)" || { echo "MOBILE_SYNC_SPM_PATH is required" >&2; exit 1; }
	@test -d "$(MOBILE_SYNC_SPM_PATH)" || { echo "mobile-sync-spm not found at $(MOBILE_SYNC_SPM_PATH)" >&2; exit 1; }
	@test -n "$(MOBILE_SYNC_XCFRAMEWORK_PATH)" || { echo "MOBILE_SYNC_XCFRAMEWORK_PATH is required" >&2; exit 1; }
	cd "$(MOBILE_SYNC_DIR)" && ./gradlew :umbrella:assembleSharedDebugXCFramework
	@test -d "$(MOBILE_SYNC_XCFRAMEWORK_OUTPUT)" || { echo "XCFramework not found at $(MOBILE_SYNC_XCFRAMEWORK_OUTPUT)" >&2; exit 1; }
	cd "$(MOBILE_SYNC_SPM_PATH)" && ( $(WITH_LOCAL_MOBILE_SYNC) xcrun xcodebuild -derivedDataPath "$(MOBILE_SYNC_SPM_DERIVED_DATA)" build -scheme "$(MOBILE_SYNC_SPM_SCHEME)" -sdk "$(MOBILE_SYNC_SPM_SDK)" -destination "$(MOBILE_SYNC_SPM_DESTINATION)" CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | xcbeautify --renderer github-actions )

build-sync-local-debug: build-mobile-sync-spm
	$(WITH_LOCAL_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITH_LOCAL_QURAN_SYNC_DERIVED_DATA)" build -scheme "$(BUILD_SCHEME)" -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" 2>&1 | xcbeautify --renderer github-actions

test-sync-local-debug: build-mobile-sync-spm
	$(WITH_LOCAL_QURAN_SYNC) $(WITH_TEST_TIMEOUT) xcrun xcodebuild -derivedDataPath "$(WITH_LOCAL_QURAN_SYNC_DERIVED_DATA)" $(TEST_ACTION) $(TEST_SOURCE_FLAGS) $(TEST_RUN_FLAGS) $(PACKAGE_TEST_FLAGS) $(PACKAGE_TEST_SETTINGS) -sdk "$(PACKAGE_SDK)" -destination "$(PACKAGE_DESTINATION)" $(TEST_PARALLEL_FLAGS) $(BUILD_TIMING_FLAGS) 2>&1 $(BUILD_TIMING_TEE) | xcbeautify --renderer github-actions

build-example-no-sync:
	$(WITHOUT_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITHOUT_QURAN_SYNC_DERIVED_DATA)" build -project $(EXAMPLE_PROJECT) -scheme $(EXAMPLE_SCHEME) -sdk "$(EXAMPLE_SDK)" -destination "$(EXAMPLE_DESTINATION)" CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | xcbeautify --renderer github-actions

build-example-sync:
	$(WITH_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITH_QURAN_SYNC_DERIVED_DATA)" build -project $(EXAMPLE_PROJECT) -scheme $(EXAMPLE_SCHEME) -sdk "$(EXAMPLE_SDK)" -destination "$(EXAMPLE_DESTINATION)" CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO $(WITH_QURAN_SYNC_APP_SWIFT_FLAGS) 2>&1 | xcbeautify --renderer github-actions

build-example-sync-local-debug: build-mobile-sync-spm
	$(WITH_LOCAL_QURAN_SYNC) xcrun xcodebuild -derivedDataPath "$(WITH_LOCAL_QURAN_SYNC_DERIVED_DATA)" build -project $(EXAMPLE_PROJECT) -scheme $(EXAMPLE_SCHEME) -sdk "$(EXAMPLE_SDK)" -destination "$(EXAMPLE_DESTINATION)" CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO $(WITH_QURAN_SYNC_APP_SWIFT_FLAGS) 2>&1 | xcbeautify --renderer github-actions

run-example-no-sync: EXAMPLE_DESTINATION = $(call simulator-destination,$(EXAMPLE_NO_SYNC_SIMULATOR))
run-example-sync: EXAMPLE_DESTINATION = $(call simulator-destination,$(EXAMPLE_SYNC_SIMULATOR))
run-example-no-sync-whats-new: EXAMPLE_DESTINATION = $(call simulator-destination,$(EXAMPLE_NO_SYNC_SIMULATOR))
run-example-sync-whats-new: EXAMPLE_DESTINATION = $(call simulator-destination,$(EXAMPLE_SYNC_SIMULATOR))
run-example-sync-local-debug: EXAMPLE_DESTINATION = $(call simulator-destination,$(EXAMPLE_SYNC_SIMULATOR))

run-example-no-sync: build-example-no-sync
	$(call run-example-app,$(EXAMPLE_NO_SYNC_SIMULATOR),$(WITHOUT_QURAN_SYNC_DERIVED_DATA))

run-example-sync: build-example-sync
	$(call run-example-app,$(EXAMPLE_SYNC_SIMULATOR),$(WITH_QURAN_SYNC_DERIVED_DATA))

run-example-sync-local-debug: build-example-sync-local-debug
	$(call run-example-app,$(EXAMPLE_SYNC_SIMULATOR),$(WITH_LOCAL_QURAN_SYNC_DERIVED_DATA),,$(LOCAL_SYNC_SIMULATOR_ENV))

run-example-no-sync-whats-new: build-example-no-sync
	$(call run-example-app,$(EXAMPLE_NO_SYNC_SIMULATOR),$(WITHOUT_QURAN_SYNC_DERIVED_DATA),$(WHATS_NEW_LAUNCH_ARGUMENTS))

run-example-sync-whats-new: build-example-sync
	$(call run-example-app,$(EXAMPLE_SYNC_SIMULATOR),$(WITH_QURAN_SYNC_DERIVED_DATA),$(WHATS_NEW_LAUNCH_ARGUMENTS))

preview: export PREVIEW_FILE = $(f)
preview:
	@env QURAN_SYNC= node Tools/preview.mjs

test-preview-tools:
	node --test Tools/preview.test.mjs

# Both need LOKALISE_API_TOKEN; see AGENTS.md's Localization section.
lokalise-pull:
	Tools/lokalise.py pull

lokalise-push:
	Tools/lokalise.py push $(if $(SINCE),--since "$(SINCE)") $(if $(MAX_DELETIONS),--max-deletions "$(MAX_DELETIONS)")

test-lokalise-tools:
	python3 -B -m unittest discover -s Tools -p 'lokalise_test.py'

clone-swiftformat:
	@mkdir -p $(BUILD_TOOLS_DIR)
	@if [ ! -d $(SWIFT_FORMAT_DIR) ]; then \
		echo "Cloning SwiftFormat repository..."; \
		git clone --branch $(SWIFT_FORMAT_VERSION) --depth 1 $(SWIFT_FORMAT_REPO) $(SWIFT_FORMAT_DIR); \
	else \
		echo "SwiftFormat repository already exists. Checking out $(SWIFT_FORMAT_VERSION)."; \
		cd $(SWIFT_FORMAT_DIR) && git fetch --depth 1 origin tag $(SWIFT_FORMAT_VERSION) && git checkout $(SWIFT_FORMAT_VERSION); \
	fi

build-swiftformat: clone-swiftformat
	@if [ ! -f $(SWIFT_FORMAT_BIN) ] || [ "$$(cat $(SWIFT_FORMAT_VERSION_FILE) 2>/dev/null)" != "$(SWIFT_FORMAT_VERSION)" ]; then \
		echo "Building swiftformat in $(SWIFT_FORMAT_DIR)"; \
		cd $(SWIFT_FORMAT_DIR) && swift build -c release; \
		echo "$(SWIFT_FORMAT_VERSION)" > $(SWIFT_FORMAT_VERSION_FILE); \
	else \
		echo "SwiftFormat binary already exists."; \
	fi

force-build-swiftformat: clone-swiftformat
	@echo "Force building swiftformat in $(SWIFT_FORMAT_DIR)"
	cd $(SWIFT_FORMAT_DIR) && swift build -c release
	@echo "$(SWIFT_FORMAT_VERSION)" > $(SWIFT_FORMAT_VERSION_FILE)

clean-swiftformat:
	@rm -rf $(SWIFT_FORMAT_DIR)/.build

# MobileSync's Kotlin binary is the `Shared` module. Importing it reaches every Kotlin type, so the
# import is forbidden; the names catch Kotlin types that leak in any other way. Kotlin names that
# quran-ios also uses for its own types, such as Note and ReadingBookmark, can't be listed.
SHARED_IMPORT_PATTERN = (^|[[:space:]])import([[:space:]]+(class|struct|enum|protocol|typealias|func|var|let))?[[:space:]]+Shared([^[:alnum:]_]|$$)
KOTLIN_TYPE_NAMES = Kotlin[A-Z][[:alnum:]]*|[A-Z][[:alnum:]]*_|QuranDataService|SyncAuthService|SharedDependencyGraph|AppGraph|DriverFactory|AppleMobileSyncStorageFactory|MobileSyncStorage(Names)?|SynchronizationEnvironment|Auth(Config|Environment|RuntimeConfig)|AuthFlowFactoryProvider|AuthState|UserInfo|LogoutResult|LogoutWarning(Type)?|SyncErrorKind|PersistenceImport(Data|Result)|Import(Collection|CollectionAyahBookmark|ReadingSession|ReadingBookmark|Note|AyahHighlight)|NoteRange|BookmarkCollection|AyahBookmark|AyahHighlight|ReadingSession|AppEnvironment|SyncStatus|CollectionWithAyahBookmarks|CollectionAyahBookmark|BookmarkCollectionsReplacementResult|AyahHighlightColor|(Ayah|Page|Empty)ReadingBookmark|TextLength(Field|Bound)|(TextLengthLimit|ReadOnlyCollection|DuplicateCollectionName|ReservedCollectionName|DatabaseStorageFull|SessionResetInProgress|Authentication(Cancelled|Network|Failed)?|AuthNotConfigured|SyncHttp|HeadChanged|SyncSuperseded|LogoutTokenCapture)Exception
KOTLIN_TYPE_PATTERN = (^|[^[:alnum:]_])($(KOTLIN_TYPE_NAMES))([^[:alnum:]_]|$$)

lint-no-kotlin-interop:
	@matches="$$(git grep --untracked --line-number --extended-regexp '(^|[[:space:]])import[[:space:]]+KMPNativeCoroutines|(^|[^[:alnum:]_])(asyncFunction|asyncSequence)[[:space:]]*\(' -- '*.swift' || true)"; \
	if [ -n "$$matches" ]; then \
		echo "$$matches"; \
		echo "error: Direct Kotlin coroutine interop is forbidden in QuranEngine Swift sources." >&2; \
		echo "Use the Swift-native async APIs exposed by MobileSync; add missing wrappers upstream." >&2; \
		exit 1; \
	fi
	@matches="$$(git grep --untracked --line-number --extended-regexp -e '$(SHARED_IMPORT_PATTERN)' -e '$(KOTLIN_TYPE_PATTERN)' -- '*.swift' || true)"; \
	if [ -n "$$matches" ]; then \
		echo "$$matches"; \
		echo "error: Kotlin types are forbidden in QuranEngine Swift sources." >&2; \
		echo "Use MobileSync's Swift API instead of importing Shared; add missing wrappers to mobile-sync-spm." >&2; \
		exit 1; \
	fi

# SF Symbol names come from NoorUI's NoorSystemImage, so a symbol string literal is flagged. Tests and
# UIx (which can't depend on NoorUI) are skipped. So are #Preview blocks, whose placeholder icons
# aren't app symbols: awk skips from a top-level `#Preview` line until its braces balance.
SYSTEM_SYMBOL_LITERAL_PATTERN = (systemName|systemImage):[^,)]*"|\.symbol\([^,)]*"

lint-system-symbols:
	@files="$$(git grep --untracked --files-with-matches --extended-regexp '$(SYSTEM_SYMBOL_LITERAL_PATTERN)' -- '*.swift' ':(exclude)*/Tests/*' ':(exclude)UI/UIx/*')"; \
	status=$$?; \
	if [ $$status -gt 1 ]; then \
		echo "error: git grep failed with status $$status." >&2; \
		exit 1; \
	fi; \
	if [ -z "$$files" ]; then \
		exit 0; \
	fi; \
	matches="$$(printf '%s\n' "$$files" | tr '\n' '\0' | xargs -0 awk ' \
			FNR == 1 { preview = 0 } \
			/^#Preview/ { preview = 1; depth = 0; opened = 0 } \
			preview { \
				line = $$0; opens = gsub(/[{]/, "", line); closes = gsub(/[}]/, "", line); \
				depth += opens - closes; if (opens > 0) opened = 1; if (opened && depth <= 0) preview = 0; \
				next \
			} \
			/$(SYSTEM_SYMBOL_LITERAL_PATTERN)/ { print FILENAME ":" FNR ":" $$0 }')"; \
	status=$$?; \
	if [ $$status -ne 0 ]; then \
		echo "error: awk failed with status $$status while checking SF Symbol literals." >&2; \
		exit 1; \
	fi; \
	if [ -n "$$matches" ]; then \
		echo "$$matches"; \
		echo "error: SF Symbol string literals are forbidden outside tests, UIx and #Preview blocks." >&2; \
		echo "Add a case named by meaning to NoorSystemImage and use .image or .uiImage," >&2; \
		echo "or a static var alias if the glyph already has a case with another meaning." >&2; \
		exit 1; \
	fi

format-lint: lint-no-kotlin-interop lint-system-symbols $(SWIFT_FORMAT_BIN)
	$(SWIFT_FORMAT_BIN) --lint .

format-autocorrect: $(SWIFT_FORMAT_BIN)
	$(SWIFT_FORMAT_BIN) .

$(SWIFT_FORMAT_BIN): build-swiftformat

install-swiftlint:
	brew install swiftlint

build-for-analyzer:
	xcrun xcodebuild clean build -scheme QuranEngine-Package -sdk "iphonesimulator" -destination "$(PACKAGE_DESTINATION)" > .build/xcodebuild.log

swiftlint-analyzer:
	swiftlint analyze --strict  --quiet --compiler-log-path .build/xcodebuild.log

# Renders the Example's icon images from its Icon Composer icons: the App Icon screen previews,
# and the Now Playing artwork. The default icon's preview renders larger because the
# What's New reveal shows it at 148 pt.
export-example-app-icon-images:
	Tools/export-app-icon-images.sh preview "$(EXAMPLE_RESOURCES_DIR)/AppIcon.icon" "$(EXAMPLE_RESOURCES_DIR)/Assets.xcassets/app-icon-engine-amber.imageset" 180
	Tools/export-app-icon-images.sh preview "$(EXAMPLE_RESOURCES_DIR)/AppIcon-Graphite.icon" "$(EXAMPLE_RESOURCES_DIR)/Assets.xcassets/app-icon-engine-graphite.imageset" 60
	Tools/export-app-icon-images.sh artwork "$(EXAMPLE_RESOURCES_DIR)/AppIcon.icon" "$(EXAMPLE_RESOURCES_DIR)/Assets.xcassets/app-artwork-engine-amber.imageset" 512
	Tools/export-app-icon-images.sh artwork "$(EXAMPLE_RESOURCES_DIR)/AppIcon-Graphite.icon" "$(EXAMPLE_RESOURCES_DIR)/Assets.xcassets/app-artwork-engine-graphite.imageset" 512
