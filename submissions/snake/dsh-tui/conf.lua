-- conf.lua: fixed 560x560 window (20 * 28)
function love.conf(t)
    t.window.title = "Snake - Love2D"
    t.window.width = 560
    t.window.height = 560
    t.window.resizable = false
end
