import type { On, RenderSurface, SessionUsage } from 'claude-code'
import { describe, expect, test } from 'claude-code/testing'

const USAGE: SessionUsage = {
  startedAt: 0,
  context: { tokens: 124000, window: 200000, percent: 62 },
  rateLimits: [
    { kind: 'five_hour', percentUsed: 42, resetsAt: '2026-12-30T18:00:00.000Z' },
    { kind: 'seven_day', percentUsed: 17 },
  ],
  cost: { usd: 3.214 },
  promptCache: { isWarm: true, expiresAt: 1798482404500, ttl: '1h' },
}

const STEP = { turnId: 't', index: 0, model: 'claude-opus-5-6', messageCount: 1, effort: 'high' } as const

// Stands in for Claude Code, and returns what record.sh is given.
function engine(on: On, { usage = USAGE, model = 'claude-opus-5-6[1m]', surfaces = ['terminal'] as RenderSurface[] } = {}) {
  const saved: unknown[] = []
  on('session.usage', () => ({ value: usage }))
  on('session.model', () => ({ value: model }))
  on('session.surfaces', () => ({ value: surfaces }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('process.run', (_, e) => {
    if (e.argv[0]?.endsWith('/record.sh')) saved.push(JSON.parse(e.init?.stdin ?? ''))
    return { value: { exitCode: 0, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
  })
  on('turn.step', async function* (_, e) {
    return { turnId: e.turnId, index: e.index, answer: '', toolUses: [] } as never
  })
  return saved
}

describe('when a request of the main conversation ends', () => {
  test("saves the session's numbers", async ($, on) => {
    const saved = engine(on)
    for await (const _ of $.turn.step(STEP)) {}
    expect(saved).toEqual([
      {
        model: { display_name: 'Opus 5.6' },
        effort: { level: 'high' },
        context_window: { used_percentage: 62, total_input_tokens: 124000, context_window_size: 200000 },
        cost: { total_cost_usd: 3.214 },
        prompt_cache: { expires_at: 1798482404 },
        rate_limits: {
          five_hour: { used_percentage: 42, resets_at: 1798653600 },
          seven_day: { used_percentage: 17 },
        },
      },
    ])
  })
})

describe("when a subagent's request ends", () => {
  test('saves nothing', async ($, on) => {
    const saved = engine(on)
    for await (const _ of $.turn.step({ ...STEP, agentId: 'subagent' })) {}
    expect(saved).toEqual([])
  })
})

describe('when the session has no terminal', () => {
  test("saves nothing, so it can't replace the numbers of the session it runs in", async ($, on) => {
    const saved = engine(on, { surfaces: [] })
    await $.session.start({ cwd: '/', surface: null, isInteractive: false })
    for await (const _ of $.turn.step(STEP)) {}
    expect(saved).toEqual([])
  })
})

describe('when a session starts', () => {
  test('saves the numbers it has, and an unfamiliar model name as it is', async ($, on) => {
    const saved = engine(on, { usage: { startedAt: 0, context: { window: 200000 }, rateLimits: [] }, model: 'custom-model' })
    await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
    expect(saved).toEqual([
      {
        model: { display_name: 'custom-model' },
        effort: {},
        context_window: { context_window_size: 200000 },
        cost: {},
        prompt_cache: {},
        rate_limits: {},
      },
    ])
  })
})
