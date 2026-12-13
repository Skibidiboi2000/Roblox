local CarouselLayout = require("../src/shared/CarouselLayout")

-- Reference size, 1280x591 with 36 characters
local layout = CarouselLayout.compute(591, 36)
assert(layout.barHeight == 130, "barHeight " .. layout.barHeight)
assert(layout.gap == 10, "gap " .. layout.gap)
assert(layout.cell == 50, "cell " .. layout.cell)
assert(layout.columns == 18, "columns " .. layout.columns)
assert(layout.ringPad == 5, "ringPad " .. layout.ringPad)
assert(layout.canvasWidth == 1090, "canvasWidth " .. layout.canvasWidth)

-- Tall screen grows the cells
local tall = CarouselLayout.compute(1080, 36)
assert(tall.barHeight == 237 and tall.gap == 18 and tall.cell == 91, "tall layout")
assert(tall.canvasWidth == 1980, "tall canvasWidth " .. tall.canvasWidth)

-- Short screen clamps the bar height
local short = CarouselLayout.compute(300, 36)
assert(short.barHeight == 120 and short.cell == 46, "short layout")

-- Odd counts round the column count up
assert(CarouselLayout.compute(591, 5).columns == 3, "odd count columns")

-- Cells fill column by column
local x, y = CarouselLayout.cellPosition(1, layout)
assert(x == 10 and y == 10, "cell 1")
x, y = CarouselLayout.cellPosition(2, layout)
assert(x == 10 and y == 70, "cell 2 sits under cell 1")
x, y = CarouselLayout.cellPosition(3, layout)
assert(x == 70 and y == 10, "cell 3 starts the next column")
x, y = CarouselLayout.cellPosition(36, layout)
assert(x == 1030 and y == 70, "cell 36")

-- Scroll target centers the cell and stays inside the canvas
assert(CarouselLayout.scrollX(1, layout, 800) == 0, "first cell clamps to 0")
assert(CarouselLayout.scrollX(36, layout, 800) == 290, "last cell clamps to the canvas end")
assert(CarouselLayout.scrollX(19, layout, 400) == 375, "middle cell is centered")
assert(CarouselLayout.scrollX(36, layout, 1280) == 0, "no scroll when the canvas fits")

print("layout ok")
