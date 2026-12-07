// Run from backend/: npm run glyphs
// One-time preparation of glyph resources; phones do not contact this public
// provider. Review original font licensing before redistributing bundles.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const home = path.dirname(fileURLToPath(import.meta.url));
const target = path.join(home, '..', 'backend', 'glyphs', 'Noto Sans Regular');
await fs.mkdir(target, { recursive: true });
const ranges = [0, 256, 512, 768, 1024, 3328, 8192];
for (const start of ranges) {
  const filename = `${start}-${start + 255}.pbf`;
  const destination = path.join(target, filename);
  try {
    if ((await fs.stat(destination)).size > 0) continue;
  } catch (_) { /* Need to download. */ }
  const url = `https://demotiles.maplibre.org/font/Noto%20Sans%20Regular/${filename}`;
  console.log(`Fetching ${filename}`);
  const response = await fetch(url);
  if (!response.ok) throw Error(`${filename}: HTTP ${response.status}`);
  await fs.writeFile(destination, Buffer.from(await response.arrayBuffer()));
}
console.log(`Prepared glyphs at ${target}`);
