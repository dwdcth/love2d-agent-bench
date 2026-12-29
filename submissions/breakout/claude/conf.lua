-- conf.lua: 窗口配置 640x480
function love.conf(t)
    t.identity = "breakout"
    t.version = "11.5"
    t.window.title = "Breakout"
    t.window.width = 640
    t.window.height = 480
    t.window.resizable = false
    t.window.vsync = 1
end