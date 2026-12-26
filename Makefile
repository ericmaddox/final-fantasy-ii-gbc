ROM      := build/ff2gbc.gbc
MAP      := build/ff2gbc.map
SYM      := build/ff2gbc.sym

RGBASM   := rgbasm
RGBLINK  := rgblink
RGBFIX   := rgbfix
PYTHON   := python3

ASM_SRCS := src/header.asm src/main.asm src/title.asm src/overworld.asm src/assets.asm
OBJS     := $(patsubst src/%.asm,build/obj/%.o,$(ASM_SRCS))
ASSETS   := build/assets/menu_font.2bpp \
            build/assets/title_serif.2bpp \
            build/assets/title_logo.2bpp \
            build/assets/cursor.2bpp \
            build/assets/ow_tiles.2bpp \
            build/assets/firion_ow.2bpp \
            build/assets/ow_meta_tl.bin \
            build/assets/ow_map_q0.bin

.PHONY: all assets test-m1 test-m2 clean

all: $(ROM)

assets: $(ASSETS)

$(ASSETS): tools/extract_assets.py
	@mkdir -p build/assets
	$(PYTHON) tools/extract_assets.py

build/obj/%.o: src/%.asm src/hardware.inc src/constants.inc $(ASSETS)
	@mkdir -p build/obj
	$(RGBASM) -I src -I build/assets -o $@ $<

$(ROM): $(OBJS)
	$(RGBLINK) -n $(SYM) -m $(MAP) -o $@ $(OBJS)
	$(RGBFIX) -v -C -m 0x13 -r 0x03 -p 0xFF -t "FINALFANTASY2" $@

test-m1: $(ROM)
	$(PYTHON) tools/verify_m1.py

test-m2: $(ROM)
	$(PYTHON) tools/verify_m2.py

clean:
	rm -rf build
