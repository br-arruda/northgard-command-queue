// CommandQueueSP 0.1 - experimento local para Northgard, cliente de 64 bits.
// Adaptador inspirado nos pontos de integracao vistos em Attack Move Controls
// 0.2.0-mp1 (강두, Workshop 3815230101). Fila independente por combatente.
// Usa membros internos sujeitos a mudanca. Sem RPC, arquivos ou dados externos.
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
var cqLast:Float = 0.0;

@sync function cqCall(obj:Dynamic, method:String, args:Dynamic):Dynamic {
    return cqReflection.callMethod(obj, cqReflection.field(obj, method), args);
}

@sync function cqMsg(message:String) {
    try { debug("[CQ] " + message); } catch (ignored:Dynamic) {}
}

@sync function cqDispose() {
    cqLive = false;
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
    return cqCall(unit, "get_isFighter", []) && cqCall(unit, "canControl", [(null:Dynamic)]);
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

// Esquece apenas as etapas do mod. O movimento ja entregue ao jogo continua.
@sync function cqForget(picked:Array<Dynamic>):Bool {
    var keep:Array<Dynamic> = [];
    var changed = false;
    for (route in cqRoutes) {
        if (picked.indexOf(route.unit) < 0) keep.push(route);
        else {
            var rest:Array<Dynamic> = route.rest;
            if (rest.length > 0) changed = true;
        }
    }
    cqRoutes = keep;
    return changed;
}

@sync function cqAppend(unit:Dynamic, dest:Dynamic):Bool {
    var route:Dynamic = null;
    for (entry in cqRoutes) {
        if (entry.unit == unit) route = entry;
    }
    if (route == null) {
        route = {unit:unit, active:null, rest:[], sent:0.0, since:0.0, best:1.0e20};
        cqRoutes.push(route);
    }
    var todo:Array<Dynamic> = route.rest;
    if (todo.length >= 32) return false;
    todo.push(dest);
    return true;
}

// Retorna true enquanto esta rota ainda precisa de acompanhamento.
@sync function cqAdvance(route:Dynamic, now:Float):Bool {
    var u:Dynamic = route.unit;
    if (!cqMine(u) || u.assignTo != null) return false;
    var job:Dynamic = u.job;
    var kind = "" + job.kind;
    if (kind == "Flee") return false;
    if (job.lock || kind == "Fight" || kind == "AttackBuilding") {
        route.since = now;
        return true;
    }
    var moving = kind == "Moving" || u.goingTo != null;
    var idle = kind == "Stop" || kind == "Wait" || kind == "Orient" || kind == "Patrol";
    if (!moving && !idle) return false;
    var dest:Dynamic = route.active;
    if (dest != null) {
        var dx:Float = (u.x:Float) - (dest.x:Float);
        var dy:Float = (u.y:Float) - (dest.y:Float);
        var d2 = dx * dx + dy * dy;
        if (u.zone != dest.zone || d2 > 2.25) {
            if (d2 + 0.01 < route.best) { route.best = d2; route.since = now; }
            if (now - route.since > 45.0 || (!moving && now - route.sent > 2.0)) {
                cqMsg("Rota interrompida antes do destino.");
                return false;
            }
            return true;
        }
        route.active = null;
    } else if (moving) {
        // Primeiro ponto anexado durante uma ordem nativa. Espere a unidade parar.
        return true;
    }
    var todo:Array<Dynamic> = route.rest;
    if (todo.length == 0) return false;
    var next:Dynamic = todo.shift();
    if (!cqCall(u.path, "canGoTo", [(next.zone:Dynamic), null, null])) {
        cqMsg("Zona inacessivel. Rota cancelada.");
        return false;
    }
    var position:Dynamic = {x:next.x, y:next.y};
    cqCall(u, "moveToZone", [(next.zone:Dynamic), true, position, null]);
    route.active = next;
    route.sent = now;
    route.since = now;
    route.best = 1.0e20;
    return true;
}

@sync function cqTick(dt:Float):Bool {
    try {
        if (!cqLive || !cqLocal()) { cqDispose(); return true; }
        var now:Float = (cqGame.state:Dynamic).time;
        if (now < cqLast) { cqRoutes = []; cqLast = now; }
        if (now - cqLast < 0.1 || cqRoutes.length == 0) return false;
        cqLast = now;
        var remaining:Array<Dynamic> = [];
        for (r in cqRoutes) {
            try { if (cqAdvance(r, now)) remaining.push(r); }
            catch (err:Dynamic) { cqMsg("Rota descartada: " + err); }
        }
        cqRoutes = remaining;
        return false;
    } catch (err:Dynamic) { cqMsg("Atualizacao desativada: " + err); cqDispose(); return true; }
}

@sync function cqPanel(e:Dynamic):Bool {
    var x:Float = e.relX;
    var y:Float = e.relY;
    var blocked = true;
    try {
        cqCall(cqGame.s2d, "screenToViewport", [(e:Dynamic)]);
        blocked = cqCall(cqGame.s2d, "getInteractive", [(e.relX:Dynamic), e.relY]) != null;
    } catch (ignored:Dynamic) { blocked = true; }
    e.relX = x;
    e.relY = y;
    return blocked;
}

// Somente o clique esquerdo de rota e o Esc que cancela pendencias chegam aqui.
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
        if (k == "EFocusLost") { cqLeft = false; cqEscape = false; return; }
        if (k == "ERelease" && e.button == 0 && cqLeft) {
            cqLeft = false; cqClaim(e); return;
        }
        if ((k == "EKeyUp" || k == "EKeyDown") && e.keyCode == 27 && cqEscape) {
            if (k == "EKeyUp") cqEscape = false;
            cqClaim(e); return;
        }
        if (k != "EPush" && !(k == "EKeyDown" && e.keyCode == 27)) return;
        var ui:Dynamic = cqGame.ui;
        if (ui.currentDialog != null || ui.escMenu != null || ui.lockSelect) return;
        if (cqCall(ui, "chatIsActive", []) || cqCall(ui, "consoleIsActive", [])) return;
        if (k == "EKeyDown") {
            if (cqRoutes.length > 0 && cqForget(cqSelection())) {
                cqEscape = true;
                cqClaim(e);
                cqMsg("Pendencias canceladas.");
            }
            return;
        }
        if (e.button == 1) {
            // Nunca bloquear, reenviar nem alterar o evento do botao direito.
            if (cqRoutes.length > 0) cqForget(cqSelection());
            return;
        }
        if (e.button != 0 || !cqCall(cqKeys, "isDown", [(16:Dynamic)])) return;
        if (cqCall(cqKeys, "isDown", [(17:Dynamic)]) || cqCall(cqKeys, "isDown", [(18:Dynamic)])) return;
        if (cqPanel(e) || ui.currentOver != null) return;
        var squad = cqSelection();
        if (squad.length == 0) return;
        var point:Dynamic = cqCall(cqGame, "getMousePicker", [(null:Dynamic), null]);
        if (point == null) return;
        var zone:Dynamic = cqCall(cqGame.world, "getZone", [(point.x:Dynamic), point.y, true, true, false]);
        if (zone == null) return;
        var target:Dynamic = {zone:zone, x:point.x, y:point.y};
        var n = 0;
        for (fighter in squad) {
            if (cqAppend(fighter, target)) n++;
        }
        cqLeft = true;
        cqClaim(e);
        if (n == 0) cqMsg("Fila cheia.");
        else cqMsg("Ponto adicionado. Unidades: " + n);
    } catch (err:Dynamic) { cqMsg("Entrada desativada: " + err); cqDispose(); }
}

