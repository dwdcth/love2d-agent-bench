-- conf.lua: 固定窗口 480x640
function love.conf(t)
    t.window.title = "Flappy Bird (LÖVE)"
    t.window.width = 480
    t.window.height = 640
    t.window.resizable = false
end
