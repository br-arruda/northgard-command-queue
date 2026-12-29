// CommandQueueSP 0.3.1 - experimental single-player mod for Northgard (64-bit client).
// The input adapter uses integration points from Attack Move Controls
// 0.2.0-mp1 by 강두 (Steam Workshop item 3815230101).
// Internal client APIs may change. No RPC, file access or external data.
var cqGame:Dynamic = null;
var cqWin:Dynamic = null;
var cqReflection:{field:Dynamic->String->Dynamic, callMethod:Dynamic->Dynamic->Dynamic->Dynamic} = null;
var cqKeys:Dynamic = null;
var cqStd:Dynamic = null;
var cqType:Dynamic = null;
var cqMotion:Dynamic = null;
var cqRoutes:Array<Dynamic> = [];
var cqLive:Bool = false;
var cqLeft:Bool = false;
var cqEscape:Bool = false;
var cqShift:Bool = false;
var cqStatus:Array<String> = [];
var cqHUnit:Dynamic = null;
var cqBase:Dynamic = null;
var cqBootPending:Bool = false;
var cqBootAttempts:Int = 0;
var cqStep:String = "init";
var cqFirstKey:Bool = true;
var cqLast:Float = 0.0;

@sync function cqCall(obj:Dynamic, method:String, args:Dynamic):Dynamic {
    return cqReflection.callMethod(obj, cqReflection.field(obj, method), args);
}

// Keep recent events visible in the mod panel even when the debug console is closed.
@sync function cqRecord(message:String) {
    cqStatus.push(message);
    if (cqStatus.length > 9) cqStatus.shift();
    try { state.scriptDesc = "Command Queue 0.3.1\n" + cqStatus.join("\n"); } catch (ignored:Dynamic) {}
    try { debug("[CQ 0.3.1] " + message); } catch (ignored:Dynamic) {}
}

@sync function cqMsg(message:String) {
    cqRecord(message);
    try { me().genericNotify("CQ 0.3.1 | " + message); }
    catch (err:Dynamic) { cqRecord("N1 | Notification unavailable. " + err); }
}

@sync function cqDispose() {
    cqLive = false;
    cqBootPending = false;
    cqShift = false;
    cqRoutes = [];
    cqLeft = false;
    cqEscape = false;
    if (cqWin != null) {
        try { cqCall(cqWin, "removeEventTarget", [(cqInput:Dynamic)]); } catch (ignored:Dynamic) {}
    }
    cqWin = null;
}

@sync function cqLocal():Bool {
    return cqGame != null && !cqGame.isDisposed && cqGame.host == null && isHost();
}

@sync function cqMine(unit:Dynamic):Bool {
    if (unit == null || !cqCall(cqStd, "isOfType", [(unit:Dynamic), cqType])) return false;
    if (cqCall(unit, "isRemoved", []) || unit.owner != (cqGame.state:Dynamic).me) return false;
    if (unit.zone == null || unit.job == null || unit.path == null) return false;
    if (!cqCall(unit, "canControl", [(null:Dynamic)])) return false;
    if (cqCall(unit, "get_isFighter", [])) return true;
    var combatant:Dynamic = unit;
    return combatant.isMilitary == true;
}

@sync function cqSelection():Array<Dynamic> {
    var picked:Array<Dynamic> = [];
    var choice:Dynamic = (cqGame.ui:Dynamic).currentSel;
    if (choice == null) return picked;
    var members:Array<Dynamic> = choice.group;
    if (members == null) {
        if (cqMine(choice)) picked.push(choice);
    } else {
        var i = 0;
        while (i < members.length) {
            var u:Dynamic = members[i];
            if (cqMine(u) && picked.indexOf(u) < 0) picked.push(u);
            i++;
        }
    }
    return picked;
}

