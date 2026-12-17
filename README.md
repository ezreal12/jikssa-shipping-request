# jikssa-shipping-request

Agent skill for filling, submitting, and reviewing **jikssa (직싸) package-forwarding requests** (배송대행 신청서) by matching warehouse tracking numbers against **Taobao orders**.

The skill drives an already-logged-in Chrome browser through the [`bsk`](https://www.npmjs.com/package/browser-skill) (browser-skill) CLI.

## Contents

```
jikssa-shipping-request/
├── SKILL.md                          # main skill instructions
├── references/
│   ├── workflow-details.md           # bsk commands, field names, JS snippets, site map
│   └── review-checklist.md           # pre-submit and pre-report checklists
├── scripts/
│   └── scan-pii.ps1                  # scan repo files for personal-data patterns
├── README.md
├── LICENSE
└── .gitignore
```

## Install

Copy the folder into your agent's skills directory, e.g.

- OpenCode: `~/.config/opencode/skills/jikssa-shipping-request/`
- Claude Code: `~/.claude/skills/jikssa-shipping-request/`

## Usage

Ask the agent something like:

- "직싸 배송대행 신청서 작성해줘"
- "미등록 운송장 처리해줘"
- "타오바오 주문으로 직싸 신청서 써줘"

The agent then loads `SKILL.md` and follows the workflow.

## Hard rules built into the skill

1. **Never create a shipping request without the Chinese order number** (`buy_shop_oid`).
2. **Re-review every submitted request before reporting completion**; report or fix any problem first.
3. **Never write personal data** (recipient name, phone, address, customs code, mailbox number, real tracking/order numbers) into files, logs, or replies.

## Privacy

- All examples in this repository use placeholders (`{TRACKING_NO}`, `{ORDER_NO}`, `{OID}`), not real data.
- Run `scripts/scan-pii.ps1` before committing to check for phone numbers, customs codes, mailbox numbers, etc.
- Do not commit browser snapshots, screenshots, `.env` files, or HTML dumps.

## License

MIT
