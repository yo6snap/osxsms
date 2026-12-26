# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT

# Builds copper-xmas.sms. First: ./configure

include config.mk

copper-xmas.sms: rom.py build/copper-xmas.ihx
	$(PYTHON) rom.py build/copper-xmas.ihx $@

build/copper-xmas.ihx: build/copper-xmas.rel
	$(LD) -n -i $@ $<

build/copper-xmas.rel: copper-xmas.asm levels.asm music.asm player.asm voice.asm voices.asm build/art.inc
	$(AS) -Ibuild -o $@ copper-xmas.asm

# The pictures, the moves and the message
build/art.inc: art.py message.txt
	$(PYTHON) art.py build

config.mk:
	@echo 'First: ./configure' >&2; exit 1

clean:
	rm -rf build copper-xmas.sms

.PHONY: clean
