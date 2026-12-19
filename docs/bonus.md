# 보너스 과제 2가지

미션 5절의 보너스 두 가지를 모두 했다. 아래 출력은 전부 직접 실행해 복사한 것이다.

## 한눈에 보는 표

| 미션이 요구한 것 | 구현·기록 위치 | 확인 명령 |
|---|---|---|
| 쿼리 하나를 골라 인덱스 전후 실행 결과와 실행 계획 비교 | [보너스 1](#보너스-1--인덱스를-걸기-전과-건-뒤를-같은-쿼리로-재-보기) · 대상은 `queries.sql` 의 Q2 | `sqlite3 cafe.db "EXPLAIN QUERY PLAN SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"` |
| 인덱스 컬럼은 기본 키와 UNIQUE 를 뺀 것에서 고르기 | `cafe_order.ordered_at` — 기본 키는 `order_id`, 이 테이블에 UNIQUE 선언은 없다 | `sqlite3 cafe.db ".schema cafe_order"` |
| 같은 업무 질문을 조인과 서브쿼리로 각각 풀어 비교 | [보너스 2](#보너스-2--같은-질문을-서브쿼리로도-조인으로도-풀어-보기) · 업무 질문 8 (`queries.sql` Q8) | 아래 (가)·(나) 쿼리를 차례로 실행 |

두 보너스 모두 **요구 4의 스키마와 요구 6의 쿼리를 그대로** 썼다. 스키마는 건드리지 않았고,
인덱스는 `CREATE INDEX` 로 따로 붙였다 뗐다.

---

## 보너스 1 — 인덱스를 걸기 전과 건 뒤를 같은 쿼리로 재 보기

> 배움 포인트 (미션 5절): *"인덱스가 필요한지는 짐작이 아니라 같은 쿼리를 두 번 측정해 보고 정하는 것임을 확인할 수 있다."*

### 고른 쿼리와 컬럼

- 쿼리: `queries.sql` 의 **Q2** — "최근에 들어온 주문 5건은 언제, 어느 창구로?"
- 인덱스를 걸 컬럼: **`cafe_order.ordered_at`**

이 컬럼을 고른 이유는 Q2 가 `ordered_at` 으로 **거르고(WHERE) 또 정렬(ORDER BY)** 하기 때문이다.
`cafe_order` 의 기본 키는 `order_id` 고 이 테이블에는 `UNIQUE` 선언이 없어서,
미션이 제외하라고 한 두 종류(기본 키, UNIQUE 선언 컬럼)에 해당하지 않는다.

### 인덱스 적용 전

```
$ sqlite3 cafe.db "EXPLAIN QUERY PLAN SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"
QUERY PLAN
|--SCAN cafe_order
`--USE TEMP B-TREE FOR ORDER BY

$ sqlite3 -header -column cafe.db "SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"
order_id     ordered_at     channel
--------  ----------------  -------
      14  2026-12-16 18:30  APP
      13  2026-12-15 10:50  STORE
      12  2026-12-14 12:05  KIOSK
      11  2026-12-12 16:35  APP
      10  2026-12-11 08:20  STORE

$ sqlite3 cafe.db '.indexes cafe_order'
```

마지막 명령은 출력이 없다. 이 테이블에 인덱스가 하나도 없다는 뜻이다.

### 인덱스 적용 후

```
$ sqlite3 cafe.db "CREATE INDEX idx_cafe_order_ordered_at ON cafe_order(ordered_at);"
$ sqlite3 cafe.db '.indexes cafe_order'
idx_cafe_order_ordered_at

$ sqlite3 cafe.db "EXPLAIN QUERY PLAN SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"
QUERY PLAN
`--SEARCH cafe_order USING INDEX idx_cafe_order_ordered_at (ordered_at>?)

$ sqlite3 -header -column cafe.db "SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"
order_id     ordered_at     channel
--------  ----------------  -------
      14  2026-12-16 18:30  APP
      13  2026-12-15 10:50  STORE
      12  2026-12-14 12:05  KIOSK
      11  2026-12-12 16:35  APP
      10  2026-12-11 08:20  STORE
```

### 무엇이 달라졌나

**결과는 다섯 행이 순서까지 똑같다.** 인덱스는 답을 바꾸지 않는다. 답을 찾아가는 길만 바꾼다.

바뀐 것은 실행 계획이고, 두 군데가 달라졌다.

| | 인덱스 전 | 인덱스 후 |
|---|---|---|
| 행을 찾는 방법 | `SCAN cafe_order` — 테이블을 처음부터 끝까지 훑는다 | `SEARCH cafe_order USING INDEX ... (ordered_at>?)` — 인덱스에서 `2026-12-10` 자리를 바로 찾아 거기서부터 읽는다 |
| 정렬 | `USE TEMP B-TREE FOR ORDER BY` — 찾은 행을 임시 자료구조에 넣고 다시 정렬한다 | 그 줄이 **사라졌다** |

두 번째가 더 중요하다. 인덱스는 `ordered_at` 순서대로 저장되어 있어서,
거꾸로 읽기만 하면 `ORDER BY ordered_at DESC` 가 이미 풀려 있다.
정렬하려고 임시로 쌓는 단계 자체가 없어진 것이다.

### 행이 14개뿐이라 속도는 안 보인다 — 그래서 데이터를 늘려 봤다

샘플 데이터는 주문이 14건이다. 이 정도면 전부 훑어도 순식간이라 시간 차이가 안 나온다.
미션도 "행 수가 적어 차이가 뚜렷하지 않으면 실행 계획만 적으라"고 했는데,
**정말 차이가 없는 건지 아니면 데이터가 적어서인지**를 확인하고 싶어서
같은 스키마·같은 쿼리에 데이터만 늘린 별도 파일(`big.db`)을 만들어 쟀다.

측정용 파일을 만드는 명령은 이렇다. **`cafe.db` 를 복사하지 않고 빈 파일에서 새로 만든다.**
바로 위에서 `cafe.db` 에 인덱스를 걸어 둔 상태라, 복사하면 인덱스가 딸려와서
"인덱스 없을 때"를 잴 수 없다. (처음에 복사로 했다가 `index ... already exists` 를 보고 알았다)

```
$ rm -f big.db
$ sqlite3 big.db < schema.sql
$ sqlite3 big.db < sample_data.sql
$ sqlite3 big.db "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM n WHERE i < 200000) INSERT INTO cafe_order (order_id, customer_id, ordered_at, channel) SELECT 1000+i, 1+(i%10), substr(datetime('2020-01-01', '+' || (i*20) || ' minutes'), 1, 16), 'APP' FROM n;"
$ sqlite3 -header -column big.db "SELECT COUNT(*) AS total_rows, MIN(ordered_at) AS first_at, MAX(ordered_at) AS last_at FROM cafe_order;"
total_rows      first_at          last_at
----------  ----------------  ----------------
    200014  2020-01-01 00:20  2027-08-09 18:40
$ sqlite3 -header -column big.db "SELECT COUNT(*) AS rows_in_range FROM cafe_order WHERE ordered_at >= '2026-12-10';"
rows_in_range
-------------
        17487
```

`customer_id` 를 `1+(i%10)` 으로 만든 것은 샘플에 있는 고객 1~10번만 쓰려는 것이다.
없는 고객을 참조하면 외래 키에 걸린다. 이 `datetime` 과 `||` 는 SQLite 문법이지만
**측정용 데이터를 만드는 명령이고 제출하는 `.sql` 세 개에는 들어 있지 않다.**

같은 쿼리를 500번(인덱스 없을 때) 또는 5000번(있을 때) 반복해 실행하고 전체 시간을 쟀다.
한 번만 재면 0.01초 단위 아래로 내려가 `0.00` 으로 뭉개져서, 반복해서 1회당 시간을 구했다.

```
$ Q2="SELECT order_id, ordered_at, channel FROM cafe_order WHERE ordered_at >= '2026-12-10' ORDER BY ordered_at DESC LIMIT 5;"
$ { repeat 500 echo "$Q2" } > rep500.sql
$ { repeat 5000 echo "$Q2" } > rep5000.sql
$ wc -l rep500.sql rep5000.sql
     500 rep500.sql
    5000 rep5000.sql
    5500 total
$ cp big.db big_noidx.db
$ sqlite3 big.db "CREATE INDEX idx_cafe_order_ordered_at ON cafe_order(ordered_at);"
$ for r in 1 2 3; do /usr/bin/time -p sqlite3 big_noidx.db < rep500.sql > /dev/null; done 2>&1 | grep real
real 2.37
real 2.36
real 2.38
$ for r in 1 2 3; do /usr/bin/time -p sqlite3 big.db < rep5000.sql > /dev/null; done 2>&1 | grep real
real 0.04
real 0.04
real 0.04
$ { repeat 5000 echo "SELECT 1;" } > base5000.sql
$ for r in 1 2 3; do /usr/bin/time -p sqlite3 big.db < base5000.sql > /dev/null; done 2>&1 | grep real
real 0.00
real 0.00
real 0.00
```

마지막 것은 기준선이다. `SELECT 1;` 5000번이 `0.00` 이니까, 쿼리를 읽고 넘기는 비용 자체는
측정 한계 아래다. 위 숫자는 조회에 쓴 시간으로 봐도 된다.

> 반복 파일을 만들 때 중괄호가 필요하다. `repeat 500 echo "$Q2" > rep500.sql` 처럼 쓰면
> **매 반복마다 파일을 새로 덮어써서 1줄짜리 파일이 된다.** 처음에 이렇게 했다가
> "인덱스 없는 쪽이 0.01초"라는 이상한 값이 나왔고, `wc -l` 로 세어 보고 알았다.
> 측정값이 예상과 다르면 측정 장치부터 의심하는 게 맞았다.

| | 반복 | 전체 시간 | 1회당 |
|---|---|---|---|
| 인덱스 없음 | 500회 | 2.38초 | 약 **4.8 ms** |
| 인덱스 있음 | 5000회 | 0.04초 | 약 **0.008 ms** |

약 **600배** 차이다. 다만 이 배수는 그대로 믿을 값이 아니다.
인덱스 쪽 0.04초에는 쿼리를 5000번 파싱하는 비용이 섞여 있어서, 실제 조회 시간은 이보다 더 짧다.
확실하게 말할 수 있는 건 **인덱스 없는 쪽은 전체를 훑느라 행 수에 비례해 느려지고,
있는 쪽은 20만 행이어도 측정이 안 될 만큼 빠르다**는 것이다.

### 인덱스를 두는 값이 있나

공짜가 아니라서 비용도 쟀다.

```
$ INS="WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM n WHERE i < 200000) INSERT INTO cafe_order (order_id, customer_id, ordered_at, channel) SELECT 900000+i, 1+(i%10), substr(datetime('2019-01-01', '+' || (i*20) || ' minutes'), 1, 16), 'APP' FROM n;"
$ for db in big_noidx.db big.db; do printf '%-14s' "$db"; for r in 1 2 3; do cp $db t.db; /usr/bin/time -p sqlite3 t.db "$INS" 2>&1 | grep real | tr '\n' ' '; rm -f t.db; done; echo; done
big_noidx.db  real 0.12 real 0.12 real 0.11
big.db        real 0.19 real 0.19 real 0.19
$ sqlite3 -header -column big.db "SELECT name, SUM(pgsize) AS bytes FROM dbstat WHERE name IN ('cafe_order','idx_cafe_order_ordered_at') GROUP BY name;"
          name              bytes
-------------------------  -------
cafe_order                 6258688
idx_cafe_order_ordered_at  5009408
```

매번 `cp` 로 사본을 떠서 재는 이유는, 한 파일에 계속 넣으면 두 번째부터는
행이 이미 더 많은 상태라 조건이 달라지기 때문이다.

- 쓰기: 20만 행 넣는 데 0.12초 → 0.19초. 약 **1.6배** 느려진다. 행을 넣을 때마다 인덱스도 같이 고쳐야 해서다.
- 용량: 인덱스가 **5.0 MB**. 테이블 본체(6.3 MB)의 80%나 된다.

**판단: 지금 이 카페에는 둘 값이 없다.** 주문이 하루 몇 건이라 1년 모아도 수천 행이고,
전부 훑어도 사람이 느낄 시간이 아니다. 용량이 거의 두 배가 되는 대가만 남는다.

**둘 값이 생기는 시점은 정해져 있다.** Q2 처럼 "최근 것만 보는" 조회는 데이터가 쌓일수록 느려지는데,
이 가게가 지점을 늘려 주문이 수만 건이 되면 그때는 4.8 ms 와 0.008 ms 의 차이가 화면 반응으로 나타난다.
그때 다시 재 보고 붙이면 된다. 인덱스는 `CREATE INDEX` 한 줄로 나중에 붙일 수 있어서
**미리 걸어 둘 이유가 없다**는 점이 판단에 중요하게 작용했다.

실제로 이번에 배운 게 이거다. 처음에는 "인덱스는 좋은 것"이라고만 알고 있었는데,
재 보니 **같은 인덱스가 14행에서는 아무 의미가 없고 20만 행에서는 600배**였다.
쿼리와 인덱스만 보고는 정할 수 없고 데이터가 얼마나 쌓였는지를 같이 봐야 한다.

---

## 보너스 2 — 같은 질문을 서브쿼리로도, 조인으로도 풀어 보기

> 배움 포인트 (미션 5절): *"한 질문에 답하는 길이 하나가 아니라는 것을 자기 데이터로 확인할 수 있다."*

### 고른 업무 질문

`queries.sql` 의 **업무 질문 8 — "메뉴판에 있는데 한 번도 안 팔린 메뉴는?"** 을 그대로 썼다.
단종 후보를 추릴 때 쓰는 질문이다.

> 아래 실행은 `schema.sql` → `sample_data.sql` 만 넣은 상태(Q9·Q10 실행 전)에서 했다.
> Q10 이 주문 한 건을 지우기 때문에, 그 뒤에 돌리면 결과가 달라질 수 있다.

### (가) 서브쿼리로 — `queries.sql` 의 Q8 그대로

```sql
SELECT menu_id, name, price, is_active
FROM menu
WHERE menu_id NOT IN (SELECT menu_id FROM order_item)
ORDER BY menu_id;
```

```
menu_id     name     price  is_active
-------  ----------  -----  ---------
      3  바닐라라떼   5500          1
```

### (나) 조인으로 — LEFT JOIN 한 뒤 짝이 없는 행만

```sql
SELECT m.menu_id, m.name, m.price, m.is_active
FROM menu AS m
LEFT JOIN order_item AS i ON i.menu_id = m.menu_id
WHERE i.order_item_id IS NULL
ORDER BY m.menu_id;
```

```
menu_id     name     price  is_active
-------  ----------  -----  ---------
      3  바닐라라떼   5500          1
```

### 결과와 모양 비교

| | (가) 서브쿼리 | (나) LEFT JOIN |
|---|---|---|
| 결과 | 1행 (바닐라라떼) | 1행 (바닐라라떼) — **완전히 같다** |
| 문장 길이 | 4줄 | 5줄 |
| 읽는 순서 | "팔린 메뉴 목록을 만들고, 거기 없는 메뉴를 고른다" | "메뉴에 주문 기록을 붙여 보고, 안 붙은 행만 남긴다" |
| 별칭 | 필요 없음 | `m`, `i` 두 개 필요 |
| 실행 계획 | `SCAN menu` + `LIST SUBQUERY` | `SCAN m` + `SEARCH i USING AUTOMATIC COVERING INDEX` |

실행 계획은 이렇게 나왔다.

```
$ sqlite3 cafe.db "EXPLAIN QUERY PLAN SELECT menu_id, name, price, is_active FROM menu WHERE menu_id NOT IN (SELECT menu_id FROM order_item) ORDER BY menu_id;"
QUERY PLAN
|--SCAN menu
`--LIST SUBQUERY 1
   |--SCAN order_item USING COVERING INDEX sqlite_autoindex_order_item_1
   `--CREATE BLOOM FILTER

$ sqlite3 cafe.db "EXPLAIN QUERY PLAN SELECT m.menu_id, m.name, m.price, m.is_active FROM menu AS m LEFT JOIN order_item AS i ON i.menu_id = m.menu_id WHERE i.order_item_id IS NULL ORDER BY m.menu_id;"
QUERY PLAN
|--SCAN m
|--BLOOM FILTER ON i (menu_id=?)
`--SEARCH i USING AUTOMATIC COVERING INDEX (menu_id=?) LEFT-JOIN
```

서브쿼리 쪽은 `sqlite_autoindex_order_item_1` 을 쓴다. 이건 내가 만든 게 아니라
`schema.sql` 의 `UNIQUE (order_id, menu_id)` 때문에 **SQLite 가 자동으로 만든 인덱스**다.
조인 쪽은 쓸 인덱스가 없어서 실행하는 동안 임시 인덱스(`AUTOMATIC COVERING INDEX`)를 만들어 쓴다.
행이 25개뿐이라 둘 다 체감 차이는 없다.

### 어느 쪽이 읽기 쉬운가

**이 질문에서는 (가) 서브쿼리가 읽기 쉽다.** 질문이 "~에 없는 것"이고 문장도
`NOT IN (팔린 메뉴 목록)` 이라, **묻는 말과 쓰는 말의 순서가 같기** 때문이다.

(나) 는 한 단계를 돌아간다. 안 팔린 메뉴를 찾는데 일단 주문 기록을 **붙여 보고**,
`WHERE i.order_item_id IS NULL` 로 "안 붙은 것"을 골라낸다.
`LEFT JOIN` 을 한 다음 `IS NULL` 로 거른다는 수법을 알고 있어야 읽히는 문장이라,
SQL 을 처음 보는 사람에게는 (가) 쪽이 바로 들어온다.

다만 **(나) 가 나은 경우도 분명히 있다.** 여기서는 "안 팔렸다"만 알면 되지만,
질문이 "메뉴별로 몇 개 팔렸나, 0개인 것도 포함해서" 로 바뀌면 서브쿼리로는
판매 수량을 같이 가져올 수 없다. 그때는 `LEFT JOIN` + `COUNT` 여야 한다.
실제로 `queries.sql` 의 Q5 가 그 경우다.

### 그리고 (가) 에는 함정이 하나 있다

`NOT IN` 은 괄호 안 목록에 `NULL` 이 하나라도 섞이면 **아무 행도 돌려주지 않는다.**
"그렇다더라"로 넘기지 않고 재현해 봤다. `order_item.menu_id` 에는 `NOT NULL` 이 걸려 있어서
NULL 을 넣을 수 없으므로, 제약이 없는 임시 테이블을 따로 만들어 확인했다.

```
$ sqlite3 -header -column cafe.db "
CREATE TABLE loose_item (loose_id INTEGER PRIMARY KEY, menu_id INTEGER);
INSERT INTO loose_item VALUES (1, 1), (2, 2), (3, NULL);
SELECT '(가) NOT IN 서브쿼리' AS method, COUNT(*) AS result_rows FROM (SELECT menu_id FROM menu WHERE menu_id NOT IN (SELECT menu_id FROM loose_item));
SELECT '(나) LEFT JOIN' AS method, COUNT(*) AS result_rows FROM (SELECT m.menu_id FROM menu AS m LEFT JOIN loose_item AS l ON l.menu_id = m.menu_id WHERE l.loose_id IS NULL);"
       method         result_rows
--------------------  -----------
(가) NOT IN 서브쿼리            0
    method      result_rows
--------------  -----------
(나) LEFT JOIN           10
```

같은 데이터인데 **(가) 는 0행, (나) 는 10행**이다. 1번과 2번 메뉴만 "팔린" 상태니까
나머지 10개가 나오는 (나) 가 맞다. (가) 가 0을 주는 건
`NULL` 과 비교한 결과가 참도 거짓도 아니라서 `NOT IN` 전체가 참이 될 수 없기 때문이다.

NULL 행만 빼면 둘이 같아진다.

```
$ sqlite3 -header -column cafe.db "
DELETE FROM loose_item WHERE menu_id IS NULL;
SELECT '(가) NOT IN 서브쿼리' AS method, COUNT(*) AS result_rows FROM (SELECT menu_id FROM menu WHERE menu_id NOT IN (SELECT menu_id FROM loose_item));
SELECT '(나) LEFT JOIN' AS method, COUNT(*) AS result_rows FROM (SELECT m.menu_id FROM menu AS m LEFT JOIN loose_item AS l ON l.menu_id = m.menu_id WHERE l.loose_id IS NULL);"
       method         result_rows
--------------------  -----------
(가) NOT IN 서브쿼리           10
    method      result_rows
--------------  -----------
(나) LEFT JOIN           10
```

**내 데이터에서 (가) 를 써도 되는 이유가 여기서 분명해졌다.**
`schema.sql` 에서 `order_item.menu_id` 에 `NOT NULL` 을 걸어 뒀기 때문에 그 목록에는 NULL 이 들어올 수 없다.
제약조건이 데이터를 지키는 동시에 **더 짧은 쿼리를 쓸 수 있게 해 준** 자리다.
만약 그 제약이 없었다면 읽기 어렵더라도 (나) 를 써야 했다.

### 두 쿼리를 다 써 보고 남은 것

한 질문에 답하는 길이 둘이고, **결과가 같다고 해서 아무거나 써도 되는 건 아니었다.**
읽기 쉬운 쪽은 질문의 모양이 정하고(여기서는 서브쿼리),
써도 되는지는 **데이터에 걸린 제약이 정한다**(NOT NULL 이 있어서 NOT IN 이 안전했다).
짧은 쪽을 고르기 전에 스키마를 먼저 봐야 한다는 걸 이번에 알았다.
