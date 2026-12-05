-- OrderBook(); platform database. PostgreSQL.
--
-- The engine never touches this. The gateway writes here in batches, after the
-- fact, from the events the engine has already emitted.
--
-- Money is bigint pence. Never numeric-with-decimals, never float: the same rule
-- as the C++.

create table if not exists accounts (
    id          bigint primary key,
    name        text   not null,
    kind        text   not null
);

create table if not exists balances (
    account     bigint not null references accounts (id),
    asset       text   not null,              -- 'GBP' or a stock symbol
    available   bigint not null,
    reserved    bigint not null,
    updated_at  timestamptz not null default now(),
    primary key (account, asset)
);

create table if not exists orders (
    id          bigint primary key,           -- the engine's order id; never reused
    account     bigint not null,
    symbol      text   not null,
    side        text   not null check (side in ('BUY', 'SELL')),
    type        text   not null check (type in ('LIMIT', 'MARKET')),
    price       bigint,                       -- null for a market order
    quantity    bigint not null,
    filled      bigint not null default 0,
    status      text   not null,              -- NEW, PARTIAL, FILLED, CANCELLED, REJECTED
    reason      text,                         -- why it was rejected or cancelled
    created_at  timestamptz not null default now()
);
create index if not exists orders_open on orders (account) where status in ('NEW', 'PARTIAL');

create table if not exists trades (
    id            bigserial primary key,
    symbol        text   not null,
    price         bigint not null,
    quantity      bigint not null,
    maker_order   bigint not null,
    taker_order   bigint not null,
    maker_account bigint not null,
    taker_account bigint not null,
    taker_side    text   not null,
    at            timestamptz not null default now()
);
create index if not exists trades_symbol_at on trades (symbol, at);

-- Every line that went into the engine and every line that came out, in order.
-- Append-only: the trigger below refuses any change to a row once written.
create table if not exists events (
    seq        bigserial primary key,
    at         timestamptz not null default now(),
    direction  text not null check (direction in ('IN', 'OUT')),
    line       text not null
);

create or replace function events_are_append_only() returns trigger as $$
begin
    raise exception 'the event log is append-only';
end;
$$ language plpgsql;

drop trigger if exists events_no_change on events;
create trigger events_no_change
    before update or delete on events
    for each row execute function events_are_append_only();
