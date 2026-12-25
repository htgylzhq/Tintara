import type { EngineInterface, Register, ThemeResult } from 'claude-code'

import { type Intent, parseIntent } from './intent'
import { PALETTES, type PaletteName } from './palettes'

const POLL_MS = 500

type Outcome = 'drawn' | 'cleared' | 'pending' | 'denied' | 'error' | 'superseded'

const state = {
  root: '',
  session: 'unknown',
  seen: '',
  latest: 0,
  /** 当前主题是不是本模组设的。只有是，才可以清除。 */
  isOurs: false,
  isBusy: false,
  /** 会话能收到文件变化事件，不需要轮询。 */
  isWatched: false,
  log: [] as object[],
}

const file = () => `${state.root}/intent.json`

async function locate($: EngineInterface) {
  if (state.root === '') state.root = `${await $.env.get('HOME')}/Library/Application Support/Tintara/claude`
}

const paint = ($: EngineInterface, theme: PaletteName, { large, mode }: Intent): Promise<ThemeResult> =>
  $.theme.set({
    colors: PALETTES[theme].theme,
    ...(mode === undefined ? {} : { overrideColorScheme: mode }),
    ...(large ? { style: { Text: { fontSize: 16, lineHeight: 28 } } } : {}),
  })

// isDrawn 只说明有窗口接收了主题。有 requestId 而未绘制时只能算等待。
const outcomeOf = (result: ThemeResult): Outcome =>
  result.isDrawn ? 'drawn' : 'requestId' in result && result.requestId !== undefined ? 'pending' : 'denied'

async function receipt($: EngineInterface, entry: object) {
  state.log.push({ ...entry, at: await $.clock.now() })
  const body = { session: state.session, log: state.log.slice(-20) }
  await $.fs.write(`${state.root}/receipts/${state.session}.json`, JSON.stringify(body, null, 1))
}

const read = async ($: EngineInterface) => ((await $.fs.exists(file())) ? await $.fs.read(file()) : '')

async function check($: EngineInterface) {
  const text = await read($)
  if (text === state.seen) return
  state.seen = text
  if (text === '') return
  const intent = parseIntent(text)
  if (typeof intent === 'string') return receipt($, { state: 'rejected', reason: intent })
  const { version } = intent
  if (version <= state.latest) return receipt($, { state: 'stale-version', version })
  state.latest = version
  let outcome: Outcome
  let reason: string | undefined
  try {
    if (intent.theme === 'none') {
      // 清除的返回值总是“未绘制”，不能用来判断成败。
      if (state.isOurs) await $.theme.clear()
      state.isOurs = false
      outcome = 'cleared'
    } else {
      const result = await paint($, intent.theme, intent)
      outcome = outcomeOf(result)
      if (outcome === 'denied') reason = (result as { reason?: string }).reason
      else state.isOurs = true
    }
  } catch (error) {
    outcome = 'error'
    reason = String(error)
  }
  // 等待期间又切换过，这份结果已经过期。
  if (version !== state.latest) outcome = 'superseded'
  await receipt($, { state: outcome, version, reason })
}

/** 新会话沿用当前选择，不写回执，以免每开一个会话就多一个文件。 */
async function start($: EngineInterface) {
  await locate($)
  state.session = (await $.session.id()).slice(0, 8)
  state.seen = await read($)
  const intent = parseIntent(state.seen)
  if (typeof intent === 'string') return
  state.latest = intent.version
  if (intent.theme === 'none') return
  state.isOurs = outcomeOf(await paint($, intent.theme, intent)) !== 'denied'
}

async function tick($: EngineInterface) {
  if (state.isBusy || state.isWatched) return
  state.isBusy = true
  try {
    await check($)
  } catch (error) {
    $.ui.log(String(error))
  } finally {
    state.isBusy = false
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    try {
      await start($)
    } catch (error) {
      $.ui.log(String(error))
    }
    // 会话中途装载，或打开会话时 Tintara 还没写过文件，都收不到文件事件，只有这时才轮询。
    if (!state.isWatched) $.clock.every(POLL_MS, () => tick($))
    return next(e)
  })

  on('classic.SessionStart', async ($, e, next) => {
    const result = await next(e)
    await locate($)
    // 目录还不存在时监听无效，留给轮询。
    state.isWatched = await $.fs.exists(file())
    return { ...result, watchPaths: [...(result.watchPaths ?? []), file()] }
  })

  on('classic.FileChanged', async ($, e, next) => {
    if (e.file_path === file()) await check($)
    return next(e)
  })
}
