# Workflow details

이 문서는 `SKILL.md`의 상세 실행 노트다. 명령·필드 이름·페이지 URL·JS 스니펫을 담는다.
예시의 `{TRACKING_NO}`, `{ORDER_NO}`, `{OID}`는 실제 값이 아니라 자리표시자다.

---

## 0. 사전 준비: bsk(browser-skill)

### 데몬

`bsk`는 로컬 데몬을 쓴다. 자동 시작이 실패하면(Windows 잡 오브젝트 문제 등) 영속 세션에서 직접 띄운다.

```powershell
# 영속 터미널(tmux 등)에서 한 번
bsk daemon start --foreground

# 클라이언트 명령에서는 자동 시작을 끈다
$env:BSK_AUTO_START="0"
bsk status --json
```

### 브라우저·세션 확인

```powershell
bsk browsers --json
bsk session list --json
```

- 연결된 Chrome이 여러 개면 `version_skew: false`인 인스턴스를 `--browser <instance_id>`로 고른다.
- 세션 ID(`session_id`)를 이후 모든 명령의 `--session`에 넘긴다.
- 탭 ID는 `bsk tab list --session <SID> --scope agent --json`에서 읽는다.

### cooperate sync → context / observation

입력·클릭·JS 실행 전에는 반드시 sync로 제어 컨텍스트를 받는다.

```powershell
$s = bsk cooperate sync --session <SID> --tab-id <TAB> --policy target --json --max-tokens 20000 | ConvertFrom-Json
# 최상위 필드를 쓴다. observation.observation_id가 아니다.
$s.context_id
$s.observation_id
```

```powershell
bsk fill <REF> --value "<VALUE>" --session <SID> --tab-id <TAB> --context <CTX> --observation <OBS> --json
bsk click <REF> --session <SID> --tab-id <TAB> --context <CTX> --observation <OBS> --json
bsk evaluate "<JS>" --session <SID> --tab-id <TAB> --context <CTX> --observation <OBS> --json
bsk navigate --session <SID> --tab-id <TAB> "<URL>" --context <CTX> --observation <OBS> --json
```

### 스냅샷 읽기

```powershell
$k = bsk snapshot --session <SID> --tab-id <TAB> --json --max-tokens 20000 | ConvertFrom-Json
$k.text            # VOM 텍스트(@eN ref 포함)
$k.observation_id  # 이 스냅샷 기준 ref로 입력할 때 사용
```

### 자주 만나는 함정

- **PowerShell 인용**: `bsk evaluate`에 JS를 문자열로 넘길 때 큰따옴표가 사라질 수 있다.
  JS 안에서는 작은따옴표만 쓰고, `document.getElementsByName('...')`처럼 따옴표가 필요 없는 API를 쓴다.
  `querySelectorAll('input[name="..."]')` 같은 선택자는 큰따옴표가 사라져 실패한다.
- **팝업 창**: 사이트의 `window.open(...)` 팝업은 `bsk tab list`에 안 나타날 수 있다.
  페이지의 `onclick` 문자열에서 URL을 읽어 새 탭을 만들거나, 아는 URL이면 직접 연다.
  ```powershell
  bsk tab create --session <SID> --url "<URL>" --json
  ```
- **네이티브 다이얼로그(alert/confirm)**: 다음 명령이 `dialog_pending`(exit 6)로 막힌다.
  ```powershell
  bsk dialog status --session <SID> --json
  bsk dialog accept <DIALOG_ID> --session <SID> --json
  bsk dialog dismiss <DIALOG_ID> --session <SID> --json
  ```
- **대기**: `bsk wait-ms 3000` (세션 옵션 없이 실행).
- **문서 읽기**: `bsk get-html --session <SID> --tab-id <TAB> --json --out <FILE>`.
  (`--context`/`--observation`은 get-html에 쓰지 않는다.)

---

## 1. 직싸 페이지 지도

