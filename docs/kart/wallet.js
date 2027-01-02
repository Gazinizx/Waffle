'use strict';
const $=id=>document.getElementById(id),content=$('content'),sheet=$('sheet');
const esc=value=>String(value??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const money=value=>Number(value).toLocaleString('tr-TR',{style:'currency',currency:'TRY'});
const notice=message=>$('notice').textContent=message;
let db,account,revision=0,timer;
const current=(v)=>revision===v;
function stop(){
 clearInterval(timer);
 if(sheet.open)sheet.close();
 sheet.replaceChildren();
}
function begin(name){
 stop();revision++;notice('');content.replaceChildren();
 $('profile').hidden=!account||name==='profile';
 return revision;
}
function openSheet(html){
 sheet.innerHTML=html+'<button class="full link" id="dismiss">Kapat</button>';
 $('dismiss').onclick=stop;sheet.showModal();
}
sheet.addEventListener('cancel',()=>{clearInterval(timer);sheet.replaceChildren()});
function login(register=false){
 const v=begin('login');
 content.innerHTML=`<section class="ticket"><span class="eyebrow">SADAKAT KARTIM</span>
 <h1>Damgaların hep yanında</h1><p>Uygulama yüklemeden damga topla. Kartın dolunca ödülünü kasada kullan.</p></section>
 <form id="auth" class="box"><h2>${register?'Hesap oluştur':'Kartımı aç'}</h2>
 <p>${register?'Bu hesabı uygulamada da kullanabilirsin.':'Tatlı Krizim hesabın varsa aynı bilgilerle giriş yap.'}</p>
 ${register?'<label>Ad soyad<input name="fullName" autocomplete="name" maxlength="100" required></label><label>Telefon<input type="tel" name="phone" maxlength="24" required autocomplete="tel"></label>':''}
 <label>E-posta<input type="email" name="email" required autocomplete="email"></label>
 <label>Şifre<input type="password" name="password" required ${register?'minlength="8" placeholder="En az 8 karakter" autocomplete="new-password"':'autocomplete="current-password"'}></label>
 ${register?'<p>Belgeleri açıp sonuna kadar oku ve ayrı ayrı onayla.</p><div id="docs"></div>':''}
 <p id="feedback" role="alert"></p>
 <button class="full" id="submit">${register?'Hesap oluştur':'Giriş yap'}</button>
 <button type="button" class="full link" id="switch">${register?'Zaten hesabım var':'İlk kez mi geldin? Hesap oluştur'}</button></form>
 <small>Ortak bir cihazdaysan işlem sonunda Profilim’den çıkış yap.</small>`;
 const form=$('auth'),checks=new Set(),keys=['notice','transfer','terms'];
 $('switch').onclick=()=>login(!register);
 function drawChecks(){
   $('docs').replaceChildren();
   for(const key of keys){
     const b=document.createElement('button');
     b.type='button';b.className='doc '+(checks.has(key)?'ok':'light');
     b.textContent=(checks.has(key)?'✓ ':'› ')+legal[key].title;
     b.onclick=()=>{
       openSheet(`<h2 id="heading">${esc(legal[key].title)}</h2>
       <div id="reading" tabindex="0">${legal[key].sections.map(([title,body])=>`<h3>${esc(title)}</h3><p>${esc(body)}</p>`).join('')}</div>
       <button id="accept" class="full" disabled>${key==='terms'?'Okudum ve kabul ediyorum':'Okudum, bilgilendirildim'}</button>`);
       const box=$('reading'),button=$('accept');
       box.onscroll=()=>{if(box.scrollTop+box.clientHeight>=box.scrollHeight-2)button.disabled=false};
       box.onscroll();
       button.onclick=()=>{checks.add(key);stop();drawChecks()};
     };
     $('docs').append(b);
   }
 }
 if(register){
   drawChecks();
   form.oninput=e=>{if(e.target.name!=='password'&&checks.size){checks.clear();drawChecks()}};
 }
 form.onsubmit=async e=>{
   e.preventDefault();if(form.inert)return;
   const f=form.elements,credentials={email:f.email.value.trim(),password:f.password.value};
   const info=$('feedback');info.textContent='';
   if(register){
     const name=f.fullName.value.trim(),phone=f.phone.value.trim();
     if(name.length<2||!/^\+?\d{10,15}$/.test(phone.replace(/[\s().-]/g,''))){info.textContent='Ad soyad ve telefon numaranı kontrol et.';return}
     if(checks.size!==3){info.textContent='Üç kayıt belgesini de tamamla.';return}
     credentials.options={data:{
       full_name:name,phone,account_type:'customer',
       registration_documents:{version:legal.version,notice_read:true,transfer_read:true,terms_accepted:true}
     }};
     if(location.protocol==='https:')credentials.options.emailRedirectTo=location.origin+location.pathname;
   }
   form.inert=true;info.textContent='Lütfen bekle…';
   try{
     const {data,error}=register?await db.auth.signUp(credentials):await db.auth.signInWithPassword(credentials);
     if(!current(v))return;
     if(error)throw error;
     if(!data.session){
       login();notice('E-postandaki doğrulama bağlantısını aç. Sonra bu sayfaya dönüp giriş yap.');return;
     }
     account=data.session.user;await wallet();
   }catch(err){
     info.textContent=err.code==='email_not_confirmed'?'Önce e-posta adresini doğrula.':err.status===429?'Çok fazla istek gönderildi. Biraz bekle.':register?'Kayıt tamamlanamadı. Bilgilerini kontrol et veya mevcut hesabınla giriş yap.':'Giriş yapılamadı. E-posta, şifre ve bağlantını kontrol et.';
   }finally{form.inert=false}
 };
}
$('profile').onclick=()=>{
 begin('profile');
 content.innerHTML=`<section class="box"><h1>Profilim</h1><p>${esc(account.email)}</p><button class="full" id="back">Kartlarıma dön</button>
 <button class="link full" id="logout">Çıkış yap</button></section>`;
 $('back').onclick=()=>wallet();
 $('logout').onclick=async()=>{
   try{
     const {error}=await db.auth.signOut({scope:'local'});if(error)throw error;
     account=null;login();
   }catch{notice('Çıkış yapılamadı. Yeniden dene.')}
 };
};
async function rpc(name,args){
 const {data,error}=await db.rpc(name,args);
 if(error||data==null)throw error||Error('empty');
 return data;
}
async function wallet(message=''){
 const v=begin('wallet');
 notice(message);
 content.innerHTML='<p>Kartlar yükleniyor…</p>';
 try{
   const cards=await rpc('my_stamp_cards',{p_business_id:null});
   if(!current(v))return;
   cards.sort((a,b)=>b.rewards.length-a.rewards.length||b.progress/b.goal-a.progress/a.goal);
   content.innerHTML=`<div class="row"><h2>Kartlarım</h2><button id="refresh" class="link">Yenile ↻</button></div>
   ${cards.length?'':'<p class="box">Bu hesap için gösterilecek kart yok. İşletmenin kart programını açtığından emin ol.</p>'}`;
   $('refresh').onclick=()=>wallet();
   if(cards.length>1){
     const search=document.createElement('input');
     search.type='search';search.placeholder='İşletme ara';search.setAttribute('aria-label','İşletme ara');
     const empty=document.createElement('p');empty.hidden=true;empty.textContent='Eşleşen işletme yok.';
     search.oninput=()=>{
       const term=search.value.trim().toLocaleLowerCase('tr-TR');
       let matches=0;
       content.querySelectorAll('section').forEach((section,i)=>{
         section.hidden=!cards[i].name.toLocaleLowerCase('tr-TR').includes(term);
         if(!section.hidden)matches++;
       });
       empty.hidden=matches>0;
     };
     content.append(search,empty);
   }
   for(const c of cards){
     const section=document.createElement('section');
     const remaining=c.goal-c.progress;
     const cols=Math.ceil(c.goal/Math.ceil(c.goal/5));
     section.innerHTML=`<article class="ticket">
       <span class="eyebrow">${c.enabled?'DAMGA KARTI':'ARA VERİLDİ'}</span><h1>${esc(c.name)}</h1>
       <p>${esc(c.reward)}</p>
       <div class="spots" aria-hidden="true" style="--cols:${cols}">${Array.from({length:c.goal},(_,i)=>i<c.progress?'<span class="filled">✓</span>':`<span>${i+1===c.goal?'★':i+1}</span>`).join('')}</div>
       <div class="row"><b>${c.progress} / ${c.goal} damga</b><small>${remaining} damga kaldı</small></div>
       <div class="rule"><small>${c.enabled?(c.minimum>0?money(c.minimum)+' ve üzeri her alışverişe 1 damga.':'Her alışverişe 1 damga.'):'Damgaların ve ödüllerin korunuyor.'}</small></div>
       ${c.enabled?'<button class="full earn">Damga kodu göster</button>':''}
     </article>
     ${c.rewards.map(r=>`<article class="box reward"><small>★ ÖDÜL BİLETİ · ${esc(c.name)}</small><h2>${esc(r.reward)}</h2><button class="use full">Ödülü kullan</button></article>`).join('')}`;
     const earn=section.querySelector('.earn');
     if(earn)earn.onclick=()=>issue(c,null,v);
     section.querySelectorAll('.use').forEach((b,i)=>b.onclick=()=>issue(c,c.rewards[i],v));
     content.append(section);
   }
   const footer=document.createElement('div');
   footer.innerHTML=`<p class="box">Mağazada ödeme yaparken kodunu göster. Uygun internet siparişleri tamamlanınca damgan otomatik eklenir.</p>`;
   content.append(footer);
 }catch{
   if(!current(v))return;
   content.innerHTML='<p>Kartların yüklenemedi.</p><button id="retry">Tekrar dene</button>';
   $('retry').onclick=()=>wallet();
 }
}
async function issue(card,reward,v){
 if(sheet.open||!current(v))return;
 const heading=reward?'Ödül kodun':'Damga kodun';
 openSheet(`<h2 id="heading">${heading}</h2><p>${esc(card.name)}</p><div id="live" role="status">Kod hazırlanıyor…</div>`);
 const live=$('live'),active=()=>current(v)&&sheet.open&&live.isConnected;
 try{
   const args={p_business_id:card.business_id};
   const result=await rpc('issue_stamp_code',{...args,p_reward_id:reward?.id??null});
   if(!active())return;
   if(!/^\d{8}$/.test(result.code)||!Number.isFinite(Date.parse(result.expires_at)))throw Error('format');
   live.innerHTML=`<p>${reward?esc(reward.reward)+' · Ödülünü teslim alırken göster.':'Ödeme sırasında kasiyere göster.'}</p><div class="code">${result.code.slice(0,4)} ${result.code.slice(4)}</div>
   <p id="remaining"></p><small>Kodu sadece kasada göster. Ekran görüntüsünü paylaşma. Yeni kod oluşturursan önceki kod geçersiz olur.</small><p id="poll"></p>`;
   let checking=false,next=0;
   async function tick(){
     if(!active())return;
     const left=Math.ceil((Date.parse(result.expires_at)-Date.now())/1000);
     $('remaining').textContent=left>0?'Kalan süre '+Math.floor(left/60)+':'+String(left%60).padStart(2,'0'):'Süre doldu';
     if(left<=0)live.querySelector('.code').textContent='—';
     if(checking||Date.now()<next||document.hidden)return;
     checking=true;next=Date.now()+3000;
     try{
       const status=await rpc('stamp_code_status',{...args,p_code:result.code});
       if(!active())return;
       if(status==='used'){await wallet(reward?'Ödülün teslim edildi. Afiyet olsun!':'Damgan eklendi!');return}
       if(status==='expired'||left<=0){clearInterval(timer);live.innerHTML='<p>Kodun süresi doldu veya kod yenilendi. Kapatıp yeni kod oluşturabilirsin.</p>';return}
       $('poll').textContent='Kasa onayı bekleniyor…';
     }catch{if(active())$('poll').textContent='Bağlantı bekleniyor. İşlemi tekrarlamadan kartını yenile.'}
     finally{checking=false}
   }
   timer=setInterval(tick,1000);tick();
 }catch{if(active())live.textContent='Kod oluşturulamadı. Kartını yenileyip tekrar dene.'}
}
async function init(){
 db=window.supabase.createClient(SUPABASE_URL,SUPABASE_KEY,{auth:{storageKey:'tk-customer-wallet-v1'}});
 db.auth.onAuthStateChange((event,session)=>{
   if(event==='SIGNED_OUT'&&account){account=null;login()}
   if(event==='SIGNED_IN'&&account&&session?.user.id!==account.id){account=session.user;setTimeout(()=>{if(account)wallet()},0)}
 });
 const {data,error}=await db.auth.getSession();if(error)throw error;
 account=data.session?.user;
 if(account)return wallet();
 login();
}
init().catch(()=>{content.innerHTML='<p>Bağlantı kurulamadı.</p><button id="reload">Yeniden dene</button>';$('reload').onclick=()=>location.reload()});
