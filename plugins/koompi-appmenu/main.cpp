// SPDX-FileCopyrightText: 2026 KOOMPI
// SPDX-License-Identifier: GPL-3.0-only
//
// Chrome and Electron put their menus on D-Bus under Wayland only when the
// compositor offers KDE's appmenu protocol, and they look for it once, at start.
// Hyprland does not offer it, so this plugin does, and passes each window's menu
// address to the bar's menu registrar. Everything about menus themselves stays in
// the registrar (globalmenu/, Rust); this is only the protocol shim.

#include "protocol.hpp"

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/version.h>

#include <dlfcn.h>
#include <format>
#include <string>
#include <string_view>

namespace {
    bool                g_started = false;
    CHyprSignalListener* g_focus  = nullptr;

    // Hyprland checks only the API number, so a build for another Hyprland would load
    // and poke at structures that have moved. The full build string is compared here.
    std::string builtFor() {
        auto upToMinor = [](std::string_view v) { return std::string{v.contains('.') ? v.substr(0, v.find_last_of('.')) : v}; };
        return std::format("{}_aq_{}_hu_{}_hg_{}_hc_{}_hlg_{}", GIT_COMMIT_HASH, upToMinor(AQUAMARINE_VERSION), upToMinor(HYPRUTILS_VERSION), upToMinor(HYPRGRAPHICS_VERSION),
                           upToMinor(HYPRCURSOR_VERSION), upToMinor(HYPRLANG_VERSION));
    }

    // Clients keep the objects they made from our global after an unload, and Hyprland
    // destroys every client after unloading every plugin. Their callbacks are our code,
    // so the code stays mapped for the life of the compositor.
    void stayResident() {
        Dl_info info{};
        if (dladdr(reinterpret_cast<void*>(&stayResident), &info) && info.dli_fname)
            dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD | RTLD_NODELETE);
    }

    wl_resource* surfaceOf(const PHLWINDOW& window) {
        if (!window)
            return nullptr;
        const auto surface = window->resource();
        if (!surface || !surface->getResource())
            return nullptr;
        return surface->getResource()->resource();
    }

    wl_resource* focusedSurface() {
        return surfaceOf(Desktop::focusState()->window());
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE) {
    const PLUGIN_DESCRIPTION_INFO info = {"koompi-appmenu", "Chrome and Electron menus for the bar (KDE appmenu protocol)", "KOOMPI", "1.0"};

    // built for another Hyprland: offer nothing and say nothing, the next rebuild fixes it
    if (builtFor() != __hyprland_api_get_hash())
        return info;

    stayResident();
    Appmenu::start(g_pCompositor->m_wlDisplay, g_pCompositor->m_wlEventLoop, focusedSurface);
    g_focus   = new CHyprSignalListener(Event::bus()->m_events.window.active.listen([](PHLWINDOW window, Desktop::eFocusReason) { Appmenu::onFocus(surfaceOf(window)); }));
    g_started = true;
    return info;
}

APICALL EXPORT void PLUGIN_EXIT() {
    if (!g_started)
        return;
    g_started = false;
    delete g_focus;
    g_focus = nullptr;
    Appmenu::stop();
}
