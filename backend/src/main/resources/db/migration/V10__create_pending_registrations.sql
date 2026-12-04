create table if not exists pending_registrations (
    email varchar(320) primary key,
    password_hash varchar(255) not null,
    display_name varchar(255) not null,
    code_hash varchar(255) not null,
    expires_at timestamp with time zone not null,
    resend_available_at timestamp with time zone not null,
    attempts integer not null default 0,
    created_at timestamp with time zone not null default current_timestamp
);

create index if not exists idx_pending_registrations_expires_at on pending_registrations (expires_at);
