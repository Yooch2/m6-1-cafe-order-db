-- queries.sql
-- 주제: 동네 카페 주문 관리 / 데이터베이스: SQLite 3.54.0
-- 실행: sqlite3 cafe.db < schema.sql
--       sqlite3 cafe.db < sample_data.sql
--       sqlite3 -header -column cafe.db < queries.sql
-- 이 파일은 위에서부터 순서대로 실행한다. Q9(UPDATE) 와 Q10(DELETE) 이 데이터를 바꾸므로,
-- 순서를 바꿔 실행하면 Q1~Q8 의 결과가 아래 기록과 달라진다.
--
-- 아래 '실행 결과' 주석은 전부 내 맥에서 실제로 실행해 나온 출력을 그대로 옮긴 것이다.
-- 출력은 sqlite3 -header -column 기준이다.
--
-- ======================================================================
-- 이 데이터베이스는 누가 쓰고, 무슨 문제를 푸는가
-- ======================================================================
-- 사용 대상
--   좌석 20석짜리 동네 카페. 점주 한 명과 아르바이트 두 명이 쓴다.
--   점주는 메뉴판 가격과 단종 여부를 정하고 재료를 발주한다.
--   아르바이트는 들어온 주문서를 확인하고 전화번호로 적립 회원을 조회한다.
--
-- 지금 겪는 업무 문제
--   (1) 영수증 묶음과 종이 적립 장부가 따로 놀아서, 누가 단골인지 세어 볼 방법이 없다.
--       같은 손님 연락처가 장부 여러 줄에 적혀 있고 바뀐 번호는 한 줄만 고쳐져 있다.
--       (이 문제를 재현한 기록이 observations.md 1절이다)
--   (2) 메뉴를 빼고 넣는 판단을 "요즘 저건 잘 안 나가는 것 같다"는 느낌으로 한다.
--   (3) 어느 날 사람이 몰리는지 몰라서 발주량을 지난주 기억에 맞춘다.
--
-- 그래서 데이터베이스가 답해야 할 업무 질문 8개
--   업무 질문 1. 지금 파는 메뉴 중 가격이 높은 것부터 5개는 무엇인가?            -> Q1
--   업무 질문 2. 최근에 들어온 주문 5건은 언제, 어느 창구로 들어왔는가?           -> Q2
--   업무 질문 3. 특정 주문서에는 어떤 메뉴가 몇 개씩 담겼고 줄마다 얼마인가?      -> Q3
--   업무 질문 4. 주문한 적이 있는 고객은 각각 얼마를 썼는가?                      -> Q4
--   업무 질문 5. 가입 회원 전체로 보면 각각 얼마를 썼는가 (한 번도 안 시킨 회원 포함)? -> Q5
--   업무 질문 6. 메뉴 분류별로 몇 개가 나갔고 매출은 얼마인가?                    -> Q6
--   업무 질문 7. 날짜별 주문 건수와 매출, 주문 한 건당 평균 금액은 얼마인가?      -> Q7
--   업무 질문 8. 메뉴판에 있는데 한 번도 안 팔린 메뉴는 무엇인가?                 -> Q8
--
-- 질문별로 어떤 업무 판단에 쓰는지는 각 쿼리 머리에 적었다.
--
-- ======================================================================
-- 쿼리 범주 (총 10개)
-- ======================================================================
--   일반 조회 2개 : Q1, Q2            (WHERE / ORDER BY / LIMIT)
--   조인     3개 : Q3, Q4 (INNER), Q5 (LEFT)
--   집계     2개 : Q6, Q7            (GROUP BY + 집계 함수)
--   서브쿼리 1개 : Q8
--   데이터 조작 2개 : Q9 (UPDATE), Q10 (DELETE)
--
-- 조인과 집계를 함께 쓴 쿼리는 한 범주로만 셌다.
--   Q4, Q5 는 집계 함수도 쓰지만 '조인'으로 셌다. 두 쿼리를 만든 목적 자체가
--   INNER JOIN 과 LEFT JOIN 의 결과 행 수 차이를 보는 것이기 때문이다.
--   Q6, Q7 은 조인도 쓰지만 '집계'로 셌다. 조인은 이름과 날짜를 끌어오려고 쓴 것이고,
--   답하려는 내용 자체가 GROUP BY 로 묶은 합계이기 때문이다.
--   Q8 은 조인을 쓰지 않은 순수 서브쿼리다.
--
-- 같은 테이블을 대상으로 한 INNER / LEFT 비교: Q4 와 Q5
--   둘 다 customer + cafe_order + order_item 세 테이블을 같은 조건으로 연결한다.
--   결과 행 수는 Q4 가 10행, Q5 가 12행이다. 차이와 이유는 Q5 주석에 적었다.

