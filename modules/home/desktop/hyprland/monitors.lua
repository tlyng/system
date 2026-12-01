local vars = require("vars")

-- Inside `build-vm` there is no G9, just a virtio display
if os.getenv("MY_VM") then
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "1" })
    return
end

for _, m in ipairs(vars.monitors) do
    hl.monitor(m)
end

-- Anything else that gets plugged in
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
