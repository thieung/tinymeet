// WebKit DOM transport. All model selection and presentation rules live in Blood.
const byId=id=>document.getElementById(id);
const provider=byId("provider"),model=byId("model");
const post=data=>window.webkit.messageHandlers.native.postMessage(data);
function send(action){
 if(provider.value)post({action,terms:byId("terms").value,provider:provider.value,
                        model:action==="provider"?null:model.value});
}
for(const b of document.querySelectorAll("button"))b.onclick=()=>send(b.id);
provider.onchange=()=>send("provider");
model.onchange=()=>send("settings");
let hidden=[];
function show(s){
 if(!provider.options.length)for(const option of s.providers)provider.add(new Option(...option));
 provider.value=s.provider;
 if(model.dataset.provider!==s.provider){
  model.replaceChildren(...s.models.map(option=>new Option(...option)));
  model.dataset.provider=s.provider;
 }
 model.value=s.model;
 model.disabled=s.models.length===1;
 for(const id of hidden)byId(id).hidden=false;
 for(const id of s.hidden)byId(id).hidden=true;
 hidden=s.hidden;
 for(const [id,text] of s.labels)byId(id).textContent=text;
 byId("downloadBar").value=s.percent;
 byId("terms").value=s.terms;
 byId("privacy").classList.toggle("remote",s.remote);
 byId("live").classList.toggle("hide",!s.recording);
 byId("onboard").classList.toggle("loaded",true);
}
function meter(m,s,clock){
 byId("mic").value=m;byId("system").value=s;byId("timer").textContent=clock;
}
post({action:"ready"});
