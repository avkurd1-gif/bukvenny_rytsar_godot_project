"use strict";
// Keep the enlarged drawing independent of the book, including its current page.
function makeGallery(images){
 const get=id=>document.getElementById(id);
 const dialog=get('gallery'),area=get('area'),sheet=get('sheet'),study=get('study');
 const zoom=get('zoom'),marks=get('marks'),close=get('return');
 let index=0,large=false,x=0,y=0,scale=1,drag=null,anchor=null;
 const buttons=brod.map((entry,i)=>{
  const button=document.createElement('button');
  button.title=entry.title;
  button.setAttribute('aria-label',entry.title);
  button.onclick=()=>select(i);
  return button;
 });
 marks.replaceChildren(...buttons);
 function layout(){
  if(!dialog.open)return;
  const image=images[index],w=area.clientWidth,h=area.clientHeight;
  if(w<17||h<19)return;
  const fit=Math.min((w-16)/image.width,(h-18)/image.height);
  const a=fit*image.width,b=fit*image.height;
  scale=large?Math.max(2.15,Math.min(3.2,Math.max(w/a,h/b))):1;
  sheet.style.width=a*scale+'px';sheet.style.height=b*scale+'px';
  sheet.style.left=(w-a*scale)/2+'px';sheet.style.top=(h-b*scale)/2+'px';
  const limit=(v,d)=>Math.min(Math.max(0,d),Math.max(-Math.max(0,d),v));
  x=limit(x,(a*scale-w)/2);y=limit(y,(b*scale-h)/2);
  sheet.style.transform='translate('+x+'px,'+y+'px)';
  area.classList.toggle('loupe',large);
  zoom.setAttribute('aria-pressed',String(large));
  zoom.title=large?'Показать целиком':'Приблизить рисунок';
  zoom.setAttribute('aria-label',zoom.title);
 }
 function select(i){
  index=(i+brod.length)%brod.length;
  x=y=0;large=false;drag=null;
  study.src=images[index].src;study.alt=brod[index].alt;
  buttons.forEach((b,k)=>b.setAttribute('aria-current',String(k===index)));
  get('galleryStatus').textContent=brod[index].title+'. '+(index+1)+' из '+brod.length;
  layout();
 }
 function magnify(event){
  large=!large;x=y=0;layout();
  if(large&&event){
   const b=area.getBoundingClientRect();
   x=(b.left+b.width/2-event.clientX)*(scale-1);
   y=(b.top+b.height/2-event.clientY)*(scale-1);
   layout();
  }
 }
 area.addEventListener('pointerdown',e=>{
  if(!e.isPrimary||e.button!==0){drag=null;return}
  drag={id:e.pointerId,x:e.clientX,y:e.clientY,dx:x,dy:y,hit:e.target===sheet};
  area.setPointerCapture(e.pointerId);
 });
 area.addEventListener('pointermove',e=>{
  if(!large||!drag||e.pointerId!==drag.id)return;
  x=drag.dx+e.clientX-drag.x;y=drag.dy+e.clientY-drag.y;layout();
 });
 area.addEventListener('pointercancel',()=>drag=null);
 area.addEventListener('pointerup',e=>{
  if(!drag||drag.id!==e.pointerId)return;
  const dx=e.clientX-drag.x,dy=e.clientY-drag.y,hit=drag.hit;
  drag=null;
  if(!large&&Math.abs(dx)>32&&Math.abs(dx)>Math.abs(dy)*1.3)select(index-Math.sign(dx));
  else if(Math.hypot(dx,dy)<8){
   if(hit||large)magnify(e);else dialog.close();
  }
 });
 zoom.onclick=()=>magnify();
 close.onclick=()=>dialog.close();
 dialog.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.altKey||e.metaKey)return;
  if(e.key==='Escape'&&large){e.preventDefault();magnify();return}
  const i={ArrowLeft:index-1,ArrowRight:index+1,Home:0,End:brod.length-1}[e.key];
  if(typeof i==='number'){e.preventDefault();select(i)}
 });
 dialog.addEventListener('close',()=>{
  drag=null;
  if(anchor?.isConnected)anchor.focus({preventScroll:true});
  anchor=null;
 });
 new ResizeObserver(layout).observe(area);
 return {dialog,open:(i,el)=>{
  if(!images[i])return;
  anchor=el;
  dialog.showModal();
  select(i);
 }};
}
