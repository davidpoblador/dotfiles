# Stripe

Checked 2026-12-16.

**For:** a project that takes payments with Stripe.
**Not for:** an app built on alltuner/reference, which has its own payments part:
follow its `docs/payments.md` for the integration. The skills below still help
there with Stripe's own API.

## Required

```toml
[skills.stripe-best-practices]
source = "github:stripe/ai"
ref = "43ac9d1a33de484379ccd7fd9700fc38060667b4"
path = "skills/stripe-best-practices"
```

It covers which API to use, subscriptions, tax, Connect and test environments.
Stripe's repo has ten more. Add one only when the project needs it, as an entry
of its own with the same `source` and `ref`: `connect-recommend` for a
marketplace, `metronome` for usage-based billing, `stripe-docs` to search the
documentation from the terminal.

Rules for the project's `AGENTS.md`:

- Develop against a sandbox with a restricted key, in the project's
  `fnox.toml`. Never use a live key in development or in an agent session.
- A change that touches money gets a failing test first and an independent
  review before it merges.
- Trust a payment only from a webhook with a verified signature, and handle the
  same event arriving twice.

## Check

The agent lists `stripe-best-practices` in a new session, and
`stripe --version` works (`stripe` in the project's `[tools]` if not).

## Optional: Stripe's MCP server

`https://mcp.stripe.com` lets an agent read and change the connected Stripe
account. Connect it to a sandbox only. Not tested here.

## Ruled out

- The Claude Code plugin (`stripe@claude-plugins-official`): it is the same
  skills plus commands, hooks and the MCP server, for Claude Code only, and all
  eleven skills load in every session.
- `stripe-pay`, `stripe-projects` and `stripe-directory`: they send money, buy
  services or find payees, which no project here needs.
