set search_path to study, finance, analytics, public;

-- 19. аналитические отчёты

-- r1. успеваемость по группам и дисциплинам
with groups as (
select program_code, group_code, plan_disc_id, discipline_name, lecturer_tab_num,
count(*) as expected, count(final_grade) as assessed, sum(final_grade) as score,
avg(final_grade) as avg_grade, count(case when final_grade < 4 then 1 end) as failed
from analytics.mv_progress
group by program_code, group_code, plan_disc_id, discipline_name, lecturer_tab_num
)
select program_code, group_code, plan_disc_id, discipline_name, lecturer_tab_num,
expected, assessed, round(avg_grade, 2) as avg_grade, failed,
round(100.0 * failed / nullif(assessed, 0), 2) as fail_pct,
round(sum(score) over (partition by program_code) / nullif(sum(assessed) over (partition by program_code), 0), 2) as program_avg,
dense_rank() over (partition by program_code order by avg_grade desc nulls last) as quality_rank
from groups order by program_code, quality_rank, group_code, plan_disc_id;

-- r2. академические долги и неполные ведомости
with results as (
select v_student.program_code, v_student.group_code, student_id, full_name,
count(plan_disc_id) as expected, count(final_grade) as assessed,
coalesce(array_agg(plan_disc_id order by plan_disc_id) filter (where final_grade < 4), array[]::int[]) as debt_plans,
sum(case when final_grade < 4 then credits else 0 end) as debt_credits,
(select count(*) from finance.retake join study.attestation_result using (result_id)
where attestation_result.student_id = v_student.student_id) as applications
from analytics.v_student left join analytics.mv_progress using (student_id)
where v_student.program_code = any (array['БИ', 'ТАД', 'УЦП'])
group by v_student.program_code, v_student.group_code, student_id, full_name
)
select *, dense_rank() over (partition by program_code order by debt_credits desc) as debt_rank,
sum(debt_credits) over (partition by group_code) as group_debt_credits
from results where debt_credits > 0 or assessed < expected
order by program_code, group_code, debt_rank, student_id;

-- r3. начисления и оплаты по месяцам
with recursive months(dt) as (
select date '2025-08-01'
union all select (dt + interval '1 month')::date from months where dt < date '2026-10-01'
), monthly as (
select curriculum.program_code, student_group.group_code, dt,
coalesce(sum(charged), 0) as charged, coalesce(sum(paid), 0) as paid
from study.student_group join study.curriculum using (curriculum_id) cross join months
left join analytics.mv_money_day on mv_money_day.group_code = student_group.group_code
and event_date >= dt and event_date < dt + interval '1 month'
group by curriculum.program_code, student_group.group_code, dt
)
select *, paid - lag(paid) over (partition by group_code order by dt) as change_month,
paid - lag(paid, 12) over (partition by group_code order by dt) as change_year,
sum(charged) over (partition by group_code order by dt rows between unbounded preceding and current row) as charges_to_date,
sum(paid) over (partition by group_code order by dt rows between unbounded preceding and current row) as payments_to_date,
sum(charged - paid) over (partition by group_code order by dt rows between unbounded preceding and current row) as net_balance
from monthly order by program_code, group_code, dt;

-- r4. рейтинг и скидки
with ranked as (
select v_rating.*, coalesce(discount_pct, 0) as assigned_pct,
dense_rank() over (partition by curriculum_id, v_rating.academic_year order by kro desc) as kro_rank
from analytics.v_rating left join finance.discount using (rating_id)
)
select *, pct_by_rating - assigned_pct as discount_gap,
round(avg(kro) over (partition by curriculum_id, academic_year), 2) as cohort_avg_kro,
count(case when assigned_pct > 0 then 1 end) over (partition by curriculum_id, academic_year) as cohort_discounts
from ranked order by academic_year, program_code, curriculum_id, place, student_id;

-- r5. заявления, счета и оплата повторного изучения
with retake_totals as (
select academic_year, program_code, discipline_name, target_year,
count(*) as applications, count(approval_date) as approved, count(charge_id) as billed,
coalesce(sum(amount), 0) as billed_amount, coalesce(sum(paid), 0) as paid
from analytics.v_retake left join analytics.payment_total using (charge_id)
group by academic_year, program_code, discipline_name, target_year
)
select *, applications - billed as unbilled,
round(100.0 * billed / nullif(applications, 0), 2) as billed_pct,
round(100.0 * paid / nullif(billed_amount, 0), 2) as paid_pct,
round(100.0 * billed_amount / nullif(sum(billed_amount) over (partition by academic_year), 0), 2) as year_share,
dense_rank() over (partition by academic_year order by applications desc) as demand_rank
from retake_totals order by academic_year, demand_rank, program_code, discipline_name, target_year;

-- r6. академические и финансовые долги на две даты
with dates(dt) as (values (date '2026-09-30'), (date '2026-11-16')),
money as (
select dt, student_id, sum(debt) as debt
from dates cross join lateral finance.balance_at(dt)
where debt > 0 group by dt, student_id
), student_debts as (
select dates.dt, v_student.student_id, group_code,
exists (select 1 from study.attestation_result where attestation_result.student_id = v_student.student_id
and final_grade < 4 and result_date <= dates.dt) as study_debt,
coalesce(money.debt, 0) as debt
from dates cross join analytics.v_student
left join money on money.dt = dates.dt and money.student_id = v_student.student_id
), groups as (
select dates.dt, program_code, student_group.group_code, count(student_id) as students,
count(case when study_debt then 1 end) as academic_debt,
count(case when debt > 0 then 1 end) as financial_debt,
count(case when study_debt and debt > 0 then 1 end) as both_debts,
coalesce(sum(debt), 0) as debt
from dates cross join study.student_group join study.curriculum using (curriculum_id)
left join student_debts on student_debts.group_code = student_group.group_code and student_debts.dt = dates.dt
group by dates.dt, program_code, student_group.group_code
)
select *, round(100.0 * both_debts / nullif(students, 0), 2) as both_pct,
debt - lag(debt) over (partition by group_code order by dt) as debt_change,
dense_rank() over (partition by dt, program_code order by debt desc) as risk_rank
from groups order by dt, program_code, risk_rank, group_code;

-- r7. пропуски в ведомостях
with gaps as (
select program_code, group_code, plan_disc_id, discipline_name, count(distinct student_id) as students,
array_agg(quality order by student_id, element_id) filter (where quality @> '{"пропуск":true}'::jsonb) as missing
from analytics.v_controls
group by program_code, group_code, plan_disc_id, discipline_name
), types as (
select program_code, group_code, plan_disc_id, discipline_name, students,
count(*) as missing_marks, count(case when unnest ->> 'вид' = 'экзамен' then 1 end) as missing_exams
from gaps cross join lateral unnest(missing)
group by program_code, group_code, plan_disc_id, discipline_name, students
)
select *, round(100.0 * missing_marks / nullif(sum(missing_marks) over (partition by program_code), 0), 2) as program_share,
dense_rank() over (partition by program_code order by missing_marks desc, missing_exams desc) as quality_risk_rank,
jsonb_set('{"показатель":"пропуски"}'::jsonb, '{число_экзаменов}', missing_exams::text::jsonb) as quality_sample
from types order by program_code, quality_risk_rank, group_code, plan_disc_id;
