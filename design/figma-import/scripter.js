// TeamFinder System 03 — paste this entire file into Scripter, without Markdown fences.
// Standalone version: no original component IDs are required. Scripter stays open.
async function getNode(id) {
  if (typeof figma.getNodeByIdAsync === 'function') return await figma.getNodeByIdAsync(id);
  return figma.getNodeById(id);
}
async function selectPage(page) {
  if (typeof figma.setCurrentPageAsync === 'function') { await figma.setCurrentPageAsync(page); return; }
  figma.currentPage = page;
}

function autoLayout(direction='HORIZONTAL',props={}){const n=figma.createFrame();n.layoutMode=direction;n.primaryAxisSizingMode='AUTO';n.counterAxisSizingMode='AUTO';for(const [k,v]of Object.entries(props))n[k]=v;return n;}
(async()=>{
for (const style of ['Regular', 'Medium']) { await figma.loadFontAsync({family:'Manrope', style:style}); }
let page=figma.root.children.find(p=>p.name==='TeamFinder · System 03');
if(page)throw new Error('Revision already exists; inspect before retry');
page=figma.createPage();page.name='TeamFinder · System 03';await selectPage(page);
const C={bg:'0b0b0b',surface:'171717',elevated:'252525',ink:'f5f5f2',muted:'a6a6a6',line:'363636',lime:'c8f169'};
const BRAND_SVG="<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 512 512\"><path fill=\"#C8F169\" transform=\"translate(0 512) scale(1 -1)\" d=\"M271 367C262 374 250 374 241 367C199 329 192 281 192 256C192 231 199 183 241 145C250 138 262 138 271 145C313 183 320 231 320 256C320 281 313 329 271 367ZM193 152C186 150 178 149 171 149C112 149 64 197 64 256C64 315 112 363 171 363C178 363 186 362 193 360C201 372 212 384 225 395C208 401 190 405 171 405C88 405 21 338 21 256C21 174 88 107 171 107C190 107 208 111 225 117C212 128 201 140 193 152ZM341 405C322 405 304 401 287 395C300 384 311 372 319 360C326 362 334 363 341 363C400 363 448 315 448 256C448 197 400 149 341 149C334 149 326 150 319 152C311 140 300 128 287 117C304 111 322 107 341 107C424 107 491 174 491 256C491 338 424 405 341 405Z\"/></svg>";
function brand(parent,w){
 const row=box('Brand / TeamFinder',w,0,10,null,'HORIZONTAL');
 row.counterAxisAlignItems='CENTER';
 parent.appendChild(row);
 const mark=figma.createNodeFromSvg(BRAND_SVG);
 mark.name='Logo / join_inner_rounded';
 row.appendChild(mark);
 text(row,'teamfinder',20,C.ink,w-34,true);
 return row;
}
function fill(h){return[{type:'SOLID',color:{r:parseInt(h.slice(0,2),16)/255,g:parseInt(h.slice(2,4),16)/255,b:parseInt(h.slice(4,6),16)/255}}]}
function box(name,w,pad=0,gap=12,color=null,dir='VERTICAL'){
 const n=autoLayout(dir,{name,itemSpacing:gap});n.resize(w,48);n.counterAxisSizingMode='FIXED';n.primaryAxisSizingMode='AUTO';n.paddingLeft=n.paddingRight=n.paddingTop=n.paddingBottom=pad;n.fills=color?fill(color):[];return n;
}
function text(parent,s,size=16,color=C.ink,w=parent.width-parent.paddingLeft-parent.paddingRight,medium=false){
 const n=figma.createText();n.name=s.slice(0,50);n.fontName={family:'Manrope',style:medium?'Medium':'Regular'};n.fontSize=size;n.lineHeight={unit:'PERCENT',value:size>=28?115:150};n.letterSpacing={unit:'PERCENT',value:size>=24?-3.5:0};n.fills=fill(color);n.textAutoResize='HEIGHT';n.resize(w,24);n.characters=s;parent.appendChild(n);return n;
}
async function button(parent, label, w, outline=false) {
  const n=box((outline?'Secondary / ':'Primary / ')+label,w,0,0,outline?C.surface:C.lime,'HORIZONTAL');
  parent.appendChild(n);
  n.resize(w,48);
  n.primaryAxisSizingMode='FIXED';
  n.counterAxisSizingMode='FIXED';
  n.primaryAxisAlignItems='CENTER';
  n.counterAxisAlignItems='CENTER';
  n.cornerRadius=8;
  n.strokes=outline?fill('666666'):[];
  const t=text(n,label,14,outline?C.ink:C.bg,w-32,true);
  t.textAlignHorizontal='CENTER';
  return n;
}
function field(parent,label,value,w=342,multiline=false){const n=box('Field / '+label,w,0,8);parent.appendChild(n);text(n,label,13);const input=box('Input / '+label,w,16,0,C.surface);input.cornerRadius=8;input.strokes=fill('666666');input.strokeWeight=1;n.appendChild(input);text(input,value,14,C.muted,w-32);if(multiline)input.paddingBottom=48;return n;}
function tags(parent, labels, w=342) {
  const row=box('Skills',w,0,8,null,'HORIZONTAL');
  row.layoutWrap='WRAP';
  row.counterAxisSpacing=8;
  parent.appendChild(row);
  for (const label of labels) {
    const width=Math.max(56,label.length*7+24);
    const tag=box('Tag / '+label,width,0,0,C.elevated,'HORIZONTAL');
    row.appendChild(tag);
    tag.resize(width,28);
    tag.primaryAxisSizingMode='FIXED';
    tag.counterAxisSizingMode='FIXED';
    tag.primaryAxisAlignItems='CENTER';
    tag.counterAxisAlignItems='CENTER';
    tag.cornerRadius=6;
    const t=text(tag,label,13,C.ink,width-16);
    t.textAlignHorizontal='CENTER';
  }
  return row;
}
function line(parent,w){const r=figma.createRectangle();r.name='Divider';r.resize(w,1);r.fills=fill(C.line);parent.appendChild(r);}
function heading(parent,kicker,title,w=342){text(parent,kicker,13,C.muted,w);text(parent,title,36,C.ink,w,true);}
async function card(parent,title,type,skills,where,w=342){const n=box('Project / '+title,w,24,16,C.surface);n.cornerRadius=16;n.strokes=fill(C.line);n.strokeWeight=1;parent.appendChild(n);const inner=w-48;
 text(n,type+'  ·  Открыт',13,C.muted,inner);text(n,title,22,C.ink,inner,true);text(n,'Автор: Мария К. · 2/4 участника',13,C.muted,inner);
 text(n,'Создаём полезный продукт и ищем единомышленников в команду.',16,C.ink,inner);tags(n,skills,inner);line(n,inner);text(n,where,13,C.muted,inner);await button(n,'Подробнее',inner,true);return n;}
function nav(parent,active,w=342){const n=box('Navigation',w,0,0,null,'HORIZONTAL');parent.appendChild(n);for(const label of ['Лента','Заявки','Создать','Профиль']){const col=box(label,w/4,4,4);n.appendChild(col);text(col,({'Лента':'⌂','Заявки':'♡','Создать':'+','Профиль':'♙'})[label],24,label===active?C.lime:C.muted,w/4-8);text(col,label,11,label===active?C.lime:C.muted,w/4-8);}return n;}
let x=80,y=200;const frames=[];
function screen(name){const n=box('Mobile / '+name,390,24,24,C.bg);n.cornerRadius=20;n.strokes=fill(C.line);n.strokeWeight=1;page.appendChild(n);n.x=x;n.y=y;x+=438;if(x>1900){x=80;y+=1320;}brand(n,342);frames.push(n);return n;}
let f=screen('Feed');heading(f,'Проекты / Обзор','Найди свою\nкоманду');field(f,'Поиск проектов','Найти проект или навык');tags(f,['Все проекты','Хакатоны','Pet-проекты']);text(f,'Проекты рядом',24,C.ink,342,true);await card(f,'EcoTrack — умный город','Хакатон · 3 дня',['Flutter','UI/UX','Python'],'Москва · до 18 мая');await card(f,'StudyBuddy','Pet-проект',['Backend','Дизайн'],'Онлайн · без дедлайна');nav(f,'Лента');
f=screen('Project Detail');text(f,'‹  Назад к проектам',14,C.muted);heading(f,'Хакатон · 3 дня','EcoTrack —\nумный город');text(f,'Москва · до 18 мая',14,C.muted);line(f,342);text(f,'О проекте',24);text(f,'Создаём сервис для отслеживания экологичных привычек жителей города. Ищем людей, которым интересно превратить идею в работающий прототип.');text(f,'Нам нужны',24);tags(f,['Flutter','UI/UX','Python']);text(f,'Команда',24);text(f,'2 из 4 участников · Мария и Анна',14,C.muted);await button(f,'Подать заявку',342);
f=screen('Application');text(f,'‹  Назад к проекту',14,C.muted);heading(f,'Заявка в EcoTrack','Расскажи о себе');text(f,'Автор проекта поймёт, чем ты можешь быть полезен команде.',16,C.muted);field(f,'Коротко о себе','Кто ты и чем занимаешься?',342,true);field(f,'Твои навыки','Flutter, Figma, Python');await button(f,'Отправить заявку',342);
f=screen('Create Project');heading(f,'Проекты / Публикация','Собери свою\nкоманду');field(f,'Название проекта','Например, EcoTrack');field(f,'Тип проекта','Pet-проект');field(f,'Расскажи об идее','Что вы создаёте?',342,true);field(f,'Какие навыки нужны?','Flutter, дизайн, аналитика');field(f,'Где проходит проект?','Онлайн');await button(f,'Опубликовать проект',342);nav(f,'Создать');
f=screen('Requests');heading(f,'Команда / Отклики','Заявки');text(f,'EcoTrack — умный город',20);for(const [name,role]of [['Илья Петров','Backend-разработчик'],['София Ли','UX-дизайнер'],['Данил Романов','Data Analyst']]){const r=box('Application / '+name,342,24,12,C.surface);r.cornerRadius=16;r.strokes=fill(C.line);f.appendChild(r);text(r,name,20,C.ink,294,true);text(r,role,14,C.muted,294);const a=box('Actions',294,0,8,null,'HORIZONTAL');r.appendChild(a);await button(a,'Принять',143);await button(a,'Отклонить',143,true);}nav(f,'Заявки');
f=screen('Profile');heading(f,'Аккаунт / Профиль','Мой профиль');text(f,'Анна Смирнова',24,C.ink,342,true);text(f,'Пользователь TeamFinder',13,C.muted);field(f,'Имя','Анна Смирнова');field(f,'О себе','Помогаю превращать идеи в понятные продукты.',342,true);field(f,'Навыки','Figma, Dart, UX research');await button(f,'Сохранить профиль',342);await button(f,'Выйти из аккаунта',342,true);nav(f,'Профиль');
for(const register of [false,true]){f=screen(register?'Register':'Login');heading(f,'Аккаунт TeamFinder',register?'Создай аккаунт':'С возвращением');text(f,'Войди, чтобы найти свою команду.',16,C.muted);if(register)field(f,'Имя','Анна Смирнова');field(f,'Email','you@example.com');field(f,'Пароль','Минимум 8 символов');await button(f,register?'Зарегистрироваться':'Войти',342);await button(f,register?'Уже есть аккаунт? Войти':'Создать аккаунт',342,true);}
f=screen('Success');heading(f,'Заявка отправлена','Отличное начало');text(f,'✓',72,C.lime);text(f,'Статус заявки доступен в разделе «Заявки».');await button(f,'Перейти к заявкам',342);await button(f,'Вернуться в ленту',342,true);
for(const error of [false,true]){f=screen(error?'Load Error':'Empty Results');heading(f,'Проекты / Обзор',error?'Не удалось загрузить проекты':'Проекты не найдены');text(f,error?'Проверь соединение и попробуй ещё раз.':'Измени запрос или выбери другой фильтр.',16,C.muted);if(error)await button(f,'Повторить',342);nav(f,'Лента');}
const desktop=box('Desktop / Feed',1440,0,0,C.bg,'HORIZONTAL');page.appendChild(desktop);desktop.x=80;desktop.y=y+1400;
const rail=box('Sidebar',232,24,24,C.bg);desktop.appendChild(rail);brand(rail,184);for(const l of ['Лента','Заявки','Создать','Профиль'])text(rail,l,16,l==='Лента'?C.lime:C.muted,184);
const main=box('Workspace',1208,48,24);desktop.appendChild(main);heading(main,'Проекты / Обзор','Найди свою команду',1112);field(main,'Поиск проектов','Найти проект или навык',1112);tags(main,['Все проекты','Хакатоны','Pet-проекты'],1112);text(main,'Проекты рядом',24,C.ink,1112,true);const row=box('Project grid',1112,0,24,null,'HORIZONTAL');main.appendChild(row);await card(row,'EcoTrack — умный город','Хакатон · 3 дня',['Flutter','UI/UX','Python'],'Москва · до 18 мая',544);await card(row,'StudyBuddy','Pet-проект',['Backend','Дизайн'],'Онлайн · без дедлайна',544);
const tokens=box('Foundations / Black White Lime',1440,48,24,C.surface);page.appendChild(tokens);tokens.x=80;tokens.y=desktop.y+1000;text(tokens,'TeamFinder / System 03',48,C.ink,1344,true);text(tokens,'Manrope · 400 / 500 · 90% neutral / 10% lime',24,C.muted,1344);const sw=box('Palette',1344,0,24,null,'HORIZONTAL');tokens.appendChild(sw);for(const [name,value]of Object.entries(C)){const c=box(name,168,16,12,value);sw.appendChild(c);text(c,name,14,['ink','lime'].includes(name)?C.bg:C.ink,136);text(c,'#'+value.toUpperCase(),13,['ink','lime'].includes(name)?C.bg:C.ink,136);}
return {pageId:page.id,frames:frames.map(n=>({id:n.id,name:n.name,width:n.width,height:n.height})),desktopId:desktop.id,foundationsId:tokens.id,createdNodeIds:[page.id,...page.findAll(()=>true).map(n=>n.id)]};
})().then(function(result){ print('Готово: создана страница TeamFinder · System 03'); print(result); }).catch(function(error){ print('Ошибка импорта: '+String(error)); throw error; });

