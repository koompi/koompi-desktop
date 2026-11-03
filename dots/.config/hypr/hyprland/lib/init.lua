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

function workspace_in_group(i)
    local curr = hl.get_active_workspace().id
    local newVal = math.floor((curr - 1) / workspaceGroupSize) * workspaceGroupSize + i
    -- hl.notification.create({ text = "curr " .. curr .. " floor " .. math.floor(curr / 10) .. " new " .. newVal, duration = 5000 })
    return newVal
end

-- Walking desks one at a time (Ctrl+Super+arrows, Super+PageUp/PageDown, the wheel
-- over the bar, Super+scroll) has ends, the way the 4-finger swipe does with
-- workspace_swipe_use_r off. It steps over the desks that exist on this screen in
-- number order; past the last one there is one empty desk to start, and nothing
-- after an empty desk. Left stops at the first desk. Nothing wraps.
--
-- desk_walk(n) focuses the desk n steps over (n < 0 is left); desk_walk(n, true)
-- takes the focused window along. It returns a dispatcher, so the shell can run
-- `hyprctl dispatch 'desk_walk(1)'` and a bind runs hl.dispatch(desk_walk(1)).
function desk_walk_target(n, carry)
    local active = hl.get_active_workspace()
    if not active or not active.id or active.id < 1 then return nil end
    local monitor = active.monitor
    local ids, windows = {}, {}
    for _, ws in ipairs(hl.get_workspaces()) do
        local id = ws.id
        if id and id > 0 and ws.monitor and monitor and ws.monitor.id == monitor.id then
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
            if not nextId and (windows[at] or 0) > 0 then nextId = at + 1 end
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
