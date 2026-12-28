// CommandQueueSP 0.2 - experimento local para Northgard, cliente de 64 bits.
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
var cqShift:Bool = false;
var cqStatus:Array<String> = [];
var cqBase:Dynamic = null;
var cqReady:Bool = false;
var cqStep:String = "init";
var cqFirstKey:Bool = true;
var cqLast:Float = 0.0;

@sync function cqCall(obj:Dynamic, method:String, args:Dynamic):Dynamic {
    return cqReflection.callMethod(obj, cqReflection.field(obj, method), args);
}

// O painel do mod mostra os ultimos eventos, mesmo sem console de depuracao.
@sync function cqRecord(message:String) {
    cqStatus.push(message);
    if (cqStatus.length > 9) cqStatus.shift();
    try { state.scriptDesc = "Command Queue 0.2\n" + cqStatus.join("\n"); } catch (ignored:Dynamic) {}
    try { debug("[CQ 0.2] " + message); } catch (ignored:Dynamic) {}
}

@sync function cqMsg(message:String) {
    cqRecord(message);
    try { me().genericNotify("CQ 0.2 | " + message); } catch (ignored:Dynamic) {}
}

@sync function cqDispose() {
    cqLive = false;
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
        route = {unit:unit, active:null, rest:[], issued:0, waiting:false, sent:0.0, since:0.0, best:1000000000.0};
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
    if (!cqMine(u)) { cqMsg("U2 | Unidade indisponivel."); return false; }
    var job:Dynamic = u.job;
    var kind = "" + job.kind;
    if (kind == "Flee" || u.assignTo != null) {
        cqMsg("U3 | Rota cancelada. Fuga ou nova tarefa.");
        return false;
    }
    var dest:Dynamic = route.active;
    if (job.lock || kind == "Fight" || kind == "AttackBuilding") {
        if (!route.waiting) cqRecord("W1 | Aguardando " + kind);
        route.waiting = true;
        route.since = now;
        return true;
    }
    // goingTo pode continuar preenchido depois que a unidade parou.
    var idle = kind == "Stop" || kind == "Wait" || kind == "Orient" || kind == "Patrol";
    var moving = kind == "Moving" || (!idle && u.goingTo != null);
    if (dest == null && moving) {
        if (!route.waiting) cqRecord("W2 | Movimento anterior em curso.");
        route.waiting = true;
        return true;
    }
    route.waiting = false;
    if (dest != null) {
        var dx:Float = (u.x:Float) - (dest.x:Float);
        var dy:Float = (u.y:Float) - (dest.y:Float);
        var d2 = dx * dx + dy * dy;
        var reached = u.zone == dest.zone && (d2 <= 2.25 || (!moving && d2 <= 9.0 && now - route.sent >= 0.6));
        if (!reached) {
            if (d2 + 0.01 < route.best) { route.best = d2; route.since = now; }
            if (now - route.since > 45.0 || (!moving && now - route.since > 3.0)) {
                cqMsg("M2 | Travou no ponto " + route.issued + " (" + kind + ").");
                return false;
            }
            return true;
        }
        cqRecord("M1 | Chegou ao ponto " + route.issued);
        route.active = null;
    }
    var todo:Array<Dynamic> = route.rest;
    if (todo.length == 0) return false;

    var next:Dynamic = todo.shift();
    if (u.zone != next.zone && !cqCall(u.path, "canGoTo", [(next.zone:Dynamic), null, null])) {
        cqMsg("M3 | Zona inacessivel. Rota cancelada.");
        return false;
    }
    var position:Dynamic = {x:next.x, y:next.y};
    cqCall(u, "moveToZone", [(next.zone:Dynamic), true, position, null]);
    route.issued = route.issued + 1;
    cqRecord("M0 | Ordem " + route.issued + " enviada. Restam " + todo.length);
    route.active = next;
    route.sent = now;
    route.since = now;
    route.best = 1000000000.0;
    return true;
}

