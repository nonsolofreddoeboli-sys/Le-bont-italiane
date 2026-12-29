import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const out = path.join(root, 'dist');
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_PUBLISHABLE_KEY || '';
const expectedHost = 'hpgylrtipcsjddtotene.supabase.co';

if (!url || !key) throw new Error('Missing Supabase development environment. Build stopped (fail closed).');
const parsed = new URL(url);
if (parsed.protocol !== 'https:' || parsed.hostname !== expectedHost) {
  throw new Error('Refusing to build: Supabase URL is not the isolated development project.');
}
if (!key.startsWith('sb_publishable_')) throw new Error('Only a Supabase publishable key is accepted.');

fs.rmSync(out, { recursive: true, force: true });
fs.cpSync(root, out, {
  recursive: true,
  filter(source) {
    const rel = path.relative(root, source);
    if (!rel) return true;
    const parts = rel.split(path.sep);
    return !parts.some(p => ['.git', '.vercel', 'node_modules', 'dist'].includes(p));
  }
});
fs.writeFileSync(path.join(out, 'supabase-config.js'),
  'window.LBI_SUPABASE_CONFIG=Object.freeze(' + JSON.stringify({ url: parsed.origin, publishableKey: key }) + ');\n',
  { mode: 0o644 });
fs.writeFileSync(path.join(out, 'robots.txt'), 'User-agent: *\nDisallow: /\n');

for (const rel of ['index.html', 'business/index.html']) {
  const file = path.join(out, rel);
  if (!fs.existsSync(file)) continue;
  let html = fs.readFileSync(file, 'utf8');
  html = html.replace(/<meta[^>]+name=["']robots["'][^>]*>/ig, '');
  html = html.replace('</head>', '<meta name="robots" content="noindex,nofollow,noarchive">\\n</head>');
  fs.writeFileSync(file, html);
}
console.log('Preview build generated for isolated Supabase project.');
