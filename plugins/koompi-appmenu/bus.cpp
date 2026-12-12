// SPDX-FileCopyrightText: 2026 KOOMPI
// SPDX-License-Identifier: GPL-3.0-only

#include "bus.hpp"

#include <cstring>
#include <ctime>
#include <poll.h>
#include <systemd/sd-bus.h>
#include <wayland-server-core.h>

namespace {
    constexpr const char* REGISTRAR = "com.canonical.AppMenu.Registrar";
    constexpr const char* PATH      = "/com/canonical/AppMenu/Registrar";
    constexpr const char* OWNER_MATCH =
        "type='signal',sender='org.freedesktop.DBus',path='/org/freedesktop/DBus',"
        "interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='com.canonical.AppMenu.Registrar'";

    struct SBus {
        wl_event_loop*        loop  = nullptr;
        sd_bus*               bus   = nullptr;
        wl_event_source*      fd    = nullptr;
        wl_event_source*      timer = nullptr;
        std::function<void()> onRegistrar;
    };

    // never freed: Hyprland tears down its event loop after the plugins, in whatever order
    SBus& self() {
        static auto* s = new SBus;
        return *s;
    }

    void drop() {
        auto& s = self();
        if (s.fd)
            wl_event_source_remove(s.fd);
        if (s.timer)
            wl_event_source_remove(s.timer);
        s.fd    = nullptr;
        s.timer = nullptr;
        // close, not flush: flushing could block the compositor on a stuck bus
        s.bus = sd_bus_close_unref(s.bus);
    }

    uint64_t nowUsec() {
        timespec ts{};
        clock_gettime(CLOCK_MONOTONIC, &ts);
        return uint64_t(ts.tv_sec) * 1000000 + uint64_t(ts.tv_nsec) / 1000;
    }

    // tell the event loop what sd-bus is waiting for: the socket, and auth or hello timeouts
    void arm() {
        auto&     s  = self();
        const int ev = sd_bus_get_events(s.bus);
        if (ev < 0) {
            drop();
            return;
        }
        uint32_t mask = 0;
        if (ev & POLLIN)
            mask |= WL_EVENT_READABLE;
        if (ev & POLLOUT)
            mask |= WL_EVENT_WRITABLE;
        wl_event_source_fd_update(s.fd, mask);

        uint64_t until = UINT64_MAX;
        int      ms    = 0;
        if (sd_bus_get_timeout(s.bus, &until) >= 0 && until != UINT64_MAX) {
            const uint64_t now = nowUsec();
            ms                 = until > now ? int((until - now + 999) / 1000) : 1;
        }
        wl_event_source_timer_update(s.timer, ms);
    }

    void pump() {
        auto& s = self();
        if (!s.bus)
            return;
        for (int i = 0; i < 256; ++i) {
            const int r = sd_bus_process(s.bus, nullptr);
            if (r < 0) {
                drop();
                return;
            }
            if (r == 0)
                break;
        }
        arm();
    }

    int onFd(int, uint32_t, void*) {
        pump();
        return 0;
    }

    int onTimer(void*) {
        pump();
        return 0;
    }

    int onOwnerChanged(sd_bus_message* m, void*, sd_bus_error*) {
        const char *name = nullptr, *before = nullptr, *after = nullptr;
        if (sd_bus_message_read(m, "sss", &name, &before, &after) < 0)
            return 0;
        if (name && after && *after && std::strcmp(name, REGISTRAR) == 0 && self().onRegistrar)
            self().onRegistrar();
        return 0;
    }

    // connecting and authenticating happen in pump(), so this does not block either
    bool open() {
        auto& s = self();
        if (s.bus)
            return true;
        if (!s.loop || sd_bus_open_user(&s.bus) < 0) {
            s.bus = nullptr;
            return false;
        }
        s.fd    = wl_event_loop_add_fd(s.loop, sd_bus_get_fd(s.bus), WL_EVENT_READABLE, onFd, nullptr);
        s.timer = wl_event_loop_add_timer(s.loop, onTimer, nullptr);
        if (!s.fd || !s.timer || sd_bus_add_match_async(s.bus, nullptr, OWNER_MATCH, onOwnerChanged, nullptr, nullptr) < 0) {
            drop();
            return false;
        }
        pump();
        return s.bus != nullptr;
    }

    template <typename... Args>
    void call(const char* method, const char* signature, Args... args) {
        if (!open())
            return;
        auto&           s = self();
        sd_bus_message* m = nullptr;
        // an append fails on a string that is not UTF-8, which a client can send; the call is then dropped
        if (sd_bus_message_new_method_call(s.bus, &m, REGISTRAR, PATH, REGISTRAR, method) >= 0 && sd_bus_message_append(m, signature, args...) >= 0 &&
            sd_bus_message_set_expect_reply(m, 0) >= 0 && sd_bus_send(s.bus, m, nullptr) < 0) {
            sd_bus_message_unref(m);
            drop();
            return;
        }
        sd_bus_message_unref(m);
        pump();
    }
}

void Bus::start(wl_event_loop* loop, std::function<void()> onRegistrar) {
    auto& s       = self();
    s.loop        = loop;
    s.onRegistrar = std::move(onRegistrar);
    open();
}

void Bus::stop() {
    drop();
    self().loop        = nullptr;
    self().onRegistrar = nullptr;
}

void Bus::registerSurfaceMenu(uint32_t pid, const std::string& service, const std::string& path) {
    call("RegisterSurfaceMenu", "uss", pid, service.c_str(), path.c_str());
}

void Bus::unregisterWindow(uint32_t pid) {
    call("UnregisterWindow", "u", pid);
}
