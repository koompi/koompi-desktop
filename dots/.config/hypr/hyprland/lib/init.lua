HOME = os.getenv("HOME")

function is_file_exists(name)
   local f = io.open(name, "r")
   if f ~= nil then
      io.close(f)
      return true
   else
      return false
   end
end

function create_if_not_exists(path)
   if not is_file_exists(path) then
      os.execute("mkdir -p \"$(dirname \"" .. path .. "\")\"")
      os.execute("echo '-- This file will not be overwritten across dots-hyprland updates.\n-- The file name is for the sake of organization and does not matter\n-- See the corresponding files in ~/.config/hypr/hyprland for examples' > \"" .. path .. "\"")
      return true
   end
   return false
end

-- There are ten desks, 1 to 10, one per number key. Nothing makes an 11th: walking
-- stops at 10, and whatever lands past it anyway (a swipe off the end, a script, a
-- saved session, a typed `hyprctl dispatch`) is brought back to desk 10 by the guard
-- below. While locked, the lock screen parks each monitor near the top of the id
-- range (2147483647 - desk) to hide its windows; the guard leaves that range alone.
MAX_DESKS = 10
local LOCK_PARK_FLOOR = 2147483647 - 1000

local function past_last_desk(id)
    return id ~= nil and id > MAX_DESKS and id <= LOCK_PARK_FLOOR
end

local function bring_back_desks()
    for _, ws in ipairs(hl.get_workspaces()) do
        if past_last_desk(ws.id) then
            for _, w in ipairs(hl.get_workspace_windows(ws)) do
                hl.dispatch(hl.dsp.window.move({ workspace = MAX_DESKS, follow = false, window = w }))
            end
        end
    end
    for _, m in ipairs(hl.get_monitors()) do
        local ws = m.active_workspace
        if ws and past_last_desk(ws.id) then
            hl.dispatch(hl.dsp.focus({ monitor = m.name }))
            hl.dispatch(hl.dsp.focus({ workspace = MAX_DESKS }))
        end
    end
end

hl.on("workspace.active", bring_back_desks)
hl.on("window.move_to_workspace", bring_back_desks)
hl.on("window.open", bring_back_desks)

-- Super+number goes to that desk. The name is kept for custom binds that call it;
-- there are no groups of ten past desk 10 any more.
function workspace_in_group(i)
    return math.max(1, math.min(i, MAX_DESKS))
end

-- Walking desks one at a time (Ctrl+Super+arrows, Super+PageUp/PageDown, the wheel
-- over the bar, Super+scroll) has ends, the way the 4-finger swipe does with
-- workspace_swipe_use_r off. It steps over the desks that exist on this screen in
-- number order; past the last one there is one empty desk to start, and nothing
-- after an empty desk or past desk 10. Left stops at the first desk. Nothing wraps.
--
-- desk_walk(n) focuses the desk n steps over (n < 0 is left); desk_walk(n, true)
-- takes the focused window along. It returns a dispatcher, so the shell can run
-- `hyprctl dispatch 'desk_walk(1)'` and a bind runs hl.dispatch(desk_walk(1)).
function desk_walk_target(n, carry)
    local active = hl.get_active_workspace()
    if not active or not active.id or active.id < 1 or active.id > MAX_DESKS then return nil end
    local monitor = active.monitor
    local ids, windows = {}, {}
    for _, ws in ipairs(hl.get_workspaces()) do
        local id = ws.id
        if id and id > 0 and id <= MAX_DESKS and ws.monitor and monitor and ws.monitor.id == monitor.id then
            ids[#ids + 1] = id
            windows[id] = ws.windows or 0
        end
    end
    table.sort(ids)
    -- a carried window leaves its desk, so that desk only counts what stays behind
    if carry then windows[active.id] = math.max((windows[active.id] or 1) - 1, 0) end

    local at = active.id
    for _ = 1, math.abs(n) do
        local nextId
        if n > 0 then
            for _, id in ipairs(ids) do
                if id > at then nextId = id; break end
            end
            if not nextId and (windows[at] or 0) > 0 and at < MAX_DESKS then nextId = at + 1 end
        else
            for i = #ids, 1, -1 do
                if ids[i] < at then nextId = ids[i]; break end
            end
        end
        if not nextId then break end
        at = nextId
    end
    if at == active.id then return nil end
    return at
end

function desk_walk(n, carry)
    return function()
        local target = desk_walk_target(n, carry)
        if not target then return end
        if carry then
            hl.dispatch(hl.dsp.window.move({ workspace = target }))
        else
            hl.dispatch(hl.dsp.focus({ workspace = target }))
        end
    end
end
