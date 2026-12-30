import type { EngineInterface, Register } from 'claude-code'

// The last main request's effort.
let effort: string | number | undefined

const seconds = (milliseconds: number) => Math.floor(milliseconds / 1000)

// "claude-opus-5-6[1m]" as "Opus 5.6".
function displayName(model: string) {
  const [, family, major, minor] = /^claude-([a-z]+)-(\d+)(?:-(\d{1,2}))?(?!\d)/.exec(model) ?? []
  if (!family) return model
  return `${family[0]?.toUpperCase()}${family.slice(1)} ${minor ? `${major}.${minor}` : major}`
}

// Hands record.sh the fields it reads. A session without a terminal, such as `claude -p`, may have
// inherited another session's pane, so it saves nothing.
async function save($: EngineInterface) {
  if (!(await $.session.surfaces()).includes('terminal')) return
  const { context, rateLimits, cost, promptCache } = await $.session.usage()
  const input = {
    model: { display_name: displayName(await $.session.model()) },
    effort: { level: effort },
    context_window: {
      used_percentage: context.percent,
      total_input_tokens: context.tokens,
      context_window_size: context.window,
    },
    cost: { total_cost_usd: cost?.usd },
    prompt_cache: { expires_at: promptCache?.expiresAt && seconds(promptCache.expiresAt) },
    rate_limits: Object.fromEntries(
      rateLimits.map(({ kind, percentUsed, resetsAt }) => [
        kind,
        { used_percentage: percentUsed, resets_at: resetsAt && seconds(Date.parse(resetsAt)) },
      ]),
    ),
  }
  await $.process.run([`${$.plugin.root}/record.sh`], { stdin: JSON.stringify(input) })
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    await save($)
    return started
  })

  on('turn.step', async function* ($, e, next) {
    const result = yield* next(e)
    if (e.agentId === undefined) {
      effort = e.effort
      await save($)
    }
    return result
  })
}