-- SQLite 전용: 외래 키 제약을 켠다. Q10 의 ON DELETE CASCADE 가 이 설정에 걸려 있다.
PRAGMA foreign_keys = ON;


-- ======================================================================
-- Q1 [일반 조회 1/2]  업무 질문 1. 지금 파는 메뉴 중 가격이 높은 것부터 5개는?
-- ======================================================================
-- 쓰는 곳: 가격 조정 회의. 비싼 메뉴부터 보면서 "이 값이면 손님이 집어 드나"를 따진다.
-- 사용 테이블: menu (단일 테이블)
-- WHERE 로 단종 메뉴를 빼고, ORDER BY 로 비싼 순서, LIMIT 으로 위에서 5개만 본다.
-- 가격이 같을 때 순서가 매번 바뀌지 않게 name 을 두 번째 정렬 기준으로 넣었다.
SELECT name, price
FROM menu
WHERE is_active = 1
ORDER BY price DESC, name
LIMIT 5;
-- 실행 결과
--    name     price
-- ----------  -----
-- 치즈케이크   6500
-- 자몽에이드   6000
-- 고구마라떼   5800
-- 바닐라라떼   5500
-- 콜드브루     5500
--
-- 단종한 티라미수(7000원)가 가장 비싸지만 WHERE is_active = 1 에 걸려 빠졌다.


-- ======================================================================
-- Q2 [일반 조회 2/2]  업무 질문 2. 최근에 들어온 주문 5건은 언제, 어느 창구로?
-- ======================================================================
-- 쓰는 곳: 교대할 때 직전 근무 시간대에 뭐가 들어왔는지 훑어본다.
--          앱 주문이 몰리는 시간대를 알면 미리 준비할 수 있다.
-- 사용 테이블: cafe_order (단일 테이블)
-- ordered_at 이 'YYYY-MM-DD HH:MM' 형식의 TEXT 라서 문자열 비교와 정렬이 시간 순서와 같다.
SELECT order_id, ordered_at, channel
FROM cafe_order
WHERE ordered_at >= '2026-12-10'
ORDER BY ordered_at DESC
LIMIT 5;
-- 실행 결과
-- order_id     ordered_at     channel
-- --------  ----------------  -------
--       14  2026-12-16 18:30  APP
--       13  2026-12-15 10:50  STORE
--       12  2026-12-14 12:05  KIOSK
--       11  2026-12-12 16:35  APP
--       10  2026-12-11 08:20  STORE


-- ======================================================================
-- Q3 [조인 1/3 · INNER JOIN]  업무 질문 3. 특정 주문서에 어떤 메뉴가 몇 개 담겼나?
-- ======================================================================
-- 쓰는 곳: 손님이 "제 주문 뭐였죠" 하고 물을 때, 그리고 포장 누락 확인할 때.
-- 사용 테이블: cafe_order + order_item + menu  (1:N 관계 두 개를 한 번에 탄다)
--   cafe_order 1:N order_item  (주문서 한 장에 품목 줄이 여럿)
--   menu 1:N order_item        (한 메뉴가 여러 주문에 걸쳐 팔림)
-- INNER JOIN 인 이유: 품목이 하나도 없는 주문서나 주문에 안 쓰인 메뉴는 영수증에 쓸 일이 없다.
-- 줄 금액은 수량 x 주문 시점 판매가로 계산한다. menu.price 가 아니라 order_item.unit_price 를 쓴다.
-- (정가가 나중에 바뀌어도 과거 영수증 금액은 그대로여야 하기 때문이다. Q9 에서 확인한다)
SELECT o.order_id,
       o.ordered_at,
       m.name AS menu_name,
       i.quantity,
       i.unit_price,
       i.quantity * i.unit_price AS line_total
