-- Host profiles: machine-specific config (monitors, devices, startup apps)
-- lives in hyprland/hosts/ and only loads on the host it belongs to.
--
-- Which host file loads:
--   1. hosts/sphenisca     when /etc/os-release has ID=sphenisca (SpheniscaOS;
--                          it ships its own desk profile and needs none of
--                          the workstation lines)
--   2. hosts/<hostname>    when that file exists (add one to give a single
--                          machine its own set)
--   3. hosts/default       everywhere else: the workstation set, exactly as
--                          before host profiles existed
--
-- A host file returns a list of part names from hosts/parts/. Each part
-- returns a table of section functions; run(section) calls that section
-- of every part, in list order. A profile can pin the host with use(name).

local M = {}

local selected = nil

local function read_first_line(path)
    local f = io.open(path, "r")
    if not f then
        return nil
    end
    local line = f:read("l")
    f:close()
    return line
end

local function os_release_id()
    for _, path in ipairs({ "/etc/os-release", "/usr/lib/os-release" }) do
        local f = io.open(path, "r")
        if f then
            local id = nil
            for line in f:lines() do
                local v = line:match("^ID=(.*)$")
                if v then
                    id = v:gsub("^[\"']", ""):gsub("[\"']$", "")
                    break
                end
            end
            f:close()
            return id
        end
    end
    return nil
end

local function hostname()
    local name = read_first_line("/proc/sys/kernel/hostname") or read_first_line("/etc/hostname")
    if not name then
        return nil
    end
    name = name:match("^%s*(.-)%s*$")
    -- Only plain names map to a file; anything else falls through to default.
    if name == "" or not name:match("^[%w][%w%-_.]*$") then
        return nil
    end
    return name
end

local function has_host_file(name)
    return package.searchpath("hyprland/hosts/" .. name, package.path) ~= nil
end

function M.resolve()
    if os_release_id() == "sphenisca" then
        return "sphenisca"
    end
    local name = hostname()
    if name and has_host_file(name) then
        return name
    end
    return "default"
end

-- Pin the host profile (used by profiles that know where they run).
function M.use(name)
    selected = name
end

function M.name()
    if not selected then
        selected = M.resolve()
    end
    return selected
end

function M.parts()
    local list = require("hyprland/hosts/" .. M.name())
    if type(list) ~= "table" then
        return {}
    end
    return list
end

function M.run(section)
    for _, part_name in ipairs(M.parts()) do
        local part = require("hyprland/hosts/parts/" .. part_name)
        if type(part) == "table" and type(part[section]) == "function" then
            part[section]()
        end
    end
end

return M
