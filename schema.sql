-- schema.sql
-- 주제: 동네 카페 주문 관리
-- 데이터베이스: SQLite 3.54.0
-- 실행: sqlite3 cafe.db < schema.sql
--
-- 테이블 5개, 1:N 관계 4개로 설계했다.
--
--   category 1---N menu 1---N order_item N---1 cafe_order N---1 customer
--
--   (1) category 1:N menu        한 분류에 메뉴가 여러 개 (커피 분류에 아메리카노, 카페라떼 ...)
--   (2) customer 1:N cafe_order  한 고객이 주문을 여러 번
--   (3) cafe_order 1:N order_item  한 주문서에 품목 줄이 여러 개 (아메리카노 2잔 + 치즈케이크 1개)
--   (4) menu 1:N order_item      한 메뉴가 여러 주문에 걸쳐 팔림
--
-- 분리 기준: "무엇에 딸린 정보인가"로 나눴다. 연락처는 고객에 딸린 값이라 customer 에만 두고,
-- 주문은 customer_id 로 가리킨다. 메뉴 이름과 정가는 메뉴에 딸린 값이라 menu 에만 둔다.
-- 다만 주문 시점의 판매가는 order_item.unit_price 에 따로 적는다. 정가가 나중에 바뀌어도
-- 과거 영수증 금액이 따라 변하면 안 되기 때문이다. (중복처럼 보이지만 의미가 다른 값이다)

-- SQLite 전용: 외래 키 제약이 연결마다 꺼진 채 시작하므로 켠다.
-- MySQL, PostgreSQL, H2 는 기본으로 강제하므로 이 줄이 필요 없다.
PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS order_item;
DROP TABLE IF EXISTS cafe_order;
DROP TABLE IF EXISTS menu;
DROP TABLE IF EXISTS category;
DROP TABLE IF EXISTS customer;

-- 메뉴 분류: 커피 / 논커피 / 디저트처럼 메뉴판을 묶는 단위
CREATE TABLE category (
    category_id   INTEGER PRIMARY KEY,
    name          TEXT    NOT NULL UNIQUE,   -- 같은 이름의 분류가 둘 있으면 메뉴판이 갈라진다
    display_order INTEGER NOT NULL           -- 메뉴판에 찍히는 순서
);

-- 메뉴: 분류 하나에 속한다 (category 1:N menu)
CREATE TABLE menu (
    menu_id     INTEGER PRIMARY KEY,
    category_id INTEGER NOT NULL REFERENCES category(category_id),
    name        TEXT    NOT NULL UNIQUE,     -- 메뉴 이름은 가게에서 유일해야 주문을 받을 수 있다
    price       INTEGER NOT NULL CHECK (price >= 0),  -- 원 단위 정가
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))  -- 1 = 판매 중, 0 = 단종
);

-- 고객: 전화번호로 적립하는 멤버십 회원
CREATE TABLE customer (
    customer_id INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL,            -- 이름은 겹칠 수 있으므로 UNIQUE 를 걸지 않았다
    phone       TEXT    NOT NULL UNIQUE,     -- 적립 조회 기준이라 중복되면 남의 적립이 섞인다
    joined_on   TEXT    NOT NULL,            -- 가입일 'YYYY-MM-DD'
    tier        TEXT    NOT NULL DEFAULT 'BASIC' CHECK (tier IN ('BASIC', 'GOLD'))
);

-- 주문서: 고객 한 명의 한 번 주문 (customer 1:N cafe_order)
CREATE TABLE cafe_order (
    order_id    INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customer(customer_id),
    ordered_at  TEXT    NOT NULL,            -- 주문 시각 'YYYY-MM-DD HH:MM'
    channel     TEXT    NOT NULL CHECK (channel IN ('STORE', 'APP', 'KIOSK'))
);

-- 주문 품목: 주문서 한 장에 들어간 한 줄 (cafe_order 1:N order_item, menu 1:N order_item)
CREATE TABLE order_item (
    order_item_id INTEGER PRIMARY KEY,
    order_id      INTEGER NOT NULL REFERENCES cafe_order(order_id) ON DELETE CASCADE,
    menu_id       INTEGER NOT NULL REFERENCES menu(menu_id),
    quantity      INTEGER NOT NULL CHECK (quantity > 0),
    unit_price    INTEGER NOT NULL CHECK (unit_price >= 0),  -- 주문 시점의 판매가
    UNIQUE (order_id, menu_id)               -- 같은 주문서에 같은 메뉴가 두 줄로 들어가는 것을 막는다
);
