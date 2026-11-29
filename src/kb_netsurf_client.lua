local UIManager = require("ui/uimanager")
local ffi = require("ffi")
require("ffi/posix_h")
local ffiutil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local C = ffi.C

local plugin_root = require("common/kb_plugin_root")

local SIGKILL = 9

local NetSurfClient = {}
NetSurfClient.__index = NetSurfClient

local null = ffi.cast("const char *", nil)

function NetSurfClient:new()
    local obj = setmetatable({}, self)
    local ok, err = obj:launch()
    if not ok then
        return nil, err
    end
    return obj
end

function NetSurfClient:launch()
    local root = plugin_root
    if root:sub(1, 1) ~= "/" then
        local cwd, err = lfs.currentdir()
        if not cwd then
            return nil, err
        end
        root = cwd .. "/" .. root
    end
    local executable = root .. "/netsurf/nskobrowser"

    local template = "/tmp/kobrowser-XXXXXX"
    local dir = ffi.new("char[?]", #template + 1)
    ffi.copy(dir, template, #template)
    if C.mkdtemp(dir) == nil then
        return nil, "mkdtemp: " .. ffi.string(C.strerror(ffi.errno()))
    end

    local runtime_dir = ffi.string(dir)
    local socket_path = runtime_dir .. "/rpc.sock"
    local exec_error = "KOBrowser: could not exec " .. executable .. "\n"

    local pid, err = ffiutil.runInSubProcess(function()
        C.execl(executable, executable, "--ipc-socket", socket_path, null)

        C.write(2, exec_error, #exec_error)
        C._exit(127)
    end)

    if not pid then
        lfs.rmdir(runtime_dir)
        return nil, err
    end

    self.pid = pid
    self.runtime_dir = runtime_dir
    self.socket_path = socket_path
    return true
end

function NetSurfClient:stop(wait)
    if self.reap_task then
        UIManager:unschedule(self.reap_task)
        self.reap_task = nil
    end

    local pid = self.pid
    if not pid then
        return true
    end

    if not ffiutil.isSubProcessDone(pid) then
        if C.kill(pid, SIGKILL) ~= 0 then
            local errno = ffi.errno()
            if not ffiutil.isSubProcessDone(pid) then
                return nil, "kill: " .. ffi.string(C.strerror(errno))
            end
        end
    end

    local function reap()
        if not ffiutil.isSubProcessDone(pid, wait) then
            self.reap_task = reap
            UIManager:scheduleIn(0.05, reap)
            return
        end

        self.reap_task = nil
        self.pid = nil
        os.remove(self.socket_path)
        lfs.rmdir(self.runtime_dir)
    end

    reap()
    return true
end

return NetSurfClient