// Each click captures the current selection in a single queue entry.
// Separate groups advance independently. Overlapping groups preserve order.
@sync function cqForget(picked:Array<Dynamic>):Bool {
    var keep:Array<Dynamic> = [];
    var changed = false;
    for (order in cqRoutes) {
        var group:Array<Dynamic> = order.units;
        var rest:Array<Dynamic> = [];
        for (u in group) {
            if (picked.indexOf(u) < 0) rest.push(u);
            else if (!order.active || order.healing) changed = true;
        }
        order.units = rest;
        if (rest.length > 0) keep.push(order);
    }
    cqRoutes = keep;
    return changed;
}

@sync function cqHome(z:Dynamic):Bool {
    return z != null && z.owner == (cqGame.state:Dynamic).me;
}

// hitLife measures accumulated damage. Zero means full health.
// Keep the group waiting if the client cannot report health.
@sync function cqFull(u:Dynamic):Bool {
    var dmg:Dynamic = u.hitLife;
    if (dmg != null) return dmg == 0;
    var hp:Dynamic = u.life;
    var cap:Dynamic = u.maxLife;
    if (hp == null || cap == null) {
        try {
            hp = cqCall(u, "get_life", []);
            cap = cqCall(u, "get_maxLife", []);
        } catch (ignored:Dynamic) { return false; }
    }
    return hp != null && cap != null && cap > 0 && hp >= cap;
}

@sync function cqMoving(u:Dynamic):Bool {
    var kind = "" + (u.job:Dynamic).kind;
    if (kind == "Moving") return true;
    if (kind == "Stop" || kind == "Wait" || kind == "Orient" || kind == "Patrol") return false;
    return u.goingTo != null;
}

@sync function cqCombat(u:Dynamic):Bool {
    var kind = "" + (u.job:Dynamic).kind;
    return kind == "Fight" || kind == "AttackBuilding";
}

@sync function cqAppend(squad:Array<Dynamic>, z:Dynamic, x:Float, y:Float, enemy:Dynamic, nativeMove:Bool):Int {
    var step = 1;
    var outside = false;
    for (u in squad) {
        var pending = 0;
        var prior = false;
        for (old in cqRoutes) {
            var members:Array<Dynamic> = old.units;
            if (members.indexOf(u) < 0) continue;
            prior = true;
            if (!old.active) pending++;
            if (old.step >= step) step = old.step + 1;
        }
        if (pending >= 32) return 0;
        if (!prior && !cqHome(u.zone) && cqMoving(u)) outside = true;
    }
    var now:Float = (cqGame.state:Dynamic).time;
    var order:Dynamic = {units:squad, zone:z, x:x, y:y, enemy:enemy, step:step, active:nativeMove,
        observed:nativeMove, heal:nativeMove, healing:false, outside:outside, waitCode:"",
        sent:now, progress:[]};
    cqRoutes.push(order);
    return step;
}

@sync function cqWait(o:Dynamic, code:String) {
    if (o.waitCode != code) { o.waitCode = code; cqRecord(code); }
}

// cqRun returns 0 on completion, 1 to wait, or 2 to cancel subsequent orders.
@sync function cqRecover(o:Dynamic):Int {
    var group:Array<Dynamic> = o.units;
    var hurt = 0;
    for (u in group) {
        if (!cqHome(u.zone)) {
            cqMsg("H3 | Territory lost. Queue canceled.");
            return 2;
        }
        if (!cqFull(u)) hurt++;
    }
    if (hurt > 0) {
        if (!o.healing) cqMsg("H1 | Waiting for the group to heal.");
        o.healing = true;
        cqWait(o, "H1 | Wounded units: " + hurt + "/" + group.length);
        return 1;
    }
    if (o.healing) cqMsg("H2 | All units are at full health.");
    return 0;
}

@sync function cqCanAttack(u:Dynamic, target:Dynamic):Bool {
    return cqHUnit != null && target != null && !cqCall(target, "isRemoved", [])
        && target.zone != null && cqCall(cqHUnit, "canAttack", [(u:Dynamic), target]);
}

