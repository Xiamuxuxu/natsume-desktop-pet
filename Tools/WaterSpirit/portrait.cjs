const fs = require('node:fs')
const sharp = require('sharp')
const job = process.argv[2]
const rgba = fs.readFileSync(job + '/first.rgba')
// PNG uses straight color. The runtime surfaces store premultiplied color.
for (let i = 0; i < rgba.length; i += 4) {
  const a = rgba[i + 3]
  if (a) for (let k = i; k < i + 3; k++) rgba[k] = Math.min(255, Math.round(rgba[k] * 255 / a))
}
sharp(rgba, { raw: { width: 400, height: 496, channels: 4 } }).png().toFile(job + '/summer-4.png')
