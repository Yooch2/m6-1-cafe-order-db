# 관찰 기록 (observations.md)

카페 주문 관리 데이터베이스를 만들면서 직접 실행한 결과를 모은 문서다.
아래 명령과 출력은 전부 내 맥(macOS, SQLite 3.54.0)에서 실행해 그대로 옮긴 것이다.

## 목차

- [1. 데이터 중복과 수정 불일치 관찰](#1-데이터-중복과-수정-불일치-관찰)
  - [1-1. 동일한 정보가 여러 행에 중복된 상태](#1-1-동일한-정보가-여러-행에-중복된-상태)
  - [1-2. 중복된 정보 중 일부만 수정한 결과](#1-2-중복된-정보-중-일부만-수정한-결과)
  - [1-3. 테이블 분리 후 동일한 정보를 수정한 결과](#1-3-테이블-분리-후-동일한-정보를-수정한-결과)
  - [1-4. 무엇이 달라졌나](#1-4-무엇이-달라졌나)
- [2. 제약 위반 거부 확인](#2-제약-위반-거부-확인)
  - [2-0. 외래 키 제약이 켜져 있는지부터 확인](#2-0-외래-키-제약이-켜져-있는지부터-확인)
  - [2-1. 기본 키 중복](#2-1-기본-키-중복)
  - [2-2. 존재하지 않는 외래 키 참조](#2-2-존재하지-않는-외래-키-참조)
  - [2-3. NOT NULL 위반](#2-3-not-null-위반)
  - [2-4. UNIQUE 위반](#2-4-unique-위반)
  - [2-5. 요구 4가지 외에 걸어 둔 제약](#2-5-요구-4가지-외에-걸어-둔-제약)
  - [2-6. 거부된 뒤 데이터가 그대로인지](#2-6-거부된-뒤-데이터가-그대로인지)
  - [2-7. 오류 메시지 형식은 입력 경로마다 다르다](#2-7-오류-메시지-형식은-입력-경로마다-다르다)
- [3. 데이터베이스 선택 근거](#3-데이터베이스-선택-근거)
  - [3-1. SQLite 를 고른 이유](#3-1-sqlite-를-고른-이유)
  - [3-2. 알고도 받아들인 단점](#3-2-알고도-받아들인-단점)
  - [3-3. 전용 문법을 쓴 곳](#3-3-전용-문법을-쓴-곳)
- [4. 쿼리를 쓰면서 확인한 것](#4-쿼리를-쓰면서-확인한-것)
  - [4-1. INNER JOIN 과 LEFT JOIN 의 행 수 차이](#4-1-inner-join-과-left-join-의-행-수-차이)
  - [4-2. 외래 키를 끈 채로 부모 행을 지우면](#4-2-외래-키를-끈-채로-부모-행을-지우면)

---

## 1. 데이터 중복과 수정 불일치 관찰

실습 상황은 이렇다. 카페 주문을 `order_flat` 이라는 **표 하나**에 전부 적어 두었다.
한 행에 고객 이름·연락처·메뉴·가격·주문일이 같이 들어 있어서, 같은 고객이 세 번 주문하면
그 고객의 연락처도 세 번 적힌다. 이 상태에서 고객이 번호를 바꿨다고 하고 수정해 본다.

### 요약표

| 시도 | 결과 |
|---|---|
| 동일한 정보가 여러 행에 중복된 상태 확인 | 고객 3명의 주문 7행인데 연락처는 7번 적혀 있다. 한가람은 같은 번호가 3행에 중복됐다 |
| 중복된 정보 중 일부만 수정한 결과 | `WHERE row_id = 1` 로 1행만 고치니 한가람의 연락처가 `010-2000-9999` 와 `010-2000-0001` 두 가지가 됐다 (`phone_kinds = 2`). 표만 보고는 어느 쪽이 맞는지 알 수 없다 |
| 테이블 분리 후 동일한 정보를 수정한 결과 | `flat_customer` 1행만 고쳤는데(`changes() = 1`) 한가람의 주문 3건이 모두 새 번호로 조회됐다. 어긋날 행 자체가 없다 |

### 1-1. 동일한 정보가 여러 행에 중복된 상태

```
$ sqlite3 dup_demo.db "CREATE TABLE order_flat (row_id INTEGER PRIMARY KEY, customer_name TEXT, customer_phone TEXT, menu_name TEXT, price INTEGER, ordered_on TEXT);"
$ sqlite3 dup_demo.db "INSERT INTO order_flat VALUES (1,'한가람','010-2000-0001','아메리카노',4500,'2026-12-01'),(2,'도이든','010-2000-0002','카페라떼',5000,'2026-12-01'),(3,'한가람','010-2000-0001','콜드브루',5500,'2026-12-03'),(4,'노아람','010-2000-0003','아메리카노',4500,'2026-12-04'),(5,'한가람','010-2000-0001','바닐라라떼',5500,'2026-12-07'),(6,'도이든','010-2000-0002','아메리카노',4500,'2026-12-08'),(7,'노아람','010-2000-0003','카페라떼',5000,'2026-12-09');"
$ sqlite3 -header -column dup_demo.db "SELECT * FROM order_flat ORDER BY row_id;"
row_id  customer_name  customer_phone  menu_name   price  ordered_on
------  -------------  --------------  ----------  -----  ----------
     1  한가람         010-2000-0001   아메리카노   4500  2026-12-01
     2  도이든         010-2000-0002   카페라떼     5000  2026-12-01
     3  한가람         010-2000-0001   콜드브루     5500  2026-12-03
     4  노아람         010-2000-0003   아메리카노   4500  2026-12-04
     5  한가람         010-2000-0001   바닐라라떼   5500  2026-12-07
     6  도이든         010-2000-0002   아메리카노   4500  2026-12-08
     7  노아람         010-2000-0003   카페라떼     5000  2026-12-09
```

같은 연락처가 몇 번씩 적혀 있는지 세어 봤다.

```
$ sqlite3 -header -column dup_demo.db "SELECT customer_name, customer_phone, COUNT(*) AS rows_kept FROM order_flat GROUP BY customer_name, customer_phone ORDER BY customer_name;"
customer_name  customer_phone  rows_kept
-------------  --------------  ---------
노아람         010-2000-0003           2
도이든         010-2000-0002           2
한가람         010-2000-0001           3
```

고객은 3명인데 연락처는 7칸에 적혀 있다. 한가람의 번호는 3행에 같은 값으로 들어 있다.
**연락처는 고객에 딸린 정보인데 주문 건수만큼 복사되어 있는 상태**다.

### 1-2. 중복된 정보 중 일부만 수정한 결과

한가람이 번호를 `010-2000-9999` 로 바꿨다고 하고, 눈에 보인 첫 행만 고쳐 봤다.

```
$ sqlite3 dup_demo.db "UPDATE order_flat SET customer_phone = '010-2000-9999' WHERE row_id = 1; SELECT changes() AS updated_rows;"
1
$ sqlite3 -header -column dup_demo.db "SELECT row_id, customer_name, customer_phone, menu_name FROM order_flat WHERE customer_name = '한가람' ORDER BY row_id;"
row_id  customer_name  customer_phone  menu_name
------  -------------  --------------  ----------
     1  한가람         010-2000-9999   아메리카노
     3  한가람         010-2000-0001   콜드브루
     5  한가람         010-2000-0001   바닐라라떼
$ sqlite3 -header -column dup_demo.db "SELECT customer_name, COUNT(DISTINCT customer_phone) AS phone_kinds FROM order_flat GROUP BY customer_name ORDER BY customer_name;"
customer_name  phone_kinds
-------------  -----------
노아람                   1
도이든                   1
한가람                   2
```

한 사람의 연락처가 **두 가지**가 됐다. 이게 갱신 이상이다.
문제는 틀린 값이 생겼다는 것만이 아니라, **표만 보고는 어느 쪽이 맞는지 판단할 근거가 없다는 점**이다.
`010-2000-9999` 가 새 번호인지, 아니면 1번 행을 잘못 건드린 건지 데이터 안에 적혀 있지 않다.

이 상태에서 테이블을 분리하려고 고객 목록을 뽑으면 이렇게 된다.

```
$ sqlite3 -header -column dup_demo.db "SELECT DISTINCT customer_name, customer_phone FROM order_flat ORDER BY customer_name, customer_phone;"
customer_name  customer_phone
-------------  --------------
노아람         010-2000-0003
도이든         010-2000-0002
한가람         010-2000-0001
한가람         010-2000-9999
```

실제 고객은 3명인데 **4명으로 보인다.** 한 번 어긋나고 나면 분리하는 것만으로는 고쳐지지 않고,
어느 값이 맞는지 사람이 따로 확인해 주어야 한다는 뜻이다.
그래서 분리 전에 한 표에서 먼저 값을 맞췄다. 이때 **고쳐야 하는 행이 3개**라는 게 그대로 드러난다.

```
$ sqlite3 dup_demo.db "UPDATE order_flat SET customer_phone = '010-2000-9999' WHERE customer_name = '한가람'; SELECT changes() AS updated_rows;"
3
```

### 1-3. 테이블 분리 후 동일한 정보를 수정한 결과

같은 데이터를 **고객 테이블**과 **주문 테이블** 둘로 나눴다.
연락처는 `flat_customer` 에만 두고, 주문은 고객 번호로 가리키게 했다.

```
$ sqlite3 dup_demo.db "CREATE TABLE flat_customer (customer_id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL UNIQUE); CREATE TABLE flat_order (order_id INTEGER PRIMARY KEY, customer_id INTEGER NOT NULL REFERENCES flat_customer(customer_id), menu_name TEXT NOT NULL, price INTEGER NOT NULL, ordered_on TEXT NOT NULL);"
$ sqlite3 dup_demo.db "INSERT INTO flat_customer (name, phone) SELECT DISTINCT customer_name, customer_phone FROM order_flat; INSERT INTO flat_order (order_id, customer_id, menu_name, price, ordered_on) SELECT f.row_id, c.customer_id, f.menu_name, f.price, f.ordered_on FROM order_flat AS f JOIN flat_customer AS c ON c.phone = f.customer_phone;"
$ sqlite3 -header -column dup_demo.db "SELECT 'flat_customer' AS table_name, COUNT(*) AS rows FROM flat_customer UNION ALL SELECT 'flat_order', COUNT(*) FROM flat_order;"
 table_name    rows
-------------  ----
flat_customer     3
flat_order        7
```

이제 번호를 한 번 더 바꿔 본다. 1-2와 똑같이 "한가람의 번호를 바꾼다"는 수정이다.

```
$ sqlite3 dup_demo.db "UPDATE flat_customer SET phone = '010-2000-7777' WHERE name = '한가람'; SELECT changes() AS updated_rows;"
1
$ sqlite3 -header -column dup_demo.db "SELECT o.order_id, c.name, c.phone, o.menu_name FROM flat_order AS o JOIN flat_customer AS c ON c.customer_id = o.customer_id WHERE c.name = '한가람' ORDER BY o.order_id;"
order_id   name       phone      menu_name
--------  ------  -------------  ----------
       1  한가람  010-2000-7777  아메리카노
       3  한가람  010-2000-7777  콜드브루
       5  한가람  010-2000-7777  바닐라라떼
$ sqlite3 -header -column dup_demo.db "SELECT c.name, COUNT(DISTINCT c.phone) AS phone_kinds FROM flat_order AS o JOIN flat_customer AS c ON c.customer_id = o.customer_id GROUP BY c.name ORDER BY c.name;"
 name   phone_kinds
------  -----------
노아람            1
도이든            1
한가람            1
```

고친 행은 1개(`changes() = 1`)인데 주문 3건이 전부 새 번호로 나온다.
`phone_kinds` 도 1-2에서 2였던 것이 **1**이 됐다.

### 1-4. 무엇이 달라졌나

| 항목 | 한 표(`order_flat`) | 분리 후(`flat_customer` + `flat_order`) |
|---|---|---|
| 연락처가 저장된 횟수 | 주문 건수만큼 (7칸) | 고객 수만큼 (3칸) |
| 번호 하나 바꾸는 데 고치는 행 | 3행 (`changes() = 3`) | 1행 (`changes() = 1`) |
| 일부만 고쳤을 때 | 한 사람 번호가 2가지로 어긋남 | 어긋날 수 없음. 고객당 행이 하나뿐이라 "일부만 고치기"가 성립하지 않는다 |
| 고객이 몇 명인지 세기 | `DISTINCT` 로 추정해야 하고, 어긋나 있으면 3명이 4명으로 보인다 | `SELECT COUNT(*) FROM flat_customer` 로 바로 나온다 |

핵심은 수정 횟수가 3에서 1로 줄었다는 것 자체가 아니다.
**고쳐야 할 자리가 하나뿐이면 "일부만 고쳐서 어긋나는 일"이 애초에 일어날 수 없다**는 점이다.
한 표 쪽은 아무리 조심해도 `WHERE` 를 잘못 쓰면 어긋나고, 어긋난 뒤에는 데이터만 보고 복구할 수 없다.

다만 분리에도 대가가 있다. 주문 목록에 고객 이름을 같이 보여주려면 `JOIN` 이 필요해져서
1-1의 `SELECT * FROM order_flat` 처럼 한 줄로는 안 된다. 위의 조회 쿼리가 길어진 게 그 대가다.
읽는 쿼리가 길어지는 대신 **쓰는 쪽에서 어긋날 가능성을 없앤 것**이고, 주문 데이터는
한 번 쓰고 여러 번 읽으니 이쪽이 이득이라고 보고 분리했다.

> 이 절의 `dup_demo.db` 는 중복 문제를 보여주기 위한 실습용이라 저장소에 포함하지 않았다.
> 위 명령을 순서대로 실행하면 같은 결과를 다시 만들 수 있다.
> 실제 설계는 [schema.sql](schema.sql) 에 있고, 거기서는 테이블을 5개로 나눴다.

---

## 2. 제약 위반 거부 확인

[schema.sql](schema.sql) 로 만든 테이블에 **일부러 잘못된 값을 넣어** 데이터베이스가 거부하는지 봤다.
아래 명령은 모두 샘플 데이터까지 들어간 `cafe.db` 에 실행했다.

### 요약표

| 제약조건 | 시도한 입력 | 오류 메시지 원문 | 방지한 문제 |
|---|---|---|---|
| 기본 키 | `customer` 에 이미 있는 `customer_id = 1` 로 새 고객 삽입 | `Error in 2nd command line argument: UNIQUE constraint failed: customer.customer_id` | 한 번호에 두 사람이 매달리는 것. 1번이 둘이면 주문의 `customer_id = 1` 이 누구의 주문인지 정할 수 없다 |
| 외래 키 | 없는 고객 `customer_id = 999` 로 주문 삽입 | `Error in 2nd command line argument: FOREIGN KEY constraint failed` | 주인 없는 주문이 생기는 것. 고객별 매출을 집계하면 어디에도 안 잡히는 금액이 된다 |
| NOT NULL | `customer.name` 을 빼고 삽입 / 같은 칸에 `NULL` 을 넣고 삽입 | `Error in 2nd command line argument: NOT NULL constraint failed: customer.name` | 이름 없는 고객이 등록되는 것. 적립 전화는 와도 누구인지 부를 수 없다 |
| UNIQUE | 이미 쓰는 번호 `010-2000-0001` 로 새 고객 삽입 | `Error in 2nd command line argument: UNIQUE constraint failed: customer.phone` | 같은 번호가 두 회원에 붙는 것. 적립 조회 기준이 번호라서 남의 적립이 섞인다 |

> **기본 키 중복과 UNIQUE 위반은 메시지가 똑같이 `UNIQUE constraint failed` 로 나온다.**
> SQLite 는 기본 키도 내부적으로 유일 제약으로 처리하기 때문이다.
> 둘을 구분하는 단서는 뒤에 붙은 컬럼 이름이다 — `customer.customer_id`(기본 키) 와
> `customer.phone`(UNIQUE 로 선언한 일반 컬럼).

### 2-0. 외래 키 제약이 켜져 있는지부터 확인

SQLite 는 **연결마다 외래 키 제약이 꺼진 채 시작**한다. 먼저 그걸 확인했다.

```
$ sqlite3 cafe.db 'PRAGMA foreign_keys;'
0
$ sqlite3 cafe.db 'PRAGMA foreign_keys = ON; PRAGMA foreign_keys;'
1
```

`0` 이 꺼짐, `1` 이 켜짐이다. 그래서 이 아래 거부 실험은 전부 `PRAGMA foreign_keys = ON;` 을
**같은 호출 안에서** 먼저 실행한다. `sqlite3` 를 따로 호출하면 그 호출 안에서만 켜지기 때문이다.

꺼진 채로 두면 어떻게 되는지도 사본을 떠서 확인했다. 잘못된 참조가 **그대로 들어간다.**

```
$ cp cafe.db cafe_fkoff.db
$ sqlite3 cafe_fkoff.db "INSERT INTO cafe_order (order_id, customer_id, ordered_at, channel) VALUES (99, 999, '2026-12-20 10:00', 'STORE');"
$ echo $?
0
$ sqlite3 -header -column cafe_fkoff.db 'PRAGMA foreign_key_check;'
  table     rowid   parent   fkid
----------  -----  --------  ----
cafe_order     99  customer     0
$ rm cafe_fkoff.db
```

종료 코드가 `0`, 즉 성공이다. 999번 고객은 없는데 주문이 들어갔다.
`PRAGMA foreign_key_check` 로 뒤늦게 깨진 행을 찾을 수는 있지만, 그건 이미 들어간 다음이다.
**제약을 켜 두는 것과 나중에 검사하는 것은 다르다**는 걸 이 실험으로 확인했다.

### 2-1. 기본 키 중복

```
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO customer (customer_id, name, phone, joined_on, tier) VALUES (1, '표하람', '010-2000-0099', '2026-12-20', 'BASIC');"
Error in 2nd command line argument: UNIQUE constraint failed: customer.customer_id
$ echo $?
1
```

1번은 이미 한가람이다. 기본 키가 막아 주지 않으면 1번 고객이 둘이 되고,
`cafe_order.customer_id = 1` 인 주문 6건이 **누구 것인지 정할 수 없게** 된다.
기본 키는 "이 테이블에서 한 행을 가리키는 이름표가 겹치지 않는다"를 보장한다.

### 2-2. 존재하지 않는 외래 키 참조

```
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO cafe_order (order_id, customer_id, ordered_at, channel) VALUES (99, 999, '2026-12-20 10:00', 'STORE');"
Error in 2nd command line argument: FOREIGN KEY constraint failed
$ echo $?
1
```

999번 고객은 없다. 이게 들어가면 주인 없는 주문이 생긴다.
고객별 매출을 `INNER JOIN` 으로 집계하면 이 주문은 어느 고객에도 안 붙어서 **조용히 빠진다.**
합계가 안 맞는데 원인이 어디인지 보이지 않는 종류의 오류라, 입력 시점에 막는 게 중요하다.
외래 키는 "가리키는 상대가 실제로 있다"를 보장한다.

### 2-3. NOT NULL 위반

미션 예시대로 두 가지를 다 해 봤다. **컬럼을 아예 빼고 넣은 경우**와 **그 칸에 `NULL` 을 넣은 경우**다.

```
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO customer (customer_id, phone, joined_on, tier) VALUES (21, '010-2000-0021', '2026-12-20', 'BASIC');"
Error in 2nd command line argument: NOT NULL constraint failed: customer.name
$ echo $?
1
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO customer (customer_id, name, phone, joined_on, tier) VALUES (22, NULL, '010-2000-0022', '2026-12-20', 'BASIC');"
Error in 2nd command line argument: NOT NULL constraint failed: customer.name
$ echo $?
1
```

둘 다 같은 메시지로 거부됐다. **컬럼을 생략하면 기본값이 없는 한 `NULL` 이 들어가기 때문**에
결과가 같다. `name` 에 기본값을 안 준 것은 의도한 것이다. 기본값으로 `'이름없음'` 같은 걸 넣어
두면 거부되지 않고 쓸모없는 행이 조용히 쌓인다.
`NOT NULL` 은 "이 칸은 비워 둘 수 없다 — 모르면 넣지 마라"를 강제한다.

### 2-4. UNIQUE 위반

```
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO customer (customer_id, name, phone, joined_on, tier) VALUES (23, '표하람', '010-2000-0001', '2026-12-20', 'BASIC');"
Error in 2nd command line argument: UNIQUE constraint failed: customer.phone
$ echo $?
1
```

`010-2000-0001` 은 한가람이 쓰는 번호다. 고객 번호(`customer_id`)는 23번으로 다르니
기본 키로는 안 막힌다. 막은 것은 `phone` 에 건 `UNIQUE` 다.
이 가게는 **전화번호로 적립을 조회**하므로, 같은 번호가 두 회원에 붙으면 조회 결과가 둘로 갈라지고
어느 쪽에 적립할지 정할 수 없다.
반대로 `name` 에는 `UNIQUE` 를 걸지 않았다. 동명이인은 실제로 있을 수 있고,
이름이 같다고 가입을 막으면 그게 더 잘못된 거부다.

### 2-5. 요구 4가지 외에 걸어 둔 제약

미션이 요구한 네 가지 말고 `CHECK` 와 복합 `UNIQUE` 도 걸어 두었다. 같이 확인했다.

```
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO order_item (order_item_id, order_id, menu_id, quantity, unit_price) VALUES (99, 1, 3, 0, 5500);"
Error in 2nd command line argument: CHECK constraint failed: quantity > 0
$ echo $?
1
$ sqlite3 cafe.db "PRAGMA foreign_keys = ON; INSERT INTO order_item (order_item_id, order_id, menu_id, quantity, unit_price) VALUES (99, 1, 1, 1, 4500);"
Error in 2nd command line argument: UNIQUE constraint failed: order_item.order_id, order_item.menu_id
$ echo $?
1
```

- `CHECK (quantity > 0)` — 0잔짜리 주문 줄을 막는다. 숫자 칸이 비어 있지 않다고 해서 말이 되는 값인 건 아니다.
- `UNIQUE (order_id, menu_id)` — 1번 주문서에 아메리카노가 이미 한 줄 있는데 또 넣으려 해서 막혔다.
  한 주문서에 같은 메뉴가 두 줄로 들어가면 "아메리카노 2잔 + 아메리카노 1잔"이 되어
  영수증과 재고 차감이 어긋난다. 수량을 고치는 게 맞지 행을 늘리는 게 아니다.
  **두 컬럼을 묶어 유일성을 거는 것**이라, 컬럼 하나짜리 `UNIQUE` 와 달리 메시지에 컬럼이 두 개 찍힌다.

### 2-6. 거부된 뒤 데이터가 그대로인지

거부가 "오류만 띄우고 일부는 들어가는" 식이면 의미가 없다. 행 수를 다시 셌다.

```
$ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS customer_rows FROM customer;" "SELECT COUNT(*) AS order_rows FROM cafe_order;" "SELECT COUNT(*) AS item_rows FROM order_item;"
customer_rows
-------------
           12
order_rows
----------
        14
item_rows
---------
       25
```

[sample_data.sql](sample_data.sql) 을 넣은 직후와 같은 12 / 14 / 25 다. 거부된 7건은 하나도 들어가지 않았다.

### 2-7. 오류 메시지 형식은 입력 경로마다 다르다

같은 외래 키 위반이라도 **SQL 을 어떻게 넘기느냐에 따라 메시지 앞부분이 달라진다.**
처음에 미션 예시와 내 출력이 달라 보여서 확인한 내용이다.

```
$ cat reject_fk.sql
PRAGMA foreign_keys = ON;
INSERT INTO cafe_order (order_id, customer_id, ordered_at, channel) VALUES (99, 999, '2026-12-20 10:00', 'STORE');
$ sqlite3 cafe.db < reject_fk.sql
Error near line 2: FOREIGN KEY constraint failed
$ echo $?
1
```

| 넘기는 방법 | 메시지 | 종료 코드 |
|---|---|---|
| 명령줄 인자 (`sqlite3 db "SQL"`) | `Error in 2nd command line argument: FOREIGN KEY constraint failed` | 1 |
| 파일/표준 입력 (`sqlite3 db < file.sql`) | `Error near line 2: FOREIGN KEY constraint failed` | 1 |
| 미션 예시에 실린 형식 | `Error: stepping, FOREIGN KEY constraint failed (19)` | 19 |

`FOREIGN KEY constraint failed` 라는 **알맹이는 셋 다 같고**, 앞에 붙는 설명과 종료 코드만 다르다.
미션 예시의 `(19)` 와 종료 코드 19 는 SQLite 가 내부 오류 번호를 그대로 돌려주던 형식인데,
내가 쓴 3.54.0 은 오류 종류와 상관없이 `1` 을 돌려준다. 버전 차이라서 양쪽 다 적어 두었다.

> 이 문서의 실행 기록을 `sqlite>` 프롬프트가 아니라 셸 한 줄 호출(`$ sqlite3 ...`) 로 통일한 이유도 같다.
> 내 맥에 깔린 sqlite3 는 대화형 프롬프트가 `SQLite-3.54 cafe.db->` 이고 색상 제어문자까지 섞여서,
> 세션을 그대로 옮기면 로그가 읽히지 않는다. 한 줄 호출은 **그대로 복사해 다시 실행할 수 있다**는 장점도 있다.

---

## 3. 데이터베이스 선택 근거

미션이 고르라고 한 넷(SQLite, MySQL, PostgreSQL, H2) 중 **SQLite** 를 썼다. 버전은 `3.54.0` 이다.

### 3-1. SQLite 를 고른 이유

1. **설치가 필요 없었다.** 내 맥에 이미 들어 있었다.
   ```
   $ sqlite3 --version
   3.54.0 2026-04-09 12:25:13 8fa8248e303219400c646a885e36dfc52eae33d83f4412e3f369b2be5373aapl (64-bit)
   ```
   MySQL 과 PostgreSQL 은 `which mysql psql` 이 아무것도 못 찾아서 Homebrew 로 새로 깔아야 했다.
   이번 미션에서 확인하려는 것은 **테이블을 어떻게 나누고 제약을 어디에 거는가**이지
   서버 운영이 아니라서, 서버를 띄우고 계정을 만드는 단계가 필요 없는 쪽을 골랐다.

2. **데이터베이스가 파일 하나라서 실험을 반복하기 쉬웠다.**
   2절의 거부 실험을 하다 데이터를 망가뜨려도 `rm cafe.db` 하고 `schema.sql` 과
   `sample_data.sql` 을 다시 실행하면 처음 상태로 돌아온다.
   2-0 에서 "외래 키를 끈 채로 넣으면 어떻게 되는지"를 실험할 때도 `cp cafe.db cafe_fkoff.db` 로
   사본을 떠서 거기서 망가뜨리고 지웠다. 서버형 데이터베이스였다면 이 실험을 하기 번거로웠을 것이다.

3. **미션 설명이 SQLite 기준으로 쓰여 있다.** `PRAGMA foreign_keys` 가 연결마다 꺼진 채
   시작한다는 것, 기본 키 중복도 `UNIQUE constraint failed` 로 나온다는 것이 미션 본문에 적혀 있다.
   내 출력이 그 설명과 맞는지 바로 대조할 수 있었다.

4. 이 카페는 **점주 한 명과 아르바이트 두 명**이 쓴다. 동시에 수십 명이 접속하거나
   사용자별 권한을 나눌 일이 없다. SQLite 가 약한 지점(동시 쓰기, 접속 권한)이
   이 업무에서는 문제가 되지 않는다.

### 3-2. 알고도 받아들인 단점

고른 이유만 적으면 공평하지 않아서, 쓰면서 걸린 점도 적는다.

- **타입이 느슨하다.** SQLite 는 `INTEGER` 컬럼에 문자열을 넣어도 대개 받아 준다.
  그래서 타입 선언만으로는 "말이 되는 값"을 보장하지 못한다.
  `price INTEGER NOT NULL CHECK (price >= 0)` 처럼 **`CHECK` 를 같이 건 이유가 이것**이다.
  MySQL 이나 PostgreSQL 이었으면 타입만으로 걸러졌을 입력도 여기서는 직접 막아야 한다.
- **`ALTER TABLE` 로 기존 컬럼에 제약을 붙일 수 없다.** 그래서 제약은 전부
  `CREATE TABLE` 안에서 선언했다. 설계를 바꾸려면 테이블을 다시 만들어야 하므로,
  `schema.sql` 맨 앞에 `DROP TABLE IF EXISTS` 를 넣어 몇 번이고 다시 실행할 수 있게 했다.
- **외래 키가 기본으로 꺼져 있다.** 2-0 에서 확인한 대로, 깜빡하면 잘못된 참조가 그냥 들어간다.
  이건 다른 셋에는 없는 함정이다.
- 동시에 여러 명이 쓰기를 하면 파일 잠금 때문에 한쪽이 기다린다. 지금 규모에서는 문제가 아니지만,
  이 카페가 지점을 늘려 포스기가 여러 대가 되면 그때는 서버형으로 옮겨야 한다.

### 3-3. 전용 문법을 쓴 곳

**SQLite 전용 문법은 `PRAGMA foreign_keys = ON;` 한 가지만 썼다.** 쓴 자리는 세 곳이다.

| 파일 | 줄 | 왜 필요한가 |
|---|---|---|
| `schema.sql` | 22 | 테이블을 만들 때 켜 둔다 |
| `sample_data.sql` | 9 | 샘플 데이터를 넣는 동안 잘못된 참조를 그 자리에서 거르려고 |
| `queries.sql` | 60 | Q10 의 `ON DELETE CASCADE` 가 이 설정에 걸려 있다 |

세 파일 모두 해당 줄 바로 위에 **"SQLite 전용"이라는 주석**을 달아 두었다.
MySQL, PostgreSQL, H2 는 외래 키를 기본으로 강제하므로 이 줄이 필요 없다.

나머지는 네 데이터베이스에 다 있는 문법만 썼다. 쓰다가 **일부러 피한 것**은 이렇다.

| 안 쓴 것 | 대신 쓴 것 | 이유 |
|---|---|---|
| `strftime('%Y-%m-%d', ...)` | `substr(ordered_at, 1, 10)` (queries.sql Q7) | `strftime` 은 PostgreSQL 에 없다 |
| `IFNULL(x, 0)` | `COALESCE(x, 0)` (queries.sql Q5) | `IFNULL` 은 PostgreSQL 에 없다. `COALESCE` 는 넷 다 있다 |
| `AUTOINCREMENT` | 샘플 데이터에서 기본 키 값을 직접 적음 | 자동 증가 구문이 데이터베이스마다 다르다 (`AUTO_INCREMENT`, `SERIAL` ...) |
| `a || b` 문자열 연결 | 안 씀 | MySQL 은 기본 설정에서 `||` 를 OR 로 읽는다 |

`LIMIT` 은 미션에 적힌 대로 공통 문법으로 보고 썼다 (queries.sql Q1, Q2).

주장만 하지 않고 실제로 세어 봤다. `sed` 로 줄 주석(`--` 뒤)을 지운 다음,
남은 실행문에서 데이터베이스마다 다를 만한 낱말을 전부 찾았다.

```
$ for f in schema.sql sample_data.sql queries.sql; do echo "--- $f ---"; sed 's/--.*//' $f | grep -n -E 'PRAGMA|strftime|IFNULL|AUTOINCREMENT|GLOB|rowid|\|\||COALESCE|substr\(|LIMIT'; done
--- schema.sql ---
22:PRAGMA foreign_keys = ON;
--- sample_data.sql ---
9:PRAGMA foreign_keys = ON;
--- queries.sql ---
60:PRAGMA foreign_keys = ON;
74:LIMIT 5;
98:LIMIT 5;
189:       COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_spent
261:SELECT substr(o.ordered_at, 1, 10) AS order_date,
267:GROUP BY substr(o.ordered_at, 1, 10)
```

`sed` 가 줄을 없애지 않고 내용만 비우기 때문에 **줄 번호는 원본 파일 그대로**다.
걸린 것은 `PRAGMA` 3곳과, 네 데이터베이스에 다 있는 `LIMIT` · `COALESCE` · `substr` 뿐이다.
`strftime`, `IFNULL`, `AUTOINCREMENT`, `GLOB`, `rowid`, `||` 는 한 건도 안 나왔다.

`queries.sql` 본문에는 `strftime` 과 `IFNULL` 이라는 낱말이 한 번씩 적혀 있지만 둘 다 **주석**이다.
"이건 안 쓰고 저걸 썼다"고 적어 둔 문장이라, 주석을 지우고 찾으면 위처럼 안 걸린다.

> 이 문서 1절과 2절에 나오는 `.tables` 같은 점으로 시작하는 명령은 SQL 이 아니라
> `sqlite3` 클라이언트의 명령이다. `-header -column` 옵션도 마찬가지로 출력 형식을 정하는
> 클라이언트 옵션이지 SQL 문법이 아니다. 제출한 `.sql` 파일 세 개에는 점 명령이 하나도 없다.

---

## 4. 쿼리를 쓰면서 확인한 것

[queries.sql](queries.sql) 에서 주석으로만 언급한 두 가지를 여기에 실행 원문으로 남긴다.

### 4-1. INNER JOIN 과 LEFT JOIN 의 행 수 차이

Q4 와 Q5 는 **같은 세 테이블**(`customer` + `cafe_order` + `order_item`)을 같은 조건으로 연결한다.
조인 종류만 다르다. 결과 행 수를 직접 셌다.

```
$ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS row_count FROM (SELECT c.customer_id FROM customer AS c INNER JOIN cafe_order AS o ON o.customer_id = c.customer_id INNER JOIN order_item AS i ON i.order_id = o.order_id GROUP BY c.customer_id);"
row_count
---------
       10
$ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS row_count FROM (SELECT c.customer_id FROM customer AS c LEFT JOIN cafe_order AS o ON o.customer_id = c.customer_id LEFT JOIN order_item AS i ON i.order_id = o.order_id GROUP BY c.customer_id);"
row_count
---------
       12
```

| 쿼리 | 조인 | 결과 행 수 | 빠지는 행 |
|---|---|---|---|
| Q4 | `INNER JOIN` | 10 | 주문 이력이 없는 회원 2명 |
| Q5 | `LEFT JOIN` | 12 | 없음 (회원 12명 전원) |

차이 2행은 진겨레(11번)와 표하람(12번)이다. 가입만 하고 아직 주문한 적이 없다.
`INNER JOIN` 은 **양쪽에 짝이 있는 행만** 남기고, `LEFT JOIN` 은 **왼쪽 테이블 행을 전부** 남긴다.

여기서 중요한 건 어느 쪽이 맞느냐가 아니라 **질문이 다르다**는 점이다.
"얼마를 벌었나"를 물으면 Q4 가 맞고(안 온 사람은 매출에 영향이 없다),
"어떤 회원에게 첫 주문 쿠폰을 보낼까"를 물으면 Q5 라야 한다.
Q4 만 보고 있으면 **보내야 할 두 명이 화면에 아예 안 나타난다.**
`total_spent` 가 0 으로 찍히는 두 행이 LEFT JOIN 을 쓴 이유 그 자체다.

`COALESCE` 를 안 썼다면 그 두 행의 금액은 `0` 이 아니라 빈칸(`NULL`)으로 나온다.
`SUM` 은 더할 행이 하나도 없으면 0 이 아니라 `NULL` 을 돌려주기 때문이다.

### 4-2. 외래 키를 끈 채로 부모 행을 지우면

Q10 은 주문서 한 장을 지우면 그 주문의 품목 줄도 같이 지워지게 설계했다
(`order_item.order_id` 에 건 `ON DELETE CASCADE`).
이게 외래 키 설정에 **걸려 있다**는 걸 확인하려고, 사본에서 외래 키를 끈 채 같은 삭제를 해 봤다.

```
$ cp cafe.db cafe_nocascade.db
$ sqlite3 cafe_nocascade.db "DELETE FROM cafe_order WHERE order_id = 12;"
$ sqlite3 -header -column cafe_nocascade.db "SELECT order_item_id, order_id, menu_id FROM order_item WHERE order_id = 12;"
order_item_id  order_id  menu_id
-------------  --------  -------
           20        12        6
$ sqlite3 -header -column cafe_nocascade.db "PRAGMA foreign_key_check;"
  table     rowid    parent    fkid
----------  -----  ----------  ----
order_item     20  cafe_order     1
$ rm cafe_nocascade.db
```

주문서는 사라졌는데 **품목 20번이 남았다.** 이제 이 행은 없는 주문서 12번을 가리킨다.
이 상태로 Q6(분류별 매출)을 돌리면 취소한 주문의 고구마라떼 5,800원이 매출에 그대로 잡힌다.
주문 목록 어디에도 없는 금액이라, 합계가 안 맞는데 원인을 찾기 어려운 종류의 오류다.

외래 키를 켜고 같은 삭제를 하면 품목이 함께 지워진다.

```
$ sqlite3 -header -column cafe.db "PRAGMA foreign_keys = ON; DELETE FROM cafe_order WHERE order_id = 12; SELECT changes() AS deleted_rows;"
deleted_rows
------------
           1
$ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS left_items FROM order_item WHERE order_id = 12;"
left_items
----------
         0
$ sqlite3 cafe.db "PRAGMA foreign_key_check;"
```

마지막 `foreign_key_check` 는 **출력이 없다.** 깨진 참조가 하나도 없다는 뜻이다.

`changes()` 가 `1` 인 점도 짚어 둘 만하다. 실제로 사라진 행은 2개(주문서 1 + 품목 1)인데
`changes()` 는 `DELETE` 문이 직접 건드린 행만 센다. 지워진 전체 행 수를 알고 싶으면
`changes()` 가 아니라 테이블별 `COUNT(*)` 를 전후로 비교해야 한다
(`order_item` 25행 → 24행).
