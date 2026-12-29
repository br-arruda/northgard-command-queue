// Temporary single-player load test. Uses only public Northgard APIs.
var cqCheckSent = false;

function init() {
    state.scriptDesc = "CQ LOAD TEST | INIT OK";
    cqCheckSent = false;
}

function regularUpdate(dt:Float) {
    if (cqCheckSent) return;
    state.scriptDesc = "CQ LOAD TEST | UPDATE OK";
    if (state.time < 2.0 || me() == null) return;
    cqCheckSent = true;
    state.scriptDesc = "CQ LOAD TEST OK";
    me().genericNotify("CQ LOAD TEST OK");
}