| 용도 | URL |
|---|---|
| 미등록 운송장 목록 | `https://www.jikssa.com/mp_not_request_order.html` |
| 신청서 작성 | `https://www.jikssa.com/application_20220801.html` |
| 신청 완료 | `https://www.jikssa.com/application_finish.html?oid={OID}` |
| 배송 내역 조회(센터도착) | `https://www.jikssa.com/mp_check.html?state=30` |
| 신청서 상세 | `https://www.jikssa.com/mp_detail_new.html?oid={OID}` |
| 신청서 수정(팝업) | `https://www.jikssa.com/pop_application_waybill_modify_20170919.html?oid={OID}` |
| 품목(HS) 자동완성 API | `https://www.jikssa.com/get_search_hscode.html?term={encodeURIComponent(한글어휘)}` |

### 미등록 목록(`mp_not_request_order.html`)

- 표의 각 행은 `row "미등록 <TRACKING> <DATE>"` 또는 `(접수완료)/(한국으로 배송중)/(배송완료)`로 시작한다.
- 각 미등록 행에는 `신청서작성` 링크가 있다. 이 링크의 onclick은
  `window.open('pop_application_auto_request.html?tracking_no=<TRACKING>', ...)` 형태다.
- 제출 후 목록을 새로고침하면 해당 행이 `(접수완료)`로 바뀐다.
- 목록 아래쪽의 배송중/배송완료 행은 과거 건이다. 대상은 "미등록" 행뿐이다.

---

## 2. 타오바오에서 주문 찾기

- 탭 URL 예: `https://buyertrade.taobao.com/trade/itemlist/list_bought_items.htm`
- 필터 입력칸의 placeholder: `商品标题/订单号/店铺名/快递单号`
- 절차:
  1. 스냅샷에서 `textbox "商品标题/订单号/店铺名/快递单号"`의 ref를 찾는다.
  2. `bsk fill <ref> --value "<TRACKING_NO>"`.
  3. 같은 관찰의 `button "确认"` ref를 클릭한다. 처음엔 `筛选` 버튼을 눌러 펼쳐야 할 수 있다.
  4. 3초쯤 뒤 새 스냅샷을 읽는다.
- 결과 판독:
  - 주문이 있으면 `StaticText "订单号:"` 다음 줄에 주문번호가 나온다. 1개 이상일 수 있다.
  - 없으면 `StaticText "无订单"`.
- 필터는 운송장 **전체 문자열**만 찾는다. `765789` 같은 부분 문자열로는 결과가 없다.
- 필터 결과에는 페이지에 안 보이는 과거 주문도 포함된다(서버 검색).

### 주문 카드에서 읽을 값

- 주문번호(`订单号:` 다음 줄)
- 주문일, 상태(`交易成功`, `卖家已发货`, `部分发货`, `买家已付款` 등)
- 상품별: 제목 링크(`[交易快照]`로 끝남), 옵션 텍스트, 단가, 수량
- 합계: `实付款`, `含运费`
- "退款成功" 표시가 있으면 그 상품은 환불된 것이다.

### 상품별 URL·이미지 추출 (evaluate)

```js
(() => {
  const rows = [...document.querySelectorAll('div')]
    .filter(d => typeof d.className === 'string' && d.className.includes('itemInfoColItem'));
  return JSON.stringify(rows.map(r => {
    const links = [...r.querySelectorAll('a')].map(a => a.href).filter(h => h.includes('item.taobao.com'));
    const bgEl = [...r.querySelectorAll('*')].find(e => e.style && e.style.backgroundImage && e.style.backgroundImage.includes('alicdn'));
    const title = [...r.querySelectorAll('*')]
      .filter(e => typeof e.className === 'string' && e.className.includes('titleText'))
      .map(e => e.textContent.trim()).join(' ');
    return { title, href: links[0] || '', bg: bgEl ? bgEl.style.backgroundImage : '' };
  }));
})()
```

- `bg`는 `url("//img.alicdn.com/...")` 형태다. 앞의 `url("`와 `")`를 떼고 `https:`를 붙여 `https://img.alicdn.com/...`로 쓴다.
- **하지 말 것**: 제목 링크에서 `parentElement`로 위로 올라가며 배경 이미지를 찾는 방법.
  공통 컨테이너의 배경을 집어 모든 상품에 같은 이미지가 들어간다.
  반드시 `itemInfoColItem` 행(row) 안에서만 찾는다.

### 물류 상세로 교차 확인

