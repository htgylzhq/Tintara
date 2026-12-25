import { expect, mock, test } from 'claude-code/testing'

import { parseIntent } from './intent'

const START = { cwd: '/', surface: 'desktop', isInteractive: true } as const
const ROOT = '/home/me/Library/Application Support/Tintara/claude'
const FILE = `${ROOT}/intent.json`
const RECEIPT = `${ROOT}/receipts/testtest.json`
const intent = (version: number, theme: string, rest: object = {}) =>
  JSON.stringify({ format: 1, version, theme, large: false, ...rest })

const setUp = (on: any) => {
  const world = { files: new Map<string, string>(), sets: [] as any[], clears: 0, isDenied: false, clock: mock.clock(on) }
  on('env.get', () => ({ value: '/home/me' }))
  on('session.id', () => ({ value: 'testtest-0000' }))
  on('session.start', (_: any, e: any) => ({ cwd: e.cwd }))
  on('fs.exists', (_: any, e: any) => ({ value: world.files.has(e.path) }))
  on('fs.read', (_: any, e: any) => ({ value: world.files.get(e.path) ?? '' }))
  on('fs.write', (_: any, e: any) => {
    world.files.set(e.path, e.text)
    return { value: undefined }
  })
  on('theme.set', (_: any, e: any) => {
    world.sets.push(e)
    return { value: world.isDenied ? { isDrawn: false, reason: 'denied' } : { isDrawn: true, requestId: 'theme' } }
  })
  on('theme.clear', () => {
    world.clears++
    return { value: { isDrawn: false, reason: 'the theme is cleared' } }
  })
  return world
}
const last = (world: { files: Map<string, string> }) => JSON.parse(world.files.get(RECEIPT) ?? '{"log":[]}').log.at(-1)

test('没有意图文件时什么都不做，也不建文件', async ($, on) => {
  const world = setUp(on)
  await $.session.start(START)
  await world.clock.advance(2000)
  expect([world.sets.length, world.clears, world.files.size]).toEqual([0, 0, 0])
})

test('切换、强制明暗、字号、恢复', async ($, on) => {
  const world = setUp(on)
  await $.session.start(START)
  world.files.set(FILE, intent(1, 'sage'))
  await world.clock.advance(1000)
  expect(last(world).state).toBe('drawn')
  expect('overrideColorScheme' in world.sets[0]).toBe(false)
  expect('style' in world.sets[0]).toBe(false)
  world.files.set(FILE, intent(2, 'latte', { mode: 'dark', large: true }))
  await world.clock.advance(1000)
  expect(world.sets[1].overrideColorScheme).toBe('dark')
  expect(world.sets[1].style.Text.fontSize).toBe(16)
  expect(world.sets[1].colors.label === world.sets[0].colors.label).toBe(false)
  world.files.set(FILE, intent(3, 'none'))
  await world.clock.advance(1000)
  expect([world.clears, world.sets.length, last(world).state]).toEqual([1, 2, 'cleared'])
})

test('新会话沿用当前选择且不写回执；旧版本、非法内容和被拒绝都不算成功', async ($, on) => {
  const world = setUp(on)
  world.files.set(FILE, intent(5, 'solar', { mode: 'light' }))
  await $.session.start(START)
  expect(world.sets[0].overrideColorScheme).toBe('light')
  expect(world.files.has(RECEIPT)).toBe(false)
  world.files.set(FILE, intent(4, 'sage'))
  await world.clock.advance(1000)
  expect([world.sets.length, last(world).state]).toEqual([1, 'stale-version'])
  world.files.set(FILE, '{oops')
  await world.clock.advance(1000)
  expect([world.sets.length, last(world).state]).toEqual([1, 'rejected'])
  world.isDenied = true
  world.files.set(FILE, intent(6, 'sage'))
  await world.clock.advance(1000)
  expect(last(world).state).toBe('denied')
})

test('不清除别的模组设的主题', async ($, on) => {
  const world = setUp(on)
  world.files.set(FILE, intent(1, 'none'))
  await $.session.start(START)
  world.files.set(FILE, intent(2, 'none'))
  await world.clock.advance(1000)
  expect([world.clears, world.sets.length]).toEqual([0, 0])
})

test('意图文件只接受白名单', () => {
  expect(typeof parseIntent(intent(1, 'parchment'))).toBe('object')
  expect(parseIntent(intent(1, '../x'))).toBe('theme')
  expect(parseIntent(intent(1, 'constructor'))).toBe('theme')
  expect(parseIntent(intent(0, 'sage'))).toBe('version')
  expect(parseIntent(intent(1, 'sage', { mode: 'dim' }))).toBe('mode')
  expect(parseIntent(intent(1, 'sage', { run: 'x' }))).toBe('unknown-key')
})
