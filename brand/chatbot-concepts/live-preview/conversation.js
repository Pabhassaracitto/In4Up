'use strict';
const people = [
  {id:'m15',name:'Minh Anh',role:'Gia sư phát âm'},
  {id:'m23',name:'Bảo Châu',role:'Gia sư IPA'},
  {id:'s03',name:'Sara',role:'Bạn học Bồ Đề'},
  {id:'s06',name:'Mitta',role:'Bạn học Bồ Đề'},
  {id:'m16',name:'Bảo Nam',role:'Quản gia học tập'},
  {id:'m17',name:'Minh Triết',role:'Người đọc trầm ấm'},
  {id:'m18',name:'Linh Đan',role:'Hướng dẫn giao tiếp'},
  {id:'m19',name:'Nhã Uyên',role:'Quản gia thư viện'},
  {id:'m20',name:'Khôi Nguyên',role:'Coach luyện nói'},
  {id:'m21',name:'Cô Từ Tâm',role:'Người đọc dịu hiền'},
  {id:'m22',name:'AI Nhân Bản',role:'Quản gia In4Up'},
  {id:'m24',name:'GS Hiền Triết',role:'Gia sư ngữ pháp'}
];
const mascots = [{id:'s01',name:'Sen ngọc–nước',role:'Linh vật dung hợp'}, {id:'m09',name:'In4Up',role:'Linh vật cá'}, {id:'m11',name:'Giọt Nước',role:'Linh vật ý tưởng'}, {id:'m14',name:'Chim Sẻ',role:'Linh vật ý tưởng'}];
const $ = s => document.querySelector(s);
let group='human', selected=people[0], frame='chest', fish='tail', lotus='fused', talking=false, talkTimer=null;
const actor=$('#actor');
const actorSurface=$('#actor-surface');
const actorContext=actorSurface.getContext('2d');
// The embedded rig shares our origin. Copy only its alpha canvas, not the
// iframe document's white default background; never use this for remote frames.
function copyActorFrame() {
  if (!document.hidden && !actorSurface.hidden && !$('#character-panel').hidden) {
    try {
      const source = actor.contentDocument?.getElementById('mirrorCanvas');
      if (source) {
        actorContext.clearRect(0, 0, actorSurface.width, actorSurface.height);
        actorContext.drawImage(source, 0, 0, actorSurface.width, actorSurface.height);
      }
    } catch (_) { /* Leave the previous frame while the local rig loads. */ }
  }
  requestAnimationFrame(copyActorFrame);
}
requestAnimationFrame(copyActorFrame);
function actorId() { if(selected.id==='m09' && fish==='head') return 'preview-fish-head'; return selected.id==='s01' && lotus!=='fused' ? 'legacy-'+lotus : selected.id; }
function isStatic() { return Boolean(selected.staticOnly); }
function syncActor() { actor.contentWindow?.postMessage({type:'conversation-preview',id:actorId(),talking,visible:!$('#character-panel').hidden},location.origin); }
function stopTalking() { clearTimeout(talkTimer); talking=false; syncActor(); }
function startTalking() { if(isStatic()) return; clearTimeout(talkTimer); talking=true; syncActor(); talkTimer=setTimeout(stopTalking,5000); }
actor.addEventListener('load',syncActor);
const overlay=$('#overlay'), portrait=$('#portrait'), grid=$('#grid'), input=$('#input');
function pressed(selector, field, value) {
  document.querySelectorAll(selector).forEach(button => button.setAttribute('aria-pressed',String(button.dataset[field]===value)));
}
function draw() {
  pressed('#groups button','group',group); pressed('#frames button','frame',frame); pressed('#fish-variants button','fish',fish);
  grid.replaceChildren();
  (group==='human'?people:mascots).forEach(item => {
    const b=document.createElement('button');b.type='button';b.className='person';b.setAttribute('aria-pressed',String(selected.id===item.id));
    const img=document.createElement('img');img.src=item.src||'/assets/'+item.id+'.webp';img.alt='';
    const label=document.createElement('span');label.textContent=item.name;b.append(img,label);
    b.addEventListener('click',()=>{stopTalking();selected=item;draw();});grid.append(b);
  });
  $('#human-options').hidden=group!=='human';$('#fish-options').hidden=selected.id!=='m09';$('#lotus-options').hidden=selected.id!=='s01';pressed('#lotus-variants button','lotus',lotus);
  portrait.src=selected.id==='m09'&&fish==='head'?'/assets/in4up-before.webp':selected.src||'/assets/'+selected.id+'.webp';
  portrait.hidden=!isStatic();actorSurface.hidden=isStatic();$('#try-speech').disabled=isStatic();
  $('#actor-note').textContent=isStatic()?'Ảnh cũ tĩnh · chưa hiệu chỉnh chuyển động miệng':matchMedia('(prefers-reduced-motion: reduce)').matches?'Thiết bị đang giảm chuyển động · miệng tĩnh':'Chuyển động minh họa · không có âm thanh';syncActor();
  portrait.alt=selected.name+(selected.id==='m09'?(fish==='head'?' · chính diện chỉ đầu':' · có đuôi'):'');
  $('#visual').dataset.frame=group==='human'?frame:'chest'; $('#visual').dataset.kind=group;
  $('#name').textContent=selected.name;$('#chat-name').textContent=selected.name;$('#role').textContent=selected.role;
  document.querySelectorAll('[data-sample-speaker]').forEach(label=>label.textContent=selected.name+' · mẫu');
}
document.querySelectorAll('#groups button').forEach(b=>b.addEventListener('click',()=>{stopTalking();group=b.dataset.group;selected=(group==='human'?people:mascots)[0];draw();}));
document.querySelectorAll('#frames button').forEach(b=>b.addEventListener('click',()=>{frame=b.dataset.frame;draw();}));
document.querySelectorAll('#fish-variants button').forEach(b=>b.addEventListener('click',()=>{stopTalking();fish=b.dataset.fish;draw();}));
document.querySelectorAll('#lotus-variants button').forEach(b=>b.addEventListener('click',()=>{stopTalking();lotus=b.dataset.lotus;draw();}));
$('#try-speech').addEventListener('click',startTalking);
// Change presentation only: never rebuild the composer or message history.
function setView(view) {
  const onlyChat = view === 'chat';
  const onlyCharacter = view === 'character';
  const stage = $('#character-panel');
  const panel = $('#chat-panel');
  stage.hidden = onlyChat;
  panel.hidden = onlyCharacter;
  $('#layout').classList.toggle('chat-collapsed', onlyCharacter);
  $('#layout').classList.toggle('chat-only', onlyChat);
  $('#position-note').textContent = onlyCharacter ? '● NHÂN VẬT Ở GIỮA' : '● BÊN TRÁI KHI MỞ CHAT';
  $('#chat-title').textContent = onlyChat ? 'Chat · toàn màn hình' : 'Chat · bên phải';
  $('#chat-only').setAttribute('aria-pressed', String(onlyChat));
  $('#split-view').setAttribute('aria-pressed', String(!onlyChat && !onlyCharacter));
  $('#character-only').setAttribute('aria-pressed', String(onlyCharacter));
  syncActor();
}
$('#chat-only').addEventListener('click', () => setView('chat'));
$('#split-view').addEventListener('click', () => setView('split'));
$('#character-only').addEventListener('click', () => setView('character'));
function close(){overlay.hidden=true;$('#open').focus();}
$('#open').addEventListener('click',()=>{overlay.hidden=false;$('#close').focus();});$('#close').addEventListener('click',close);
overlay.addEventListener('click',e=>{if(e.target===overlay)close();});
document.addEventListener('keydown',e=>{if(overlay.hidden)return;if(e.key==='Escape')close();if(e.key==='Tab'){const focusable=[...overlay.querySelectorAll('button:not([hidden])')].filter(el=>el.offsetParent!==null);if(!focusable.length)return;const first=focusable[0],last=focusable[focusable.length-1];if(e.shiftKey&&document.activeElement===first){e.preventDefault();last.focus();}else if(!e.shiftKey&&document.activeElement===last){e.preventDefault();first.focus();}}});
function addMessage(name,text,own){const msg=document.createElement('div');msg.className='message'+(own?' user':'');const label=document.createElement('small');label.textContent=name;msg.append(label,document.createTextNode(text));const messages=$('#messages');messages.append(msg);messages.scrollTop=messages.scrollHeight;}
function send(text){text=text.trim();if(!text)return;addMessage('Bạn',text,true);input.value='';startTalking();const reply=text.includes('/iː/')?'Môi bè nhẹ, giữ lưỡi cao và kéo âm /iː/ một chút. Mình thử lại với từ “speak” nhé!':text.includes('tiếng Anh')?'Hello! What would you like to talk about today? Mình có thể bắt đầu bằng vài câu đơn giản.':'Mình đã nhận tin nhắn mẫu. Khi kết nối AI thật, người đồng hành sẽ trả lời theo nội dung bạn gửi.';addMessage(selected.name+' · phản hồi mẫu',reply,false);}
$('#form').addEventListener('submit',e=>{e.preventDefault();send(input.value);});
document.querySelectorAll('[data-prompt]').forEach(b=>b.addEventListener('click',()=>send(b.dataset.prompt)));
draw();
