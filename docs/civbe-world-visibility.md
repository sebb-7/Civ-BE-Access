# WorldVisibility contract

Single Fog-of-War gate: `src/dlc/UI/Shared/WorldVisibility.lua`.

## API

| Function | Purpose |
|----------|---------|
| `WorldVisibility.filterPlot(playerId, plotOrIndex)` | Plot snapshot for cognition layers |
| `WorldVisibility.filterUnit(playerId, unit)` | Unit snapshot; `nil` if hidden |
| `WorldVisibility.filterCity(playerId, city)` | City facts under vision rules |
| `WorldVisibility.filterEntity(playerId, entity)` | Dispatches plot/unit/city/snap |
| `WorldVisibility.isVisible(playerId, object)` | Boolean; full line-of-sight only |
| `WorldVisibility.plotVisibilityClass(playerId, plot)` | `visible` / `partial` / `hidden` |

## Output modes

- **Visible** — full structured fields (resources, improvements, identified units).
- **Partial** — terrain (+ feature on explored fog); no resources, improvements, or unit identity.
- **Hidden** — `{ hidden = true }` or `nil` for units.

## Ingestion points (only)

- `CivBEMap_Scanner` — `plotIndex`, surveyor totals, scanner builders
- `CivBEAccess_Unit` — `snapshot` (foreign units), `stackOnPlot`
- `CivBEAccess_MapCursor` — via filtered `plotIndex` / `stackOnPlot`
- `CivBEAccess_Targeting` — `_plotData` previews

## Forbidden

No `IsVisible` / `IsRevealed` checks outside `WorldVisibility.lua`. No fog branching in Speech, Scanner phrasing, or UnitActions.

## Tests

`lua tests/test_world_visibility.lua` — hidden unit, fog tile, partial-reveal edge cases.
