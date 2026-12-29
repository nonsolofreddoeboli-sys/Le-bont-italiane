import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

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
for (const entry of fs.readdirSync(root, { withFileTypes: true })) {
  if (['.git', '.vercel', 'node_modules', 'dist'].includes(entry.name)) continue;
  const source = path.join(root, entry.name);
  const destination = path.join(out, entry.name);
  fs.cpSync(source, destination, {
    recursive: true,
    filter(item) {
      const rel = path.relative(source, item);
      return !rel.split(path.sep).some(part => ['.git', '.vercel', 'node_modules', 'dist'].includes(part));
    }
  });
}
fs.writeFileSync(path.join(out, 'supabase-config.js'),
  'window.LBI_SUPABASE_CONFIG=Object.freeze(' + JSON.stringify({ url: parsed.origin, publishableKey: key }) + ');\n',
  { mode: 0o644 });
fs.writeFileSync(path.join(out, 'robots.txt'), 'User-agent: *\nDisallow: /\n');

for (const rel of ['index.html', 'business/index.html']) {
  const file = path.join(out, rel);
  if (!fs.existsSync(file)) continue;
  let html = fs.readFileSync(file, 'utf8');
  html = html.replace(/<meta[^>]+name=["']robots["'][^>]*>/ig, '');
  html = html.replace('</head>', '<meta name="robots" content="noindex,nofollow,noarchive">\n</head>');
  fs.writeFileSync(file, html);
}
for (const rel of ['index.html', 'business/index.html']) {
  const html = fs.readFileSync(path.join(out, rel), 'utf8');
  const scripts = html.matchAll(/<script\\b([^>]*)>([\\s\\S]*?)<\\/script>/gi);
  let scriptIndex = 0;
  for (const match of scripts) {
    const attrs = match[1] || '';
    if (/\\bsrc\\s*=|type\\s*=\\s*["'](?:application\\/json|application\\/ld\\+json|module)["']/i.test(attrs)) continue;
    new vm.Script(match[2], { filename: rel + ':inline-' + (++scriptIndex) });
  }
}
console.log('Preview build generated for isolated Supabase project.');
