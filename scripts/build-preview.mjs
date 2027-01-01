import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const root = process.cwd();
const out = path.join(root, 'dist');
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_PUBLISHABLE_KEY || '';
const isProduction = process.env.VERCEL_ENV === 'production';
const expectedHost = isProduction
  ? 'plkxxumxakkiopzngccz.supabase.co'
  : 'hpgylrtipcsjddtotene.supabase.co';

if (!url || !key) throw new Error('Missing Supabase environment. Build stopped (fail closed).');
const parsed = new URL(url);
if (parsed.protocol !== 'https:' || parsed.hostname !== expectedHost) {
  throw new Error('Refusing to build: Supabase URL does not match the explicitly allowed ' + (isProduction ? 'production' : 'development') + ' project.');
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
  'window.LBI_SUPABASE_CONFIG=Object.freeze(' + JSON.stringify({ url: parsed.origin, publishableKey: key }) + ');\\n',
  { mode: 0o644 });
fs.writeFileSync(path.join(out, 'robots.txt'),
  isProduction ? 'User-agent: *\\nAllow: /\\n' : 'User-agent: *\\nDisallow: /\\n');

for (const rel of ['index.html', 'business/index.html']) {
  const file = path.join(out, rel);
  if (!fs.existsSync(file)) continue;
  let html = fs.readFileSync(file, 'utf8');
  html = html.replace(/<meta[^>]+name=["']robots["'][^>]*>/ig, '');
  if (!isProduction) {
    html = html.replace('</head>', '<meta name="robots" content="noindex,nofollow,noarchive">\\n</head>');
  }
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
const homeHtml = fs.readFileSync(path.join(out, 'index.html'), 'utf8');
const adminHtml = fs.readFileSync(path.join(out, 'business/index.html'), 'utf8');
for (const feature of ['function showConfiguredPopup()', 'SETTINGS.popups', 'setTimeout(showConfiguredPopup,250)']) {
  if (!homeHtml.includes(feature)) throw new Error('Build validation failed: missing homepage popup feature ' + feature);
}
const catalogMarkerAt = homeHtml.indexOf('id="catalog-data"');
const catalogOpenEnd = catalogMarkerAt < 0 ? -1 : homeHtml.indexOf('>', catalogMarkerAt);
const catalogClose = catalogOpenEnd < 0 ? -1 : homeHtml.indexOf('</script>', catalogOpenEnd);
if (catalogMarkerAt < 0 || catalogOpenEnd < 0 || catalogClose < 0) {
  throw new Error('Build validation failed: original catalog data block is missing.');
}
const originalCatalog = JSON.parse(homeHtml.slice(catalogOpenEnd + 1, catalogClose));
const originalAssetCount = Object.keys(originalCatalog.assets || {}).length;
if (originalAssetCount < 60) throw new Error('Build validation failed: original image assets are incomplete.');
const requiredAdminFeatures = [
  'db.auth.signInWithPassword',
  'app_metadata?.lbi_admin!==true',
  'save_catalog_draft',
  'publish_catalog_draft',
  'restore_catalog_version',
  'site_content_drafts',
  'site_content_versions',
  'site_analytics_events',
  'analyticsRange',
  'catalog-assets',
  'catalog-originals',
  '@bg0/browser',
  'removeBackground',
  'processSelectedImages',
  'openImageCompare',
  'originalImages',
  'restoreOriginal',
  'archiveAllCurrentPhotos',
  'exportFullBackup',
  'importFullBackup',
  'exportProductsXlsx',
  'importProductsXlsx',
  'renderBrands',
  'renderSmartDashboard',
  'printCatalogPdf',
  'function renderPopups()',
  'function editPopup(i)',
  'popupPreviewBtn',
  'category-switch',
  'xlsx.full.min.js',
  'jszip.min.js'
];
for (const feature of requiredAdminFeatures) {
  if (!adminHtml.includes(feature)) throw new Error('Build validation failed: missing admin feature ' + feature);
}
if (!isProduction) {
  for (const rel of ['index.html', 'business/index.html']) {
    const html = fs.readFileSync(path.join(out, rel), 'utf8');
    if (!/<meta[^>]+name=["']robots["'][^>]+content=["']noindex,nofollow,noarchive["']/i.test(html)) {
      throw new Error('Preview validation failed: noindex protection missing from ' + rel);
    }
  }
}
if (adminHtml.includes('service_role') || adminHtml.includes('SUPABASE_SERVICE_ROLE_KEY')) {
  throw new Error('Build validation failed: privileged Supabase credential reference found in admin client.');
}
console.log((isProduction ? 'Production' : 'Preview') + ' build generated for the explicitly selected Supabase project.');
