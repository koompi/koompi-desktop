# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only

SCANNER ?= $(shell pkg-config --variable=wayland_scanner wayland-scanner 2>/dev/null || echo wayland-scanner)

CXXFLAGS += -shared -fPIC --no-gnu-unique -std=c++26 -Wall -O2
CXXFLAGS += $(shell pkg-config --cflags hyprland pixman-1 libdrm libsystemd)
CFLAGS   += -fPIC -O2 $(shell pkg-config --cflags wayland-server)
LDLIBS   += $(shell pkg-config --libs libsystemd wayland-server)

SOURCES = main.cpp protocol.cpp bus.cpp

all: koompi-appmenu.so

appmenu-protocol.h: appmenu.xml
	$(SCANNER) server-header $< $@

appmenu-protocol.c: appmenu.xml
	$(SCANNER) private-code $< $@

appmenu-protocol.o: appmenu-protocol.c
	$(CC) $(CFLAGS) -c $< -o $@

koompi-appmenu.so: $(SOURCES) protocol.hpp bus.hpp appmenu-protocol.h appmenu-protocol.o
	$(CXX) $(CXXFLAGS) $(SOURCES) appmenu-protocol.o -o $@ $(LDLIBS)

clean:
	rm -f koompi-appmenu.so appmenu-protocol.h appmenu-protocol.c appmenu-protocol.o

.PHONY: all clean
