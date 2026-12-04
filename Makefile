# Build, test and install QLStephen's Quick Look extensions.
#
#   make            build a Release app into build/
#   make test       run the core package's tests
#   make install    build, install into $(INSTALL_DIR), register and enable
#                   the extensions, and reset Quick Look
#   make uninstall  remove the app and its extensions
#   make package    zip the Release app for distribution

APP_NAME     = QLStephen
BUNDLE_ID    = com.whomwah.quicklookstephen
EXTENSIONS   = $(BUNDLE_ID).preview $(BUNDLE_ID).thumbnail
INSTALL_DIR ?= $(HOME)/Applications

PROJECT      = $(APP_NAME).xcodeproj
DERIVED_DATA = build/DerivedData
BUILT_APP    = $(DERIVED_DATA)/Build/Products/Release/$(APP_NAME).app
INSTALLED    = $(INSTALL_DIR)/$(APP_NAME).app
LEGACY       = $(HOME)/Library/QuickLook/QLStephen.qlgenerator
LOCAL_CONFIG = Config/Local.xcconfig
LSREGISTER   = /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

.PHONY: all build project test install uninstall package clean

all: build

# The project is generated from project.yml on every build, so it is never stale.
project: $(LOCAL_CONFIG)
	@command -v xcodegen >/dev/null || { echo "xcodegen is needed: brew install xcodegen"; exit 1; }
	xcodegen generate --quiet

# Quick Look loads only signed extensions, and the app group that shares
# settings is named after the signing team. Take the team from the Apple
# Development certificate in the keychain (its OU); without one, sign ad hoc.
$(LOCAL_CONFIG):
	@team=$$(security find-certificate -c "Apple Development" -p 2>/dev/null \
	    | openssl x509 -noout -subject 2>/dev/null \
	    | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p'); \
	if [ -n "$$team" ]; then \
	    printf 'DEVELOPMENT_TEAM = %s\nCODE_SIGN_IDENTITY = Apple Development\n' "$$team" > $@; \
	    echo "Signing with team $$team (written to $@)"; \
	else \
	    : > $@; \
	    echo "No Apple Development certificate: signing ad hoc. The extensions will use the default size limit."; \
	fi

build: project
	xcodebuild -project $(PROJECT) -scheme $(APP_NAME) -configuration Release \
	    -destination generic/platform=macOS -derivedDataPath $(DERIVED_DATA) -quiet build

test:
	cd QLStephenCore && swift test

install: build
	@# The old plugin does nothing on macOS 15 and later; take it away.
	@if [ -d "$(LEGACY)" ]; then echo "Removing $(LEGACY)"; rm -rf "$(LEGACY)"; fi
	@# Quit a running copy so the new one replaces it cleanly.
	@osascript -e 'quit app id "$(BUNDLE_ID)"' >/dev/null 2>&1 || true
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALLED)"
	ditto "$(BUILT_APP)" "$(INSTALLED)"
	@# Forget the copy in build/, so Quick Look uses the installed one.
	-@$(LSREGISTER) -u "$(BUILT_APP)" 2>/dev/null || true
	-@for ext in "$(BUILT_APP)"/Contents/PlugIns/*.appex; do pluginkit -r "$$ext" 2>/dev/null || true; done
	$(LSREGISTER) -f -R -trusted "$(INSTALLED)"
	@for ext in "$(INSTALLED)"/Contents/PlugIns/*.appex; do pluginkit -a "$$ext"; done
	@for id in $(EXTENSIONS); do pluginkit -e use -i $$id; done
	qlmanage -r >/dev/null
	qlmanage -r cache >/dev/null
	@echo
	@echo "Installed $(INSTALLED). Registered extensions (+ means enabled):"
	@for id in $(EXTENSIONS); do pluginkit -m -i $$id; done
	@echo "Open the app to change the preview size limit."

uninstall:
	@osascript -e 'quit app id "$(BUNDLE_ID)"' >/dev/null 2>&1 || true
	-@for ext in "$(INSTALLED)"/Contents/PlugIns/*.appex; do pluginkit -r "$$ext" 2>/dev/null || true; done
	-@$(LSREGISTER) -u "$(INSTALLED)" 2>/dev/null || true
	rm -rf "$(INSTALLED)"
	qlmanage -r >/dev/null
	qlmanage -r cache >/dev/null

package: build
	rm -rf build/packaged
	mkdir -p build/packaged
	ditto -c -k --keepParent "$(BUILT_APP)" "build/packaged/$(APP_NAME).app.zip"
	shasum -a 256 "build/packaged/$(APP_NAME).app.zip"

clean:
	rm -rf build
