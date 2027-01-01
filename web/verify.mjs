import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const scriptStart = html.indexOf('<script>');
const scriptEnd = html.indexOf('</script>', scriptStart + 8);
if (scriptStart < 0 || scriptEnd < 0) throw new Error('Inline application script not found.');
const source = html.slice(scriptStart + 8, scriptEnd);
new Function(source);

const checks = [
  ['owner-scoped business list', `eq('owner_id',user.id)`],
  ['business-scoped order loading', `.eq('business_id',id)`],
  ['order item snapshot names', 'product_name_snapshot||i.product_name||i.name'],
  ['realtime order updates', `on('postgres_changes'`],
  ['desktop notification permission', 'Notification.requestPermission()'],
  ['separate and combined receipt modes', `mode==='separate'`],
  ['58/80 mm receipt selection', '58 veya 80'],
  ['business image uploads', 'uploadBusinessImage'],
  ['image size validation', 'file.size>5*1024*1024'],
  ['CSV report export', 'wafflecim-siparis-raporu.csv'],
];

for (const [name, needle] of checks) {
  if (!source.includes(needle) && !html.includes(needle)) {
    throw new Error(`Missing web panel requirement: ${name}`);
  }
  process.stdout.write(`✓ ${name}\n`);
}

for (const forbidden of ['service_role', 'FIREBASE_SERVICE_ACCOUNT']) {
  if (html.includes(forbidden)) throw new Error(`Forbidden secret material found: ${forbidden}`);
}
process.stdout.write('✓ no service-role or Firebase service-account secret in web panel\n');
for (const page of [html, readFileSync(new URL('../docs/index.html', import.meta.url), 'utf8')]) {
  for (const key of ['data-page="stamps"', 'stamp_program', 'save_stamp_program', 'inspect_stamp_code', 'use_stamp_code']) {
    if (!page.includes(key)) throw new Error('Missing loyalty control: ' + key);
  }
  const stampScript = panel => panel.slice(panel.indexOf('async function stampRequest('),panel.indexOf('const pages='));
  if (!stampScript(page) || stampScript(page)!==stampScript(html)) throw new Error('Loyalty panels diverged');
  const calls = [];
  const db = {rpc: async (name, args) => {
    calls.push([name,args]);
    return name==='inspect_stamp_code' ? {error:{code:'P0001',message:'Kod geçersiz.'}} : {data:{enabled:true}};
  }};
  const {stampRequest, stampError} = new Function('db',stampScript(page)+'\nreturn {stampRequest, stampError}')(db);
  const saved=await stampRequest('shop-1','save_stamp_program',{p_goal:6});
  if(!saved.enabled || calls[0][1].p_business_id!=='shop-1' || calls[0][1].p_goal!==6) throw new Error('Incorrect shop or goal');
  const reason=await stampRequest('shop-2','inspect_stamp_code',{p_code:'00000001'}).catch(error=>stampError(error,'unknown'));
  if(reason!=='Kod geçersiz.' || calls[1][1].p_business_id!=='shop-2' || calls[1][1].p_code!=='00000001') throw new Error('Loyalty code handling failed');
  if(stampError({message:'Internal details'},'retry')!=='retry') throw new Error('Unexpected backend error disclosure');
  new Function(page.slice(page.indexOf('<script>') + 8, page.lastIndexOf('</script>')));
  if (!page.includes('Tatlı Krizim İşletme Paneli') || !page.includes('Tatlı Krizim Sipariş Fişi')) {
    throw new Error('Missing panel or receipt branding');
  }
  if (page.includes('prompt(') || !page.includes('data-size="58"') || !page.includes('data-size="80"')) {
    throw new Error('Missing printer width dialog');
  }
  if (!page.includes('aria-modal="true"') || !page.includes("e.key==='Escape'")) {
    throw new Error('Missing dialog keyboard support');
  }
}
process.stdout.write('✓ both panels have consistent branding, paper sizes and dialog controls\n');
process.stdout.write('✓ both loyalty panels preserve business scope, code format and safe errors\n');
process.stdout.write('Web panel static checks passed.\n');
