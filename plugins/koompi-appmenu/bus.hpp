// SPDX-FileCopyrightText: 2026 KOOMPI
// SPDX-License-Identifier: GPL-3.0-only
//
// The session bus, from inside the compositor: fire-and-forget calls to the menu
// registrar, and word of a new registrar. Nothing here ever waits on the bus.

#pragma once

#include <cstdint>
#include <functional>
#include <string>

struct wl_event_loop;

namespace Bus {
    void start(wl_event_loop* loop, std::function<void()> onRegistrar);
    void stop();

    void registerSurfaceMenu(uint32_t pid, const std::string& service, const std::string& path);
    void unregisterWindow(uint32_t pid);
}
