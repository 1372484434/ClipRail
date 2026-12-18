import { recommendedSystem } from './platform.mjs';

const system = recommendedSystem(navigator);
const repositories = {
  mac: 'https://github.com/1372484434/ClipRail',
  windows: 'https://github.com/1372484434/ClipRail-Windows'
};
const repository = repositories[system || 'mac'];
const displayOrder = system === 'windows' ? ['windows','mac'] : ['mac','windows'];
const osName = {mac:'Mac', windows:'Windows'};
const $ = id => document.getElementById(id);
const desktop = $('desktop'), wall = $('wallpaper'), rail = $('rail');
const dialog = $('dialog'), body = $('body'), crop = $('cropArea');
const cn = new URLSearchParams(location.search).get('lang') !== 'en';
let english = !cn, mode = 'screen', cards = [], timer, next = 0;
const t = (zh, en) => english ? en : zh;
const node = (type, text, className) => {
  const el = document.createElement(type);
  if (text) el.textContent = text;
  if (className) el.className = className;
  return el;
};
const note = () => t('周末去露营\n07:30 湖边集合\n带上相机和咖啡', 'Weekend camping\nMeet at 7:30 by the lake\nCamera, coffee, tent');
const label = item => item.sample ? note() : item.value || t(item.zh, item.en);
const fallback = () => t('试试下方的截屏按钮，或点击上方卡片复制', 'Try a capture below, or click a card to copy it');
function hint(message = fallback()) {
  clearTimeout(timer);
  $('hint').textContent = message;
  if (message !== fallback()) timer = setTimeout(() => hint(), 3400);
}
function showRail(show) {
  rail.classList.toggle('up', !show);
  document.querySelector('[data-do=hide]').setAttribute('aria-expanded', String(show));
}
// Move the actual anchor so the visual and keyboard order agree.
if (system) {
  const primary = $(system);
  const tag = node('span', '', 'recommendation');
  tag.dataset.cn = '推荐';
  tag.dataset.en = 'Recommended';
  primary.append(tag);
  primary.classList.add('recommended');
  $('downloads').prepend(primary);
}
$('source').href = repository;
function updateLanguage() {
  document.documentElement.lang = t('zh-CN','en');
  document.title = t('ClipRail · Mac 和 Windows 截图工具','ClipRail · Screenshots for Mac and Windows');
  document.querySelectorAll('[data-cn]').forEach(el => el.textContent = t(el.dataset.cn,el.dataset.en));
  document.querySelectorAll('[data-tip]').forEach(el => el.setAttribute('aria-label',t(el.dataset.tip,el.dataset.etip)));
  $('language').lastElementChild.textContent = t('EN','中文');
  const mac = t('macOS 14+ · v0.1.0 未公证', 'macOS 14+ · v0.1.0 · Not notarized');
  const win = t('Windows 10 / 11 · v0.1.0 未签名', 'Windows 10 / 11 · v0.1.0 · Unsigned');
  const neutral = t('桌面开发版 v0.1.0 · 安装说明', 'Desktop preview v0.1.0 · Install guide');
  const info = system === 'mac' ? mac : system === 'windows' ? win : neutral;
  $('requirements').textContent = info;
  $('requirements').parentElement.setAttribute('aria-label', t('安装说明 · ', 'Installation guide · ') + info);
  $('source').setAttribute('aria-label', system === 'windows' ? 'ClipRail for Windows · GitHub' : 'ClipRail · GitHub');
  $('mac').title = t('macOS 14+ · DMG · 开发版未公证', 'macOS 14+ · DMG · Not notarized');
  $('windows').title = t('Windows 10 / 11 · ZIP · 开发版未签名', 'Windows 10 / 11 · ZIP · Unsigned');
  clock(); hint(); render();
}
function clock() {
  $('clock').textContent = new Date().toLocaleTimeString(t('zh-CN','en-GB'),{hour:'2-digit',minute:'2-digit',hour12:false});
}
function reset() {
  cards = [
    {type:'photo',src:'assets/lake.jpg',zh:'雪山与湖泊的日落',en:'Alpine lake sunset'},
    {type:'text',sample:true},
    {type:'photo',src:'assets/cat.jpg',zh:'花丛里的小橘猫',en:'Ginger kitten in the daisies'},
    {type:'link',value:repository}
  ];
  next=0; showRail(true); setMode('screen'); hint(); render();
}
function add(item) {
  cards.push(item);
  if(cards.length>12) cards.shift();
  showRail(true); render(item);
  hint(t('已挂上 · 点击卡片复制，点 × 取下','On the rail · Click to copy, × to remove'));
}
function render(added) {
  const strip = $('clips');
  strip.replaceChildren();
  const w = desktop.clientWidth, max = w <= 760 ? 3 : 5;
  const live = w <= 760 && !next && cards.length === 4 && cards[3].type==='link' ? cards.slice(0,3) : cards.slice(-max);
  live.forEach((item,i) => {
    const hanger = node('div','','hanger');
    const btn = node('button','', 'card '+item.type);
    btn.title = t('点击复制 · ','Click to copy · ')+label(item);
    btn.setAttribute('aria-label',btn.title);
    btn.draggable=true;
    btn.ondragstart = e => {
      const value = item.src ? new URL(item.src,document.baseURI).href : label(item);
      e.dataTransfer.setData('text/plain',value);
      if (item.src || item.type === 'link') e.dataTransfer.setData('text/uri-list',value);
    };
    if (item.src) {
      const image = node('img');
      image.src=item.src; image.alt=label(item); image.draggable=false; btn.append(image);
    } else if (item.type==='link') {
      const tag = node('span','','linkCard');
      tag.append($('source').firstElementChild.cloneNode(true),node('b','github.com'),node('small',system === 'windows' ? 'ClipRail-Windows' : 'ClipRail'));
      btn.append(tag);
    } else {
      const page = node('span','','paper');
      const [title,...lines] = label(item).split('\n');
      page.append(node('strong',title),document.createTextNode(lines.join('\n')));btn.append(page);
    }
    btn.onclick = () => copy(item);
    const remove = node('button','×','remove');
    remove.setAttribute('aria-label',t('取下','Remove')+' '+label(item));
    remove.onclick = () => {
      cards=cards.filter(c=>c!==item); next++;render();
      hint(cards.length?t('已取下卡片','Card removed'):t('绳上空了，试试截屏','All clear. Try a capture.'));
    };
    hanger.style.setProperty('--tilt',[-4,3,-2.5,4,-3][i]+'deg');
    hanger.style.setProperty('--pin',[5,-5,3,-4,2][i]+'deg');
    if (added && added!==item) hanger.style.animation='none';
    hanger.append(btn,remove);strip.append(hanger);
  });
  const card = strip.firstElementChild;
  if (!card) return;
  const cw = card.offsetWidth, hw=rail.querySelector('svg').getBoundingClientRect().height;
  [...strip.children].forEach((el,i) => {
    const u=.5+(i-(live.length-1)/2)*cw*1.19/w;
    const sag = hw*(1+188*u*(1-u))/60;
    el.style.setProperty('--y',(sag+cw*.042-2)+'px');
  });
}
function asPNG(src) {
  return new Promise((resolve,reject)=>{
    const image = new Image();
    image.onload = () => {
      const canvas=node('canvas');canvas.width=image.naturalWidth;canvas.height=image.naturalHeight;
      canvas.getContext('2d').drawImage(image,0,0);
      canvas.toBlob(b=>b?resolve(b):reject(),'image/png');
    };
    image.onerror=reject;image.src=src;
  });
}
async function copy(item) {
  if (dialog.open) dialog.close();
  showRail(true);
  try {
    if (item.src) await navigator.clipboard.write([new ClipboardItem({'image/png':asPNG(item.src)})]);
    else await navigator.clipboard.writeText(label(item));
    hint(t('已复制到剪贴板','Copied to clipboard'));
  } catch {
    panel(t('手动复制','Copy manually'));
    body.append(node('p',t('浏览器未允许自动复制，请手动选取内容或保存图片。','Your browser blocked copying. Select the text or save the image.')));
    if (item.src) {
      const save=node('a',t('保存图片','Save image'));save.href=item.src;save.download=item.src.endsWith('jpg')?'ClipRail.jpg':'ClipRail.png';body.append(save);
    } else {
      const field=node('textarea');field.value=label(item);field.readOnly=true;body.append(field);field.select();
    }
  }
}
function setMode(value) {
  mode=value;
  document.querySelectorAll('[data-mode]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.mode===mode)));
  hint(({screen:fallback(),window:t('按「截屏」截取示例窗口','Capture a sample window'),crop:t('按「截屏」后，拖出一块区域','Press Capture, then drag to select an area')})[mode]);
}
function shoot(rect) {
  if(!wall.naturalWidth) {hint(t('壁纸加载中，请稍后再试','Wallpaper loading. Try again in a moment.'));return}
  if(mode==='crop'&&!rect) {
    crop.hidden=false;$('box').hidden=true;
    crop.querySelector('.cropHint').textContent=t('拖动选取一块壁纸，松开截取','Drag over the wallpaper to capture');
    return;
  }
  const canvas=node('canvas'), c=canvas.getContext('2d');
  const W=wall.clientWidth,H=wall.clientHeight;
  const scale=Math.max(W/wall.naturalWidth,H/wall.naturalHeight);
  const x=(W-wall.naturalWidth*scale)*(W<=760?.65:.5),y=(H-wall.naturalHeight*scale)/2;
  const box=rect||{left:0,top:0,width:W,height:H};
  const d=Math.min(2,1440/Math.max(box.width,box.height));
  canvas.width=Math.max(1,Math.round(d*box.width));canvas.height=Math.max(1,Math.round(d*box.height));
  c.scale(d,d);
  c.drawImage(wall,x-box.left,y-box.top,wall.naturalWidth*scale,wall.naturalHeight*scale);
  if(mode==='window') {
    canvas.width=880;canvas.height=560;
    c.drawImage(wall,0,0,880,560);
    c.fillStyle='#e5edf8';c.fillRect(0,0,880,55);
    ['#fb645e','#fdbb32','#31c844'].forEach((color,i)=>{c.beginPath();c.arc(28+31*i,27,10,0,Math.PI*2);c.fillStyle=color;c.fill()});
    c.fillStyle='#223655';c.font='600 21px sans-serif';c.textAlign='center';c.fillText('ClipRail',440,35);
    c.fillStyle='white';c.font='bold 100px sans-serif';c.fillText('ClipRail',440,315);
  }
  if(!matchMedia('(prefers-reduced-motion: reduce)').matches) $('flash').animate([{opacity:.72},{opacity:0}],{duration:300});
  const n=++next;
  add({type:'photo',src:canvas.toDataURL('image/png'),zh:'模拟截图 '+n,en:'Capture '+n});
}
let start;
function select(e) {
  const b=$('box'),x=Math.max(0,Math.min(e.clientX,crop.clientWidth)),y=Math.max(0,Math.min(e.clientY,crop.clientHeight));
  const rect={left:Math.min(x,start.x),top:Math.min(y,start.y),width:Math.abs(x-start.x),height:Math.abs(y-start.y)};
  for(const key in rect)b.style[key]=rect[key]+'px';
  b.hidden=false;return rect;
}
crop.onpointerdown=e=>{
  if(e.target!==crop)return;
  start={x:e.clientX,y:e.clientY};crop.setPointerCapture(e.pointerId);select(e);
};
crop.onpointermove=e=>{if(start)select(e)};
crop.onpointerup=e=>{
  if(!start)return;
  const rect=select(e);start=null;
  if(rect.width<12||rect.height<12)return;
  crop.hidden=true;shoot(rect);
};
crop.onpointercancel=()=>{start=null;crop.hidden=true};
function panel(title){
  body.replaceChildren(node('h2',title));if(!dialog.open)dialog.showModal();
}
function newNote(){
  panel(t('挂一张便签','Add a note'));
  const input=node('textarea');input.rows=4;input.maxLength=240;
  input.placeholder=t('第一行会成为标题…','First line becomes the title…');
  input.setAttribute('aria-label',input.placeholder);
  const save=node('button',t('挂到绳上','Hang on rail'),'ok');
  save.onclick=()=>{const value=input.value.trim();if(!value){input.focus();return}dialog.close();next++;add({type:'text',value})};
  input.onkeydown=e=>{if(e.key==='Enter'&&(e.metaKey||e.ctrlKey)){e.preventDefault();save.click()}};
  body.append(input,save);input.focus();
}
function search(){
  panel(t('搜索卡片','Search cards'));
  const q=node('input'),results=node('div');results.id='results';
  q.type='search';q.placeholder=t('搜索便签、链接或示例图片名','Search notes, links or image names');q.setAttribute('aria-label',q.placeholder);
  q.oninput=()=>{
    results.replaceChildren();
    const words=q.value.trim().toLowerCase().split(/\s+/);
    [...cards].reverse().filter(item=>words.every(s=>label(item).toLowerCase().includes(s))).forEach(item=>{
      const button=node('button',label(item));button.onclick=()=>copy(item);results.append(button);
    });
    if(!results.childElementCount) results.append(node('p',t('没有匹配的卡片','No matches')));
  };
  q.onkeydown=e=>{if(e.key==='Enter'&&!e.isComposing){e.preventDefault();results.querySelector('button')?.click()}};
  body.append(q,results);q.oninput();q.focus();
}
function help() {
  panel(t('试试这条截图绳','Try the rail'));
  body.append(
    node('p',t('用底部工具栏截取壁纸、示例窗口或自选区域。点便签写几行字，用放大镜查找卡片。',
      'Use the toolbar to capture the wallpaper, a sample window or a selection. Write a note or search your cards.')),
    node('p',t('点击卡片复制，点 × 取下。用右上角的叠片图标收起或展开。刷新网页会清空演示内容。',
      'Click to copy. Use × to remove a card or the stack icon to hide the rail. Reload to clear the demo.'))
  );
  const keys = {
    mac: t('用 ⇧⌘4 截图，⌃⌥T 显示或隐藏卡片，⌃⌥F 搜索图片中的文字。',
      'Press ⇧⌘4 to capture, ⌃⌥T to toggle the rail and ⌃⌥F to search text in images.'),
    windows: t('用 Ctrl + Alt + S 截图标注，Ctrl + Alt + T 显示或隐藏卡片。右键图片选择「按步骤分享」，按点选顺序导出。',
      'Use Ctrl + Alt + S for capture and markup, Ctrl + Alt + T to toggle the rail. Right-click a picture and choose Share in steps to export images in click order.')
  };
  for (const os of displayOrder) body.append(node('h3', osName[os]),node('p',keys[os]));
  body.append(node('small',t('网页演示只使用页面素材和你输入的内容，不读取桌面和剪贴板历史。',
    'This demo only uses page artwork and text you enter. It never reads your desktop or clipboard history.')));
}

function externalLink(text, href) {
  const a = node('a',text);
  a.href = href; a.target = '_blank'; a.rel = 'noopener';
  return a;
}
function about(){
  panel(t('安装 ClipRail','Install ClipRail'));
  const guides = {
    mac: {
      title: 'Mac · macOS 14+',
      details: t('支持 Apple 芯片和 Intel。退出 Tendedero，打开 DMG，把 ClipRail 拖入「应用程序」。可在 Mac 上离线搜索截图中的文字。',
        'For Apple silicon and Intel Macs. Quit Tendedero, open the DMG and drag ClipRail into Applications. Search text in screenshots locally.'),
      warning: t('此开发版仅使用本地临时签名，未经 Apple 公证。也可用 Xcode 从源码构建。',
        'This ad hoc build is not notarized by Apple. You can also build it from source in Xcode.'),
      upstream: 'Tendedero 2.2.0', url: 'https://github.com/alejandrobujan/tendedero/tree/v2.2.0'
    },
    windows: {
      title: 'Windows 10 / 11',
      details: t('需要 .NET Framework 4.8。完整解压 ZIP，双击 ClipRail.exe。右键任务栏通知区域的图标，选择「按步骤分享」。',
        'Requires .NET Framework 4.8. Extract the ZIP and run ClipRail.exe. Right-click the tray icon and choose Share in steps.'),
      warning: t('开发版未签名，Windows 可能提示未知发布者。剪贴板图片自动保存默认关闭。',
        'This build is unsigned. Windows may show an unknown publisher warning. Saving clipboard images is off by default.'),
      upstream: 'Pegline', url: 'https://github.com/2829632740/Pegline'
    }
  };
  for (const os of displayOrder) {
    const guide = guides[os];
    const links = node('small');
    links.append(externalLink('GitHub', repositories[os]), t(' · 基于 ', ' · Based on '),
      externalLink(guide.upstream, guide.url),' · MIT');
    body.append(node('h3',guide.title), node('p',guide.details), node('p',guide.warning,'warning'), links);
  }
  const sums = node('a', t('下载校验值（SHA-256）','Download checksums (SHA-256)'), 'checksums');
  sums.href = 'files/SHA256SUMS.txt';
  sums.download = 'SHA256SUMS.txt';
  body.append(sums);
}
const actions={note:newNote,search,help,about,reset,shoot:()=>shoot(),hide:()=>showRail(rail.classList.contains('up')),language:()=>{english=!english;updateLanguage()},cancel:()=>{start=null;crop.hidden=true}};
document.querySelectorAll('[data-do]').forEach(btn=>btn.addEventListener('click',actions[btn.dataset.do]));
document.querySelectorAll('[data-mode]').forEach(btn=>btn.onclick=()=>setMode(btn.dataset.mode));
document.addEventListener('copy', () => {
  const selection = window.getSelection();
  if (dialog.open || !selection || !document.querySelector('.hero').contains(selection.anchorNode)) return;
  const value = selection.toString().trim().slice(0,240);
  if (value) { next++; add({type:'text',value}); }
});
document.addEventListener('keydown',e=>{
  if(dialog.open)return;
  if(e.key==='Escape'){actions.cancel();return}
  if(e.altKey&&e.ctrlKey&&['KeyT','KeyF'].includes(e.code)){
    e.preventDefault();if(e.code==='KeyT')actions.hide();else search();
  }
});
dialog.onclick=e=>{if(e.target===dialog&&(e.clientX<dialog.getBoundingClientRect().left||e.clientX>dialog.getBoundingClientRect().right||e.clientY<dialog.getBoundingClientRect().top||e.clientY>dialog.getBoundingClientRect().bottom))dialog.close()};
let resize;
window.onresize=()=>{clearTimeout(resize);resize=setTimeout(()=>render(),100)};
$('mac').onclick = () => hint(t('Mac 开发版未公证 · 打开 DMG 拖入「应用程序」','Not notarized · Open the DMG and drag ClipRail to Applications'));
$('windows').onclick = () => hint(t('Windows 开发版未签名 · 解压后运行 ClipRail.exe','Unsigned · Extract the ZIP and run ClipRail.exe'));
reset();updateLanguage();setInterval(clock,10000);
