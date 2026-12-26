// node render.mjs <svg folder> <out folder>: paints paper grain over each SVG and saves a WebP.
import { createRequire } from 'module'; import fs from 'fs'; import path from 'path';
const { chromium } = createRequire('/opt/node22/lib/node_modules/')('playwright');
const [src, out] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
const b = await chromium.launch(); const files = fs.readdirSync(src).filter(f => f.endsWith('.svg'));
await Promise.all([0, 1, 2, 3].map(async w => {
  const p = await b.newPage({ viewport: { width: 672, height: 432 } });
  for (const f of files.filter((_, i) => i % 4 === w)) {
    await p.setContent(`<body style="margin:0;background:#000">${fs.readFileSync(path.join(src, f), 'utf8')}
<svg style="position:absolute;inset:0;mix-blend-mode:multiply" width="672" height="432"><filter id="g"><feTurbulence type="fractalNoise" baseFrequency=".035 .5" numOctaves="3" seed="4"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 .97  0 0 0 0 .9  .9 .5 0 0 -.45"/><feComponentTransfer result="a"/></filter><filter id="n"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="2" seed="9"/><feColorMatrix values=".45 0 0 0 .7  .45 0 0 0 .69  .45 0 0 0 .67  0 0 0 0 1"/></filter><rect width="672" height="432" filter="url(#n)"/></svg>
<svg style="position:absolute;inset:0;mix-blend-mode:soft-light;opacity:.55" width="672" height="432"><rect width="672" height="432" filter="url(#g)"/></svg></body>`);
    await p.screenshot({ path: path.join(out, f.replace('.svg', '.png')) });
  }
}));
await b.close();