FROM cafe_order AS o
INNER JOIN order_item AS i ON i.order_id = o.order_id
INNER JOIN menu       AS m ON m.menu_id  = i.menu_id
WHERE o.order_id IN (1, 13)
ORDER BY o.order_id, m.name;
-- 실행 결과
-- order_id     ordered_at     menu_name   quantity  unit_price  line_total
-- --------  ----------------  ----------  --------  ----------  ----------
--        1  2026-12-01 09:12  아메리카노         2        4500        9000
--        1  2026-12-01 09:12  치즈케이크         1        6500        6500
--       13  2026-12-15 10:50  아메리카노         1        4500        4500
--       13  2026-12-15 10:50  치즈케이크         1        6500        6500
--       13  2026-12-15 10:50  카페라떼           1        5000        5000
--
-- 주문서 1장이 품목 여러 줄로 펼쳐진다. 1번은 2줄, 13번은 3줄이다.


-- ======================================================================
-- Q4 [조인 2/3 · INNER JOIN]  업무 질문 4. 주문한 적이 있는 고객은 각각 얼마를 썼나?
-- ======================================================================
-- 쓰는 곳: 단골 판단. 쿠폰을 누구에게 줄지 정할 때 쓴다.
-- 사용 테이블: customer + cafe_order + order_item   (Q5 와 같은 조합)
-- 범주: 집계 함수를 쓰지만 '조인'으로 셌다. Q5 와 짝을 이뤄 INNER / LEFT 차이를 보는 쿼리다.
-- INNER JOIN 이라 주문이 한 건도 없는 회원은 결과에서 빠진다.
SELECT c.customer_id,
       c.name,
       COUNT(DISTINCT o.order_id) AS order_count,
       SUM(i.quantity * i.unit_price) AS total_spent
FROM customer AS c
INNER JOIN cafe_order AS o ON o.customer_id = c.customer_id
INNER JOIN order_item AS i ON i.order_id    = o.order_id
GROUP BY c.customer_id, c.name
ORDER BY total_spent DESC, c.customer_id;
-- 실행 결과 (10행)
-- customer_id   name   order_count  total_spent
-- -----------  ------  -----------  -----------
--           1  한가람            3        40500
--           7  백나린            1        26500
--           2  도이든            2        21500
--           4  서가온            2        19000
--          10  임보라            1        18000
--           9  오하늬            1        16000
--           5  민들레            1        10000
--           3  노아람            1         9500
--           8  강단비            1         5800
--           6  윤새벽            1         5000
--
-- COUNT(DISTINCT o.order_id) 로 센 이유: 주문서 한 장에 품목이 여러 줄이라
-- 그냥 COUNT(o.order_id) 로 세면 품목 줄 수가 나와서 한가람이 3건이 아니라 5건으로 찍힌다.


-- ======================================================================
-- Q5 [조인 3/3 · LEFT JOIN]  업무 질문 5. 가입 회원 전체로 보면 각각 얼마를 썼나?
-- ======================================================================
-- 쓰는 곳: "가입만 하고 한 번도 안 온 회원"을 찾는 것이 목적이다.
--          이 사람들에게 첫 주문 쿠폰을 보낸다. Q4 로는 아예 안 보이는 사람들이다.
-- 사용 테이블: customer + cafe_order + order_item   (Q4 와 같은 조합, 조인 종류만 다르다)
-- 범주: 집계 함수를 쓰지만 '조인'으로 셌다.
-- LEFT JOIN 이라 오른쪽에 짝이 없어도 왼쪽(customer) 행이 남는다. 짝이 없으면 NULL 이 되고,
-- SUM(NULL) 도 NULL 이라 COALESCE 로 0 으로 바꿔 줬다.
-- (COALESCE 를 쓴 이유: IFNULL 은 PostgreSQL 에 없어서 네 데이터베이스 공통 문법이 아니다)
SELECT c.customer_id,
       c.name,
       COUNT(DISTINCT o.order_id) AS order_count,
       COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_spent