// Check every fighter before issuing an order to the group.
// Send all commands in the same update regardless of animation timing.
@sync function cqDispatch(o:Dynamic, now:Float):Int {
    var group:Array<Dynamic> = o.units;
    if (o.enemy != null) {
        if (cqCall(o.enemy, "isRemoved", []) || o.enemy.zone == null) {
            cqRecord("A1 | Target gone. Skipping attack.");
            return 0;
        }
        o.zone = o.enemy.zone;
    }
    var home = o.enemy == null && cqHome(o.zone);
    var returning = false;
    var nativeBusy = false;
    var blocked = false;
    for (u in group) {
        var away = !cqHome(u.zone);
        if (home && away) returning = true;
        if (cqMoving(u) && !cqCombat(u)) {
            nativeBusy = true;
            if (away) o.outside = true;
        }
        if ((u.job:Dynamic).lock || (cqCombat(u) && !(home && away))) blocked = true;
    }
    if (blocked) { cqWait(o, "W1 | Waiting for combat to end or controls to unlock."); return 1; }
    if (nativeBusy) { cqWait(o, "W2 | Previous move still in progress."); return 1; }
    if (o.outside) {
        var atHome = true;
        for (u in group) { if (!cqHome(u.zone)) atHome = false; }
        if (atHome) {
            var gate = cqRecover(o);
            if (gate != 0) return gate;
        }
        o.outside = false;
        o.healing = false;
    }
    for (u in group) {
        if (o.enemy != null && !cqCanAttack(u, o.enemy)) {
            cqMsg("A2 | Invalid target for this group. Queue canceled.");
            return 2;
        }
        if (u.zone != o.zone && !cqCall(u.path, "canGoTo", [(o.zone:Dynamic), null, null])) {
            cqMsg("M3 | Group path blocked.");
            return 2;
        }
    }
    var progress:Array<Dynamic> = [];
    for (u in group) {
        if (o.enemy == null) {
            var point:Dynamic = {x:o.x, y:o.y};
            cqCall(u, "moveToZone", [(o.zone:Dynamic), true, point, null]);
        } else {
            cqCall(u, "moveToZone", [(o.zone:Dynamic), true, null, o.enemy]);
        }
        progress.push({unit:u, best:1000000000.0, since:now, arrived:false});
    }
    o.progress = progress;
    o.sent = now;
    o.active = true;
    o.heal = returning;
    cqRecord("M0 | Order " + o.step + " issued. Group size: " + group.length);
    return 1;
}

@sync function cqRun(o:Dynamic, now:Float):Int {
    var group:Array<Dynamic> = o.units;
    for (u in group) {
        if (u.assignTo != null || ("" + (u.job:Dynamic).kind) == "Flee") {
            cqMsg("U3 | Unit fleeing or reassigned. Queue canceled.");
            return 2;
        }
    }
    if (!o.active) return cqDispatch(o, now);
    if (o.enemy != null) {
        if (cqCall(o.enemy, "isRemoved", []) || o.enemy.zone == null) return 0;
        for (u in group) {
            if (!cqCanAttack(u, o.enemy)) return 0;
        }
        for (u in group) {
            if (cqMoving(u) || cqCombat(u) || (u.job:Dynamic).lock) { o.sent = now; return 1; }
        }
        if (now - o.sent > 5.0) { cqMsg("A3 | Attack interrupted."); return 2; }
        return 1;
    }
    if (o.heal && !cqHome(o.zone)) { cqMsg("H3 | Destination lost. Queue canceled."); return 2; }
    var waiting = false;
    var progress:Array<Dynamic> = o.progress;
    for (u in group) {
        var busy = (u.job:Dynamic).lock || cqCombat(u);
        if (o.observed) {
            if (busy || cqMoving(u)) { waiting = true; o.sent = now; }
            else if (u.zone != o.zone) {
                if (now - o.sent > 2.0) { cqRecord("W3 | Manual return unconfirmed."); return 2; }
                waiting = true;
            }
            continue;
        }
        var p:Dynamic = null;
        for (track in progress) { if (track.unit == u) p = track; }
        if (p == null) return 2;
        if (busy) { p.since = now; waiting = true; continue; }
        if (p.arrived && u.zone == o.zone) continue;
        var dx:Float = (u.x:Float) - (o.x:Float);
        var dy:Float = (u.y:Float) - (o.y:Float);
        var d2 = dx * dx + dy * dy;
        var moving = cqMoving(u);
        if (u.zone == o.zone && (d2 <= 2.25 || (!moving && d2 <= 9.0 && now - o.sent >= 0.6))) {
            p.arrived = true;
            continue;
        }
        if (d2 + 0.01 < p.best) { p.best = d2; p.since = now; }
        if (now - p.since > 45.0 || (!moving && now - p.since > 3.0)) {
            cqMsg("M2 | Group stalled at waypoint " + o.step);
            return 2;
        }
        waiting = true;
    }
    if (waiting) return 1;
    if (o.heal) {
        var gate = cqRecover(o);
        if (gate != 0) return gate;
    }
    cqRecord("M1 | Group reached waypoint " + o.step);
    return 0;
}

