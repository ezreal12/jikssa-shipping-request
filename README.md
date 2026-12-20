# jikssa-shipping-request

Last updated: 2026-12-20

직싸(jikssa)의 **해외 운송장 미등록** 건을 **타오바오 주문**과 대조해 배송대행 신청서를 작성·제출·검토하는 에이전트 스킬입니다.

이미 로그인된 Chrome 브라우저를 [`bsk`](https://www.npmjs.com/package/browser-skill)(browser-skill) CLI로 제어합니다.

## 주요 기능 / 용도

- 직싸 마이페이지의 "해외 운송장 미등록" 목록(`mp_not_request_order.html`)에서 운송장 번호와 등록일을 수집합니다.
- 타오바오 "已买到的宝贝"에서 운송장 **전체 번호**로 주문을 찾아 주문번호(`buy_shop_oid`)·상품·옵션·단가·수량·상태를 확인합니다. 결과가 없으면("无订单") 추측하지 않고 보류합니다.
- 직싸 `application_20220801.html`에서 신청서를 작성하고 `state=20`으로 제출합니다. 완료 페이지는 `application_finish.html?oid=...`입니다.
- 제출 후 목록을 새로고침해 `(접수완료)`를 확인하고, `mp_check.html?state=30`과 `mp_detail_new.html?oid={신청서번호}`에서 신청서를 다시 읽어 `references/review-checklist.md`로 검토합니다. 고칠 수 있는 항목은 `pop_application_waybill_modify_20170919.html?oid={신청서번호}`에서 수정합니다.
- 결과를 표(운송장, 신청서번호, 주문번호, 상품 수, CNY, 판정, 문제점)로 보고하고, 미해결 건과 사용자가 정해야 할 것을 따로 적습니다.

## 설치 및 사용법

스킬 폴더를 사용하는 에이전트의 스킬 디렉터리에 복사합니다. 예:

- OpenCode: `~/.config/opencode/skills/jikssa-shipping-request/`
- Claude Code: `~/.claude/skills/jikssa-shipping-request/`

에이전트에게 아래처럼 요청하면 `SKILL.md`를 읽고 워크플로를 따릅니다.

- "직싸 배송대행 신청서 작성해줘"
- "미등록 운송장 처리해줘"
- "타오바오 주문으로 직싸 신청서 써줘"

세부 명령·필드 이름·페이지 URL·JS 스니펫은 `references/workflow-details.md`, 제출 전·보고 전 체크리스트는 `references/review-checklist.md`에 있습니다.

## 저장소 구조

```
jikssa-shipping-request/
├── SKILL.md                          # 스킬 본문 (규칙·워크플로)
├── references/
│   ├── workflow-details.md           # bsk 명령, 필드 이름, JS 스니펫, 사이트 맵
│   └── review-checklist.md           # 제출 전·보고 전 체크리스트
├── scripts/
│   └── scan-pii.ps1                  # 저장소 파일 개인정보 패턴 검사
├── README.md
├── LICENSE
└── .gitignore
```

## 요구사항 / 주의사항

- 이미 로그인된 Chrome과 `bsk`(browser-skill) CLI가 필요합니다. 브라우저·세션 준비 방법과 명령은 `references/workflow-details.md`를 따릅니다.
- **중국 주문번호(`buy_shop_oid`) 없이 신청서를 쓰지 않습니다.** 수정 화면에서는 중국 주문번호를 고칠 수 없으므로 제출 전에 채워야 합니다.
- **완료 보고 전에 제출된 모든 신청서를 다시 검토합니다.** 문제는 고치고, 고칠 수 없으면 숨기지 않고 보고합니다.
- **개인정보를 파일·로그·답변에 남기지 않습니다.** 수령인 이름, 전화번호, 주소, 개인통관부호, 사서함번호, 실제 운송장·주문번호를 문서·예시에 넣지 않습니다. 저장소의 예시는 모두 placeholder(`{TRACKING_NO}`, `{ORDER_NO}`, `{OID}`)입니다.
- 커밋 전에 `scripts/scan-pii.ps1`로 전화번호·개인통관부호·사서함번호 등 개인정보 패턴을 검사합니다.
- 브라우저 스냅샷, 스크린샷, `.env` 파일, HTML 덤프는 커밋하지 않습니다.

## License

MIT
