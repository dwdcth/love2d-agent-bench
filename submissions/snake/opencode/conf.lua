-- conf.lua: 固定窗口 560x560 (20 * 28)
function love.conf(t)
    t.window.title = "Snake (LÖVE 11.5)"
    t.window.width = 560
    t.window.height = 560
    t.window.resizable = false
end
