# Testing Northgard Command Queue 0.3.1

Use a new single-player game in the 64-bit Windows client. For a first installation, follow the [setup instructions](README.md#installation).

## Upgrade an existing map

1. Close the game. In Steam, browse Northgard's local files.
2. Find your test map under `mods`. Save a copy of its previous script outside the map folder.
3. Replace only the map's `script.hx` with [the current script](CommandQueueSP/script.hx). It belongs next to `map.dat`. Do not create another subfolder inside the map folder.
4. Start a new game with the test map. Leave the map data and Workshop files unchanged. Attack Move Controls is not required.

## Check startup

Start a fresh local game and let the game clock run for 10 seconds. Look for notifications in the upper left. If you missed them, open the mod panel under Victory Conditions and read the last entries.

| Last message | What to check |
| --- | --- |
| No CQ message | Check that the selected map contains `script.hx` beside `map.dat`. Show file extensions in Windows Explorer. Try the [standalone test](#check-whether-the-script-loads). |
| S0 / Loaded | Northgard ran `init()`. Look for a later code in the mod panel to see whether the first update ran. |
| S1 or S2 | Verify that this is a local single-player session. |
| S3, S4 or S5 | Capture the complete error. These stages cover internal types, the game window and the input listener. |
| S6 or Ready | The listener registered. Select a warrior and check Shift and left-click separately. |
| N1 | The notification failed. Use the panel to check the preceding code. |

## Check movement

Select one idle warrior away from combat. Hold Shift and quickly left-click three widely spaced points on open ground in a triangle. Release Shift. Check that the waypoint numbers increase and the warrior visits the points in order.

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
| S6 | Controls are registered. The script has reached **Ready**. |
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

Back up the full script outside your map folder. Temporarily replace it with [diagnostics/script.hx](diagnostics/script.hx) and start a fresh game on that same map. The test file must be named `script.hx` and sit directly beside `map.dat`. Only one script should be active.

The test uses public APIs only. It never attaches input listeners or issues orders. It writes **CQ LOAD TEST | INIT OK** to the panel at startup and **CQ LOAD TEST | UPDATE OK** on the first update. After two game seconds with a local player, it writes **CQ LOAD TEST OK** and requests a notification.

Wait 10 unpaused seconds. Report the last message you see or a screenshot of the panel. If there is no text, include the full path and visible filenames in the map folder. If the test works but the full script gives no signal, check the full script in Northgard Editor and capture the first error. [Shiro Games documents the editor and the script lifecycle](https://northgard.net/map-editor/how-to-mod/).

Close the test game, restore [CommandQueueSP/script.hx](CommandQueueSP/script.hx) and start a fresh game to use the queue.

## Run the simulated tests

Run `node test.cjs` from the repository root with Node.js 22 or later. The tests simulate input, movement, combat, and recovery. Use the checks above to verify the game interpreter, actual controls, and interface.
