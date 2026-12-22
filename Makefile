SWIFTC ?= xcrun swiftc
PREFIX ?= $(HOME)/.local
export MACOSX_DEPLOYMENT_TARGET = 13.0
COMMON = -swift-version 5 -O -parse-as-library -module-cache-path .build/module-cache
SOURCES := $(wildcard Sources/*.swift)

.build/hotaru: $(SOURCES) Makefile
	@mkdir -p .build
	$(SWIFTC) -target $(shell uname -m)-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o $@

# One binary for Apple Silicon and Intel Macs, packaged as the installer expects.
.PHONY: dist install uninstall
dist: $(SOURCES) Makefile
	@mkdir -p .build/universal
	$(SWIFTC) -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/hotaru-arm64
	$(SWIFTC) -target x86_64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/hotaru-x86_64
	lipo -create .build/universal/hotaru-arm64 .build/universal/hotaru-x86_64 -output .build/universal/hotaru
	codesign --force --sign - .build/universal/hotaru
	@rm -rf dist && mkdir -p dist/hotaru/bin && cp .build/universal/hotaru dist/hotaru/bin/
	tar -czf dist/hotaru-macos.tar.gz -C dist hotaru
	@shasum -a 256 dist/hotaru-macos.tar.gz

install: .build/hotaru
	mkdir -p "$(PREFIX)/bin"
	cp .build/hotaru "$(PREFIX)/bin/hotaru"
	@echo "Installed: $(PREFIX)/bin/hotaru"

uninstall:
	rm -f "$(PREFIX)/bin/hotaru"
