// The animation stream is premultiplied. PNG stores straight colour.
const sharp = require('sharp')
const fs = require('node:fs')
const dir = process.env.JOB
const data = fs.readFileSync(dir + '/first.rgba')
for (let i = 0; i < data.length; i += 4) {
  const alpha = data[i + 3]
  if (alpha === 0) continue
  for (let j = i; j < i + 3; j++) data[j] = Math.min(255, Math.round(data[j]*255/alpha))
}
sharp(data, {raw:{width:456,height:480,channels:4}}).png().toFile(dir+'/summer-3.png')

