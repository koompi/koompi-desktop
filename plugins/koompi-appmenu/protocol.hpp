// SPDX-FileCopyrightText: 2026 KOOMPI
// SPDX-License-Identifier: GPL-3.0-only
//
// org_kde_kwin_appmenu_manager v2: each window tells us where its menu lives on the
// session bus, and the menu registrar hears it as RegisterSurfaceMenu(pid, service, path).

#pragma once

struct wl_display;
struct wl_event_loop;
struct wl_resource;

namespace Appmenu {
    // focused: the focused window's wl_surface right now, or null
    void start(wl_display* display, wl_event_loop* loop, wl_resource* (*focused)());
    // offers nothing new, sends nothing more; every client's objects stay valid
    void stop();

    void onFocus(wl_resource* surface);
}
