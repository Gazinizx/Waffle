import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const scripts = [...html.matchAll(/<script>([\\s\\S]*?)<\\/script>/g)].map((match) => match[1]);
if (scripts.length !== 1) throw new Error(`Expected one inline application script, found ${scripts.length}.`);
const source = scripts[0];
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
  process.stdout.write(`✓ ${name}\\n`);
}

for (const forbidden of ['service_role', 'FIREBASE_SERVICE_ACCOUNT']) {
  if (html.includes(forbidden)) throw new Error(`Forbidden secret material found: ${forbidden}`);
}
process.stdout.write('✓ no service-role or Firebase service-account secret in web panel\\n');
process.stdout.write('Web panel static checks passed.\\n');
