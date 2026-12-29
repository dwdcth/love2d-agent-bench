-- conf.lua — 固定窗口 640x640（20 格 x 32 像素）
function love.conf(t)
  t.window.title = "Tank Battle (Battle City simplified)"
  t.window.width = 640
  t.window.height = 640
  t.window.resizable = false
end
