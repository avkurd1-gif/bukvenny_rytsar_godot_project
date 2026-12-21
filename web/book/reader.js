"use strict";
(async function(){
 const get=id=>document.getElementById(id);
 const shelf=get('shelf'),frame=get('frame'),canvas=get('book'),ctx=canvas.getContext('2d');
 const links=get('links'),sound=get('sound'),art=get('art'),full=get('full');
 const demo=new URLSearchParams(location.search).get('demo')==='1';
 const entries=demo?original.concat(samples):original;
 const orient=matchMedia('(orientation: portrait)'),quiet=matchMedia('(prefers-reduced-motion: reduce)');
 const image=src=>new Promise((resolve,reject)=>{
  const im=new Image(); im.onload=()=>resolve(im); im.onerror=reject; im.src=src;
 });
 const [paper,ink]=await Promise.all([image('/book/journal.webp'),
  Promise.all(brod.map(a=>image('/book/brod/'+a.id+'.webp'))),
  document.fonts.load('400 64px Chronic','Ая'),document.fonts.load('700 64px Chronic','Ая')]);
 const gallery=makeGallery(ink);
 let portrait,model,index=0,H,sketch=-1,raf=0,ac,noise,readOffset=0;
 let current=document.createElement('canvas'),prior=document.createElement('canvas');
 function rustle(){
  if(sound.getAttribute('aria-pressed')!=='true')return;
  try {
   ac??=new (window.AudioContext||window.webkitAudioContext)();
   if(ac.state==='suspended')ac.resume().catch(()=>{});
   if(!noise){
    noise=ac.createBuffer(1,Math.floor(ac.sampleRate*.45),ac.sampleRate);
    const data=noise.getChannelData(0);
    for(let i=0;i<data.length;i++) data[i]=(Math.random()*2-1)*(.72+.27*Math.sin(i/86));
   }
   const src=ac.createBufferSource(),filter=ac.createBiquadFilter(),amp=ac.createGain(),t=ac.currentTime;
   src.buffer=noise;src.playbackRate.value=.96+Math.random()*.1;
   filter.type='bandpass';filter.Q.value=.7;
   filter.frequency.setValueAtTime(1900,t);filter.frequency.exponentialRampToValueAtTime(570,t+.35);
   amp.gain.setValueAtTime(0,t);
   for(const [x,v] of [[.035,.13],[.12,.025],[.19,.18],[.28,.05],[.39,0]])amp.gain.linearRampToValueAtTime(v,t+x);
   src.connect(filter).connect(amp).connect(ac.destination);src.start();
  } catch {sound.hidden=true}
 }
 function flip(direction){
  const start=performance.now(),p=portrait;
  function tick(now){
   const t=Math.max(0,(now-start)/430);
   ctx.drawImage(current,0,0);
   if(t>=1){raf=0;return}
   const r=.5-.5*Math.cos(t*Math.PI),bend=Math.sin(r*Math.PI);
   ctx.save();
   if(direction<0){ctx.translate(W,0);ctx.scale(-1,1)}
   function piece(img,s,w,x,y,width,height){
    if(w<.1||width<.1)return;
    const top=p?71:32,bottom=p?H-94:H-67;
    ctx.save();if(direction<0){ctx.translate(x*2+width,0);ctx.scale(-1,1)}
    ctx.drawImage(img,direction<0?W-s-w:s,top,w,bottom-top,x,y+top,width,height+bottom-top);
    ctx.restore();
   }
   const fold=W/2,leaf=p?W-420:fold-151;
   const top=p?71:32,height=p?H-165:H-99;
   if(p){
    const edge=210+leaf*(1-r);
    piece(prior,210,leaf*(1-r),210,0,leaf*(1-r),0);
    ctx.fillStyle=grad(ctx,edge-135,0,edge+95,0,['#514a3e00','#f7f1e699','#30292288','#312b2400']);
    ctx.globalAlpha=bend;ctx.fillRect(edge-135,top,230,height);
   }else{
    const cosine=Math.cos(Math.PI*r),front=cosine>0,side=front?1:-1;
    const length=leaf*Math.abs(cosine),edge=fold+side*length;
    if(front)piece(prior,fold-leaf,leaf,fold-leaf,0,leaf,0);
    ctx.fillStyle=grad(ctx,edge,0,edge+side*125,0,['#261309aa','#29160b00']);
    ctx.globalAlpha=bend;ctx.fillRect(edge,top,side*125,height);ctx.globalAlpha=1;
    for(let i=0;i<36;i++){
     const a=i/36,b=(i+1)/36,k=front?a:b;
     const lift=bend*(22*Math.sin(a*Math.PI)+a*8);
     piece(front?prior:current,fold+side*k*leaf,leaf/36,fold+side*k*length,-lift,length/36+.8,lift*.8);
    }
    if(length>1){
     ctx.globalAlpha=bend;
     ctx.fillStyle=grad(ctx,fold,0,edge,0,['#392e2399','#e7e1d728','#fffbf370','#56463870']);
     ctx.fillRect(fold,top,side*length,height);
    }
   }
   ctx.restore();raf=requestAnimationFrame(tick);
  }
  raf=requestAnimationFrame(tick);
 }
 function show(target,animate=false,illustration=model.pages[target]?.sketch,offset=model.pages[target]?.offset){
  if(!model.pages[target])return;
  cancelAnimationFrame(raf);
  const direction=Math.sign(target-index);
  index=target;
  sketch=illustration;
  readOffset=offset;
  [prior,current]=[current,prior];
  const zones=render(current.getContext('2d'),paper,ink,model,index,portrait,sketch);
  const page=model.pages[index],focused=document.activeElement?.getAttribute('aria-label');
  const buttons=zones.map(z=>{
   const el=document.createElement(z.close?'a':'button');
   el.setAttribute('aria-label',z.name);el.title=z.name;
   if(z.active)el.setAttribute('aria-current','page');
   Object.assign(el.style,{left:z.x/W*100+'%',width:z.w/W*100+'%',top:z.y/H*100+'%',height:z.h/H*100+'%'});
   if(z.close)el.href='/?menu=1&v=15';
   else if(z.drawing){
    el.className='drawing';
    el.setAttribute('aria-haspopup','dialog');
    el.onclick=()=>gallery.open(sketch,el);
   }
   else el.onclick=()=>{if(index!==z.target)show(z.target,true)};
   return el;
  });
  links.replaceChildren(...buttons);
  buttons.find(b=>b.title===focused)?.focus({preventScroll:true});
  const entry=brod[sketch];
  art.querySelector('span').textContent=entry?'Рисунок '+(sketch+1)+'/'+brod.length:'Рисунки';
  art.title=entry?'Сменить рисунок «'+entry.title+'»':'Показать рисунок';
  art.setAttribute('aria-label',art.title);
  get('desc').textContent='Буква '+page.letter+'. '+(page.index+1)+' из '+page.total+'. '+page.words.map(w=>w[0]).join(', ')+'. '+(entry?.alt||'');
  if(animate&&direction)rustle();
  if(animate&&direction&&!quiet.matches)flip(direction);else ctx.drawImage(current,0,0);
 }
 function fit(){
  if(portrait!==orient.matches){
   const old=model?.pages[index],offset=readOffset;
   portrait=orient.matches;H=portrait?PH:LH;
   model=groups(entries,portrait);
   for(const c of [canvas,current,prior]){c.width=W;c.height=H}
   const next=(model.tabs.find(t=>t.letter===(old?.letter||'Б'))?.index??0)+Math.floor(offset/model.limit);
   show(next,false,old&&sketch!==-1?sketch:undefined,offset);
  }
  // The bookmark hangs past the bottom edge. Keep its tail in the viewport
  // and centre the controls beside it, including on width-limited screens.
  const tail=.19;
  const scale=Math.min(shelf.clientWidth/W,shelf.clientHeight/(H*(1+tail)));
  frame.style.width=W*scale+'px';frame.style.height=H*scale+'px';
  frame.style.marginBottom=H*scale*tail+'px';
  get('tools').style.top='calc(50% + '+(H*scale/2)+'px)';
 }
 art.onclick=()=>show(index,false,(sketch+1)%brod.length,readOffset);
 sound.onclick=()=>{sound.setAttribute('aria-pressed',String(sound.getAttribute('aria-pressed')!=='true'));rustle()};
 full.hidden=!document.fullscreenEnabled;
 full.onclick=async()=>{
  try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()}
  catch{full.hidden=true}
 };
 document.addEventListener('fullscreenchange',()=>{
  full.title=document.fullscreenElement?'Выйти из полноэкранного режима':'На весь экран';
  full.setAttribute('aria-label',full.title);fit();
 });
 let touch=null,block=false;
 frame.addEventListener('pointerdown',e=>{
  block=false;touch=e.isPrimary&&e.button===0?e:null;
 });
 frame.addEventListener('pointercancel',()=>touch=null);
 window.addEventListener('pointerup',e=>{
  if(!touch||touch.pointerId!==e.pointerId)return;
  const dx=e.clientX-touch.clientX,dy=e.clientY-touch.clientY;touch=null;
  if(Math.abs(dx)>Math.max(28,frame.clientWidth*.055)&&Math.abs(dx)>Math.abs(dy)*1.3){
   block=true;show(index-Math.sign(dx),true);
  }
 });
 frame.addEventListener('click',e=>{if(block&&e.detail){e.preventDefault();e.stopPropagation();block=false}},true);
 window.addEventListener('keydown',e=>{
  if(gallery.dialog.open||e.defaultPrevented||e.ctrlKey||e.altKey||e.metaKey)return;
  const target={ArrowRight:index+1,ArrowLeft:index-1,Home:0,End:model.pages.length-1}[e.key];
  if(typeof target==='number'){e.preventDefault();show(target,true)}
 });
 fit();get('progress').hidden=true;
 new ResizeObserver(fit).observe(shelf);
 window.addEventListener('resize',fit);
})().catch(err=>{
 document.getElementById('progress').textContent='Книга не открылась. Обновите страницу.';
 console.error(err);
});
