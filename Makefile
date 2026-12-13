# Night City Siege - every build from one Makefile.
#
#   Linux / WSL   make            build/linux/neon-edge-bin   (needs gcc, libx11-dev, libxext-dev)
#   Windows       mingw32-make    build/windows/Night-City-Siege.exe   (MinGW-w64, from PowerShell, cmd or Git Bash)
#   Browser       make web        build/web/index.html        (needs clang + wasm-ld and a POSIX shell)
#
#   make run        build and start the game for this system
#   make test       the autopilot plays 10 minutes headless (tests/smoke.c); under ASan + UBSan off Windows
#   make install    Linux: build and install for this user (runs scripts/linux_from_source.sh)
#   make clean      delete build/
#   PRIVATE=1       add to any build to include the hidden parts (private/secrets.c); make clean when switching
#
# Objects are rebuilt only when their source or a header they include changes.

CC       = gcc
WASM_CC  = clang
CFLAGS   = -O2 -Wall -fno-common
CPPFLAGS = -Isrc -Isrc/core -MMD -MP $(PRIVATE_FLAGS)
# the private build opts in explicitly, see src/core/secrets_stub.c
PRIVATE_FLAGS = $(if $(PRIVATE),-DNCS_PRIVATE_BUILD -Iprivate)

CORE = $(wildcard src/core/*.c)

ifeq ($(OS),Windows_NT)
EXE = .exe
default: windows
run: windows
	build/windows/Night-City-Siege.exe
else
default: linux
run: linux
	./build/linux/neon-edge-bin
endif

# mingw32-make runs recipes in sh when it finds one, otherwise in cmd.exe
ifeq ($(OS)$(wildcard $(SHELL)),Windows_NT)
MKDIR = if not exist "$(subst /,\,$1)" mkdir "$(subst /,\,$1)"
CLEAN = if exist build rmdir /s /q build
else
MKDIR = mkdir -p $1
CLEAN = rm -rf build
endif

# --- Windows: Win32 + GDI + waveOut + Media Foundation --------------------------------------------------------------
WIN_DIR  = build/windows
WIN_SRC  = $(CORE) $(wildcard src/platform/win32/*.c)
WIN_OBJ  = $(patsubst %.c,$(WIN_DIR)/%.o,$(notdir $(WIN_SRC))) $(WIN_DIR)/game_res.o
WIN_LIBS = -mwindows -lgdi32 -lwinmm -lcomdlg32 -lole32 -lshell32 -lmfplat -lmfreadwrite -lmfuuid -lwindowscodecs -luuid

windows: $(WIN_DIR)/Night-City-Siege.exe
$(WIN_DIR)/Night-City-Siege.exe: $(WIN_OBJ)
	$(CC) -o $@ $^ $(WIN_LIBS)
$(WIN_DIR)/%.o: src/core/%.c | $(WIN_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -Isrc/platform/win32 -c $< -o $@
$(WIN_DIR)/%.o: src/platform/win32/%.c | $(WIN_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -Isrc/platform/win32 -c $< -o $@
$(WIN_DIR)/game_res.o: src/platform/win32/game.rc assets/icons/night-city-siege.ico | $(WIN_DIR)
	windres $< -O coff -o $@

# --- Linux: X11 + MIT-SHM + PulseAudio -------------------------------------------------------------------------------
LNX_DIR  = build/linux
LNX_SRC  = $(CORE) $(wildcard src/platform/linux/*.c)
LNX_OBJ  = $(patsubst %.c,$(LNX_DIR)/%.o,$(notdir $(LNX_SRC)))

linux: $(LNX_DIR)/neon-edge-bin
$(LNX_DIR)/neon-edge-bin: $(LNX_OBJ)
	$(CC) -o $@ $^ -lX11 -lXext -lm -ldl -lpthread
$(LNX_DIR)/%.o: src/core/%.c | $(LNX_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -Isrc/platform/linux -c $< -o $@
$(LNX_DIR)/%.o: src/platform/linux/%.c | $(LNX_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -Isrc/platform/linux -c $< -o $@

install:
	sh scripts/linux_from_source.sh

# --- Test: the autopilot plays 10 minutes of game time headless, then a save is loaded back (tests/smoke.c) ----------
# Off Windows it runs under AddressSanitizer + UBSan, so any memory or undefined-behaviour bug fails it.
TEST_DIR = build/test
ifeq ($(OS),Windows_NT)
TEST_FLAGS = -O1 -g
else
TEST_FLAGS = -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer
endif

test: $(TEST_DIR)/smoke$(EXE)
	$(TEST_DIR)/smoke$(EXE)
$(TEST_DIR)/smoke$(EXE): $(CORE) tests/smoke.c $(wildcard src/core/*.h) src/game.h | $(TEST_DIR)
	$(CC) $(TEST_FLAGS) -Wall -Isrc -Isrc/core -o $@ $(CORE) tests/smoke.c -lm

# --- Browser: the core as WebAssembly, inlined into a copy of docs/index.html ----------------------------------------
# docs/ is the live website and is left alone: to publish, build with PRIVATE=1 and copy build/web/index.html there.
WEB_DIR = build/web
# every game_* function game.h declares except the test hooks, names stripped, like the public site
WEB_EXPORTS = $(filter-out game_set_bot game_stat,$(shell grep -o 'game_[a-z_]*$(lp)' src/game.h | tr -d '$(lp)' | sort -u))
lp := (

web: $(WEB_DIR)/index.html
$(WEB_DIR)/game.wasm: $(CORE) $(wildcard src/core/*.h) src/game.h $(wildcard src/platform/web/include/*.h) | $(WEB_DIR)
	$(WASM_CC) --target=wasm32 -O2 -nostdlib -Wall $(PRIVATE_FLAGS) -Isrc/platform/web/include -Isrc -Isrc/core \
		-Wl,--no-entry -Wl,--allow-undefined -Wl,--strip-all $(WEB_EXPORTS:%=-Wl,--export=%) -o $@ $(CORE)
$(WEB_DIR)/index.html: $(WEB_DIR)/game.wasm src/platform/web/slop_web.js docs/index.html
	base64 -w0 $(WEB_DIR)/game.wasm > $(WEB_DIR)/game.b64
	awk -v js=src/platform/web/slop_web.js -v b64=$(WEB_DIR)/game.b64 ' \
		/^\/\/ NIGHT CITY SIEGE - browser platform layer/ { while ((getline l < js) > 0) print l; skip = 1; next } \
		skip && /^<\/script>/ { skip = 0 } \
		skip { next } \
		/^ *const b64 = / { getline w < b64; print "    const b64 = \047" w "\047;"; next } \
		{ print }' docs/index.html > $@

$(WIN_DIR) $(LNX_DIR) $(WEB_DIR) $(TEST_DIR):
	$(call MKDIR,$@)

clean:
	$(CLEAN)

.PHONY: default run windows linux install test web clean
-include $(wildcard build/*/*.d)
