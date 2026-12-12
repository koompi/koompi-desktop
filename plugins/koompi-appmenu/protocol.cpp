// SPDX-FileCopyrightText: 2026 KOOMPI
// SPDX-License-Identifier: GPL-3.0-only

#include "protocol.hpp"
#include "bus.hpp"

#include "appmenu-protocol.h"

#include <algorithm>
#include <string>
#include <sys/types.h>
#include <unordered_map>
#include <vector>

namespace {
    struct SMenu;

    // standard layout, so the listener converts back to its owner
    struct SSurfaceWatch {
        wl_listener listener{};
        SMenu*      menu = nullptr;
    };

    struct SMenu {
        wl_resource*  surface = nullptr;
        SSurfaceWatch watch;
        uint32_t      pid = 0;
        std::string   service, path;

        bool          addressed() const {
            return surface && pid && !service.empty() && !path.empty();
        }
    };

    struct SState {
        bool                                 active = false;
        wl_global*                           global = nullptr;
        wl_resource*                         (*focused)() = nullptr;
        std::vector<SMenu*>                  menus; // oldest first
        std::unordered_map<uint32_t, SMenu*> told;  // pid -> the menu the registrar has for it
    };

    // never freed: a client can still destroy its objects after the plugin stopped,
    // and Hyprland destroys every client after unloading every plugin
    SState& self() {
        static auto* s = new SState;
        return *s;
    }

    void announce(SMenu* m) {
        auto& s = self();
        if (!s.active || !m->addressed())
            return;
        Bus::registerSurfaceMenu(m->pid, m->service, m->path);
        s.told[m->pid] = m;
    }

    // the menu the registrar has for this process is going: hand it the newest other one, or drop it
    void retire(SMenu* m) {
        auto&      s  = self();
        const auto it = s.told.find(m->pid);
        if (it == s.told.end() || it->second != m)
            return;
        s.told.erase(it);
        const auto other = std::find_if(s.menus.rbegin(), s.menus.rend(), [m](SMenu* o) { return o != m && o->pid == m->pid && o->addressed(); });
        if (other != s.menus.rend() && s.active)
            announce(*other);
        else if (s.active)
            Bus::unregisterWindow(m->pid);
    }

    void unwatch(SMenu* m) {
        if (!m->surface)
            return;
        wl_list_remove(&m->watch.listener.link);
        wl_list_init(&m->watch.listener.link);
        m->surface = nullptr;
    }

    void onSurfaceGone(wl_listener* listener, void*) {
        SMenu* m = reinterpret_cast<SSurfaceWatch*>(listener)->menu;
        retire(m);
        unwatch(m);
    }

    void onMenuGone(wl_resource* resource) {
        auto*  m = static_cast<SMenu*>(wl_resource_get_user_data(resource));
        auto&  s = self();
        retire(m);
        unwatch(m);
        std::erase(s.menus, m);
        delete m;
    }

    void setAddress(wl_client*, wl_resource* resource, const char* service, const char* path) {
        auto* m    = static_cast<SMenu*>(wl_resource_get_user_data(resource));
        m->service = service ? service : "";
        m->path    = path ? path : "";
        announce(m);
    }

    void destroyResource(wl_client*, wl_resource* resource) {
        wl_resource_destroy(resource);
    }

    const struct org_kde_kwin_appmenu_interface MENU_IMPL = {
        .set_address = setAddress,
        .release     = destroyResource,
    };

    void create(wl_client* client, wl_resource* manager, uint32_t id, wl_resource* surface) {
        wl_resource* resource = wl_resource_create(client, &org_kde_kwin_appmenu_interface, wl_resource_get_version(manager), id);
        if (!resource) {
            wl_client_post_no_memory(client);
            return;
        }
        auto* m    = new SMenu;
        m->surface = surface;
        pid_t pid   = 0;
        wl_client_get_credentials(client, &pid, nullptr, nullptr);
        m->pid                     = pid > 0 ? uint32_t(pid) : 0;
        m->watch.menu              = m;
        m->watch.listener.notify   = onSurfaceGone;
        wl_resource_add_destroy_listener(surface, &m->watch.listener);
        wl_resource_set_implementation(resource, &MENU_IMPL, m, onMenuGone);
        self().menus.push_back(m);
    }

    const struct org_kde_kwin_appmenu_manager_interface MANAGER_IMPL = {
        .create  = create,
        .release = destroyResource,
    };

    void bind(wl_client* client, void*, uint32_t version, uint32_t id) {
        wl_resource* resource = wl_resource_create(client, &org_kde_kwin_appmenu_manager_interface, std::min<uint32_t>(version, 2), id);
        if (!resource) {
            wl_client_post_no_memory(client);
            return;
        }
        wl_resource_set_implementation(resource, &MANAGER_IMPL, nullptr, nullptr);
    }

    // a registrar that just started knows nothing: tell it every menu, the focused window's last
    void announceAll() {
        auto& s = self();
        for (SMenu* m : s.menus)
            announce(m);
        if (s.focused)
            Appmenu::onFocus(s.focused());
    }
}

void Appmenu::start(wl_display* display, wl_event_loop* loop, wl_resource* (*focused)()) {
    auto& s   = self();
    s.focused = focused;
    s.global  = wl_global_create(display, &org_kde_kwin_appmenu_manager_interface, 2, nullptr, bind);
    s.active  = true;
    Bus::start(loop, announceAll);
    // menus kept from before an unload and a load are live again
    announceAll();
}

void Appmenu::stop() {
    auto& s  = self();
    s.active = false;
    // removed, never destroyed: a client binding it right now must not be killed for it
    if (s.global)
        wl_global_remove(s.global);
    s.global  = nullptr;
    s.focused = nullptr;
    Bus::stop();
}

void Appmenu::onFocus(wl_resource* surface) {
    if (!surface)
        return;
    auto&      s  = self();
    const auto it = std::find_if(s.menus.rbegin(), s.menus.rend(), [surface](SMenu* m) { return m->surface == surface && m->addressed(); });
    if (it != s.menus.rend())
        announce(*it);
}
