package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

WIDTH :: 1200
HEIGHT :: 720
RADIUS: f32 : 10
RAY_LENGTH :: 1200

MOVE_SPEED :: 100
RADIUSE :: 10
ROT_SPEED :: 60
FOV :: 80
NUM_RAYS :: 240
WALL_HEIGHT: f32 : 100

CELL :: 60
ROWS :: HEIGHT / CELL
COLS :: WIDTH / CELL

FOG_DISTANCE :: 250

ASCII_COLS :: 120
ASCII_ROWS :: 45
CHAR_W :: WIDTH / ASCII_COLS
CHAR_H :: HEIGHT / ASCII_ROWS

Ray :: struct {
	start:  rl.Vector2,
	dir:    rl.Vector2,
	length: f32,
}

Wall :: struct {
	start: rl.Vector2,
	end:   rl.Vector2,
}

Player :: struct {
	pos:   rl.Vector2,
	angle: f32,
}

walls: [dynamic]Wall
rayVertices: [dynamic]rl.Vector2
rays: [dynamic]Ray
triangles: [dynamic]i32
player: Player
distances: [dynamic]f32
grid: [ROWS][COLS]bool
hitVertical: [dynamic]bool

rayDirection :: proc(value: f32) -> rl.Vector2 {
	degreeInRadians := math.to_radians_f32(value)
	return rl.Vector2{math.cos(degreeInRadians), math.sin(degreeInRadians)}
}

updatePlayer :: proc(p: ^Player) {
	frameTime := rl.GetFrameTime()

	if rl.IsKeyDown(.LEFT) do p.angle -= ROT_SPEED * frameTime
	if rl.IsKeyDown(.RIGHT) do p.angle += ROT_SPEED * frameTime

	forward := rayDirection(p.angle)
	right := rl.Vector2{-forward.y, forward.x}

	if rl.IsKeyDown(.W) do p.pos += forward * MOVE_SPEED * frameTime
	if rl.IsKeyDown(.S) do p.pos -= forward * MOVE_SPEED * frameTime
	if rl.IsKeyDown(.D) do p.pos += right * MOVE_SPEED * frameTime
	if rl.IsKeyDown(.A) do p.pos -= right * MOVE_SPEED * frameTime

	resolveCollisions(p)
}

initiallize :: proc() {
	player = Player {
		pos   = {600, 360},
		angle = 0,
	}
	// append(
	// 	&walls,
	// 	Wall{start = {0, 0}, end = {WIDTH, 0}},
	// 	Wall{start = {WIDTH, 0}, end = {WIDTH, HEIGHT}},
	// 	Wall{start = {WIDTH, HEIGHT}, end = {0, HEIGHT}},
	// 	Wall{start = {0, HEIGHT}, end = {0, 0}},
	// 	Wall{start = {400, 100}, end = {600, 100}},
	// 	Wall{start = {600, 100}, end = {600, 300}},
	// 	Wall{start = {600, 300}, end = {400, 300}},
	// 	Wall{start = {400, 300}, end = {400, 100}},
	// 	Wall{start = {800, 500}, end = {800, 600}},
	// 	Wall{start = {800, 500}, end = {1000, 500}},
	// 	Wall{start = {1000, 500}, end = {1000, 300}},
	// 	Wall{start = {200, 500}, end = {600, 500}},
	// 	Wall{start = {600, 500}, end = {600, 600}},
	// )
	generateMaze()
	buildwalls()
}