@sync function cqTick() {
    try {
        if (!cqLive || !cqLocal()) { cqDispose(); return; }
        var now:Float = (cqGame.state:Dynamic).time;
        if (now < cqLast) { cqRoutes = []; cqLast = now; }
        if (now - cqLast < 0.1 || cqRoutes.length == 0) return;
        cqLast = now;
        var kept:Array<Dynamic> = [];
        var reserved:Array<Dynamic> = [];
        var failed:Array<Dynamic> = [];
        for (o in cqRoutes) {
            var group:Array<Dynamic> = o.units;
            var live:Array<Dynamic> = [];
            var locked = false;
            var stop = false;
            var result = 2;
            try {
                for (u in group) {
                    if (cqCall(u, "isRemoved", []) || u.owner != (cqGame.state:Dynamic).me) continue;
                    if (failed.indexOf(u) >= 0) stop = true;
                    if (reserved.indexOf(u) >= 0) locked = true;
                    live.push(u);
                }
                o.units = live;
                if (live.length == 0) continue;
                if (!stop) {
                    result = 1;
                    if (!locked) {
                        var available = true;
                        for (u in live) { if (!cqMine(u)) available = false; }
                        if (available) result = cqRun(o, now);
                        else cqWait(o, "U2 | Waiting for control of all units.");
                    }
                }
            } catch (err:Dynamic) { result = 2; cqMsg("Route discarded. Error " + err); }
            if (result == 1) {
                kept.push(o);
                for (u in live) { if (reserved.indexOf(u) < 0) reserved.push(u); }
            } else if (result == 2) {
                for (u in group) { if (failed.indexOf(u) < 0) failed.push(u); }
            }
        }
        cqRoutes = kept;
        return;
    } catch (err:Dynamic) { cqMsg("Updates disabled. Error " + err); cqDispose(); return; }
}

@sync function cqPanel(e:Dynamic):Bool {
    var x:Float = e.relX;
    var y:Float = e.relY;
    var blocked = true;
    try {
        cqCall(cqGame.s2d, "screenToViewport", [(e:Dynamic)]);
        blocked = cqCall(cqGame.s2d, "getInteractive", [(e.relX:Dynamic), e.relY]) != null;
    } catch (err:Dynamic) { cqRecord("I3 | UI error " + err); blocked = true; }
    e.relX = x;
    e.relY = y;
    return blocked;
}

// Only consume queue clicks and Esc events that cancel pending orders.
@sync function cqClaim(e:Dynamic) {
    e.kind = cqMotion;
    e.relX = cqCall(cqWin, "get_mouseX", []);
    e.relY = cqCall(cqWin, "get_mouseY", []);
    e.cancel = true;
    e.propagate = false;
}

