set search_path to study, finance, analytics, public;

-- 16. аналитический слой

create schema analytics;

set search_path to study, finance, analytics, public;

create view analytics.v_student as
select student_id, full_name, group_code, basis, status, curriculum_id, program_code, enrollment_year
from study.student join study.student_group using (group_code)
join study.curriculum using (curriculum_id);

create view analytics.v_progress as
select student_id, group_code, program_code, curriculum_id, enrollment_year, course,
plan_disc_id, lecturer_tab_num, discipline_name, credits, final_grade, retakes, result_date
from analytics.v_student join study.plan_discipline using (curriculum_id)
join study.discipline using (discipline_id)
left join study.attestation_result using (student_id, plan_disc_id);

create materialized view analytics.mv_progress as select * from analytics.v_progress;

create view analytics.v_money_event as
select contract_num, issue_date as event_date, amount as charged, 0.00::numeric as paid
from finance.charge
union all
select contract_num, pay_date, 0.00::numeric, payment.amount
from finance.payment join finance.charge using (charge_id);

create view analytics.v_money_day as
select program_code, group_code, event_date, sum(charged) as charged, sum(paid) as paid
from analytics.v_money_event join finance.contract using (contract_num)
join analytics.v_student using (student_id)
group by program_code, group_code, event_date;

create materialized view analytics.mv_money_day as select * from analytics.v_money_day;

create view analytics.v_rating as
select rating_id, curriculum.program_code, group_code, rating.curriculum_id, curriculum.enrollment_year,
student_id, academic_year, publish_date, kro, place, cohort_size, eligible_grades,
case when curriculum.enrollment_year = 2025 and curriculum.program_code in ('БИ', 'ТАД') and eligible_grades then
case when place * 100 <= 15 * cohort_size then 70
when place * 100 <= 25 * cohort_size then 50
when place * 100 <= 50 * cohort_size then 25 else 0 end
else 0 end as pct_by_rating
from study.rating join analytics.v_student using (student_id)
join study.curriculum on curriculum.curriculum_id = rating.curriculum_id;

create view analytics.v_retake as
select retake_id, v_student.program_code, group_code, v_student.enrollment_year as source_year,
curriculum.enrollment_year as target_year, discipline_name, retake.academic_year,
application_date, approval_date, charge_id, amount
from finance.retake join study.attestation_result using (result_id)
join analytics.v_student using (student_id)
join study.plan_discipline on plan_discipline.plan_disc_id = retake.target_plan_disc_id
join study.curriculum on curriculum.curriculum_id = plan_discipline.curriculum_id
join study.discipline using (discipline_id)
left join finance.charge using (retake_id);

create view analytics.v_controls as
select student_id, group_code, program_code, plan_disc_id, discipline_name, element_id, element_name, grade,
jsonb_set(case when is_exam then '{"вид":"экзамен"}'::jsonb else '{"вид":"текущий контроль"}'::jsonb end,
'{пропуск}', case when grade is null then 'true'::jsonb else 'false'::jsonb end) as quality
from analytics.v_progress join study.control_element using (plan_disc_id)
left join study.element_grade using (student_id, element_id);


-- 17. сумма платежей по каждому счёту

create table analytics.payment_total (
charge_id int primary key references finance.charge on delete cascade on update restrict,
paid numeric not null default 0 check (paid >= 0));

insert into analytics.payment_total (charge_id, paid)
select charge_id, coalesce(sum(payment.amount), 0)
from finance.charge left join finance.payment using (charge_id)
group by charge_id;

create function analytics.init_payment_total() returns trigger as $$
begin
insert into analytics.payment_total (charge_id) values (new.charge_id);
return null;
end;
$$ language plpgsql;


create trigger init_payment_total after insert on finance.charge
for each row execute function analytics.init_payment_total();

create function analytics.sync_payment_total() returns trigger as $$
begin
if tg_op = 'INSERT' then
update analytics.payment_total set paid = paid + new.amount where charge_id = new.charge_id;
elsif tg_op = 'DELETE' then
update analytics.payment_total set paid = paid - old.amount where charge_id = old.charge_id;
elsif new.charge_id <> old.charge_id or new.amount <> old.amount then
update analytics.payment_total set paid = paid
+ case when charge_id = new.charge_id then new.amount else 0 end
- case when charge_id = old.charge_id then old.amount else 0 end
where charge_id in (old.charge_id, new.charge_id);
end if;
return null;
end;
$$ language plpgsql;

create trigger sync_payment_total after insert or update or delete on finance.payment
for each row execute function analytics.sync_payment_total();


-- 18. обновление аналитического слоя

refresh materialized view analytics.mv_progress;
refresh materialized view analytics.mv_money_day;