castRay :: proc(centerPoint: rl.Vector2) {
	append(&rayVertices, centerPoint)

	for i := 0; i < NUM_RAYS; i += 1 {
		angle := player.angle - FOV / 2 + f32(i) * FOV / NUM_RAYS
		ray: Ray = {
			start  = centerPoint,
			dir    = rayDirection(angle),
			length = RAY_LENGTH,
		}
		append(&rays, ray)
	}

	for ray in rays {
		closestCollisionPoint: rl.Vector2
		foundCollision: bool = false
		minDistance: f32 = RAY_LENGTH

		vertical := false

		for w in walls {
			collisionPoint: rl.Vector2

			if rl.CheckCollisionLines(
				ray.start,
				ray.start + ray.dir * ray.length,
				w.start,
				w.end,
				&collisionPoint,
			) {
				distance := rl.Vector2Distance(ray.start, collisionPoint)
				if distance < minDistance {
					vertical = w.start.x == w.end.x
					closestCollisionPoint = collisionPoint
					minDistance = distance
					foundCollision = true
				}
			}
		}
		if foundCollision {
			append(&rayVertices, closestCollisionPoint)
		} else {
			append(&rayVertices, ray.start + ray.dir * ray.length)
		}
		append(&hitVertical, vertical)
		append(&distances, minDistance)

	}

	for i := 0; i < len(rayVertices) - 2; i += 1 {
		a := i32(0)
		b := i32(i + 2)
		c := i32(i + 1)
		append(&triangles, a, b, c)
	}
	append(&triangles, i32(0), i32(1), i32(len(rayVertices) - 1))

}

drawWalls :: proc() {
	for wall in walls {
		rl.DrawLineEx(wall.start, wall.end, 3, rl.MAGENTA)
	}
}

isSolid :: proc(x, y: int) -> bool {
	if x < 0 || y < 0 || x >= COLS || y >= ROWS do return true
	return grid[y][x]
}

buildwalls :: proc() {
	clear(&walls)
	for y in 0 ..< ROWS {
		for x in 0 ..< COLS {
			if grid[y][x] do continue

			x0 := f32(x * CELL)
			y0 := f32(y * CELL)
			x1 := x0 + CELL
			y1 := y0 + CELL

			if isSolid(x, y - 1) do append(&walls, Wall{{x0, y0}, {x1, y0}})
			if isSolid(x, y + 1) do append(&walls, Wall{{x0, y1}, {x1, y1}})
			if isSolid(x - 1, y) do append(&walls, Wall{{x0, y0}, {x0, y1}})
			if isSolid(x + 1, y) do append(&walls, Wall{{x1, y0}, {x1, y1}})
		}
	}
}

drawFloorAndCeiling :: proc(projPlaneDistance: f32) {
	half := HEIGHT / 2

	for row in 1 ..= half {
		rowDist := (WALL_HEIGHT / 2) * projPlaneDistance / f32(row)

		fog := clamp(1 - rowDist / FOG_DISTANCE, 0, 1)
		b := max(fog * fog, 0.08)

		floorColor := rl.Color{u8(150 * b), u8(120 * b), u8(90 * b), 255}
		ceilColor := rl.Color{u8(100 * b), u8(100 * b), u8(140 * b), 255}

		rl.DrawRectangle(0, i32(half + row - 1), WIDTH, 1, floorColor)
		rl.DrawRectangle(0, i32(half - row), WIDTH, 1, ceilColor)
	}
}

draw3D :: proc() {
	projPlaneDistance := (f32(WIDTH) / 2) / math.tan(math.to_radians_f32(FOV / 2))
	drawFloorAndCeiling(projPlaneDistance)
	stripWidth := f32(WIDTH) / NUM_RAYS

	for distance, i in distances {
		offset := -FOV / 2 + f32(i) * FOV / NUM_RAYS
		perpDist := distance * math.cos(math.to_radians_f32(offset))

		height := WALL_HEIGHT * projPlaneDistance / perpDist

		fog := clamp(1 - perpDist / FOG_DISTANCE, 0, 1)
		brightness := max(230 * fog * fog, 20)
		if hitVertical[i] do brightness *= 0.85
		shade := u8(brightness)
		rl.DrawRectangleRec(
			{f32(i) * stripWidth, (HEIGHT - height) / 2, stripWidth, height},
			{shade, shade, shade, 255},
		)

	}
}