@sync function cqInput(e:Dynamic) {
    try {
        if (!cqLive || !cqLocal()) { cqDispose(); return; }
        var k = "" + e.kind;
        if (k == "EFocusLost") { cqShift = false; cqLeft = false; cqEscape = false; return; }
        if (k == "ERelease" && e.button == 0 && cqLeft) {
            cqLeft = false; cqClaim(e); return;
        }
        if ((k == "EKeyUp" || k == "EKeyDown") && e.keyCode == 27 && cqEscape) {
            if (k == "EKeyUp") cqEscape = false;
            cqClaim(e); return;
        }
        if ((k == "EKeyUp" || k == "EKeyDown") && (e.keyCode == 16 || e.keyCode == 160 || e.keyCode == 161)) {
            cqShift = k == "EKeyDown";
            if (cqShift && cqFirstKey) {
                cqFirstKey = false;
                cqMsg("K1 | Shift detected");
            }
            return;
        }
        if (k != "EPush" && !(k == "EKeyDown" && e.keyCode == 27)) return;
        var ui:Dynamic = cqGame.ui;
        if (ui.currentDialog != null || ui.escMenu != null || ui.lockSelect) return;
        if (cqCall(ui, "chatIsActive", []) || cqCall(ui, "consoleIsActive", [])) return;
        if (k == "EKeyDown") {
            if (cqRoutes.length > 0 && cqForget(cqSelection())) {
                cqEscape = true;
                cqClaim(e);
                cqMsg("Pending orders canceled.");
            }
            return;
        }
        if (e.button == 1) {
            // Always pass right-clicks through to the game unchanged.
            var manual = cqSelection();
            if (cqRoutes.length > 0) cqForget(manual);
            // Track manual returns without issuing another move order.
            var away = false;
            for (u in manual) { if (!cqHome(u.zone)) away = true; }
            if (away && !cqPanel(e)) {
                var pos:Dynamic = cqCall(cqGame, "getMousePicker", [(null:Dynamic), null]);
                if (pos != null) {
                    var z:Dynamic = cqCall(cqGame.world, "getZone", [(pos.x:Dynamic), pos.y, true, true, false]);
                    if (cqHome(z)) cqAppend(manual, z, pos.x, pos.y, null, true);
                }
            }
            if (cqShift || cqCall(cqKeys, "isDown", [(16:Dynamic)])) cqMsg("K2 | Use Shift + left-click to queue. Right-click issues a normal order.");
            return;
        }
        if (e.button != 0) return;
        if (!cqShift && !cqCall(cqKeys, "isDown", [(16:Dynamic)])) return;
        if (cqCall(cqKeys, "isDown", [(17:Dynamic)]) || cqCall(cqKeys, "isDown", [(18:Dynamic)])) return;
        if (cqPanel(e)) { cqRecord("I1 | Clicked a panel or the minimap."); return; }
        var squad = cqSelection();
        if (squad.length == 0) { cqMsg("U1 | Select one of your fighters."); return; }
        var hovered:Dynamic = ui.currentOver;
        var step = 0;
        var attack = hovered != null && cqCall(cqStd, "isOfType", [(hovered:Dynamic), cqBase]);
        if (attack) {
            if (!cqCall(cqStd, "isOfType", [(hovered:Dynamic), cqType]) || hovered.owner == (cqGame.state:Dynamic).me) {
                cqRecord("I2 | Friendly unit or building. Passing click through."); return;
            }
            for (u in squad) {
                if (!cqCanAttack(u, hovered)) { cqMsg("A2 | Cannot attack this target."); return; }
            }
            step = cqAppend(squad, hovered.zone, 0.0, 0.0, hovered, false);
        } else {
            var point:Dynamic = cqCall(cqGame, "getMousePicker", [(null:Dynamic), null]);
            if (point == null) { cqMsg("P1 | No ground under the cursor."); return; }
            var zone:Dynamic = cqCall(cqGame.world, "getZone", [(point.x:Dynamic), point.y, true, true, false]);
            if (zone == null) { cqMsg("P2 | Could not identify the zone."); return; }
            step = cqAppend(squad, zone, point.x, point.y, null, false);
        }
        cqLeft = true;
        cqClaim(e);
        if (step == 0) cqMsg("Queue full.");
        else cqMsg((attack ? "Attack " : "Waypoint ") + step + " | Units: " + squad.length);
    } catch (err:Dynamic) { cqMsg("Input disabled. Error " + err); cqDispose(); }
}

