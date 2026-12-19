# m6-1 — 정보를 깔끔하게 정리하는 디지털 서랍장

동네 카페의 주문을 관리하는 관계형 데이터베이스를 설계하고, 업무 질문에 SQL 로 답한 기록이다.
테이블 5개와 1:N 관계 4개로 나눴고, 데이터베이스는 **SQLite 3.54.0** 을 썼다.

웹 프레임워크와 ORM 은 쓰지 않았다. 뷰·프로시저·트리거도 쓰지 않았다. SQL 만 직접 썼다.

## 어디에 무엇이 있는지

| 물어볼 만한 것 | 설명이 있는 곳 | 직접 확인하는 법 |
|---|---|---|
| 한 표에 다 넣으면 뭐가 문제인가 | [observations.md 1절](observations.md#1-데이터-중복과-수정-불일치-관찰) | 그 절의 명령을 순서대로 실행 |
| 제약조건이 뭘 막아 주나 | [observations.md 2절](observations.md#2-제약-위반-거부-확인) | `sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO customer (customer_id, name, phone, joined_on, tier) VALUES (1, '표하람', '010-2000-0099', '2026-12-20', 'BASIC');"` |
| 왜 SQLite 를 골랐나 | [observations.md 3절](observations.md#3-데이터베이스-선택-근거) | — |
| 전용 문법을 썼나 | [observations.md 3-3](observations.md#3-3-전용-문법을-쓴-곳) | `grep -n PRAGMA *.sql` |
| 테이블을 왜 이렇게 나눴나 | [schema.sql](schema.sql) 머리 주석 · [ERD](erd.png) | `sqlite3 cafe.db ".schema"` |
| 이 데이터베이스는 누가 쓰고 뭘 푸나 | [queries.sql](queries.sql) 머리 주석 | — |
| INNER 와 LEFT 가 왜 다른가 | [observations.md 4-1](observations.md#4-1-inner-join-과-left-join-의-행-수-차이) | Q4 와 Q5 를 차례로 실행 |
| 주문을 지우면 품목은 어떻게 되나 | [observations.md 4-2](observations.md#4-2-외래-키를-끈-채로-부모-행을-지우면) | Q10 실행 후 `PRAGMA foreign_key_check;` |
| 인덱스를 거는 게 이득인가 | [docs/bonus.md 보너스 1](docs/bonus.md#보너스-1--인덱스를-걸기-전과-건-뒤를-같은-쿼리로-재-보기) | `EXPLAIN QUERY PLAN` 전후 비교 |
| 같은 질문을 다른 쿼리로 풀 수 있나 | [docs/bonus.md 보너스 2](docs/bonus.md#보너스-2--같은-질문을-서브쿼리로도-조인으로도-풀어-보기) | (가)·(나) 쿼리 실행 |

## 파일 구조

```
.
|-- erd.png              산출물 1. ERD (erd.svg 가 원본)
|-- erd.svg
|-- schema.sql           산출물 2. 테이블·키·제약조건
|-- sample_data.sql      산출물 2. 샘플 데이터 (테이블마다 10행 이상)
|-- observations.md      산출물 3. 중복·불일치 관찰, 제약 위반 거부, 데이터베이스 선택 근거
|-- queries.sql          산출물 4. 업무 질문 8개와 쿼리 10개 + 실행 결과 주석
|-- docs/bonus.md        보너스 2가지
`-- README.md
```

`cafe.db` 는 저장소에 넣지 않았다 (`.gitignore`). 아래 두 줄이면 똑같이 다시 만들어진다.

## 실행 순서

```
$ sqlite3 cafe.db < schema.sql
$ sqlite3 cafe.db < sample_data.sql
$ sqlite3 -header -column cafe.db < queries.sql
```

`schema.sql` 을 먼저 실행해야 한다. `sample_data.sql` 은 테이블이 이미 있다고 보고 `INSERT` 만 한다.
`queries.sql` 은 위에서부터 순서대로 실행한다. 맨 끝 Q9(UPDATE)·Q10(DELETE) 이 데이터를 바꾸므로,
순서를 바꾸면 Q1~Q8 의 결과가 파일에 적힌 기록과 달라진다.

처음부터 다시 하려면 `rm cafe.db` 하고 위 세 줄을 다시 실행한다.
`schema.sql` 맨 앞에 `DROP TABLE IF EXISTS` 가 있어서 파일을 지우지 않고 다시 돌려도 된다.

빈 데이터베이스에 두 스크립트를 넣은 직후 상태는 이렇다.
`schema.sql` 이 테이블 5개를 만들고, `sample_data.sql` 이 행을 채운다.

```
$ sqlite3 cafe.db < schema.sql
$ echo $?
0
$ sqlite3 cafe.db ".tables"
cafe_order     category     customer     menu     order_item
$ echo $?
0
$ sqlite3 cafe.db < sample_data.sql
$ echo $?
0
$ sqlite3 -header -column cafe.db "SELECT 'category' AS table_name, COUNT(*) AS rows FROM category UNION ALL SELECT 'menu', COUNT(*) FROM menu UNION ALL SELECT 'customer', COUNT(*) FROM customer UNION ALL SELECT 'cafe_order', COUNT(*) FROM cafe_order UNION ALL SELECT 'order_item', COUNT(*) FROM order_item;"
table_name  rows
----------  ----
category      10
menu          12
customer      12
cafe_order    14
order_item    25
```

> SQLite 는 외래 키 제약이 **연결마다 꺼진 채** 시작한다.
> 그래서 세 `.sql` 파일 모두 맨 앞에 `PRAGMA foreign_keys = ON;` 을 넣어 두었다.
> 직접 `sqlite3` 를 열어 `INSERT` 를 해 볼 때도 같은 호출 안에서 이 줄을 먼저 실행해야 한다.

## 설계

![ERD](erd.png)

테이블 5개, 1:N 관계 4개다.

```
category 1---N menu 1---N order_item N---1 cafe_order N---1 customer
```

| 관계 | 뜻 | 샘플 데이터에서 |
|---|---|---|
| `category` 1:N `menu` | 한 분류에 메뉴가 여럿 | 커피 분류에 아메리카노·카페라떼·바닐라라떼·콜드브루 4개 |
| `customer` 1:N `cafe_order` | 한 고객이 여러 번 주문 | 한가람(1번)이 1·3·6번 주문 3건 |
| `cafe_order` 1:N `order_item` | 주문서 한 장에 품목 줄이 여럿 | 13번 주문서에 아메리카노·카페라떼·치즈케이크 3줄 |
| `menu` 1:N `order_item` | 한 메뉴가 여러 주문에 걸쳐 팔림 | 아메리카노가 1·4·6·10·13번 주문에 5줄 |

**자식 행이 없는 부모 행도 일부러 넣었다.** `LEFT JOIN` 과 `INNER JOIN` 의 차이가 데이터로 드러나게 하려고다.

- `customer` — 진겨레(11번), 표하람(12번): 가입만 하고 주문 이력 없음
- `menu` — 바닐라라떼(3번): 메뉴판에 있지만 한 잔도 안 팔림
- `category` — 스무디·빙수·원두판매·MD상품: 아직 등록한 메뉴 없음

나눈 기준은 **"무엇에 딸린 정보인가"** 다. 연락처는 고객에 딸린 값이라 `customer` 에만 두고
주문은 `customer_id` 로 가리킨다. 자세한 근거는 [schema.sql](schema.sql) 머리 주석에 있다.

`order_item.unit_price` 만 예외다. 메뉴 정가(`menu.price`)가 있는데도 주문 시점 판매가를 따로 적는다.
중복처럼 보이지만 **정가가 바뀌어도 과거 영수증 금액은 그대로여야 하기 때문**이고,
그게 실제로 지켜지는지는 [queries.sql 의 Q9](queries.sql) 에서 확인했다.

## 업무 질문과 쿼리

이 데이터베이스는 **점주 한 명과 아르바이트 두 명**이 쓴다.
감으로 하던 세 가지 판단 — 누가 단골인지, 어떤 메뉴를 뺄지, 언제 발주할지 — 에 답하는 게 목적이다.
사용 대상과 업무 문제는 [queries.sql](queries.sql) 상단 주석에 적었다.

| # | 업무 질문 | 범주 | 어떤 판단에 쓰나 |
|---|---|---|---|
| Q1 | 지금 파는 메뉴 중 가격이 높은 것부터 5개는? | 일반 조회 | 가격 조정 |
| Q2 | 최근에 들어온 주문 5건은 언제, 어느 창구로? | 일반 조회 | 교대 인수인계 |
| Q3 | 특정 주문서에 어떤 메뉴가 몇 개씩 담겼나? | INNER JOIN | 주문 확인·포장 누락 점검 |
| Q4 | 주문한 적 있는 고객은 각각 얼마를 썼나? | INNER JOIN | 단골 판단, 쿠폰 대상 |
| Q5 | 가입 회원 전체로는 각각 얼마를 썼나? | LEFT JOIN | 한 번도 안 온 회원 찾기 |
| Q6 | 메뉴 분류별 판매 수량과 매출은? | 집계 | 재료 발주 |
| Q7 | 날짜별 주문 건수·매출·건당 평균은? | 집계 | 발주 시점 |
| Q8 | 한 번도 안 팔린 메뉴는? | 서브쿼리 | 단종 후보 |
| Q9 | (아메리카노 정가 4500 → 4800 인상) | UPDATE | 원두 단가 반영 |
| Q10 | (중복 접수된 12번 주문 취소) | DELETE | 매출 집계 정정 |

범주별 개수는 미션 요구대로 **일반 조회 2 · 조인 3(INNER 2, LEFT 1) · 집계 2 · 서브쿼리 1 · 데이터 조작 2 = 10개**다.
조인과 집계를 함께 쓴 쿼리는 한 범주로만 셌고, 어느 쪽으로 셌는지는 각 쿼리 주석에 적었다.

**Q4 와 Q5 는 같은 세 테이블을 같은 조건으로 연결하고 조인 종류만 다르다.**
결과 행 수는 **INNER 가 10행, LEFT 가 12행**이다. 차이 2행이 주문 이력 없는 회원이다.
직접 센 기록은 [observations.md 4-1](observations.md#4-1-inner-join-과-left-join-의-행-수-차이) 에 있다.

쿼리 10개의 실행 결과는 전부 [queries.sql](queries.sql) 안에 주석으로 붙여 두었다.
**지어낸 출력은 없다.** 파일을 통째로 실행한 출력 72줄이 파일 안 주석과 글자까지 같은지 대조했다.

## 보너스 과제 2가지

둘 다 했다. 기록은 [docs/bonus.md](docs/bonus.md) 에 있다.

| 미션이 요구한 것 | 무엇을 했나 | 결론 |
|---|---|---|
| 쿼리 하나를 골라 인덱스 적용 전후의 실행 결과와 실행 계획 비교 | Q2 의 `cafe_order.ordered_at` 에 인덱스를 걸었다 뗐다 | 결과는 같고 실행 계획이 `SCAN` + 임시 정렬 → `SEARCH ... USING INDEX` 로 바뀌었다 |
| 같은 업무 질문을 조인과 서브쿼리로 각각 풀어 비교 | 업무 질문 8을 `NOT IN` 서브쿼리와 `LEFT JOIN` + `IS NULL` 로 | 결과는 같다. 질문 모양이 "~에 없는 것"이라 서브쿼리가 읽기 쉽다 |

### 보너스 1 — 인덱스

행이 14개뿐이라 속도 차이가 안 보여서, **같은 스키마·같은 쿼리에 데이터만 20만 행으로 늘려** 다시 쟀다.

| | 1회당 |
|---|---|
| 인덱스 없음 (500회 반복, 2.38초) | 약 4.8 ms |
| 인덱스 있음 (5000회 반복, 0.04초) | 약 0.008 ms |

대신 쓰기가 1.6배 느려지고(20만 행 삽입 0.12초 → 0.19초) 인덱스가 5.0 MB 를 더 쓴다.
**지금 이 카페에는 둘 값이 없다**고 판단했다. 주문이 하루 몇 건이라 전부 훑어도 사람이 느낄 시간이 아니다.
나중에 `CREATE INDEX` 한 줄로 붙일 수 있어서 미리 걸어 둘 이유가 없다.

### 보너스 2 — 조인과 서브쿼리

두 쿼리 결과는 1행으로 똑같다. 읽기는 서브쿼리 쪽이 쉽다.
다만 `NOT IN` 은 목록에 `NULL` 이 섞이면 **아무 행도 안 돌려준다.**
제약 없는 임시 테이블로 재현해 보니 같은 데이터에서 서브쿼리 0행, `LEFT JOIN` 10행이 나왔다.
내 데이터에서 서브쿼리를 써도 되는 건 `order_item.menu_id` 에 `NOT NULL` 을 걸어 뒀기 때문이다.
**짧은 쿼리를 고르기 전에 스키마를 먼저 봐야 한다**는 게 이번에 남은 것이다.

## 확인한 것

| 확인 | 방법 | 결과 |
|---|---|---|
| 스키마·샘플이 깨끗한 상태에서 실행되는가 | `rm cafe.db` 후 두 스크립트 실행 | 종료 코드 0, 0 |
| 테이블마다 10행 이상인가 | `COUNT(*)` 전수 | 10 / 12 / 12 / 14 / 25 |
| 참조가 깨진 행이 있는가 | `PRAGMA foreign_key_check` | 출력 없음 |
| `queries.sql` 의 결과 주석이 실제 출력과 같은가 | 파일 실행 출력 72줄을 주석과 문자열 대조 | 어긋난 줄 0 |
| 제약 위반 4가지가 실제로 거부되는가 | 7건을 직접 넣어 봄 | 전부 거부, 행 수 변화 0 |
| SQLite 전용 문법을 어디에 썼는가 | 주석을 뺀 실행문만 추려 검색 | `PRAGMA` 3곳뿐 |

## 솔직히 적어 두는 것

- **`sqlite>` 프롬프트가 보이는 세션 로그는 없다.** 내 맥의 sqlite3 는 대화형 프롬프트가
  `SQLite-3.54 cafe.db->` 이고 색상 제어문자가 섞여서 로그가 읽히지 않는다.
  그래서 기록을 전부 셸 한 줄 호출(`$ sqlite3 ...`) 로 통일했다. 그대로 복사해 재실행할 수 있다.
- **오류 메시지가 미션 예시와 형식이 다르다.** 알맹이(`FOREIGN KEY constraint failed`)는 같고
  앞에 붙는 설명과 종료 코드가 다르다. 버전 차이이고, 세 가지 형식을 모두
  [observations.md 2-7](observations.md#2-7-오류-메시지-형식은-입력-경로마다-다르다) 에 적어 두었다.
- **보너스 1 의 "약 600배"는 그대로 믿을 값이 아니다.** 인덱스 쪽 측정값에는 쿼리를
  5000번 파싱하는 비용이 섞여 있다. 확실한 건 인덱스 없는 쪽이 행 수에 비례해 느려진다는 것이다.
- **20만 행 측정에 쓴 `big.db` 는 저장소에 없다.** 11 MB 라 넣지 않았다.
  만드는 명령은 [docs/bonus.md](docs/bonus.md) 에 그대로 적혀 있다.
- 샘플 데이터의 이름과 전화번호는 **전부 지어낸 값**이다. 실제 개인정보는 쓰지 않았다.
