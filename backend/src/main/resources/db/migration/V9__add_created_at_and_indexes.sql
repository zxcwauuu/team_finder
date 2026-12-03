alter table projects add column if not exists created_at timestamp with time zone not null default current_timestamp;
alter table applications add column if not exists created_at timestamp with time zone not null default current_timestamp;

create index if not exists idx_projects_created_id on projects (created_at desc, id desc);
create index if not exists idx_applications_project_id on applications (project_id);
create index if not exists idx_applications_applicant_created on applications (applicant_user_id, created_at desc, id desc);
