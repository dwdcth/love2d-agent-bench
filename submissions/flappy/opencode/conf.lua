-- conf.lua: 固定窗口 480x640
function love.conf(t)
    t.identity = "flappy-simple"
    t.version = "11.5"
    t.window.title = "Flappy Bird (LÖVE)"
    t.window.width = 480
    t.window.height = 640
    t.window.resizable = false
    t.window.vsync = 1
end