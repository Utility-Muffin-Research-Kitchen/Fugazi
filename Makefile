# Fugazi — Leaf CRT shader tuner.
#
# Leaf stages this app with `make package-platform PLATFORM=mlp1`, which builds
# the aarch64 binary in the xylem-toolchain container and assembles the staged
# pak under build/<platform>/package/Fugazi.pak (Leaf then deploys that dir).

MLP1_PACKAGE     := build/mlp1/package/Fugazi.pak
RGDSPLUS_PACKAGE := build/rgdsplus/package/Fugazi.pak
MLP1_BIN         := ports/mlp1/pak/bin/fugazi
RGDSPLUS_BIN     := build/rgdsplus/bin/fugazi
MLP1_BUILD_PROFILE ?= release
WORKSPACE_ROOT ?= $(abspath ..)
CATASTROPHE_DIR ?= $(WORKSPACE_ROOT)/Catastrophe
MLP1_TOOLCHAIN_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/xylem-toolchain:local
MLP1_FLAGS_MK ?= $(firstword $(wildcard $(or $(TOOLCHAIN_DIR),/opt/xylem-toolchain)/umrk/mlp1-build-flags.mk $(WORKSPACE_ROOT)/xylem-toolchain/flags/umrk-build-flags.mk ../xylem-toolchain/flags/umrk-build-flags.mk))
ifneq ($(MLP1_FLAGS_MK),)
include $(MLP1_FLAGS_MK)
else
UMRK_MLP1_TARGET_SOC ?= rk3566
UMRK_MLP1_TARGET_CPU ?= cortex-a55
UMRK_MLP1_PROFILE_CFLAGS ?= -O2 -mcpu=cortex-a55 -mtune=cortex-a55 -ffunction-sections -fdata-sections -DNDEBUG
UMRK_MLP1_PROFILE_LDFLAGS ?= -Wl,--gc-sections
endif

.PHONY: package-platform package-mlp1 package-rgdsplus mlp1 rgdsplus do-package preset-ownership-test i18n-pot i18n-build i18n-check clean

i18n-pot:
	python3 tools/i18n-extract.py

I18N_LANGS := $(patsubst i18n/%.po,%,$(wildcard i18n/*.po))

i18n-build:
	@rm -rf build/i18n
	@set -e; for lang in $(I18N_LANGS); do \
		python3 tools/i18n-po2tsv.py "i18n/$$lang.po" -o "build/i18n/$$lang.tsv"; \
	done

i18n-check: i18n-build
	python3 tools/i18n-extract.py --check

# Native test for the global-preset ownership module. No SDL, no GL, no device:
# it runs on the host against tests/fixtures/global-preset.
HOST_CC ?= cc
PRESET_TEST_BIN := build/preset-ownership-test

preset-ownership-test:
	@mkdir -p build
	$(HOST_CC) -std=gnu11 -Wall -Wextra -Werror -O1 -g -Icmd/fugazi \
		-o $(PRESET_TEST_BIN) tests/preset_ownership_test.c cmd/fugazi/preset_ownership.c
	@./$(PRESET_TEST_BIN) tests/fixtures/global-preset

package-platform:
	@test -n "$(PLATFORM)" || { echo "usage: make package-platform PLATFORM=<platform>" >&2; exit 1; }
	@case "$(PLATFORM)" in \
		mlp1) $(MAKE) package-mlp1 ;; \
		rgdsplus) $(MAKE) package-rgdsplus ;; \
		*) echo "unsupported Fugazi package platform: $(PLATFORM)" >&2; exit 1 ;; \
	esac

# Cross-compile the aarch64 binary (Docker xylem-toolchain).
mlp1 rgdsplus:
	@PLATFORM="$@" MLP1_BUILD_PROFILE="$(MLP1_BUILD_PROFILE)" \
		CATASTROPHE_DIR="$(CATASTROPHE_DIR)" \
		MLP1_TOOLCHAIN_IMAGE="$(MLP1_TOOLCHAIN_IMAGE)" \
		./scripts/build-mlp1.sh

# Build, then assemble the staged pak: pak/ template + the built binary.
package-mlp1: mlp1 i18n-check
	@$(MAKE) do-package PLATFORM=mlp1 PACKAGE_DIR=$(MLP1_PACKAGE) BIN_SRC=$(MLP1_BIN)

package-rgdsplus: rgdsplus i18n-check
	@$(MAKE) do-package PLATFORM=rgdsplus PACKAGE_DIR=$(RGDSPLUS_PACKAGE) BIN_SRC=$(RGDSPLUS_BIN)

do-package:
	@rm -rf "$(PACKAGE_DIR)"
	@mkdir -p "$(PACKAGE_DIR)/bin" "$(PACKAGE_DIR)/res/i18n"
	@cp -R pak/launch.sh pak/pak.json pak/res pak/shaders "$(PACKAGE_DIR)/"
	@if [ "$(PLATFORM)" != "mlp1" ]; then \
		python3 -c 'import json, sys; p = sys.argv[1]; d = json.load(open(p, encoding="utf-8")); d["platform"] = sys.argv[2]; open(p, "w", encoding="utf-8").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")' \
			"$(PACKAGE_DIR)/pak.json" "$(PLATFORM)"; \
	fi
	@cp "$(BIN_SRC)" "$(PACKAGE_DIR)/bin/fugazi"
	@cp build/i18n/*.tsv "$(PACKAGE_DIR)/res/i18n/"
	@target_soc="$(UMRK_MLP1_TARGET_SOC)"; \
	if [ "$(PLATFORM)" = "rgdsplus" ]; then target_soc="rk3568"; fi; \
	{ \
		printf '{\n'; \
		printf '  "platform": "%s",\n' "$(PLATFORM)"; \
		printf '  "target_soc": "%s",\n' "$$target_soc"; \
		printf '  "target_cpu": "%s",\n' "$(UMRK_MLP1_TARGET_CPU)"; \
		printf '  "build_profile": "%s",\n' "$(MLP1_BUILD_PROFILE)"; \
		printf '  "cflags": "%s",\n' "$(UMRK_MLP1_PROFILE_CFLAGS)"; \
		printf '  "ldflags": "%s",\n' "$(UMRK_MLP1_PROFILE_LDFLAGS)"; \
		printf '  "binaries": ["bin/fugazi"],\n'; \
		printf '  "exceptions": []\n'; \
		printf '}\n'; \
	} > "$(PACKAGE_DIR)/build-manifest.json"
	@echo "=== Packaged: $(PACKAGE_DIR) ==="

clean:
	@rm -rf build ports/mlp1/pak/bin dist