@sync function cqStart() {
    try {
        if (cqLive || !cqBootPending) return;
        cqBootPending = false;
        cqBootAttempts++;
        cqStep = "S1";
        if (!isHost()) { cqRecord("S1 | Multiplayer client."); return; }
        var data:Dynamic = state;
        cqGame = data.game;
        if (cqGame != null && cqGame.host != null) { cqMsg("S2 | Multiplayer session detected."); return; }
        cqStep = "S4";
        // The first game update may precede the local player, UI or window.
        if (cqGame == null || me() == null || cqGame.script == null || cqGame.ui == null ||
            cqGame.sevents == null || (cqGame.sevents:Dynamic).window == null) {
            if (cqBootAttempts < 12) {
                cqBootPending = true;
                if (cqBootAttempts == 1) cqRecord("S4 | Waiting for the game window and player.");
            } else cqMsg("S4 | Game window or player unavailable.");
            return;
        }
        cqStep = "S3";
        var interpreter:Dynamic = (cqGame.script:Dynamic).interp;
        var resolve:String->Dynamic = interpreter.resolveType;
        cqReflection = resolve("Reflect");
        cqKeys = cqCall(interpreter, "resolveType", [("hxd.Key":Dynamic)]);
        cqStd = cqCall(interpreter, "resolveType", [("Std":Dynamic)]);
        cqType = cqCall(interpreter, "resolveType", [("ent.Unit":Dynamic)]);
        cqBase = cqCall(interpreter, "resolveType", [("ent.BaseUnit":Dynamic)]);
        try { cqHUnit = cqCall(interpreter, "resolveType", [("HUnit":Dynamic)]); }
        catch (ignored:Dynamic) { cqHUnit = null; }
        var typeApi:Dynamic = cqCall(interpreter, "resolveType", [("Type":Dynamic)]);
        var eventKinds:Dynamic = cqCall(interpreter, "resolveType", [("hxd.EventKind":Dynamic)]);
        cqMotion = cqCall(typeApi, "createEnum", [(eventKinds:Dynamic), "EMove", []]);

        if (cqBase == null || cqMotion == null || cqType == null || cqKeys == null || cqStd == null) throw "Required types unavailable";
        cqStep = "S4";
        cqWin = (cqGame.sevents:Dynamic).window;
        if (cqWin == null || cqGame.ui == null) throw "Game window unavailable";
        cqLast = data.time;
        cqStep = "S5";
        cqCall(cqWin.eventTargets, "push", [(cqInput:Dynamic)]);
        cqLive = true;
        cqRecord("S6 | Controls registered.");
        cqMsg("Ready | Shift + left-click the ground or an enemy");
    } catch (err:Dynamic) { cqMsg(cqStep + " | Startup failed. Error " + err); cqDispose(); }
}

// Record loading before any access to the game's internal input objects.
function init() {
    if (cqLive) cqDispose();
    cqStatus = [];
    cqBootAttempts = 0;
    cqFirstKey = true;
    cqBootPending = true;
    cqMsg("S0 | Loaded");
}

// Northgard calls this public entry point even without a window event scheduler.
function regularUpdate(dt:Float) {
    if (cqBootPending) cqStart();
    if (cqLive) cqTick();
}
