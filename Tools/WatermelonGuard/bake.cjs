// Run from the project root with Node.js and sharp.
const sharp = require('sharp')
const fs = require('node:fs/promises')
const assert = require('node:assert/strict')

const source = '动作试片/西瓜护卫战/原图.jpeg'
const output = 'Assets/Motions/Summer/WatermelonGuard'
const side = 584, width = 544, height = 512
const anchorX = 184, baseline = 488
const label = i => String(i + 1).padStart(2, '0')
const clamp = t => Math.min(1, Math.max(0, t))

function register(rgb) {
  // Only sample the two sandal soles, below the knees and left of the fruit.
  let left = side, right = 0, bottom = 0
  for (let y = 516; y < 545; ++y) {
    for (let x = 130; x < 280; ++x) {
      if (rgb[(y * side + x) * 3 + 1] >= 118) continue
      left = Math.min(left, x)
      right = Math.max(right, x)
      bottom = y
    }
  }
  const center = Math.round((left + right + 1) / 2)
  assert(center >= 201 && center <= 218 && bottom >= 528 && bottom <= 536)
  return { dx: anchorX - center, dy: baseline - bottom - 1 }
}

function cutout(rgb, {dx, dy}) {
  const n = side * side
  const outside = new Uint8Array(n), queue = new Int32Array(n)
  let end = 0
  function visit(p) {
    if (outside[p]) return
    const r = rgb[3*p], g = rgb[3*p+1], b = rgb[3*p+2]
    const low = Math.min(r,g,b), chroma = Math.max(r,g,b) - low
    // The mauve wash at the bottom is connected to the paper. Keep the
    // darker ink as a closed barrier around the cat, shirt and sandals.
    if (low >= 233 || (p >= 449*side && low >= 147 && chroma <= 36)) {
      outside[p] = 1
      queue[end++] = p
    }
  }
  for (let i = 0; i < side; ++i) {
    visit(i)
    visit(n - side + i)
    visit(i * side)
    visit(i * side + side - 1)
  }
  for (let i = 0; i < end; ++i) {
    const p = queue[i]
    if (p >= side) visit(p - side)
    if (p < n - side) visit(p + side)
    if (p % side) visit(p - 1)
    if (p % side < side - 1) visit(p + 1)
  }

  const frame = Buffer.alloc(width * height * 4)
  const neighbours = [-side-1,-side,-side+1,-1,1,side-1,side,side+1]
  for (let p = 0; p < n; ++p) {
    const x = p % side, y = Math.floor(p / side)
    const r = rgb[3*p], g = rgb[3*p+1], b = rgb[3*p+2]
    let alpha = 1, color = [r,g,b]
    if (outside[p]) {
      if (y < 449 || g > 238) continue
      // Translucent contact shadow with a soft falloff on either wallpaper.
      alpha = 0.19 * clamp((239 - g) / 68) ** 1.45
      color = [64,44,58]
    } else if (neighbours.some(d => outside[p + d])) {
      // Recover coverage from the adjacent ink, and unmix the white matte.
      // All interior pixels, even pure white ones, bypass this branch.
      let ink = g
      for (const d of neighbours) ink = Math.min(ink, rgb[(p+d)*3 + 1])
      alpha = clamp((255 - g) / (255 - Math.min(158, ink) + 0.01))
      if (alpha < 0.10) continue
      color = color.map(c => Math.round(Math.max(0, 255 - (255 - c) / alpha)))
    }
    const u = x + dx, v = y + dy
    // Reject stray JPEG seams or an unsafe shared canvas rather than clipping.
    assert(u >= 4 && v >= 4 && u < width - 4 && v < height - 4, `unsafe pixel ${x},${y}`)
    const i = (u + v * width) * 4
    frame[i] = color[0]
    frame[i+1] = color[1]
    frame[i+2] = color[2]
    frame[i+3] = Math.round(alpha * 255)
  }
  return frame
}

async function bake() {
  const image = sharp(source).removeAlpha()
  const meta = await image.metadata()
  assert(meta.width === 4*side && meta.height === 3*side)
  await fs.mkdir(output, {recursive:true})
  const frames = []
  for (let i = 0; i < 12; ++i) {
    const rgb = await image.clone().extract({
      left: (i % 4)*side, top: Math.floor(i / 4)*side, width:side, height:side
    }).raw().toBuffer()
    const shift = register(rgb)
    const rgba = cutout(rgb, shift)
    // Sample inside the shirt, cat and face, including the white of the eyes.
    for (const [x,y] of [[162,316], [410,398], [150,192], [200,183]]) {
      assert.equal(rgba[(y*width+x)*4+3], 255)
    }
    await sharp(rgba, {raw:{width,height,channels:4}}).png().toFile(`${output}/${label(i)}.png`)
    frames.push(rgba)
    console.log(label(i), 'sandal center', anchorX - shift.dx, 'ground', baseline - shift.dy)
  }
  // Preserve the original twelve-panel preview for comparison. The desktop
  // renderer only needs the clean artwork on panels 01 and 06.
  const delay = [420, 440, 410, 390, 190, 180, 220, 580, 660, 320, 350, 1100]
  assert.equal(delay.length, frames.length)
  await sharp(Buffer.concat(frames), {raw:{width, height:height*frames.length, pageHeight:height, channels:4}})
    .webp({lossless:true, loop:0, delay}).toFile('动作试片/西瓜护卫战/西瓜护卫战.webp')
}
bake().catch(error => { console.error(error); process.exitCode = 1 })
