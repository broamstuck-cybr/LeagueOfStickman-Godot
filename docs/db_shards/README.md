# Sharded DB Reference (`< 400 KB` per file for GitHub Readers)

Godot runtime reads the full `game/data/db/equipment.json` and `game/data/db/missions.json`.
This directory provides identical read-only slices under `400 KB` so web-based agents (such as Meta Muse via GitHub Connector) can inspect every record without hitting the `1 MB` file size limit.

| File | Entries | Size (KB) |
|---|---|---|
| [`equipment_sets_01.json`](equipment_sets_01.json) | 6 | 3.8 |
| [`equipment_items_01.json`](equipment_items_01.json) | 390 | 168.4 |
| [`equipment_drops_01.json`](equipment_drops_01.json) | 186 | 790.8 |
| [`equipment_drops_02.json`](equipment_drops_02.json) | 167 | 791.5 |
| [`equipment_drops_03.json`](equipment_drops_03.json) | 164 | 790.3 |
| [`equipment_drops_04.json`](equipment_drops_04.json) | 190 | 791.3 |
| [`equipment_drops_05.json`](equipment_drops_05.json) | 147 | 792.2 |
| [`equipment_drops_06.json`](equipment_drops_06.json) | 147 | 794.1 |
| [`equipment_drops_07.json`](equipment_drops_07.json) | 156 | 790.5 |
| [`equipment_drops_08.json`](equipment_drops_08.json) | 176 | 789.5 |
| [`equipment_drops_09.json`](equipment_drops_09.json) | 111 | 316.3 |
| [`missions_chapters_01.json`](missions_chapters_01.json) | 127 | 26.4 |
| [`missions_missions_01.json`](missions_missions_01.json) | 193 | 980.4 |
| [`missions_missions_02.json`](missions_missions_02.json) | 165 | 980.9 |
| [`missions_missions_03.json`](missions_missions_03.json) | 125 | 980.0 |
| [`missions_missions_04.json`](missions_missions_04.json) | 132 | 738.9 |
