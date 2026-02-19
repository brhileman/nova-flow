const ALLOWED_TYPES = ["image/png", "image/jpeg", "image/gif", "image/webp"]
const MAX_IMAGES = 5

/**
 * Validate that a file is a supported raster image type.
 * SVGs are explicitly excluded (Cursor API only supports raster formats).
 */
export function isValidImageType(file) {
  return ALLOWED_TYPES.includes(file.type)
}

/**
 * Filter a file list to only valid raster images, capped at MAX_IMAGES.
 * Returns { valid, rejected } where rejected contains files that were dropped.
 */
export function filterImageFiles(files) {
  const valid = []
  const rejected = []

  for (const file of files) {
    if (!isValidImageType(file)) {
      rejected.push(file)
    } else if (valid.length < MAX_IMAGES) {
      valid.push(file)
    } else {
      rejected.push(file)
    }
  }

  return { valid, rejected }
}

/**
 * Convert a File to the Cursor API image format:
 *   { data: "raw_base64...", dimension: { width, height } }
 *
 * @param {File} file
 * @returns {Promise<{data: string, dimension: {width: number, height: number}}>}
 */
export function fileToApiImage(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()

    reader.onload = () => {
      const dataUrl = reader.result
      const base64 = dataUrl.split(",")[1]

      const img = new Image()
      img.onload = () => {
        resolve({
          data: base64,
          dimension: { width: img.naturalWidth, height: img.naturalHeight }
        })
      }
      img.onerror = () => {
        resolve({ data: base64 })
      }
      img.src = dataUrl
    }

    reader.onerror = () => reject(reader.error)
    reader.readAsDataURL(file)
  })
}

/**
 * Convert an array of Files to the Cursor API images format.
 * Filters to valid raster types and caps at 5.
 *
 * @param {File[]} files
 * @returns {Promise<Array<{data: string, dimension?: {width: number, height: number}}>>}
 */
export async function filesToApiImages(files) {
  const { valid } = filterImageFiles(files)
  return Promise.all(valid.map(fileToApiImage))
}
