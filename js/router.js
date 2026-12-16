
(function(){
 const pages=['index','catalog','cart','reservation','confirmation','rentals','about'];
 function show(){const name=location.hash.slice(1);const current=pages.includes(name)?name:'index';
  document.querySelectorAll('.spa-page').forEach(section=>{section.hidden=section.dataset.page!==current});
  document.title=(current==='index'?'Home':current.charAt(0).toUpperCase()+current.slice(1))+' | EquipRent';
 }
 // Called before DOMContentLoaded so page modules initialize against the selected section.
 show();window.addEventListener('hashchange',()=>location.reload());
})();
