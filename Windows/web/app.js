'use strict';
const $=s=>document.querySelector(s),web=chrome.webview,dialog=$('dialog');
let S={},filter=0,query='',opened=-1,stamps=true,toastTimer,pick=false,modifier=0,phase=0,volume=0,observed,frame=0;
const titles=['Диктовка','История','Встречи','Словарь','Помощь','Настройки','Что нового'],icons=['mic','history','users','book-open','circle-help','settings','sparkles'],styles=['Обычная речь','Сообщение','Список'];
const esc=s=>String(s??'').replace(/[&<>"']/g,x=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[x]));
const ic=n=>`<i data-lucide="${n}"></i>`,send=(op,i=0,text='',value='',sec=0)=>web.postMessage({op,i,text,value,sec});
const btn=(op,label,icon='',cls='btn',i=0,tip='')=>`<button class="${cls}" data-op="${op}" data-i="${i}" title="${esc(tip||label)}" aria-label="${esc(tip||label)}">${icon?ic(icon):''}${esc(label)}</button>`;
const ib=(op,icon,tip,i=0)=>btn(op,'',icon,'icon',i,tip);
const seg=(op,items,index)=>`<div class="segment">${items.map((v,i)=>btn(op,v,'',i===index?'on':'',i)).join('')}</div>`;
const keys=()=>S.shortcut.split(' + ').map(k=>`<kbd>${esc(k)}</kbd>`).join('');
const drawIcons=()=>lucide.createIcons();
function toast(text){$('#toast').textContent=text;$('#toast').style.display='block';clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('#toast').style.display='none',2200)}
function modal(html){dialog.innerHTML=html;dialog.setAttribute("aria-label",dialog.querySelector("h2")?.textContent||"Запись");if(!dialog.open)dialog.showModal();drawIcons()}
function head(t,actions=''){return `<div class="detailHead"><h2 class="truncate">${esc(t)}</h2><div class="actions">${actions}${ib('dismiss','x','Закрыть')}</div></div>`}
function sidebar(){
 const nav=i=>`<button data-page="${i}" aria-current="${S.page===i?'page':'false'}" title="${titles[i]} · Ctrl + ${[0,2,1,3,6,4,5].indexOf(i)+1}" class="${S.page===i?'active':''}">${ic(icons[i])}${titles[i]}</button>`;
 $('aside').innerHTML=`<div class="brand"><div class="mark"><i></i><i></i><i></i><i></i></div>Voxlet</div>${[0,2,1,3].map(nav).join('')}<div class="spacer"></div>${[6,4,5].map(nav).join('')}<div class="sep"></div><div class="engine"><i class="status"></i><div><b>TinyASR</b><small>На устройстве</small></div></div>`;
}
function hero(meet){
 let status=S.busy?'Распознаю…':S.live?(S.paused?'Пауза':'Идёт запись'):meet?'Начать встречу':'Начать запись';
 let action=S.live?`<div class="keys">${S.meeting?btn('pause',S.paused?'Продолжить':'Пауза',S.paused?'play':'pause','chip'):''}${btn('cancel','Отменить','x','chip')}</div>`:S.busy?'':meet?`<div class="keys">${['Микрофон и звук ПК','Системный микрофон','Системный звук'][S.Source]}</div>`:`<div class="keys">${S.bound?(S.Hold?'Удерживайте ':'')+keys():btn('hotkey','Назначить сочетание','','chip')}</div>`;
 return `<div class="hero ${S.live?'live':''}"><canvas></canvas><div class="bar"><div class="row">${ic(meet?'users':'globe-2')}${meet?(S.Hide?'Без истории':S.KeepMeet?'Аудио и текст':'Только текст'):'Русский'}</div><button class="chip" data-op="${meet?'audio':'format'}">${ic(meet?'sliders-horizontal':'align-left')}${meet?'Запись':styles[S.Style]}${ic('chevron-down')}</button></div><button class="mic" data-op="record" title="${S.live?'Остановить':status}" ${S.busy?'disabled':''}>${ic(S.live?'square':S.busy?'loader-circle':meet?'users':'mic')}</button><div class="caption"><button id="time" data-op="record">${status}</button>${action}</div></div>`;
}
function art(title,body,icon='audio-lines'){return `<div class="panel empty"><div class="art">${ic(icon)}</div><div><h3>${title}</h3><p>${body}</p></div></div>`}
function rows(){
 let all=S.page===1;
 let items=S.entries.filter(e=>((all&&(!filter||e.Meeting===(filter===2)))||(!all&&e.Meeting===(S.page===2)))&&(!all||[e.Title,e.Text].join(' ').toLowerCase().includes(query.toLowerCase())));
 if(!items.length)return query&&all?art('Ничего не найдено','Попробуйте изменить запрос.','search'):S.Hide?art('История выключена','Сохранение записей можно включить в настройках.','shield-check'):art(S.page===2?'Здесь появятся ваши встречи':'Здесь появятся ваши записи',S.page===2?'Выберите источник звука или перетащите видео в окно.':'Начните диктовку или перетащите сюда аудио или видео.');
 if(!all)items=items.slice(0,5);
 return `<div class="panel">${items.map(e=>`<div class="entry" data-op="open" data-i="${e.i}" tabindex="0" role="button"><div class="tile ${e.Meeting?'meet':''}">${ic(e.Meeting?'users':'audio-lines')}</div><div class="grow"><b class="truncate">${esc(e.Meeting?e.Title:e.Text)}</b><div class="sub">${e.day}, ${e.time} &nbsp; · &nbsp; ${e.length}${all?' &nbsp; · &nbsp; '+(e.Meeting?'Встреча':'Диктовка'):''}</div></div><div class="actions">${e.audio?ib('play',S.playing===e.i?'square':'play','Воспроизведение',e.i):''}${ib('copy','copy','Скопировать',e.i)}${ib('more','ellipsis','Действия',e.i)}</div></div>`).join('')}</div>`;
}
function home(meet){
 const last=S.entries.find(e=>e.Meeting===meet);
 let extra=meet?`<div class="bar" style="margin-bottom:17px">${seg('Source',['Оба источника','Микрофон','Звук ПК'],S.Source)}<span class="sub">${S.Source===0?'Используйте наушники':''}</span></div>`:'';

 const edit=!meet&&S.draft?`<div class="panel box"><div class="detailHead"><h3>Текст диктовки</h3><div class="actions">${ib('draftcopy','copy','Скопировать')}${ib('clear','x','Скрыть текст')}</div></div><textarea id="draft" rows="3">${esc(S.draft)}</textarea></div>`:'';
 return extra+hero(meet)+edit+`<div class="hgroup"><h2>Последние ${meet?'встречи':'записи'}</h2>${last?btn('all','Вся история','arrow-up-right','link'):''}</div>`+rows();
}
function historyPage(){
 const all=S.entries,words=all.reduce((sum,e)=>sum+e.Text.split(/\s+/).filter(Boolean).length,0),time=Math.round(all.reduce((sum,e)=>sum+e.seconds,0));
 const stats=all.length?'<div class="stats">'+[['audio-lines',all.length,'Всего записей'],['clock-3',Math.floor(time/60)+':'+String(time%60).padStart(2,'0'),'Длительность'],['text',words.toLocaleString('ru-RU'),'Всего слов']].map(([icon,n,title])=>'<div class="row panel"><div class="tile">'+ic(icon)+'</div><div><h2>'+n+'</h2><div class="sub">'+title+'</div></div></div>').join('')+'</div>':'';
 return stats+ `<div class="bar">${seg('filter',['Все','Диктовки','Встречи'],filter)}<label class="search">${ic('search')}<input id="search" placeholder="Поиск по записям" value="${esc(query)}"></label></div><div id="results" class="top">${rows()}</div>`}
function dictionary(){return `<p>Voxlet заменит слова после распознавания. Регистр не важен.</p><div class="panel top"><form class="row rule" id="rule"><input required placeholder="Как слышит модель" maxlength="150" id="from">${ic('arrow-right')}<input required placeholder="Как писать" maxlength="250" id="to"><button class="primary">${ic('plus')}Добавить</button></form>${S.Rules.map((r,i)=>`<div class="rule row"><span>${esc(r.From)}</span>${ic('arrow-right')}<span>${esc(r.To)}</span>${ib('remove','trash-2','Удалить',i)}</div>`).join('')}</div>${S.Rules.length?'':'<div class="top">'+art('Пока нет замен','Например, можно заменить «вокслет» на Voxlet.','book-open')+'</div>'}`}
const option=(name,control,help='')=>`<div class="option"><div><h3>${name}</h3>${help?'<p>'+help+'</p>':''}</div>${control}</div>`;
const sw=(op,title,desc='')=>option(title,`<button data-op="${op}" class="toggle ${S[op]?'on':''}" role="switch" aria-label="${title}" aria-checked="${S[op]}"></button>`,desc);
const choose=(k,labels)=>`<select data-choose="${k}">${labels.map((t,i)=>`<option value="${i}" ${S[k]===i?'selected':''}>${t}</option>`).join('')}</select>`;
const group=(name,c)=>`<div class="hgroup"><h2>${name}</h2></div><div class="panel">${c}</div>`;
function storage(){return sw('Hide','Не сохранять новые записи')+(S.Hide?'':sw('KeepMic','Хранить аудио диктовок')+sw('KeepMeet','Хранить аудио встреч','Сохраняет WAV для воспроизведения по таймкодам.'))}
function settings(){return `<div class="panel permissions"><div class="row"><div class="tile">${ic("shield-check")}</div><h2>Средства доступа Windows</h2></div>${option("Микрофон",btn("access","Настройки микрофона","external-link"),"Проверьте доступ для классических приложений в параметрах Windows.")}</div><div class="panel">${option('Оформление',choose('Theme',['Системное','Светлое','Тёмное']))}${option('Индикатор записи','<div class="row">'+ib('preview','eye','Предпросмотр')+choose('Size',['Мини','Компактный','Большой'])+'</div>')}${sw('Background','Запускать в фоне','Крестик скрывает окно в трей. Горячая клавиша продолжает работать.')}</div>`+group('Диктовка',option('Горячая клавиша',btn('hotkey',S.shortcut,'pencil'),S.bound?'':'Сочетание занято')+sw('F5','Дополнительно использовать F5')+sw('Hold','Записывать при удержании')+sw('CopyOnly','Только копировать текст','Выключите, чтобы вставлять текст сразу в активное окно.')+option('Формат текста',choose('Style',styles)))+group('Данные на компьютере',storage()+option('История и звук',btn('folder','Открыть папку','folder-open'),'Данные сохраняются локально в папке Data.'))}
function article(title,body){return `<div class="panel box"><h3>${title}</h3><p>${body}</p></div>`}
function help(){return article("Управление с клавиатуры","Ctrl + 1–7 открывает разделы по порядку в меню. Ctrl + O выбирает файл, Ctrl + F открывает поиск. Tab перемещает фокус, Esc закрывает диалог.")+ article('Как диктовать',`${S.Hold?'Удерживайте':'Нажмите'} ${esc(S.shortcut)} в поле ввода. ${S.Hold?'Отпустите клавиши':'Нажмите ещё раз'}, чтобы завершить запись. Крестик на индикаторе отменяет запись. При включённом копировании вставьте текст через Ctrl + V.`)+article('Как загрузить файл','Перетащите аудио или видео в окно диктовки или встречи. Поддержка форматов зависит от кодеков Windows. Максимальная длина — два часа.')+article('Как записать звонок','Откройте «Встречи», выберите «Оба источника» и используйте наушники, чтобы избежать эха. Получите согласие участников перед записью.')+article('Как слушать по таймкодам','Включите хранение аудио до начала встречи. Откройте запись в истории и нажмите на нужную фразу.')+article('Где обрабатывается речь','Модель TinyASR для русского языка работает локально. Историю и сохранение аудио можно отключить в настройках.')}
function render(){
 let y=$('main').scrollTop;
 const active=document.activeElement,focusKey=active?.dataset.op,optionKey=active?.dataset.choose,navKey=active?.dataset.page,idx=active?.dataset.i;
 document.documentElement.classList.toggle('light',S.light);sidebar();
 let tools=S.page===0||S.page===2?btn('import','Импорт файла','upload'):S.page===1?'':S.page===6?btn('updates','Проверить обновления','external-link'):'';
 if((S.live||S.busy)&&S.page!==0&&S.page!==2)tools=btn('record',S.busy?'Распознаю…':'Остановить','square','primary');
 $('main').innerHTML=`<section><header><h1>${titles[S.page]}</h1>${tools}</header>${[()=>home(false),historyPage,()=>home(true),dictionary,help,settings,()=>article('Обновление в один клик','При запуске Voxlet проверяет новые версии на GitHub. Нажмите «Обновить», чтобы установить новую версию и перезапустить программу.')+article('Уведомление о тишине','Если речь не обнаружена, сообщение появится вверху экрана и исчезнет через три секунды.')+article('Voxlet для Windows · 0.8','На основе Voxlet 1.2.3 от @lilkirkuz. Распознавание — TinyASR, определение речи — Silero VAD.')][S.page]()}</section>`;
 $('main').scrollTop=y;
 for(const t of document.querySelectorAll('select'))t.setAttribute('aria-label',t.closest('.option')?.querySelector('h3')?.textContent||'Параметр');
 for(const t of document.querySelectorAll('input,textarea'))t.setAttribute('aria-label',t.placeholder||'Текст диктовки');
 for(const t of document.querySelectorAll('.segment button'))t.setAttribute('aria-pressed',t.classList.contains('on'));
 let focus=navKey!==undefined?$('[aria-current=page]'):optionKey?$('[data-choose="'+optionKey+'"]'):focusKey&&idx?$('[data-op="'+focusKey+'"][data-i="'+idx+'"]'):null;
 if(focus&&!dialog.open)focus.focus({preventScroll:true});
 drawIcons();wave();
}
function detail(i){
 const e=S.entries[i];if(!e)return dialog.close();opened=i;
 let lines=e.Timed.split('\n').map(l=>{let [at,t]=l.split('\t'),[m,s]=at.split(':');return `<${e.audio?'button':'div'} class="pass" data-at="${+m*60+ +s}" ${e.audio?'data-op="seek"':''}><span>${esc(at)}</span>${esc(t)}</${e.audio?'button':'div'}>`}).join('');
 modal(head(e.Title,e.Meeting?ib('rename','pencil','Переименовать',i):'')+`<p>${esc(e.Stamp)} · ${e.length}</p>${e.audio?`<div class="playback">${ib('play',S.playing===i?'square':'play','Воспроизведение',i)}<input type="range" aria-label="Позиция воспроизведения" id="seek" min="0" max="${e.seconds}" step=".1" value="0"><span id="elapsed">00:00</span></div>`:''}<div class="top">${seg('stamps',['По времени','Текст'],stamps?0:1)}</div><div class="transcript top">${stamps?lines:esc(e.Text)}</div><div class="bar top">${ib('delete','trash-2','Удалить',i)}<div class="actions">${btn('export','Экспорт','download','btn',i)}${btn('copy','Скопировать','copy','primary',i)}</div></div>`);
}
function act(op,i,x){
 let e=S.entries[i];
 switch(op){
 case 'open':stamps=e.Meeting;detail(i);return;
 case 'dismiss':dialog.close();return;
 case 'all':filter=S.page===2?2:0;query='';send('page',1);return;
 case 'filter':filter=i;render();return;
 case 'clear':S.draft='';send('draft');render();return;
 case 'draftcopy':send('copy',0,S.draft);return;
 case 'copy':send('copy',0,opened===i&&stamps?e.Timed:e.Text);return;
 case 'more':modal(head('Действия')+`<div class="row">${btn('open','Открыть','file-text','btn',i)}${btn('export','Экспорт','download','btn',i)}${btn('delete','Удалить','trash-2','btn danger',i)}</div>`);return;
 case 'export':send('export',i,'',opened===i&&stamps?'time':'');return;
 case 'delete':dialog.close();send(op,i);return;
 case 'rename':modal(head('Название встречи')+`<form id="rename" class="row"><input aria-label="Название встречи" class="grow" required maxlength="120" value="${esc(e.Title)}"><button class="primary">Сохранить</button></form>`);return;
 case 'stamps':stamps=!i;detail(opened);return;
 case 'seek':send('play',opened,'','seek',+x.dataset.at);return;
 case 'format':modal(head('Формат текста')+styles.map((t,j)=>option(t,btn('Style',S.Style===j?'Выбрано':'Выбрать','',S.Style===j?'primary':'btn',j),['Регистр и пунктуация TinyASR','Строчные буквы без точки в конце','Каждое предложение с новой строки'][j])).join(''));return;
 case 'Style':dialog.close();break;
 case 'audio':modal(head('Запись встреч')+storage());return;
 case 'Hide':case 'KeepMic':case 'KeepMeet':dialog.close();break;
 case 'hotkey':
   pick=true;modifier=0;send('keyStart');
   modal(head('Горячая клавиша')+'<p>Нажмите и отпустите одну клавишу, например правый Ctrl. Левый и правый Ctrl, Shift и Alt различаются.</p><p>Также можно выбрать F1–F24 или сочетание с буквой или цифрой.</p><p id="keyHint" role="status">Ожидание нажатия… · Esc для отмены</p><div class="top">'+btn('reset','Вернуть Ctrl + Alt + V')+'</div>');return;
 case 'reset':send('key',86,'','',3);return;
 }
 send(op,i)
}
let searchFocus=false;
function init(){
 $('aside').setAttribute('aria-label','Навигация');
 $('main').tabIndex=-1;
 $('#win').innerHTML=ib('min','minus','Свернуть')+ib('max','square','Развернуть')+ib('close','x','Скрыть в трей');
 document.addEventListener('click',ev=>{let x=ev.target.closest('[data-op],[data-page]');if(!x)return;if(x.dataset.page!==undefined){query='';filter=0;send('page',+x.dataset.page)}else act(x.dataset.op,+x.dataset.i||0,x)});

 const sideKey=e=>({ShiftLeft:160,ShiftRight:161,ControlLeft:162,ControlRight:163,AltLeft:164,AltRight:165})[e.code]||0;
 dialog.onclose=()=>{if(dialog.open)return;opened=-1;if(pick){pick=false;send('keyCancel')}};
 document.addEventListener('keyup',ev=>{
   if(!pick)return;
   ev.preventDefault();
   if(modifier>0&&sideKey(ev)===modifier)send('key',modifier);
   if(!ev.ctrlKey&&!ev.altKey&&!ev.shiftKey)modifier=0;
 });
 document.addEventListener('keydown',ev=>{
 if(pick){
   ev.preventDefault();if(ev.repeat)return;
   if(ev.key==='Escape'||ev.keyCode===27){dialog.close();return}
   const vk=sideKey(ev),hint=$('#keyHint');
   if(vk){
     modifier=modifier===0?vk:-1;
     hint.textContent=modifier<0?'Добавьте букву или цифру':['Левый Shift','Правый Shift','Левый Ctrl','Правый Ctrl','Левый Alt','Правый Alt'][vk-160]+' · отпустите для сохранения';
     return;
   }
   modifier=0;
   const mod=(ev.altKey?1:0)+(ev.ctrlKey?2:0)+(ev.shiftKey?4:0)+(ev.metaKey?8:0);
   let k=ev.keyCode;
   if(/^Key[A-Z]$/.test(ev.code))k=ev.code.charCodeAt(3);
   if(/^Digit[0-9]$/.test(ev.code))k=ev.code.charCodeAt(5);
   send('key',k,'','',mod);return;
 }
 if(!dialog.open&&ev.ctrlKey&&!ev.altKey&&!ev.shiftKey){
   if(/^Digit[1-7]$/.test(ev.code)){ev.preventDefault();document.querySelectorAll('aside [data-page]')[Number(ev.code.slice(5))-1].click();return}
   if(ev.code==='KeyO'){ev.preventDefault();send('import');return}
   if(ev.code==='KeyF'){ev.preventDefault();if($('#search'))$('#search').focus();else{searchFocus=true;filter=0;send('page',1)}return}
 }
 if(!dialog.open&&!ev.target.closest('input,select,textarea')&&['PageDown','PageUp','Home','End'].includes(ev.key)){
    ev.preventDefault();let main=$('main');main.scrollTop=ev.key==='Home'?0:ev.key==='End'?main.scrollHeight:main.scrollTop+(ev.key==='PageDown'?1:-1)*main.clientHeight*.85;return;
 }
 if(['Enter',' '].includes(ev.key)&&ev.target.classList.contains('entry')){ev.preventDefault();ev.target.click()}});
 document.addEventListener('submit',ev=>{ev.preventDefault();if(ev.target.id==='rule')send('add',0,$('#from').value,$('#to').value);else{send('name',opened,ev.target.querySelector('input').value);dialog.close()}});
 document.addEventListener('change',ev=>{let t=ev.target;if(t.dataset.choose)send(t.dataset.choose,+t.value);if(t.id==='seek')send('play',opened,'','seek',+t.value)});
 document.addEventListener('input',ev=>{if(ev.target.id==='draft'){S.draft=ev.target.value;send('draft',0,S.draft)}if(ev.target.id==='search'){query=ev.target.value;$('#results').innerHTML=rows();drawIcons()}});
 window.ondragover=ev=>{ev.preventDefault();$('#drop').style.display='grid'};window.ondragleave=ev=>{if(!ev.relatedTarget)$('#drop').style.display='none'};
 window.ondrop=ev=>{ev.preventDefault();$('#drop').style.display='none';if(ev.dataTransfer.files.length===1)web.postMessageWithAdditionalObjects({op:'drop'},[ev.dataTransfer.files[0]]);else toast('Выберите один файл')};
 web.addEventListener('message',ev=>{let n=ev.data;
 if(n.tick){volume=.62*volume+.38*Math.min(1,Math.sqrt(n.level)*2.3);if($('#time')&&!S.paused)$('#time').textContent=n.tick;return}
 if(n.play){if($('#elapsed')&&opened===S.playing){$('#elapsed').textContent=n.play;if(!$('#seek').matches(':active'))$('#seek').value=n.position;let all=[...dialog.querySelectorAll('.pass')];all.forEach((el,i)=>el.classList.toggle('now',+el.dataset.at<=n.position&&(!all[i+1]||+all[i+1].dataset.at>n.position)))}return}
 if(n.keyResult){
   if(n.error){if($('#keyHint'))$('#keyHint').textContent=n.error;return}
   if(pick){pick=false;modifier=0;dialog.close()}
   if(n.success)toast('Назначено: '+n.shortcut);
   return;
 }
 if(n.message){if(dialog.open){const b=dialog.querySelector('[data-op=copy]');if(b){const t=b.innerHTML;b.innerText='Скопировано';setTimeout(()=>b.innerHTML=t,1400)}}else toast(n.message);return}
 if(S.page!==n.page){$('main').scrollTop=0;dialog.close();query=''}
 if(S.busy&&!n.busy){$('main').scrollTop=0;query='';dialog.close()}
 if(n.live&&!S.live){dialog.close();$('main').scrollTop=0}
 S=n;render();if(searchFocus&&$("#search")){$("#search").focus();searchFocus=false}if(dialog.open&&opened>=0)detail(opened);
 });
 send('ready')
}

function wave(){
 cancelAnimationFrame(frame);if(observed)observed.disconnect();
 const c=$('canvas');if(!c)return;
 const ctx=c.getContext('2d'),reduce=matchMedia('(prefers-reduced-motion:reduce)').matches;
 let w,h,prev=0;
 const resize=()=>{let d=Math.min(devicePixelRatio,2);w=c.clientWidth;h=c.clientHeight;c.width=w*d;c.height=h*d;ctx.setTransform(d,0,0,d,0,0);paint()};
 function paint(){
 ctx.clearRect(0,0,w,h);ctx.globalCompositeOperation='lighter';
 for(let side of [-1,1]){
 ctx.save();ctx.translate(w*.5,h*.45);ctx.scale(side,1);
 let len=w*.5,off=side>0?.8:0,hot=S.live&&!S.paused?volume:0;
 let colors=side>0?['#8354ff','#d63bff','#ff4c89']:['#834dff','#5442ff','#2389ff'];
 let gradient=ctx.createLinearGradient(0,0,len,0);
 colors.forEach((a,i)=>gradient.addColorStop(i*.5,a));
 ctx.strokeStyle=gradient;
 for(let k=0;k<3;k++){
 let x=len*(.3+.31*k),y=h*.11*Math.sin(k*3+off),r=h*.57;
 let g=ctx.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,colors[k]+'32');g.addColorStop(1,colors[k]+'00');ctx.fillStyle=g;ctx.fillRect(x-r,y-r,r*2,r*2);
 }
 for(let j=0;j<60;j++){
 let f=j/59,u=f-.5;
 ctx.beginPath();ctx.lineWidth=j%11===0?1.3:.72;
 ctx.globalAlpha=.12+.42*Math.pow(Math.abs(2*u),5);
 for(let x=0;x<=len+4;x+=3){
 let t=x/len,a=Math.min(1,t*1.9),p=phase+off;
 let amp=(.84+hot*.95+.12*Math.sin(p))*h*a;
 let dy=amp*(.155*Math.sin(8.3*t-.8+off+u*2.7+.25*Math.sin(p))+.126*Math.cos(12*t+.6*Math.sin(p)+u*3.5+off)+u*.23*Math.sin(7*t-p*.45+off)+.03*Math.sin(t*18+u*4+p));
 if(x===0)ctx.moveTo(x,dy);else ctx.lineTo(x,dy)
 }
 ctx.stroke();
 }
 ctx.restore();
 }
 }
 function animate(t){if(!document.hidden&&!dialog.open&&t-prev>(S.live?32:85)){phase+=S.live?.065:.025;paint();prev=t}frame=requestAnimationFrame(animate)}
 observed=new ResizeObserver(resize);observed.observe(c);resize();if(!reduce&&!S.testing)frame=requestAnimationFrame(animate);
}
init();
