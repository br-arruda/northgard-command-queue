# Testing Northgard Command Queue 0.3

Use a new single-player game in the 64-bit Windows client. For a first installation, follow the [setup instructions](README.md#installation).

## Upgrade an existing map

1. Close the game. In Steam, browse Northgard's local files.
2. Find your test map under `mods`. Save a copy of its previous script outside the map folder.
3. Replace only the map's `script.hx` with [the current script](CommandQueueSP/script.hx). It belongs next to `map.dat`. Do not create another subfolder inside the map folder.
4. Start a new game with the test map. Leave the map data and Workshop files unchanged. Attack Move Controls is not required.

## Check movement

Let the game clock advance. Look for **CQ 0.3 | Ready**. Select one idle warrior away from combat. Hold Shift and quickly left-click three widely spaced points on open ground in a triangle. Release Shift. Check that the waypoint numbers increase and the warrior visits the points in order.

If the game shows a mod panel under Victory Conditions, take a screenshot after the three clicks. The script keeps the nine most recent events there, even if the top-of-screen notification does not appear.

## Check group recovery

1. Select two warriors outside your territory. At least one should be wounded. Choose a reachable spot in a zone you own where the game can heal them.
2. Hold Shift and left-click that spot. Before the warriors arrive, Shift + left-click another destination or an enemy unit both can attack.
3. Switch to another group. The first warrior to arrive should wait for the other. If either is wounded, look for **H1**. Once both are fully healed, expect **H2** and the next order. If both arrive at full health, they continue without an H1 message.
4. Repeat the test. Reselect the waiting group and press Esc. The pending order should disappear. To replace it with an immediate order, right-click instead.

You can also start the return by right-clicking open ground in your territory, then add the next order with Shift + left-click. The mod observes the game's original move without sending it again.

Allied and neutral zones count as outside your territory. If any fighter returns from outside, all surviving group members must recover. Removed units leave the queue. Without healing, the group keeps waiting. The mod issues orders in the same update, but fighters can arrive or strike at different times.

## Diagnostic codes

| Code | Meaning |
| --- | --- |
| S0 | The script entered `init()`. |
| S1, S2 | The script detected a network session and left the controls inactive. |
| S3–S5 | Startup failed while loading client types, finding the game window, or registering controls. |
| S6 | Controls are registered. The first update should display **Ready**. |
| K1 | The first Shift key event arrived. The script also checks Shift on click, so a waypoint can register without K1. |
| K2 | Shift + right-click issued a normal game order. Use the left button to queue. |
| I1–I3 | The click hit the interface, a unit, or a building, or the interface check failed. |
| U1–U3 | No eligible fighter was selected, control is temporarily unavailable, or a unit fled or changed tasks. |
| P1, P2 | The game could not identify the ground position or zone. |
| Waypoint, Attack | The order entered the queue. The number identifies the group's step. |
| W1, W2 | Combat, a temporary lock, or an earlier move is delaying the group. |
| W3 | The script could not confirm a manual return and canceled the queue. |
| H1 | The group is waiting for all surviving fighters to heal. |
| H2 | The group has recovered and can continue. |
| H3 | The group lost its home territory or destination. The queue was canceled. |
| A1–A3 | The target disappeared, the group could not attack it, or the attack stopped. |
| M0, M1 | The mod issued the order or detected arrival. |
| M2, M3 | The group stopped making progress or could not reach the zone. |

## Check whether the script loads

If neither notifications nor the event history appear, confirm the filename and active map. Back up the current script. Temporarily copy the contents of [LOAD-TEST.txt](LOAD-TEST.txt) into the map's `script.hx` and start a new game.

This test uses only the public API. It should display **CQ LOAD TEST OK** in a notification and the mod panel. It does not queue orders. Record which messages appear and any game errors, then restore the [full script](CommandQueueSP/script.hx).

## Run the simulated tests

Run `node test.cjs` from the repository root with Node.js 22 or later. The tests simulate input, movement, combat, and recovery. Use the checks above to verify the game interpreter, actual controls, and interface.
