// Browser-only helpers. Do not import from server code.

/**
 * Center-crops an image file to a square, scales it to `size` x `size` and returns a JPEG data URL.
 *
 * Avatars are stored as data URLs in profiles.avatar_url and sent to every member of a room by
 * /api/room-users, so a raw phone photo (hundreds of kB to several MB) makes each room page slow.
 * At 256 px / quality 0.82 an avatar is typically 10-30 kB.
 *
 * Rejects when the file is not an image the browser can decode (for example HEIC on most desktops).
 */
export async function resizeImageToDataUrl(file: File, size = 256, quality = 0.82): Promise<string> {
  const bitmap = await loadBitmap(file)
  try {
    const side = Math.min(bitmap.width, bitmap.height)
    const sx = (bitmap.width - side) / 2
    const sy = (bitmap.height - side) / 2

    const canvas = document.createElement('canvas')
    canvas.width = size
    canvas.height = size
    const ctx = canvas.getContext('2d')
    if (!ctx) throw new Error('Canvas is not supported')

    // JPEG has no alpha channel: paint white first so transparent PNGs do not turn black.
    ctx.fillStyle = '#ffffff'
    ctx.fillRect(0, 0, size, size)
    ctx.imageSmoothingQuality = 'high'
    ctx.drawImage(bitmap, sx, sy, side, side, 0, 0, size, size)

    return canvas.toDataURL('image/jpeg', quality)
  } finally {
    bitmap.close?.()
  }
}

// createImageBitmap applies the EXIF orientation of phone photos; fall back to <img> if missing.
async function loadBitmap(file: File): Promise<ImageBitmap | (HTMLImageElement & { close?: () => void })> {
  if (typeof createImageBitmap === 'function') {
    try {
      return await createImageBitmap(file)
    } catch {
      // fall through to the <img> path
    }
  }
  const url = URL.createObjectURL(file)
  try {
    const img = new Image()
    img.decoding = 'async'
    img.src = url
    await img.decode()
    return img
  } finally {
    URL.revokeObjectURL(url)
  }
}
