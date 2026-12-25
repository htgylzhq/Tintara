import { isPaletteName, type PaletteName } from './palettes'

export type Mode = 'light' | 'dark'
/** theme 为 none 表示用户在 Tintara 里恢复了原来的外观。mode 缺省表示跟随系统。 */
export type Intent = { version: number; theme: PaletteName | 'none'; large: boolean; mode?: Mode }

const KEYS = ['format', 'version', 'theme', 'large', 'mode']

/** 文件由外部程序写入，只接受白名单主题和整数版本。不合格时返回原因。 */
export const parseIntent = (text: string): Intent | string => {
  if (text.length > 1024) return 'too-large'
  let value: unknown
  try {
    value = JSON.parse(text)
  } catch {
    return 'not-json'
  }
  if (typeof value !== 'object' || value === null || Array.isArray(value)) return 'not-object'
  const { format, version, theme, large, mode } = value as Record<string, unknown>
  if (Object.keys(value).some(key => !KEYS.includes(key))) return 'unknown-key'
  if (format !== 1) return 'format'
  if (typeof version !== 'number' || !Number.isSafeInteger(version) || version < 1) return 'version'
  if (theme !== 'none' && !isPaletteName(theme)) return 'theme'
  if (typeof large !== 'boolean') return 'large'
  if (mode !== undefined && mode !== 'light' && mode !== 'dark') return 'mode'
  return { version, theme, large, ...(mode === undefined ? {} : { mode }) }
}
