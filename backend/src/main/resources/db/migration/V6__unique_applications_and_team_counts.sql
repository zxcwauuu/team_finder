-- Keep an accepted application when duplicates exist, otherwise keep the newest.
delete from applications a
using (
    select id, row_number() over (
        partition by project_id, applicant_user_id
        order by case when status = 'ACCEPTED' then 0 else 1 end, id desc
    ) as position
    from applications
    where applicant_user_id is not null
) duplicates
where a.id = duplicates.id and duplicates.position > 1;

alter table applications
    add constraint uq_applications_project_applicant unique (project_id, applicant_user_id);

-- Count the project owner and each accepted applicant.
update projects p
set current_members = 1 + (
    select count(*) from applications a
    where a.project_id = p.id and a.status = 'ACCEPTED'
)
where p.owner_id is not null;
