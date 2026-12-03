alter table users add column if not exists contacts varchar(255) not null default '';

alter table projects alter column description type text;

alter table notifications add column if not exists is_read boolean not null default false;
alter table notifications add column if not exists subject_user_id bigint;

create index if not exists idx_notifications_recipient_unread
    on notifications (recipient_id, is_read);