drawAscii :: proc() {
	wallRamp := "@%#*+=-:."
	floorRamp := "#x=-."
	font := rl.GetFontDefault()

	projPlaneDistance := (f32(WIDTH) / 2) / math.tan(math.to_radians_f32(FOV / 2))

	for col in 0 ..< ASCII_COLS {
		i := col * NUM_RAYS / ASCII_COLS
		offset := -FOV / 2 + f32(i) * FOV / NUM_RAYS
		perpDist := distances[i] * math.cos(math.to_radians_f32(offset))

		wallRows := int(WALL_HEIGHT * projPlaneDistance / perpDist / CHAR_H)
		top := (ASCII_ROWS - wallRows) / 2
		bottom := top + wallRows

		wallIdx := clamp(int(perpDist / FOG_DISTANCE * f32(len(wallRamp))), 0, len(wallRamp) - 1)

		for row in 0 ..< ASCII_ROWS {
			ch: u8 = ' ' // ceiling
			if row >= top && row < bottom {
				ch = wallRamp[wallIdx]
			} else if row >= bottom {
				t := f32(ASCII_ROWS - 1 - row) / f32(ASCII_ROWS / 2)
				ch = floorRamp[clamp(int(t * f32(len(floorRamp))), 0, len(floorRamp) - 1)]
			}
			pos := rl.Vector2{f32(col * CHAR_W), f32(row * CHAR_H)}
			rl.DrawTextCodepoint(font, rune(ch), pos, CHAR_H, rl.WHITE)
		}
	}
}

closestPointOnSegment :: proc(playerPos, a, b: rl.Vector2) -> rl.Vector2 {
	ab := b - a
	t := rl.Vector2DotProduct(playerPos - a, ab) / rl.Vector2DotProduct(ab, ab)
	t = clamp(t, 0, 1)
	return a + ab * t
}

resolveCollisions :: proc(p: ^Player) {
	for wall in walls {
		closest := closestPointOnSegment(p.pos, wall.start, wall.end)
		diff := p.pos - closest
		distance := rl.Vector2Length(diff)
		if distance < RADIUS && distance > 0 {
			p.pos += diff / distance * (RADIUS - distance)
		}
	}
}


main :: proc() {
	rl.InitWindow(WIDTH, HEIGHT, "raycast")
	initiallize()
	defer rl.CloseWindow()

	show3D := false
	asciiMode := false

	for !rl.WindowShouldClose() {
		if rl.IsKeyPressed(.TAB) do show3D = !show3D
		if rl.IsKeyPressed(.M) do asciiMode = !asciiMode
		if rl.IsKeyPressed(.R) do initiallize()
		clear(&rays)
		clear(&rayVertices)
		clear(&triangles)
		clear(&distances)
		clear(&hitVertical)

		updatePlayer(&player)
		castRay(player.pos)

		rl.BeginDrawing()
		rl.ClearBackground(rl.BLACK)

		if show3D {
			if asciiMode {
				drawAscii()
			} else {
				draw3D()
			}
		} else {

			for i := 0; i < len(triangles) - 2; i += 3 {
				a := triangles[i] //center
				b := triangles[i + 1] //first edge
				c := triangles[i + 2] //second edge
				rl.DrawTriangle(rayVertices[a], rayVertices[b], rayVertices[c], rl.WHITE)
			}
			drawWalls()

			rl.DrawCircleV(player.pos, RADIUS, rl.RED)
		}

		rl.EndDrawing()
	}
}

generateMaze :: proc() {
	for y in 0 ..< ROWS {
		for x in 0 ..< COLS {
			grid[y][x] = true
		}
	}

	stack: [dynamic][2]int
	defer delete(stack)

	start := [2]int{1, 1}
	grid[start.y][start.x] = false
	append(&stack, start)

	dirs := [4][2]int{{2, 0}, {-2, 0}, {0, 2}, {0, -2}}

	for len(stack) > 0 {
		current := stack[len(stack) - 1]

		options: [4][2]int
		count := 0
		for d in dirs {
			next := current + d
			if next.x < 1 || next.y < 1 || next.x >= COLS || next.y >= ROWS do continue
			if grid[next.y][next.x] {
				options[count] = d
				count += 1
			}
		}

		if count == 0 {
			pop(&stack)
			continue
		}

		d := options[rand.int_max(count)]
		between := current + d / 2
		next := current + d
		grid[between.y][between.x] = false
		grid[next.y][next.x] = false
		append(&stack, next)
	}

	player.pos = {1.5 * CELL, 1.5 * CELL}
	player.angle = 0
}
