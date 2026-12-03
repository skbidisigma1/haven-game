# Z-Beam

A laser puzzle game with mirrors, beam splitters, sliding pivots, and laser reactors.

Clear every zombie in one shot without hitting a researcher. Each room gives you three shots, and you can re-adjust your mirror setup after each attempt.

## Play

Open `project.godot` in Godot 4.7 and run the project, or play on itch.io.

- Drag a mirror to move it. Pieces snap to an 8-pixel grid.
- Right-click, double-click, or press R over a mirror to turn it 45 degrees. Shift+R turns it the other way.
- Space fires the laser. Escape opens the pause menu. M toggles sound. E skips cutscenes.
- Blue mirrors reflect from either side.
- Violet splitters send one beam straight ahead and reflect another.

All ten rooms are available from the room selector. Use **Show hint** if you need help on a room. Cleared rooms and records are saved locally.

Use Level Maker to build a room, test it, and copy its share code. Paste a code into **Load Code** on the title screen to play it or choose **Edit in Level Maker**.

## Code Structure

`levels.gd` contains the campaign's Level Maker codes. Positions use the 1152 × 648 playfield. Update the reference moves in `tests/campaign_test.gd` when a room changes.

Game art and sound effects are in `assets/`. The six music tracks are in `assets/music/`. Git tracks Godot's `.import` and `.uid` files and ignores its cache and exported builds.
