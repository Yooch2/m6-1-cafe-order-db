# 관찰 기록 (observations.md)

카페 주문 관리 데이터베이스를 만들면서 직접 실행한 결과를 모은 문서다.
아래 명령과 출력은 전부 내 맥(macOS, SQLite 3.54.0)에서 실행해 그대로 옮긴 것이다.

## 목차

- [1. 데이터 중복과 수정 불일치 관찰](#1-데이터-중복과-수정-불일치-관찰)
  - [1-1. 동일한 정보가 여러 행에 중복된 상태](#1-1-동일한-정보가-여러-행에-중복된-상태)
  - [1-2. 중복된 정보 중 일부만 수정한 결과](#1-2-중복된-정보-중-일부만-수정한-결과)
  - [1-3. 테이블 분리 후 동일한 정보를 수정한 결과](#1-3-테이블-분리-후-동일한-정보를-수정한-결과)
  - [1-4. 무엇이 달라졌나](#1-4-무엇이-달라졌나)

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