FROM customer AS c
LEFT JOIN cafe_order AS o ON o.customer_id = c.customer_id
LEFT JOIN order_item AS i ON i.order_id    = o.order_id
GROUP BY c.customer_id, c.name
ORDER BY total_spent DESC, c.customer_id;
-- 실행 결과 (12행)
-- customer_id   name   order_count  total_spent
-- -----------  ------  -----------  -----------
--           1  한가람            3        40500
--           7  백나린            1        26500
--           2  도이든            2        21500
--           4  서가온            2        19000
--          10  임보라            1        18000
--           9  오하늬            1        16000
--           5  민들레            1        10000
--           3  노아람            1         9500
--           8  강단비            1         5800
--           6  윤새벽            1         5000
--          11  진겨레            0            0
--          12  표하람            0            0
--
-- Q4 와 Q5 의 결과 행 수 비교
--   Q4 (INNER JOIN) : 10행
--   Q5 (LEFT  JOIN) : 12행
--   차이 2행 = 진겨레(11번), 표하람(12번). 가입만 하고 주문 이력이 없는 회원이다.
--   같은 데이터, 같은 테이블인데 INNER 는 "양쪽에 다 있는 것"만, LEFT 는 "왼쪽은 전부"를 남긴다.
--   그래서 '얼마를 썼나'를 물을 때 Q4 는 매출 분석용, Q5 는 회원 관리용으로 쓰임이 갈린다.
--   행 수를 직접 센 결과는 observations.md 4절에 적었다.


-- ======================================================================
-- Q6 [집계 1/2]  업무 질문 6. 메뉴 분류별로 몇 개가 나갔고 매출은 얼마인가?
-- ======================================================================
-- 쓰는 곳: 재료 발주. 커피 원두와 디저트 중 어디에 돈이 들어가는지 본다.
-- 사용 테이블: category + menu + order_item
-- 범주: 조인을 쓰지만 '집계'로 셌다. 조인은 분류 이름을 끌어오려고 쓴 것이고,
--       답하려는 내용은 GROUP BY 로 묶은 수량 합계와 금액 합계다.
SELECT ct.name AS category_name,
       SUM(i.quantity) AS sold_qty,
       SUM(i.quantity * i.unit_price) AS sales
FROM category AS ct
INNER JOIN menu       AS m ON m.category_id = ct.category_id
INNER JOIN order_item AS i ON i.menu_id     = m.menu_id
GROUP BY ct.category_id, ct.name
ORDER BY sales DESC;
-- 실행 결과
-- category_name  sold_qty  sales
-- -------------  --------  -----
-- 커피                 17  82500
-- 디저트                7  46500
-- 베이커리              4  16000
-- 논커피                2  10800
-- 티                    2  10000
-- 에이드                1   6000
--
-- 분류는 10개인데 6개만 나온다. INNER JOIN 이라 팔린 적 없는 분류(스무디/빙수/원두판매/MD상품)가
-- 빠졌기 때문이다. 매출을 볼 때는 이게 맞지만, "메뉴를 아직 안 넣은 분류"를 찾으려면
-- Q5 처럼 LEFT JOIN 으로 바꿔야 한다.
-- GROUP BY 에 category_id 를 같이 넣은 이유: 분류 이름이 겹치면 이름만으로 묶었을 때
-- 서로 다른 분류가 한 줄로 합쳐진다. 지금 데이터는 안 겹치지만 이름에는 UNIQUE 를 믿고
-- 묶기보다 키로 묶는 쪽이 안전하다.


-- ======================================================================
-- Q7 [집계 2/2]  업무 질문 7. 날짜별 주문 건수와 매출, 주문 한 건당 평균은?
-- ======================================================================
-- 쓰는 곳: 어느 날 사람이 몰리는지 보고 그 전날 발주량을 늘린다.
-- 사용 테이블: cafe_order + order_item
-- 범주: 조인을 쓰지만 '집계'로 셌다.
-- substr(ordered_at, 1, 10) 으로 'YYYY-MM-DD HH:MM' 에서 날짜만 잘라 묶는다.
-- (SQLite 의 strftime 을 쓰면 더 간단하지만 네 데이터베이스 공통 문법이 아니라서 substr 을 썼다)
SELECT substr(o.ordered_at, 1, 10) AS order_date,
       COUNT(DISTINCT o.order_id) AS order_count,
       SUM(i.quantity * i.unit_price) AS sales,
       SUM(i.quantity * i.unit_price) / COUNT(DISTINCT o.order_id) AS sales_per_order
