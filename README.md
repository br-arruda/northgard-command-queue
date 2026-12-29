# Northgard Command Queue

Queue moves and attacks for groups of fighters in a local single-player game of Northgard. Hold **Shift** and **left-click** each destination or enemy in order.

**Version 0.3.1 is experimental.** All 46 simulated tests pass. Input handling, health checks, and group orders still need verification in the 64-bit Windows game client.

## Controls

| Input | Effect |
| --- | --- |
| Shift + left-click open ground | Add a waypoint. |
| Shift + left-click an enemy unit | Queue an attack if every selected fighter can attack that unit. |
| Right-click | Clear the selected units' queues and issue the normal game order. |
| Esc | Clear pending orders for selected units. The current move continues. |

Each fighter can have up to 32 pending orders. Use the main map for targeting. Queues do not survive a save reload. The mod does not queue scouting, repairs, construction, or attacks on buildings.

## Group movement and healing

Each click records the selected fighters. You can switch to a different group while the first group follows its route. The mod sends each shared order to the whole group in one update and waits for the last fighter to reach the waypoint before moving on. The game controls movement speed and attack timing.

When at least one fighter returns from outside your territory to a zone you own, the group waits until every surviving member is home and at full health. This rule also applies to a lone fighter. Moving between two zones you already own does not trigger a healing wait.

For example, select three fighters outside your territory. Queue a return to your base, then an attack on an enemy. If two fighters recover first, they wait for the third before attacking. Healing depends on the game's own mechanics. If nobody can heal the group, press **Esc** to cancel pending orders or **right-click** to give a new order.

## Installation

1. Create a test map in the Northgard editor or use an existing test map. Supply your own map. The repository includes the full script and a separate diagnostic script.
2. Back up the map's existing script, if any. Copy [script.hx](CommandQueueSP/script.hx) into `Northgard/mods/<your-map>/` alongside `map.dat`.
3. Start a new local single-player game on that map. Let the game clock run. Look for **CQ 0.3.1 | S0 | Loaded**, then **CQ 0.3.1 | Ready**. If Ready never appears, follow the [startup checks](TESTING.md#check-startup).
4. Select an idle warrior. Hold Shift and left-click three open spots in a triangle. Check the waypoint numbers and watch the warrior follow the route.

## Testing and troubleshooting

See the [testing guide](TESTING.md) for the retreat test, diagnostic codes, and a standalone load check. When reporting a problem, include the game version, selected units, last diagnostic message, and what happened.

Run `node test.cjs` from the repository root with Node.js 22 or later. The test harness translates a subset of the script to JavaScript and simulates units and input events. It does not run the Northgard interpreter or client.

## Version history

- **v0.3.1** separates script loading from control registration and runs the queue from Northgard’s documented `regularUpdate` callback.
- **v0.3** added synchronized group orders, recovery waits, and attacks on individual enemies.
- **v0.2** added input diagnostics and route tracking.
- **v0.1** introduced individual movement queues. The queue did not execute in the first in-game test.

## References

- Northgard API documentation for [unit health](https://northgard.net/doc/api/current/BaseUnit.html) and [zone ownership](https://northgard.net/doc/api/current/Zone.html)
- [Shiro Games modding guide](https://northgard.net/map-editor/how-to-mod/)
- [Attack Move Controls MP by 강두](https://steamcommunity.com/sharedfiles/filedetails/?id=3815230101) informed the input and targeting code. Command Queue runs independently and uses internal client APIs that may change with game updates.

## License

[MIT](LICENSE)