@sync function cqTick(dt:Float):Bool {
    try {
        if (!cqLive || !cqLocal()) { cqDispose(); return true; }
        var now:Float = (cqGame.state:Dynamic).time;
        if (!cqReady) {
            cqReady = true;
            cqMsg("Pronto | Shift + clique esquerdo no chao");
        }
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
    } catch (err:Dynamic) { cqRecord("I3 | Interface: " + err); blocked = true; }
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
                cqMsg("K1 | Shift detectado");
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
                cqMsg("Pendencias canceladas.");
            }
            return;
        }
        if (e.button == 1) {
            // Nunca bloquear, reenviar nem alterar o evento do botao direito.
            if (cqRoutes.length > 0) cqForget(cqSelection());
            if (cqShift || cqCall(cqKeys, "isDown", [(16:Dynamic)])) cqMsg("K2 | Use Shift + esquerdo. Direito da ordem normal.");
            return;
        }
        if (e.button != 0) return;
        if (!cqShift && !cqCall(cqKeys, "isDown", [(16:Dynamic)])) return;
        if (cqCall(cqKeys, "isDown", [(17:Dynamic)]) || cqCall(cqKeys, "isDown", [(18:Dynamic)])) return;
        if (cqPanel(e)) { cqRecord("I1 | Clique no painel ou minimapa."); return; }
        // currentOver pode ser decoracao. Somente entidades jogaveis ficam com o clique.
        if (ui.currentOver != null && cqCall(cqStd, "isOfType", [(ui.currentOver:Dynamic), cqBase])) {
            cqMsg("I2 | Clique no chao livre.");
            return;
        }
        var squad = cqSelection();
        if (squad.length == 0) { cqMsg("U1 | Selecione um guerreiro seu."); return; }
        var point:Dynamic = cqCall(cqGame, "getMousePicker", [(null:Dynamic), null]);
        if (point == null) { cqMsg("P1 | Sem terreno sob o cursor."); return; }
        var zone:Dynamic = cqCall(cqGame.world, "getZone", [(point.x:Dynamic), point.y, true, true, false]);
        if (zone == null) { cqMsg("P2 | Territorio nao identificado."); return; }

        var target:Dynamic = {zone:zone, x:point.x, y:point.y};
        var n = 0;
        for (fighter in squad) {
            if (cqAppend(fighter, target)) n++;
        }
        cqLeft = true;
        cqClaim(e);
        if (n == 0) cqMsg("Fila cheia.");
        else {
            var leg = 0;
            for (r in cqRoutes) {
                if (r.unit == squad[0]) {
                    var pending:Array<Dynamic> = r.rest;
                    leg = r.issued + pending.length;
                }
            }
            cqMsg("Ponto " + leg + " | Unidades: " + n);
        }
    } catch (err:Dynamic) { cqMsg("Entrada desativada: " + err); cqDispose(); }
}

@sync function cqStart() {
    try {
        if (cqLive) return;
        cqRecord("S0 | Iniciando");
        var data:Dynamic = state;
        cqGame = data.game;
        if (!isHost()) { cqRecord("S1 | Cliente de rede."); return; }
        if (cqGame.host != null) { cqMsg("S2 | Sessao de rede detectada."); return; }
        cqStep = "S3";
        var interpreter:Dynamic = (cqGame.script:Dynamic).interp;
        var resolve:String->Dynamic = interpreter.resolveType;
        cqReflection = resolve("Reflect");
        cqKeys = cqCall(interpreter, "resolveType", [("hxd.Key":Dynamic)]);
        cqStd = cqCall(interpreter, "resolveType", [("Std":Dynamic)]);
        cqType = cqCall(interpreter, "resolveType", [("ent.Unit":Dynamic)]);
        cqBase = cqCall(interpreter, "resolveType", [("ent.BaseUnit":Dynamic)]);
        var typeApi:Dynamic = cqCall(interpreter, "resolveType", [("Type":Dynamic)]);
        var eventKinds:Dynamic = cqCall(interpreter, "resolveType", [("hxd.EventKind":Dynamic)]);
        cqMotion = cqCall(typeApi, "createEnum", [(eventKinds:Dynamic), "EMove", []]);

        if (cqBase == null || cqMotion == null || cqType == null || cqKeys == null || cqStd == null) throw "Tipos indisponiveis";
        cqStep = "S4";
        cqWin = (cqGame.sevents:Dynamic).window;
        if (cqWin == null || cqGame.ui == null) throw "Janela indisponivel";
        cqLast = data.time;
        cqLive = true;
        cqCall(cqWin.eventTargets, "push", [(cqInput:Dynamic)]);
        cqStep = "S5";
        cqCall(cqGame.event, "waitUntil", [(cqTick:Dynamic)]);
        cqRecord("S6 | Controles registrados. Aguardando atualizacao.");
    } catch (err:Dynamic) { cqMsg(cqStep + " | Falha ao iniciar: " + err); cqDispose(); }
}

function init() { cqStart(); }
