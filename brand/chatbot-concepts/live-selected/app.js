'use strict';
const $ = (s) => document.querySelector(s);
const $$ = (s) => [...document.querySelectorAll(s)];
const skins = {
  fish: {name:'In4Up đuôi cá', file:'mascot_in4up_fish_body.webp'},
  lotus: {name:'Sen ngọc–nước · bản dung hợp không thân lá', file:'mascot_lotus_boy_origin.webp'},
  sara: {name:'Sara Bồ Đề · bust hoàn chỉnh', file:'mascot_sara_bodhi_girl.webp'},
  mitta: {name:'Mitta Bồ Đề · bust hoàn chỉnh', file:'mascot_bodhi_boy_headset.webp'},
};
const state = {skin:'fish',scene:'portrait',tone:'dark',corner:'bottomRight',size:300,reduce:false,focus:false,hidden:false,selection:false,cycle:0};
const systemMotion = matchMedia('(prefers-reduced-motion: reduce)');
let pulse = null, nextTimer = null, clockTimer = null, due = 0;
const stage=$('#stage'),dock=$('#dock'),tail=$('#tail');
function angleAt(t) { return t<=0||t>=1 ? 0 : .06*Math.sin(t*Math.PI*4)*Math.sin(t*Math.PI)**2; }
function isObscured() {return state.focus||state.hidden||(state.scene!=='portrait'&&state.selection);}
function eligible() {return state.skin==='fish'&&!state.reduce&&!systemMotion.matches&&!isObscured()&&!document.hidden;}
function cancelMotion() {
  clearTimeout(nextTimer);clearTimeout(clockTimer);nextTimer=clockTimer=null;
  if(pulse) {pulse.cancel();pulse=null;}
}
function motionLabel() {
  if(isObscured()) return 'Linh vật đang nhường chỗ';
  if(state.skin!=='fish') return 'Ảnh chân dung tĩnh · Alpha thật';
  if(systemMotion.matches||state.reduce) return 'Giảm chuyển động · Đuôi đứng yên';
  if(document.hidden) return 'Tạm dừng khi rời trang';
  return `Đang nghỉ · Nhịp kế tiếp sau ${Math.max(0,Math.ceil((due-Date.now())/1000))} giây`;
}
function clock() {
  $('#motion-status').textContent=motionLabel();
  if(eligible()&&!pulse) clockTimer=setTimeout(clock,1000);
}
function schedule() {
  if(!eligible()) {$('#motion-status').textContent=motionLabel();return;}
  const delay=(14+(state.cycle*7)%9)*1000;
  due=Date.now()+delay;
  nextTimer=setTimeout(()=>swish(false),delay);
  clock();
}
function swish(manual=true) {
  if(!eligible())return;
  cancelMotion();
  const frames=Array.from({length:65},(_,i)=>({transform:`rotate(${angleAt(i/64)}rad)`,offset:i/64}));
  pulse=tail.animate(frames,{duration:1100,easing:'linear',iterations:1});
  $('#motion-status').textContent=manual?'Nhịp xem thử · 1,1 giây':'Hai nhịp nhẹ · Chỉ phần đuôi chuyển động';
  pulse.onfinish=()=>{pulse=null;state.cycle++;schedule();};
}
function syncMotion(){cancelMotion();schedule();}
function pressed(selector,key,value){$$(selector).forEach(b=>{const yes=b.dataset[key]===value;b.classList.toggle('active',yes);b.setAttribute('aria-pressed',String(yes));});}
function render(){
  stage.dataset.scene=state.scene;stage.dataset.tone=state.tone;dock.dataset.corner=state.corner;
  const actual=Math.min(state.size,state.scene==='portrait'?Math.max(96,stage.clientWidth-36):160);
  $('#character').style.setProperty('--character-size',actual+'px');
  $('#size-label').textContent=`${actual} × ${actual}`;
  $('#scale-output').textContent=`${state.size} px${state.scene!=='portrait'&&state.size>160?' · đọc: 160':''}`;
  $('#reader').hidden=state.scene==='portrait';$('#corner-settings').hidden=state.scene==='portrait';
  $('#reader-title').textContent=state.scene==='web'?'Bài đọc mẫu / Góc học tập':'Một khoảng lặng để học';
  $('#page-count').textContent=state.scene==='web'?'TRANG WEB MẪU':'01 / 12';
  $('#stage-tag').textContent=state.tone==='grid'?'KIỂM TRA ALPHA · NỀN Ô CARO DO PREVIEW VẼ':'CHÂN DUNG TÁCH NỀN';
  $('#portrait').src='/assets/'+skins[state.skin].file;$('#portrait').alt=skins[state.skin].name;
  tail.hidden=state.skin!=='fish';
  dock.hidden=isObscured();$('#empty').hidden=!isObscured();
  $('#empty-reason').textContent=state.focus?'Chế độ tập trung: nhường trọn không gian đọc.':state.selection?'Bạn đang chọn chữ. Bỏ vùng chọn để hiện lại.':'Bạn đã ẩn linh vật trong phiên xem này.';
  $('#restore').textContent=state.selection&&!state.focus?'Bỏ vùng chọn':'Hiện lại Sara';
  pressed('.tabs button','scene',state.scene);
  pressed('.tones button','tone',state.tone);pressed('.corners button','corner',state.corner);
  $$('.choice').forEach(b=>{const yes=b.dataset.skin===state.skin;b.classList.toggle('selected',yes);b.setAttribute('aria-pressed',String(yes));});
  const fish=state.skin==='fish';
  $('#motion-title').textContent=fish?'Một chiếc đuôi biết nghỉ.':'Yên tĩnh cũng là đồng hành.';
  $('#motion-copy').textContent=fish?'Hai nhịp rất nhẹ trong 1,1 giây. Sau đó nghỉ 14–22 giây, không lặp liên tục.':'Mẫu này không có đuôi. Chọn In4Up để thử chuyển động; preview giữ các chân dung khác đứng yên.';
  $('#wiggle').disabled=$('#hud-wave').disabled=!eligible();
  $('#wiggle').title=fish?'Thử đúng một nhịp đuôi':'Chọn In4Up để xem đuôi cá';
  $('#reduce').checked=state.reduce||systemMotion.matches;$('#reduce').disabled=systemMotion.matches;
  $('#focus').checked=state.focus;$('#system-note').hidden=!systemMotion.matches;
}
// Deliberately limit selectors to controls; the stage also carries scene metadata.
function setScene(scene){state.scene=scene;state.selection=false;getSelection()?.removeAllRanges();render();syncMotion();}
$$('.tabs button').forEach(b=>b.addEventListener('click',()=>setScene(b.dataset.scene)));
$$('.choice').forEach(b=>b.addEventListener('click',()=>{state.skin=b.dataset.skin;state.cycle=0;render();syncMotion();}));
$$('.tones button').forEach(b=>b.addEventListener('click',()=>{state.tone=b.dataset.tone;render();}));
$$('.corners button').forEach(b=>b.addEventListener('click',()=>{state.corner=b.dataset.corner;render();}));
$('#scale').addEventListener('input',e=>{state.size=Number(e.target.value);render();});
$('#wiggle').addEventListener('click',()=>swish(true));$('#hud-wave').addEventListener('click',()=>swish(true));
$('#hud-expand').addEventListener('click',()=>{state.size=state.scene==='portrait'?(state.size>=280?160:320):(state.size>=140?96:160);$('#scale').value=state.size;render();});
$('#hud-hide').addEventListener('click',()=>{state.hidden=true;render();syncMotion();});
$('#restore').addEventListener('click',()=>{state.hidden=state.focus=state.selection=false;getSelection()?.removeAllRanges();render();syncMotion();});
$('#reduce').addEventListener('change',e=>{state.reduce=e.target.checked;render();syncMotion();});
$('#focus').addEventListener('change',e=>{state.focus=e.target.checked;render();syncMotion();});
systemMotion.addEventListener('change',()=>{render();syncMotion();});
document.addEventListener('visibilitychange',()=>{render();syncMotion();});
document.addEventListener('selectionchange',()=>{
  if(state.scene==='portrait')return;
  const selection=getSelection();const selected=Boolean(selection?.toString().trim()&&$('#reader').contains(selection.anchorNode));
  if(state.selection!==selected){state.selection=selected;render();syncMotion();}
});
window.addEventListener('resize',render);
let drag=null;
$('#character').addEventListener('pointerdown',e=>{
  if(state.scene==='portrait'||e.button!==0)return;
  drag={x:e.clientX,y:e.clientY};$('#character').setPointerCapture(e.pointerId);
});
$('#character').addEventListener('pointermove',e=>{
  if(!drag)return;
  dock.style.translate=`${e.clientX-drag.x}px ${e.clientY-drag.y}px`;
});
function endDrag(e){
  if(!drag)return;
  const bounds=stage.getBoundingClientRect();
  if(Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>8){
    state.corner=(e.clientY<bounds.top+bounds.height/2?'top':'bottom')+(e.clientX<bounds.left+bounds.width/2?'Left':'Right');
  }
  drag=null;dock.style.translate='';render();
}
$('#character').addEventListener('pointerup',endDrag);
$('#character').addEventListener('pointercancel',()=>{drag=null;dock.style.translate='';});
render();syncMotion();
