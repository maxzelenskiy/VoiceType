APP_NAME = VoiceType
SCHEME = VoiceType
CONFIGURATION = Release
BUILD_DIR = build
ARCHIVE_PATH = $(BUILD_DIR)/$(APP_NAME).xcarchive
APP_PATH = $(ARCHIVE_PATH)/Products/Applications/$(APP_NAME).app
DMG_PATH = $(BUILD_DIR)/$(APP_NAME).dmg
DMG_VOLUME = $(APP_NAME)

.PHONY: all build archive dmg clean generate

all: dmg

generate:
	xcodegen generate

build: generate
	xcodebuild \
		-scheme $(SCHEME) \
		-configuration $(CONFIGURATION) \
		-derivedDataPath $(BUILD_DIR)/DerivedData \
		CODE_SIGN_IDENTITY="-" \
		build

archive: generate
	xcodebuild \
		-scheme $(SCHEME) \
		-configuration $(CONFIGURATION) \
		-archivePath $(ARCHIVE_PATH) \
		CODE_SIGN_IDENTITY="-" \
		archive

dmg: archive
	@mkdir -p $(BUILD_DIR)/dmg-staging
	@cp -R "$(APP_PATH)" $(BUILD_DIR)/dmg-staging/
	@ln -sf /Applications $(BUILD_DIR)/dmg-staging/Applications
	@rm -f "$(DMG_PATH)"
	hdiutil create \
		-volname "$(DMG_VOLUME)" \
		-srcfolder $(BUILD_DIR)/dmg-staging \
		-ov \
		-format UDZO \
		"$(DMG_PATH)"
	@rm -rf $(BUILD_DIR)/dmg-staging
	@echo "DMG created: $(DMG_PATH)"

clean:
	rm -rf $(BUILD_DIR)
	rm -rf *.xcodeproj
