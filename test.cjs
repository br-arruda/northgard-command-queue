// Run with Node 22+: node test.cjs
// Translate only the narrow Haxe subset used here to JS and run it against
// mocks. This does not run Northgard, HashLink or the Northgard interpreter.
const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict');
const src=fs.readFileSync(__dirname+'/CommandQueueSP/script.hx','utf8')
 .replace(/@sync /g,'').replace(/:\{field:Dynamic[^}]+\}/g,'')
 .replace(/:(String->Dynamic|Array<Dynamic>|Bool|Dynamic|Int|Float|String)\b(?!>)/g,'')
 .replaceAll(':Array<Dynamic>','').replaceAll(':Array<String>','')
 .replace(/for \((\w+) in (\w+)\)/g,'for (const $1 of $2)')
 .replaceAll('var ','let ');
const js=new vm.Script(src+'\nfunction routes(){return cqRoutes.length}');
let count=0;
function test(name,run){
 const messages=[],logs=[], listeners=[], keys=new Set([16]), me={genericNotify:t=>messages.push(t)}, a={}, b={}, c={};
 const win={eventTargets:listeners,removeEventTarget(f){listeners.splice(listeners.indexOf(f),1)},get_mouseX:()=>10,get_mouseY:()=>20};
 const ui={chatIsActive:()=>false,consoleIsActive:()=>false};
 const types={Reflect:{field:(o,k)=>o[k], callMethod:(o,f,a)=>f.apply(o,a)},
   'hxd.Key':{isDown:key=>keys.has(key)}, 'ent.Unit':'unit', 'ent.BaseUnit':'base', Std:{isOfType:(u,t)=>u.type===t||(t==='base'&&u.type==='unit')},
   'hxd.EventKind':{}, Type:{createEnum:(type,name)=>name}};
 const game={sevents:{window:win},script:{interp:{resolveType:k=>types[k]}},ui,
   event:{waitUntil:fn=>game.tick=fn},world:{getZone:()=>game.zone},s2d:{screenToViewport(){},getInteractive:()=>game.panel},
   getMousePicker:()=>game.point};
 const state=game.state={game,me,time:0};
 const ctx=vm.createContext({state,me:()=>me,debug:s=>logs.push(s),isHost:()=>!game.client});
 js.runInContext(ctx);
 function unit(){return {type:'unit',owner:me,zone:a,x:0,y:0,job:{kind:'Stop'},path:{canGoTo:z=>z!==game.block},
   isRemoved(){return !!this.dead},get_isFighter(){return !this.worker},canControl(){return true},orders:[],
   moveToZone(z,canAttack,p,t){this.orders.push([z,p.x]);this.job.kind='Moving'},
   arrive(z,x){this.x=x;this.zone=z;this.job.kind='Stop'}}}
 const u=unit(),v=unit();ui.currentSel=u;
 const event=e=>{listeners[0](e);return e};
 function click(z,x){game.zone=z;game.point={x,y:0};const e=event({kind:'EPush',button:0,relX:1,relY:2});const up=event({kind:'ERelease',button:0});assert.equal(e.cancel,up.cancel);return e.cancel;}
 function tick(n=0.2){state.time+=n;return game.tick(1)}
 const start=()=>ctx.init();
 const right=()=>{const e={kind:'EPush',button:1,relX:3,relY:2};assert.deepEqual(event({...e}),e)};
 const esc=()=>event({kind:'EKeyDown',keyCode:27}).cancel;
 run({game,ui,u,v,a,b,c,keys,ctx,click,tick,start,right,esc,event,listeners,logs,messages,state});
 assert(!logs.some(s=>/desativada|Falha|descartada/.test(s)),logs.join());count++;console.log('ok',name);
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
test('pause, duplicate init and dispose',({start,listeners,click,tick,u,b,game})=>{start();start();assert.equal(listeners.length,1);click(b,10);tick(0);assert(!u.orders.length);game.isDisposed=true;assert(tick());assert(!listeners.length)});
test('32 pending limit',({start,click,tick,u,b,logs})=>{start();for(let i=1;i<=33;i++)click(b,5*i);assert(logs.at(-1).includes('cheia'));tick();for(let i=1;i<=32;i++){u.arrive(b,5*i);tick()}assert.equal(u.orders.length,32)});
test('first update, Shift and progress report',({start,click,tick,messages,state,event,b,c,u})=>{
 start();assert(state.scriptDesc.includes('S6'));tick();assert(messages.at(-1).includes('Pronto'));
 event({kind:'EKeyDown',keyCode:16});assert(messages.at(-1).includes('K1'));click(b,21);click(c,35);
 assert(messages.at(-1).includes('Ponto 2'));tick();assert(state.scriptDesc.includes('M0 | Ordem 1'));u.arrive(b,21);tick();assert(state.scriptDesc.includes('M0 | Ordem 2'));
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
 assert(state.scriptDesc.includes('Ponto 13'));assert.equal(state.scriptDesc.split('\n').length,10)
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
console.log(count+' simulated tests passed');
