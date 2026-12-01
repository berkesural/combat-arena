// Mesh2Motion animasyonlarındaki meshopt sıkıştırmasını açar (bake_character.py düz glb okur).
// Kurulum: npm i @gltf-transform/core@4 @gltf-transform/extensions@4 meshoptimizer
// Kullanım: node tools/m2m_decompress.mjs <mesh2motion static/assets/human/animations> <çıktı klasörü>
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import fs from 'fs'; import path from 'path';
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const [src, dst] = process.argv.slice(2);
fs.mkdirSync(dst, { recursive: true });
for (const f of fs.readdirSync(src).filter(f => f.endsWith('.glb'))) {
  const doc = await io.read(path.join(src, f));
  for (const e of doc.getRoot().listExtensionsUsed()) e.dispose();
  await io.write(path.join(dst, f), doc);
}
console.log('ok');
