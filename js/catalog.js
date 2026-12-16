document.addEventListener('equiprent:ready',()=>{
 const grid=document.getElementById('equipmentGrid');if(!grid)return;
 const q=document.getElementById('searchInput'),category=document.getElementById('categoryFilter');
 window.renderCatalog=function(){
  const term=q.value.trim().toLocaleLowerCase(),cat=category.value;
  const matches=Equip.items.filter(i=>(cat==='all'||i.category===cat)&&[i.name,i.category,i.description,i.id].join(' ').toLocaleLowerCase().includes(term));
  grid.replaceChildren();document.getElementById('resultsCount').textContent=`Showing ${matches.length} of ${Equip.items.length} products`;
  document.getElementById('catalogMessage').textContent=matches.length?'':'No results. Try a different equipment name or category.';
  for(const item of matches){
   const available=Validation.remaining(item,Validation.today(),Validation.today(),Equip.history);
   const card=document.createElement('article');card.className='equipment-card';
   card.innerHTML='<div class="equipment-art"><img alt="" loading="lazy"></div><div class="equipment-body"><span class="tag"></span><h3></h3><p></p><div class="card-bottom"><strong class="rate"></strong><span class="stock"></span></div><button type="button" class="btn btn-sky full">Add to cart</button></div>';
   const image=card.querySelector('.equipment-art img');image.src=item.image;image.alt=item.name;card.querySelector('.tag').textContent=item.category;card.querySelector('h3').textContent=item.name;
   card.querySelector('p').textContent=item.description;card.querySelector('.rate').textContent=Pricing.money(item.rate)+'/day';
   card.querySelector('.stock').textContent=`${available} available today / ${item.stock} total`;
   const btn=card.querySelector('button');btn.disabled=available===0;btn.textContent=available?'Add to cart':'Unavailable today';
   btn.addEventListener('click',()=>{
    const row=Equip.cart.find(r=>r.id===item.id),today=Validation.today();
    if(row){const next={...row,quantity:row.quantity+1};if(!Validation.available(next,item,Equip.history)){alert('Not enough available stock for selected dates.');return}row.quantity++}
    else{const next={id:item.id,quantity:1,start:today,end:today};if(!Validation.available(next,item,Equip.history)){alert('No stock available today.');return}Equip.cart.push(next)}
    Equip.saveCart();location.href='index.html#cart';
   });grid.append(card);
  }
 };renderCatalog();
});