- URL: `https://market.m.taobao.com/app/dinamic/pc-trade-logistics/home.html?orderId={ORDER_NO}&entrance=pc`
- 여러 `包裹N (共K件)` 버튼이 나온다. `包裹N`을 눌러 상품명과 운송장 번호를 읽는다.
- `暂无单号`(미발송), `查不到包裹信息`(조회 불가)일 수 있다.

### 같은 운송장에 주문이 2개일 때

예: 실제 상품 주문 + `补邮费运费` 주문(1元 × N).
- 신청서에는 상품 주문을 쓴다.
- 补邮费 주문을 상품 금액에 합산할지는 사용자에게 물어 결정한다.

---

## 3. 신청서 작성 (`application_20220801.html`)

### 필드 이름 (DOM `name`)

| 의미 | name | 비고 |
|---|---|---|
| 중국 주문번호 | `buy_shop_oid` | **필수**. 수정 화면에서 편집 불가 |
| 중국 운송장 번호 | `buy_shop_tracking_no` | |
| 품목 검색어 | `keyword[]` | 자동완성 `kr_name` |
| HS 코드 | `hs_code[]` | hidden |
| 품목 ID | `item_id[]` | hidden, 자동완성 `item_no` |
| 품목 중문명(표준) | `cn_pd_new_name[]` | hidden, 자동완성 `cn_name` |
| 품목 한글명 | `kr_pd_name[]` | hidden |
| 상품명 중문 | `cn_pd_name[]` | 실제 상품 중문명 |
| 상품명 영문 | `en_pd_name[]` | 자동완성 `en_name` |
| 단가 CNY | `pd_price[]` | |
| 수량 | `pd_quantity[]` | 양의 정수 |
| USD 단가 | `usd_pd_price[]` | 읽기 전용, `CNY / 6.7` |
| 옵션 | `opt_color[]` | 한글 금지, 빈 값 금지 |
| 상품 URL | `buy_shop_url[]` | 필수 |
| 이미지 URL | `buy_shop_img_url[]` | 필수 |

- 동의: `input[name=agree]` 1개 + `input[name=agree_chk[]]` 9개 전부 체크.
- `state` hidden: 제출 시 `20`.

### 품목(HS) 자동완성

```js
(async () => {
  const r = await fetch('get_search_hscode.html?term=' + encodeURIComponent('봉제인형'));
  const j = await r.json();
  return JSON.stringify(j);
})()
```

응답 배열 각 항목: `{kr_name, en_name, cn_name, hs_code, item_no}`.
고른 항목을 다음처럼 채운다.

- `keyword[]` ← `kr_name`
- `hs_code[]` ← `hs_code`
- `item_id[]` ← `item_no`
- `cn_pd_new_name[]` ← `cn_name`
- `kr_pd_name[]` ← `kr_name`
- `en_pd_name[]` ← `en_name`
- `cn_pd_name[]` ← 실제 상품 중문명 (자동완성의 `cn_name`이 아니라 주문의 상품명)

자주 쓰는 어휘 예: `봉제인형`, `아크릴스탠드굿즈`, `지류굿즈`, `애니굿즈`, `아크릴키링`

### 행 추가

상품이 여러 개면 `＋제품추가`를 (개수-1)번 누른다.

```js
document.querySelector('a.add_row_btn').click();
```

DOM에는 같은 `name`의 input이 행 수만큼 생긴다. 인덱스 순서가 곧 행 순서다.

### 채우고 제출하는 JS 템플릿

