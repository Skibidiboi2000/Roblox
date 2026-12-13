-- Pure layout math for the two-row character carousel. No instances.

local ROWS = 2

local CarouselLayout = {}

function CarouselLayout.compute(viewportHeight: number, count: number)
	local barHeight = math.clamp(math.floor(viewportHeight * 0.22), 120, 240)
	local gap = math.max(6, math.floor(barHeight * 0.08))
	local cell = math.floor((barHeight - gap * (ROWS + 1)) / ROWS)
	local columns = math.ceil(count / ROWS)
	return {
		barHeight = barHeight,
		gap = gap,
		cell = cell,
		columns = columns,
		ringPad = math.floor(gap / 2), -- the selection ring grows into the gap
		canvasWidth = columns * (cell + gap) + gap,
	}
end

-- Top-left corner of a 1-based cell index. Cells fill column by column.
function CarouselLayout.cellPosition(index: number, layout): (number, number)
	local column = math.floor((index - 1) / ROWS)
	local row = (index - 1) % ROWS
	return layout.gap + column * (layout.cell + layout.gap), layout.gap + row * (layout.cell + layout.gap)
end

-- Horizontal scroll that centers a cell, clamped to the canvas.
function CarouselLayout.scrollX(index: number, layout, viewportWidth: number): number
	local cellX = CarouselLayout.cellPosition(index, layout)
	local target = cellX + layout.cell / 2 - viewportWidth / 2
	local maxScroll = math.max(0, layout.canvasWidth - viewportWidth)
	return math.clamp(target, 0, maxScroll)
end

return CarouselLayout
