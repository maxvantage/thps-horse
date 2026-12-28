-- DEV ONLY, never published: put in front of a mod's main.lua by scripts/perf/perf.py to time everything it does.
-- Times every callback the mod runs on the game thread, and (in HorseTurnsTool only) the length of every frame.
do
    local NAME = "@NAME@"
    local FILE = "ue4ss/Mods/" .. NAME .. "/out/perf.csv"
    local clock, rows = os.clock, {}
    local function add(kind, label, from, ms)
        if #rows < 4000 then rows[#rows + 1] = string.format("%.3f,%s,%s,%s,%.1f", from, NAME, kind, label, ms) end
    end
    local function write()
        if #rows == 0 then return end
        local f = io.open(FILE, "a")
        if f then f:write(table.concat(rows, "\n") .. "\n"); f:close() end
        rows = {}
    end
    local function timed(kind, label, fn)
        return function(...)
            local t = clock()
            local r = table.pack(fn(...))
            add(kind, label, t, (clock() - t) * 1000)
            return table.unpack(r, 1, r.n)
        end
    end
    local hook, run, delay = RegisterHook, ExecuteInGameThread, ExecuteWithDelay
    RegisterHook = function(path, fn, ...) return hook(path, timed("hook", path:match("[^%.:]+:[^:]+$") or path, fn), ...) end
    ExecuteInGameThread = function(fn) return run(timed("task", "line" .. debug.getinfo(fn, "S").linedefined, fn)) end
    -- write the results while the next player's screen is up, well after everything else
    pcall(hook, "/Script/Base.HorseGameMode:OnPlayerPawnReady", function() delay(1500, function() run(write) end) end)
    if NAME == "HorseTurnsTool" and ExecuteInGameThreadAfterFrames then
        local last, usual = nil, 16.7
        local function frame()
            local now = clock()
            if last then
                local ms = (now - last) * 1000
                if ms > usual * 1.7 and ms > 12 then add("frame", string.format("usual%.1f", usual), last, ms) end
                if ms < usual * 3 then usual = usual * 0.98 + ms * 0.02 end
            end
            last = now
            ExecuteInGameThreadAfterFrames(1, frame)
        end
        run(function() ExecuteInGameThreadAfterFrames(1, frame) end)
    end
end