```js
(() => {
  const rows = [
    // {kr, hs, id, cnnew, en, cn, price, qty, opt, url, img}
  ];
  const addBtn = document.querySelector('a.add_row_btn');
  for (let i = 1; i < rows.length; i++) addBtn.click();
  const kv = (n, i, v) => {
    const e = document.getElementsByName(n);
    if (e[i]) e[i].value = v; else throw new Error('missing ' + n + ' ' + i);
  };
  let total = 0;
  rows.forEach((d, i) => {
    kv('keyword[]', i, d.kr);
    kv('hs_code[]', i, d.hs);
    kv('item_id[]', i, d.id);
    kv('cn_pd_new_name[]', i, d.cnnew);
    kv('kr_pd_name[]', i, d.kr);
    kv('en_pd_name[]', i, d.en);
    kv('cn_pd_name[]', i, d.cn);
    kv('pd_price[]', i, d.price);
    kv('pd_quantity[]', i, d.qty);
    kv('opt_color[]', i, d.opt);
    kv('buy_shop_url[]', i, d.url);
    kv('buy_shop_img_url[]', i, d.img);
    kv('usd_pd_price[]', i, Math.max(parseFloat(d.price) / 6.7, 0.01).toFixed(2));
    total += parseFloat(d.price) * parseInt(d.qty);
  });
  kv('buy_shop_oid', 0, '{ORDER_NO}');
  kv('buy_shop_tracking_no', 0, '{TRACKING_NO}');
  document.getElementById('usd_pd_total_price').value = (total / 6.7).toFixed(2);
  const ag = document.getElementsByName('agree')[0];
  if (ag) ag.checked = true;
  const ac = document.getElementsByName('agree_chk[]');
  for (let i = 0; i < ac.length; i++) ac[i].checked = true;
  const f = document._form;
  f.state.value = '20';
  f.submit();
  return 'submitted';
})()
```

### 제출 전에 되읽기

```js
(() => {
  const g = n => [...document.getElementsByName(n)].map(e => e.value);
  return JSON.stringify({
    oid: document.getElementsByName('buy_shop_oid')[0].value,
    tracking: document.getElementsByName('buy_shop_tracking_no')[0].value,
    cn: g('cn_pd_name[]'), en: g('en_pd_name[]'), price: g('pd_price[]'),
    qty: g('pd_quantity[]'), opt: g('opt_color[]'), img: g('buy_shop_img_url[]')
  });
})()
```

- `oid`가 비어 있으면 **제출하지 않는다**.

### 제출 결과

- 성공하면 `application_finish.html?oid=...`로 가고 화면에 "배송대행 신청 완료"가 보인다.
- 신청서번호(`oid`)를 적어 둔다. (예: `JS-...`)

---

## 4. 제출 후 검토와 수정

### 검토 화면

- `mp_check.html?state=30`: 신청서 목록. 각 행에 신청서번호, `외 : N개`(전체 상품 수 = N+1), 상태 `(센터도착)`, `수정/복사/상세보기/보기` 링크가 있다.
- `mp_detail_new.html?oid={OID}`: 신청서 상세.
  - 표: 중국 운송장, 중국 주문번호, 중문/영문 상품명, 옵션, `CNY 단가 X 수량`, `USD 단가 X 수량`.
  - 아래: 주문상태, 신청서번호, 통관정보, 주문일, 촬영옵션, `(USD) 총 금액`, `(CNY) 총 금액`.

### 수정 화면(`pop_application_waybill_modify_20170919.html?oid={OID}`)

- 편집 가능: 상품 정보, 옵션, 단가, 수량, 이미지 URL 등.
- **편집 불가**: 중국 주문번호(정적 칸), 중국 운송장 번호(정적 텍스트). 그래서 제출 전에 맞춰야 한다.
- 수정 제출: 같은 form(`act/mall_20170107.php`, `act_type=mall_order_update_waybill`)이다.
  ```js
  (() => {
    const imgs = document.getElementsByName('buy_shop_img_url[]');
    imgs[0].value = 'https://...';
    document._form.submit();
    return 'submitted';
  })()
  ```
- 제출 뒤 `alert("정상적으로 수정이 완료되었습니다.")`가 뜬다 → `bsk dialog status` → `bsk dialog accept <ID>`.

### 실수로 띄운 confirm 처리

`사진만등록하기` 링크는 confirm을 띄운다. 누르지 말고, 눌렀으면 `bsk dialog dismiss <ID>`로 닫는다.

---

## 5. 안전과 정리

- 답변·파일·로그에 수령인 이름/전화/주소/개인통관부호/사서함번호를 쓰지 않는다.
- 원본 스냅샷 JSON·PNG를 저장소에 남기지 않는다. 필요하면 임시 폴더에 두고 지운다.
- 커밋 전에 `scripts/scan-pii.ps1`로 패턴 검사를 한다.