FROM cafe_order AS o
INNER JOIN order_item AS i ON i.order_id = o.order_id
GROUP BY substr(o.ordered_at, 1, 10)
ORDER BY order_date;
-- 실행 결과
-- order_date  order_count  sales  sales_per_order
-- ----------  -----------  -----  ---------------
-- 2026-12-01            2  20500            10250
-- 2026-12-03            1  13500            13500
-- 2026-12-04            1   9500             9500
-- 2026-12-05            1  10000            10000
-- 2026-12-07            1  11500            11500
-- 2026-12-08            2  26500            13250
-- 2026-12-10            1   5000             5000
-- 2026-12-11            1  26500            26500
-- 2026-12-12            1   9000             9000
-- 2026-12-14            1   5800             5800
-- 2026-12-15            1  16000            16000
-- 2026-12-16            1  18000            18000
--
-- sales_per_order 는 정수 나눗셈이라 소수점이 버려진다. 12-01 은 20500 / 2 = 10250 으로
-- 딱 떨어지지만, 안 떨어지는 날이 생기면 내림된 값이 나온다. 발주량 감을 잡는 용도라
-- 그대로 뒀다. 정확한 평균이 필요하면 1.0 을 곱해 실수로 만들어야 한다.


-- ======================================================================
-- Q8 [서브쿼리 1/1]  업무 질문 8. 메뉴판에 있는데 한 번도 안 팔린 메뉴는?
-- ======================================================================
-- 쓰는 곳: 단종 후보 추리기. (2)번 업무 문제 — 감으로 메뉴를 빼던 것 — 에 바로 답한다.
-- 사용 테이블: menu (서브쿼리로 order_item 을 본다)
-- 범주: 조인을 쓰지 않은 순수 서브쿼리다.
-- "팔린 메뉴 번호 목록"을 서브쿼리로 뽑고, 그 목록에 없는 메뉴를 고른다.
SELECT menu_id, name, price, is_active
FROM menu
WHERE menu_id NOT IN (SELECT menu_id FROM order_item)
ORDER BY menu_id;
-- 실행 결과
-- menu_id     name     price  is_active
-- -------  ----------  -----  ---------
--       3  바닐라라떼   5500          1
--
-- 바닐라라떼는 메뉴판에 올라가 있고(is_active = 1) 아직 한 잔도 안 나갔다.
-- 주의할 점: order_item.menu_id 에 NULL 이 섞이면 NOT IN 은 아무 행도 돌려주지 않는다.
-- 여기서는 schema.sql 에서 menu_id 에 NOT NULL 을 걸어 뒀기 때문에 그 걱정이 없다.
-- 제약조건이 쿼리를 단순하게 만들어 주는 자리다.
-- 같은 질문을 LEFT JOIN 으로 푼 쿼리와 비교한 내용은 docs/bonus.md 에 있다.


