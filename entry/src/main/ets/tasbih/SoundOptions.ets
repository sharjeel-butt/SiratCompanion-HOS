/**
 * Registry of Tasbih click sounds.
 *
 * Each entry maps a stable id to a bundled .ogg file.
 */
import { TASBIH_SOUND_OPTIONS } from '../core/common/RawPaths'

export interface TasbihSoundOption {
  /** Stable id used for persistence. */
  id: string

  /** Raw file path inside resources/rawfile/. */
  file: string
}

export class SoundOptions {
  /** Default sound used when nothing has been chosen. */
  static readonly DEFAULT_ID = 'soft_click'

  static byId(id: string): TasbihSoundOption | null {
    for (const opt of TASBIH_SOUND_OPTIONS) {
      if (opt.id === id) {
        return opt
      }
    }
    return null
  }

  /**
   * Derive a display name from the file name.
   */
  static deriveDisplayName(file: string): string { // 1. Extract just the filename (e.g., "tasbih_glass_tap.ogg")
    // This handles files in subdirectories correctly.
    const filename = file.substring(file.lastIndexOf('/') + 1)

    // 2. Strip the prefix and extension
    const base = filename.replace(/^tasbih_/, '').replace(/\.ogg$/, '')

    const words = base.split('_')
    let out = ''
    for (let i = 0; i < words.length; i++) {
      const w = words[i]
      if (w.length === 0) {
        continue
      }
      if (out.length > 0) {
        out += ' '
      }
      out += w.charAt(0).toUpperCase() + w.slice(1)
    }
    return out
  }

  /**
   * Derive a description from the file name.
   */
  static deriveDescription(file: string): string {
    const name = SoundOptions.deriveDisplayName(file)
    return `${name} sound`
  }
}