@sync function cqStart() {
    try {
        if (cqLive) return;
        var data:Dynamic = state;
        cqGame = data.game;
        if (!cqLocal()) { cqMsg("Apenas partida local."); return; }
        var interpreter:Dynamic = (cqGame.script:Dynamic).interp;
        var resolve:String->Dynamic = interpreter.resolveType;
        cqReflection = resolve("Reflect");
        cqKeys = resolve("hxd.Key");
        cqStd = resolve("Std");
        cqType = resolve("ent.Unit");
        cqMotion = cqCall(resolve("Type"), "createEnum", [(resolve("hxd.EventKind"):Dynamic), "EMove", []]);
        if (cqMotion == null || cqType == null || cqKeys == null || cqStd == null) throw "Tipos indisponiveis";
        cqWin = (cqGame.sevents:Dynamic).window;
        if (cqWin == null || cqGame.ui == null) throw "Janela indisponivel";
        cqLast = data.time;
        cqLive = true;
        cqCall(cqWin.eventTargets, "push", [(cqInput:Dynamic)]);
        cqCall(cqGame.event, "waitUntil", [(cqTick:Dynamic)]);
        cqMsg("0.1 pronto. Shift + clique esquerdo no terreno.");
    } catch (err:Dynamic) { cqMsg("Falha ao iniciar: " + err); cqDispose(); }
}

function init() { cqStart(); }
