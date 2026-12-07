// Runs the official Khronos glTF-Validator on each .glb given; prints one JSON line per file.
// Install once:  npm install gltf-validator   (in any folder; pass NODE_PATH to its node_modules)
const fs = require('fs');
const validator = require('gltf-validator');
(async () => {
  for (const f of process.argv.slice(2)) {
    const r = await validator.validateBytes(new Uint8Array(fs.readFileSync(f)), { maxIssues: 50 });
    const msgs = r.issues.messages.filter(m => m.severity <= 1).map(m => `${m.code}: ${m.message} @ ${m.pointer || ''}`);
    console.log(JSON.stringify({ file: f, errors: r.issues.numErrors, warnings: r.issues.numWarnings, messages: msgs }));
  }
})();
