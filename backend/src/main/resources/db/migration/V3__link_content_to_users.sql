alter table projects add column if not exists owner_id bigint;
alter table applications add column if not exists applicant_user_id bigint;

alter table projects
    add constraint fk_projects_owner
        foreign key (owner_id) references users (id);

alter table applications
    add constraint fk_applications_applicant_user
        foreign key (applicant_user_id) references users (id);
