# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT

# Builds copper.sms. First: ./configure

include config.mk

copper.sms: rom.py build/copper.ihx
	$(PYTHON) rom.py build/copper.ihx $@

build/copper.ihx: build/copper.rel
	$(LD) -n -i $@ $<

build/copper.rel: copper.asm levels.asm music.asm player.asm voice.asm voices.asm build/art.inc
	$(AS) -Ibuild -o $@ copper.asm

# The pictures, the moves and the message
build/art.inc: art.py message.txt
	$(PYTHON) art.py build

config.mk:
	@echo 'First: ./configure' >&2; exit 1

clean:
	rm -rf build copper.sms

.PHONY: clean
