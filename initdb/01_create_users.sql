CREATE TABLE public.users (
    id BIGINT PRIMARY KEY,
    first_name TEXT,
    last_name TEXT,
    email TEXT,
    gender TEXT,
    ip_address TEXT,
    last_login TIMESTAMPTZ,
    account_balance DOUBLE PRECISION,
    country TEXT,
    favorite_color TEXT
);
