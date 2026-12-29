// Run with Node 22+: node test.cjs
// Translate only the narrow Haxe subset used here to JS and run it against
// mocks. This does not run Northgard, HashLink or the Northgard interpreter.
const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict');
const translate=path=>fs.readFileSync(__dirname+'/'+path,'utf8')
 .replace(/@sync /g,'').replace(/:\{field:Dynamic[^}]+\}/g,'')
 .replace(/:(String->Dynamic|Array<Dynamic>|Bool|Dynamic|Int|Float|String)\b(?!>)/g,'')
 .replaceAll(':Array<Dynamic>','').replaceAll(':Array<String>','')
 .replace(/for \((\w+) in (\w+)\)/g,'for (const $1 of $2)')
 .replaceAll('var ','let ');
const js=new vm.Script(translate('CommandQueueSP/script.hx')+'\nfunction routes(){return cqRoutes.length}');
let count=0;
function test(name,run){
 const messages=[],logs=[], listeners=[], keys=new Set([16]), me={genericNotify:t=>messages.push(t)}, a={}, b={}, c={};
 const win={eventTargets:listeners,removeEventTarget(f){listeners.splice(listeners.indexOf(f),1)},get_mouseX:()=>10,get_mouseY:()=>20};
 const ui={chatIsActive:()=>false,consoleIsActive:()=>false};
 const types={HUnit:{canAttack:(u,t)=>t.owner!==me&&!t.dead&&!t.friendly&&!u.noAttack},Reflect:{field:(o,k)=>o[k], callMethod:(o,f,a)=>f.apply(o,a)},
   'hxd.Key':{isDown:key=>keys.has(key)}, 'ent.Unit':'unit', 'ent.BaseUnit':'base', Std:{isOfType:(u,t)=>u.type===t||(t==='base'&&u.type==='unit')},
   'hxd.EventKind':{}, Type:{createEnum:(type,name)=>name}};
 const game={sevents:{window:win},script:{interp:{resolveType:k=>types[k]}},ui,
   world:{getZone:()=>game.zone},s2d:{screenToViewport(){},getInteractive:()=>game.panel},
   getMousePicker:()=>game.point};
 const state=game.state={game,me,time:0};
 const ctx=vm.createContext({state,me:()=>state.me,debug:s=>logs.push(s),isHost:()=>!game.client});
 js.runInContext(ctx);
 function unit(){return {type:'unit',owner:me,zone:a,hitLife:0,x:0,y:0,job:{kind:'Stop'},path:{canGoTo:z=>z!==game.block},
   isRemoved(){return !!this.dead},get_isFighter(){return !this.worker},canControl(){return true},orders:[],
   moveToZone(z,canAttack,p,t){this.orders.push([z,t||p.x]);this.job.kind=t?'Fight':'Moving'},
   arrive(z,x){this.x=x;this.zone=z;this.job.kind='Stop'}}}
 const u=unit(),v=unit();ui.currentSel=u;
 const event=e=>{listeners[0](e);return e};
 function click(z,x){game.zone=z;game.point={x,y:0};const e=event({kind:'EPush',button:0,relX:1,relY:2});const up=event({kind:'ERelease',button:0});assert.equal(e.cancel,up.cancel);return e.cancel;}
 function tick(n=0.5){state.time+=n;ctx.regularUpdate(n)}
 const start=()=>{ctx.init();ctx.regularUpdate(0.5)};
 const right=()=>{const e={kind:'EPush',button:1,relX:3,relY:2};assert.deepEqual(event({...e}),e)};
 const esc=()=>event({kind:'EKeyDown',keyCode:27}).cancel;
 run({game,ui,unit,u,v,a,b,c,keys,ctx,click,tick,start,right,esc,event,listeners,logs,messages,state});
 assert(!logs.some(s=>/disabled|Startup failed|discarded/.test(s)),logs.join());count++;console.log('ok',name);
}
test('FIFO, including same zone and deselection',({start,click,tick,u,a,b,c,ui,ctx})=>{
 start();assert(click(a,6));click(b,10);click(c,30);ui.currentSel=null;tick();tick();assert.deepEqual(u.orders,[[a,6]]);
 u.arrive(a,6);tick();u.arrive(b,10);tick();u.arrive(c,30);tick();assert.deepEqual(u.orders,[[a,6],[b,10],[c,30]]);assert.equal(ctx.routes(),0)
});
test('native move precedes queue',({start,click,tick,u,a,b})=>{start();u.job.kind='Moving';click(b,12);tick();assert(!u.orders.length);u.arrive(a,3);tick();assert.equal(u.orders.length,1)});
test('right passes unchanged, cancels only selected',({start,click,tick,u,v,a,b,ui,right})=>{
 start();ui.currentSel={group:[u,v,u]};click(a,6);click(b,12);tick();ui.currentSel=u;right();u.arrive(a,6);v.arrive(a,6);tick();assert.equal(u.orders.length,1);assert.equal(v.orders.length,2)
});
test('Esc discards pending only',({start,click,tick,u,a,b,esc,event})=>{
 start();assert(!esc());click(a,6);click(b,12);tick();assert(esc());assert(event({kind:'EKeyUp',keyCode:27}).cancel);assert.equal(u.job.kind,'Moving');u.arrive(a,6);tick();assert.equal(u.orders.length,1);assert(!esc())
});
test('no shift, HUD, chat, entities, workers, other owners',({start,click,keys,game,ui,u,a,ctx})=>{
 start();keys.clear();assert(!click(a,4));keys.add(16);game.panel={};assert(!click(a,4));game.panel=null;ui.chatIsActive=()=>true;assert(!click(a,4));ui.chatIsActive=()=>false;ui.currentOver=u;assert(!click(a,4));ui.currentOver=null;u.worker=true;assert(!click(a,4));u.worker=false;u.owner={};assert(!click(a,4));assert.equal(ctx.routes(),0)
});
test('removed unit and blocked zone',({start,click,tick,u,v,game,ui,b,ctx})=>{start();ui.currentSel={group:[u,v]};click(b,10);game.block=b;u.dead=true;tick();assert.equal(ctx.routes(),0);assert(!u.orders.length&&!v.orders.length)});
test('combat waits, retreat releases',({start,click,tick,u,b,ctx})=>{start();click(b,10);u.job.kind='Fight';tick();assert(!u.orders.length);u.job.kind='Flee';tick();assert.equal(ctx.routes(),0)});
test('stalled unit',({start,click,tick,u,b,c,ctx})=>{start();click(b,10);click(c,20);tick();tick();tick(46);assert.equal(u.orders.length,1);assert.equal(ctx.routes(),0)});
test('network host disabled',({game,start,listeners})=>{game.host={};start();assert(!listeners.length)});
test('network client disabled',({game,start,listeners})=>{game.client=true;start();assert(!listeners.length)});
test('pause, duplicate init and dispose',({start,listeners,click,tick,u,b,game})=>{start();start();assert.equal(listeners.length,1);click(b,10);tick(0);assert(!u.orders.length);game.isDisposed=true;tick();assert(!listeners.length)});
test('32 pending limit',({start,click,tick,u,b,logs})=>{start();for(let i=1;i<=33;i++)click(b,5*i);assert(logs.at(-1).includes('Queue full'));tick();for(let i=1;i<=32;i++){u.arrive(b,5*i);tick()}assert.equal(u.orders.length,32)});
test('first update, Shift and progress report',({start,click,tick,messages,state,event,b,c,u})=>{
 start();assert(state.scriptDesc.includes('S6'));tick();assert(messages.at(-1).includes('Ready'));
 event({kind:'EKeyDown',keyCode:16});assert(messages.at(-1).includes('K1'));click(b,21);click(c,35);
 assert(messages.at(-1).includes('Waypoint 2'));tick();assert(state.scriptDesc.includes('M0 | Order 1'));u.arrive(b,21);tick();assert(state.scriptDesc.includes('M0 | Order 2'));
});
test('left and right Shift events work without polling',({start,keys,event,click,b})=>{
 start();keys.clear();for (const keyCode of [16,160,161]) { event({kind:'EKeyDown',keyCode});assert(click(b,10));event({kind:'EKeyUp',keyCode});assert(!click(b,10)) }
});
test('focus loss clears held Shift',({start,keys,event,click,b})=>{
 start();keys.clear();event({kind:'EKeyDown',keyCode:16});event({kind:'EFocusLost'});assert(!click(b,6));
});
test('stale goingTo while waiting, decoration under cursor',({start,click,tick,ui,u,a})=>{
 start();u.goingTo={};u.job.kind='Wait';ui.currentOver={type:'tree'};assert(click(a,10));tick();assert.deepEqual(u.orders,[[a,10]]);
});
test('unknown job without a destination',({start,click,tick,u,a})=>{
 start();u.job.kind='Idle';click(a,5);tick();assert.equal(u.orders.length,1)
});
test('diagnostic events are bounded, visible even if notification fails',({start,tick,click,me,state,b})=>{
 state.me.genericNotify=()=>{throw Error('no notification widget')};start();tick();for(let i=1;i<=13;i++)click(b,5*i);
 assert(state.scriptDesc.includes('Waypoint 13'));assert.equal(state.scriptDesc.split('\n').length,10)
});
test('right button reports K2 without swallowing click',({start,messages,right})=>{
 start();right();assert(messages.at(-1).includes('K2'))
});
test('queue resumes near waypoint if exact point blocked',({start,tick,click,u,a,b})=>{
 start();click(a,11);click(b,20);tick();u.arrive(a,9);tick(1);assert.equal(u.orders.length,2)
});
test('unsupported selection reports U1',({start,u,messages,click,a})=>{
 start();u.worker=true;assert(!click(a,15));assert(messages.at(-1).includes('U1'))
});
test('normal native movement still waits',({start,click,tick,u,a,b})=>{
 start();u.job.kind='Moving';u.goingTo={};click(b,7);tick();assert(!u.orders.length);u.arrive(a,2);tick();assert.equal(u.orders.length,1)
});
// Group tests start outside our territory in a. We own b. Zone c is another destination.
function pair(t) {
 const {ui,u,v,b,state,start}=t;
 b.owner=state.me;
 ui.currentSel={group:[u,v]};
 start();
}
function enemy(t) {
 const target=t.unit();target.owner={};target.zone=t.c;
 return target;
}
function attack(t,target) {
 t.ui.currentOver=target;
 const claimed=t.click(target.zone,40);
 t.ui.currentOver=null;return claimed;
}
test('no one advances while a survivor is hurt, including after deselection',t=>{
 pair(t);const {ui,u,v,b,c,click,tick,messages}=t;u.hitLife=2;v.hitLife=1;
 click(b,10);click(c,20);ui.currentSel=null;tick();u.arrive(b,10);u.hitLife=0;tick();
 v.arrive(b,10);tick();tick(120);assert.equal(u.orders.length,1);assert.equal(v.orders.length,1);
 assert.equal(messages.filter(m=>m.includes('H1')).length,1);
 v.hitLife=0;tick();assert.deepEqual(u.orders,[[b,10],[c,20]]);assert.deepEqual(v.orders,u.orders);
 assert.equal(messages.filter(m=>m.includes('H2')).length,1)
});
test('healing is rechecked for ALL each tick',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;click(b,10);click(c,25);tick();
 u.arrive(b,10);v.arrive(b,10);v.hitLife=2;tick();
 u.hitLife=0.001;v.hitLife=0;tick();assert.equal(v.orders.length,1);
 u.hitLife=0;tick();assert.equal(v.orders.length,2);assert.equal(u.orders.length,2)
});
test('wounded units can walk within home territory',t=>{
 pair(t);const {u,v,b,c,click,tick,state}=t;u.zone=b;v.zone=b;v.hitLife=1;c.owner=state.me;
 click(b,10);click(c,30);tick();u.arrive(b,10);v.arrive(b,10);tick();assert.equal(v.orders.length,2)
});
test('healthy unit waits for the last arrival even far from home',t=>{
 pair(t);const {u,v,a,c,click,tick}=t;click(a,10);click(c,20);tick();v.hitLife=1;u.arrive(a,10);tick();
 assert.equal(u.orders.length,1);v.arrive(a,10);tick();assert.equal(v.orders.length,2);assert.equal(u.orders.length,2)
});
test('mixed selection requires healing even for member already inside',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;v.zone=b;v.hitLife=1;click(b,10);click(c,20);tick();
 u.arrive(b,10);v.arrive(b,10);tick();assert.equal(u.orders.length,1);v.hitLife=0;tick();assert.equal(u.orders.length,2)
});
test('one surviving fighter is enough, dead unit is removed',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;click(b,10);click(c,20);tick();u.arrive(b,10);
 v.hitLife=1;v.arrive(b,10);tick();v.dead=true;tick();assert.equal(u.orders.length,2);assert.equal(v.orders.length,1)
});
test('another group advances in parallel during a long recovery',t=>{
 pair(t);const {u,v,b,c,click,tick,ui,unit}=t;click(b,10);click(c,20);tick();u.arrive(b,10);v.arrive(b,10);
 u.hitLife=1;const w=unit();ui.currentSel=w;click(c,35);tick();assert.equal(w.orders.length,1);assert.equal(v.orders.length,1)
});
test('manual return is not replayed, next queued order waits',t=>{
 pair(t);const {u,v,b,c,game,right,click,tick}=t;
 game.zone=b;game.point={x:10,y:0};right();u.job.kind=v.job.kind='Moving';click(c,35);tick();
 v.hitLife=1;v.arrive(b,10);u.arrive(b,10);tick();assert.equal(u.orders.length,0);
 v.hitLife=0;tick();assert.deepEqual(u.orders,[[c,35]]);assert.deepEqual(v.orders,u.orders)
});
test('the next command can be added after arrival during healing',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;click(b,10);tick();v.hitLife=1;
 u.arrive(b,10);v.arrive(b,10);tick();click(c,35);tick();assert.equal(u.orders.length,1);v.hitLife=0;tick();assert.equal(u.orders.length,2)
});
test('attack starts together after healing and waits for target removal',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;const foe=enemy(t);click(b,10);assert(attack(t,foe));click(c,60);tick();
 u.hitLife=4;u.arrive(b,10);v.arrive(b,10);tick();assert.equal(v.orders.length,1);
 u.hitLife=0;tick();assert.deepEqual(u.orders[1],[c,foe]);assert.deepEqual(v.orders[1],[c,foe]);
 tick();assert.equal(v.orders.length,2);foe.dead=true;u.arrive(c,40);v.arrive(c,40);tick();assert.equal(v.orders.length,3);assert.equal(u.orders.length,3)
});
test('target lost during healing is skipped by both',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;const foe=enemy(t);click(b,10);attack(t,foe);click(c,60);tick();
 u.hitLife=4;u.arrive(b,10);v.arrive(b,10);tick();foe.dead=true;u.hitLife=0;tick();
 assert.deepEqual(u.orders,[[b,10],[c,60]]);assert.deepEqual(v.orders,u.orders)
});
test('one blocked member prevents split departure',t=>{
 pair(t);const {u,v,b,c,click,tick,ctx}=t;v.path.canGoTo=()=>false;click(b,10);click(c,20);tick();
 assert.equal(u.orders.length,0);assert.equal(v.orders.length,0);assert.equal(ctx.routes(),0)
});
test('complete healing required with alternate life getters',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;delete v.hitLife;v.life=6;v.maxLife=7;
 click(b,10);click(c,20);tick();u.arrive(b,10);v.arrive(b,10);tick();assert.equal(u.orders.length,1);v.life=7;tick();assert.equal(u.orders.length,2)
});
test('Esc prevents automatic restart after recovery',t=>{
 pair(t);const {u,v,b,c,click,tick,esc}=t;v.hitLife=1;click(b,10);click(c,20);tick();
 u.arrive(b,10);v.arrive(b,10);tick();assert(esc());v.hitLife=0;tick();assert.equal(u.orders.length,1);assert.equal(v.orders.length,1)
});
test('territory lost during recovery cancels queued departure',t=>{
 pair(t);const {u,v,b,c,click,tick,ctx}=t;u.hitLife=1;click(b,10);click(c,20);tick();
 u.arrive(b,10);v.arrive(b,10);tick();b.owner=null;tick();assert.equal(ctx.routes(),0);assert.equal(v.orders.length,1)
});
test('temporarily uncontrollable member keeps group together',t=>{
 pair(t);const {u,v,b,c,click,tick}=t;click(b,10);click(c,20);tick();v.canControl=()=>false;
 u.arrive(b,10);v.arrive(b,10);tick();assert.equal(u.orders.length,1);v.canControl=()=>true;tick();assert.equal(u.orders.length,2)
});
test('a retreat while engaged can start immediately when unlocked',t=>{
 pair(t);const {u,v,b,click,tick}=t;u.job.kind='Fight';click(b,10);tick();assert.equal(u.orders.length,1);assert.equal(v.orders.length,1)
});
test('no partial queue if just one member is at capacity',t=>{
 pair(t);const {ui,u,v,b,click,tick}=t;ui.currentSel=u;for(let i=1;i<=32;i++)click(b,5*i);
 ui.currentSel={group:[u,v]};click(b,400);tick();assert.equal(u.orders.length,1);assert.equal(v.orders.length,0)
});
test('init reports load before attaching controls',({ctx,messages,state,listeners,tick})=>{
 ctx.init();assert.equal(messages[0],'CQ 0.3.1 | S0 | Loaded');
 assert(state.scriptDesc.includes('S0'));assert.equal(listeners.length,0);
 tick();assert.equal(listeners.length,1);assert(messages.at(-1).includes('Ready'));
});
test('delayed game window recovers with exactly one listener',({ctx,game,listeners,tick,messages})=>{
 const events=game.sevents;game.sevents=null;ctx.init();tick();tick();
 assert.equal(listeners.length,0);game.sevents=events;tick();tick();
 assert.equal(listeners.length,1);assert.equal(messages.filter(m=>m.includes('Ready')).length,1);
});
test('missing player at init leaves a panel trace and recovers',({state,ctx,tick,listeners,messages})=>{
 const player=state.me;state.me=null;ctx.init();tick();
 assert(state.scriptDesc.includes('N1'));assert.equal(listeners.length,0);
 state.me=player;tick();assert.equal(listeners.length,1);assert(messages.at(-1).includes('Ready'));
});
test('missing UI times out without misleading Ready or duplicate errors',({ctx,game,tick,listeners,messages})=>{
 game.ui=null;ctx.init();for(let i=0;i<24;i++)tick();
 assert.equal(listeners.length,0);assert(!messages.some(m=>m.includes('Ready')));
 assert.equal(messages.filter(m=>m.includes('S4')).length,1);
});
test('public update drives queued orders without a private scheduler',({game,ctx,tick,click,u,a,b})=>{
 assert(!game.event);ctx.init();tick();click(a,10);click(b,20);tick();
 u.arrive(a,10);tick();assert.deepEqual(u.orders,[[a,10],[b,20]]);
});
test('standalone load check uses public APIs only and reports once',()=>{
 const state={time:0}, notices=[];
 const ctx=vm.createContext({state,me:()=>({genericNotify:t=>notices.push(t)})});
 new vm.Script(translate('diagnostics/script.hx')).runInContext(ctx);
 ctx.init();assert.equal(state.scriptDesc,'CQ LOAD TEST | INIT OK');
 ctx.regularUpdate(0.5);assert.equal(state.scriptDesc,'CQ LOAD TEST | UPDATE OK');
 state.time=2;ctx.regularUpdate(0.5);ctx.regularUpdate(0.5);
 assert.deepEqual(notices,['CQ LOAD TEST OK']);assert.equal(state.scriptDesc,'CQ LOAD TEST OK');
});
console.log(count+' simulated tests passed');
