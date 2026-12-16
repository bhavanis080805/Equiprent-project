document.addEventListener('equiprent:ready',()=>{
 const search=document.getElementById('searchInput'),cat=document.getElementById('categoryFilter');if(!search)return;
 for(const name of [...new Set(Equip.items.map(i=>i.category))]){const o=document.createElement('option');o.value=name;o.textContent=name;cat.append(o)}
 const run=()=>window.renderCatalog();search.addEventListener('input',run);search.addEventListener('search',run);cat.addEventListener('change',run);
 document.getElementById('searchButton').addEventListener('click',run);
 document.getElementById('clearFilters').addEventListener('click',()=>{search.value='';cat.value='all';run();search.focus()});
});