-- ======================================================================
-- Q9 [데이터 조작 1/2 · UPDATE]  원두값이 올라 아메리카노 정가를 4500 -> 4800 으로 올린다.
-- ======================================================================
-- 무엇을 수정하는가: menu 테이블에서 아메리카노(menu_id = 1) 한 행의 price 컬럼.
-- 왜: 2026-12 원두 단가 인상분을 반영한다. 메뉴판 가격이므로 menu 에만 반영하면 된다.
-- 이미 팔린 주문의 금액은 건드리지 않는다. 그래서 order_item.unit_price 는 그대로 둔다.
--
-- 수정 전 확인
-- $ sqlite3 -header -column cafe.db "SELECT menu_id, name, price FROM menu WHERE menu_id = 1;"
-- menu_id     name     price
-- -------  ----------  -----
--       1  아메리카노   4500
-- $ sqlite3 -header -column cafe.db "SELECT order_item_id, order_id, unit_price FROM order_item WHERE menu_id = 1 ORDER BY order_item_id;"
-- order_item_id  order_id  unit_price
-- -------------  --------  ----------
--             1         1        4500
--             6         4        4500
--             9         6        4500
--            16        10        4500
--            21        13        4500
UPDATE menu
SET price = 4800
WHERE menu_id = 1;
-- 실행 결과 (같은 연결에서 SELECT changes() 로 확인)
-- updated_rows
-- ------------
--            1
--
-- 수정 후 확인
-- $ sqlite3 -header -column cafe.db "SELECT menu_id, name, price FROM menu WHERE menu_id = 1;"
-- menu_id     name     price
-- -------  ----------  -----
--       1  아메리카노   4800
-- $ sqlite3 -header -column cafe.db "SELECT order_item_id, order_id, unit_price FROM order_item WHERE menu_id = 1 ORDER BY order_item_id;"
-- order_item_id  order_id  unit_price
-- -------------  --------  ----------
--             1         1        4500
--             6         4        4500
--             9         6        4500
--            16        10        4500
--            21        13        4500
--
-- 고친 행은 1개인데 메뉴판 가격이 바뀌었다. 지난 영수증 5줄은 4500 그대로다.
-- 주문 시점 판매가를 order_item 에 따로 적어 둔 설계가 여기서 값을 한다.
-- 만약 금액을 menu.price 로 계산했다면 이 UPDATE 하나로 12월 1일 매출까지 같이 올랐을 것이다.


-- ======================================================================
-- Q10 [데이터 조작 2/2 · DELETE]  키오스크 오작동으로 중복 접수된 12번 주문을 취소한다.
-- ======================================================================
-- 무엇을 삭제하는가: cafe_order 의 12번 주문서 한 행.
--   그 주문서에 달린 order_item 줄도 같이 사라진다 (schema.sql 의 ON DELETE CASCADE).
-- 왜: 결제가 취소된 주문이라 매출 집계에 남으면 Q6, Q7 의 합계가 실제보다 커진다.
--
-- 삭제 전 확인
-- $ sqlite3 -header -column cafe.db "SELECT o.order_id, c.name, o.ordered_at, o.channel FROM cafe_order AS o INNER JOIN customer AS c ON c.customer_id = o.customer_id WHERE o.order_id = 12;"
-- order_id   name      ordered_at     channel
-- --------  ------  ----------------  -------
--       12  강단비  2026-12-14 12:05  KIOSK
-- $ sqlite3 -header -column cafe.db "SELECT order_item_id, order_id, menu_id, quantity, unit_price FROM order_item WHERE order_id = 12;"
-- order_item_id  order_id  menu_id  quantity  unit_price
-- -------------  --------  -------  --------  ----------
--            20        12        6         1        5800
-- (삭제 전 행 수: cafe_order 14행, order_item 25행)
DELETE FROM cafe_order
WHERE order_id = 12;
-- 실행 결과 (같은 연결에서 SELECT changes() 로 확인)
-- deleted_rows
-- ------------
--            1
--
-- 삭제 후 확인
-- $ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS order_rows FROM cafe_order;"
-- order_rows
-- ----------
--         13
-- $ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS item_rows FROM order_item;"
-- item_rows
-- ---------
--        24
-- $ sqlite3 -header -column cafe.db "SELECT COUNT(*) AS left_items FROM order_item WHERE order_id = 12;"
-- left_items
-- ----------
--          0
-- $ sqlite3 -header -column cafe.db "PRAGMA foreign_key_check;"
-- (출력 없음 = 깨진 참조 없음)
--
-- changes() 는 1 이지만 실제로 지워진 행은 2개다. 직접 지운 주문서 1행과
-- CASCADE 로 함께 지워진 품목 1행(order_item 25 -> 24). changes() 는 DELETE 문이
-- 직접 건드린 행만 센다는 점을 여기서 확인했다.
-- 외래 키를 끈 채로 같은 DELETE 를 하면 품목 20번이 주인 없는 행으로 남는다.
-- 그 실험 기록은 observations.md 4절에 있다.
