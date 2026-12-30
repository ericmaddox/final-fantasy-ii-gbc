ROM      := build/ff2gbc.gbc
MAP      := build/ff2gbc.map
SYM      := build/ff2gbc.sym

RGBASM   := rgbasm
RGBLINK  := rgblink
RGBFIX   := rgbfix
PYTHON   ?= $(shell for p in .venv/bin/python3 /usr/local/bin/python3 /opt/homebrew/bin/python3 /Library/Frameworks/Python.framework/Versions/Current/bin/python3 python3; do if [ -x "$$p" ] || command -v "$$p" >/dev/null 2>&1; then "$$p" -c "import pyboy, PIL" >/dev/null 2>&1 && echo "$$p" && break; fi; done)
ifeq ($(strip $(PYTHON)),)
PYTHON   := python3
endif

ASM_SRCS := src/header.asm src/main.asm src/save.asm src/audio.asm src/title.asm src/overworld.asm src/town.asm src/dungeon.asm src/battle.asm src/menu.asm src/ending.asm src/interior.asm src/dialogue.asm src/naming.asm src/p3_core.asm src/p3_menu.asm src/p4_battle.asm src/p4_ui.asm src/p5_world.asm src/p5_map.asm src/p7_story.asm src/p7_scenes.asm src/assets.asm
OBJS     := $(patsubst src/%.asm,build/obj/%.o,$(ASM_SRCS))
ASSETS   := build/assets/menu_font.2bpp \
            build/assets/title_serif.2bpp \
            build/assets/title_logo.2bpp \
            build/assets/cursor.2bpp \
            build/assets/ow_tiles.2bpp \
            build/assets/firion_ow.2bpp \
            build/assets/ow_meta_tl.bin \
            build/assets/ow_map_q0.bin \
            build/assets/town_tiles.2bpp \
            build/assets/npc_sprites.2bpp \
            build/assets/dialogue_m3.inc \
            build/assets/enemy_legeater.2bpp \
            build/assets/enemy_hornet.2bpp \
            build/assets/enemy_goblin.2bpp \
            build/assets/vehicles_ow.2bpp \
            build/assets/party_battle.2bpp \
            build/assets/interior_bank4.bin \
            build/assets/int_bank3_chr.2bpp \
            build/assets/nes_dte1.bin \
            build/assets/nes_dialogue_p2.inc \
            build/assets/p3_nes_chars.bin \
            build/assets/p3_nes_spells.bin \
            build/assets/p4_nes_monsters.bin \
            build/assets/nes_rng_256.bin \
            build/assets/p5_worldmap.bin \
            build/assets/p5_worldmap_tiles.2bpp \
            build/assets/p4_backdrops.2bpp \
            build/assets/p4_nes_monsters_decoded.bin \
            build/assets/p4_nes_drop_groups.bin \
            build/assets/p4_nes_drop_lists.bin \
            build/assets/p4_nes_gil_table.bin \
            build/assets/p4_nes_drop_thresholds.bin \
            build/assets/p4_nes_ai_scripts.bin \
            build/assets/p4_nes_ai_thresholds.bin \
            build/assets/p4_nes_ai_spells.bin \
            build/assets/p4_nes_spell_effs.bin \
            build/assets/p6_music_data.inc

.PHONY: all assets test-music-nes test-m1 test-m2 test-m3 test-m4 test-m5 test-m6 test-m7 test-m8a test-m8b test-m8c test-p1 test-p2 test-p3 test-p4 test-p5 test-p6 test-p7 test-all clean

all: $(ROM)

assets: $(ASSETS)

$(ASSETS): tools/extract_assets.py tools/transpile_music.py
	@mkdir -p build/assets
	$(PYTHON) tools/extract_assets.py
	$(PYTHON) tools/transpile_music.py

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

test-m3: $(ROM)
	$(PYTHON) tools/verify_m3.py

test-m4: $(ROM)
	$(PYTHON) tools/verify_m4.py

test-m5: $(ROM)
	$(PYTHON) tools/verify_m5.py

test-m6: $(ROM)
	$(PYTHON) tools/verify_m6.py

test-m7: $(ROM)
	$(PYTHON) tools/verify_m7.py

test-m8a: $(ROM)
	$(PYTHON) tools/verify_m8a.py

test-m8b: $(ROM)
	$(PYTHON) tools/verify_m8b.py

test-m8c: $(ROM)
	$(PYTHON) tools/verify_m8c.py

test-p1: $(ROM)
	$(PYTHON) tools/verify_p1.py

test-p2: $(ROM)
	$(PYTHON) tools/verify_p2.py

test-p3: $(ROM)
	$(PYTHON) tools/verify_p3.py

test-p4: $(ROM)
	$(PYTHON) tools/verify_p4.py

test-p5: $(ROM)
	$(PYTHON) tools/verify_p5.py

test-p6: $(ROM)
	$(PYTHON) tools/verify_p6.py

test-p7: $(ROM)
	$(PYTHON) tools/verify_p7.py

test-p8: $(ROM)
	$(PYTHON) tools/verify_p8.py

test-text: $(ROM)
	$(PYTHON) tools/verify_text.py

test-play: $(ROM)
	$(PYTHON) tools/verify_play.py

test-shops: $(ROM)
	$(PYTHON) tools/verify_shops.py

test-parity: $(ROM)
	$(PYTHON) tools/verify_parity.py

test-progression: $(ROM)
	$(PYTHON) tools/verify_progression.py

test-human: $(ROM)
	$(PYTHON) tools/verify_human_flow.py

test-overworld: $(ROM)
	$(PYTHON) tools/verify_overworld_exact.py

test-world: $(ROM)
	$(PYTHON) tools/verify_world_parity.py

test-nes-diff: $(ROM)
	$(PYTHON) tools/verify_nes_diff.py

test-npc-exact: $(ROM)
	$(PYTHON) tools/verify_npc_exact.py

test-collision-exact: $(ROM)
	$(PYTHON) tools/verify_collision_exact.py

test-dialogue-exact: $(ROM)
	$(PYTHON) tools/verify_dialogue_exact.py

test-flow-exact: $(ROM)
	$(PYTHON) tools/verify_flow_exact.py

test-gates: $(ROM)
	$(PYTHON) tools/verify_gates.py

test-music-nes: $(ROM)
	$(PYTHON) tools/verify_music_nes.py

test-coverage: $(ROM)
	$(PYTHON) tools/verify_coverage.py

test-winnability: $(ROM)
	$(PYTHON) tools/verify_winnability.py

test-fuzz: $(ROM)
	$(PYTHON) tools/verify_fuzz.py

test-joypad-bot: $(ROM)
	$(PYTHON) tools/verify_joypad_bot.py

test-fast: test-m1 test-m2 test-m3 test-m4 test-m5 test-m6 test-m7 test-m8a test-m8b test-m8c test-p1 test-p2 test-p3 test-p4 test-p5 test-p6 test-p7 test-p8 test-text test-play test-shops test-parity test-progression test-human test-overworld test-world test-nes-diff test-npc-exact test-collision-exact test-dialogue-exact test-flow-exact test-music-nes test-coverage test-winnability test-joypad-bot test-gates

test-all: test-fast test-fuzz

venv:
	python3 -m venv .venv && .venv/bin/pip install -r requirements.txt

clean:
	rm -rf build
