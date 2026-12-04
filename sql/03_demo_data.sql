set search_path to study, finance, analytics, public;

-- 15. учебное наполнение

-- добавляем по две учебные группы для каждого плана

insert into student_group (group_code, curriculum_id)
select 'Б' || program_code || substring(enrollment_year::text from 3 for 2) || generate_series,
curriculum_id
from curriculum
cross join generate_series(2, 3);

insert into seminarist (plan_disc_id, group_code, tab_num)
select plan_discipline.plan_disc_id, student_group.group_code, seminarist.tab_num
from student_group
join plan_discipline using (curriculum_id)
join seminarist on seminarist.plan_disc_id = plan_discipline.plan_disc_id
and seminarist.group_code like '%1'
where student_group.group_code like '%2' or student_group.group_code like '%3';

-- добавляем 160 студентов в каждую вторую группу программ с бюджетом

insert into student (student_id, group_code, full_name, birth_date, basis)
select 'М' || substring(enrollment_year::text from 3 for 2) || '2Б' || program_code || 'Б' || generate_series,
group_code,
case when generate_series % 2 = 0 then 'Учебный Студент' else 'Учебная Студентка' end,
date '2007-04-10' + generate_series % 200, 'бюджет'
from student_group
join curriculum using (curriculum_id)
join program using (program_code)
cross join generate_series(101, 260)
where group_code like '%2' and has_budget;

-- оформляем договор и переводим студента на платную основу одной командой

with new_contract as (
insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
select 'Б-' || enrollment_year || '-' || (10000 + curriculum_id * 1000 + right(student_id, 3)::int),
student_id, (enrollment_year::text || '-08-25')::date, 850000, 'основной'
from student
join student_group using (group_code)
join curriculum using (curriculum_id)
where group_code like '%2' and right(student_id, 3)::int % 3 <> 1
returning student_id
)
update student set basis = 'договор'
where student_id in (select student_id from new_contract);

-- добавляем оценки и оставляем пропуски для отчёта

with roster as (
select student_id, curriculum_id, enrollment_year,
right(student_id, 3)::int as student_number
from student
join student_group using (group_code)
join curriculum using (curriculum_id)
where group_code like '%2'
)
insert into element_grade (student_id, element_id, grade, grade_date)
select student_id, element_id,
case when (student_number % 9 = 0 and discipline_id = 3)
or (student_number % 11 = 0 and discipline_id = 2) then 3
else 5 + (student_number + element_id) % 5 end,
case when enrollment_year = 2025 then date '2026-06-20' else date '2026-11-12' end
from roster
join plan_discipline using (curriculum_id)
join control_element using (plan_disc_id)
where (student_number % 10 <> 0 or not is_exam)
and not (student_number % 13 = 0 and not is_exam and element_id % 3 = 0);

with calculated as (
select student_id, plan_disc_id,
study.calc_final_grade(student_id, plan_disc_id) as final_grade,
case when enrollment_year = 2025 then date '2026-06-20' else date '2026-11-12' end as result_date
from student
join student_group using (group_code)
join curriculum using (curriculum_id)
join plan_discipline using (curriculum_id)
where group_code like '%2'
)
insert into attestation_result (student_id, plan_disc_id, final_grade, retakes, result_date)
select student_id, plan_disc_id, final_grade,
case when final_grade < 4 then 1 else 0 end, result_date
from calculated
where final_grade is not null;

-- рейтинг набора 2026 года

with marks as (
select student_id, curriculum.curriculum_id,
coalesce(sum(final_grade * credits), 0) as score
from student
join student_group using (group_code)
join curriculum using (curriculum_id)
left join attestation_result using (student_id)
left join plan_discipline using (plan_disc_id)
where enrollment_year = 2026
group by student_id, curriculum.curriculum_id
)
insert into rating (student_id, academic_year, place, publish_date, curriculum_id, cohort_size)
select student_id, '2026/27',
row_number() over (partition by curriculum_id order by score desc, student_id),
date '2026-11-20', curriculum_id, count(*) over (partition by curriculum_id)
from marks;

-- заявления на повторное изучение по плану следующего набора

insert into retake (result_id, target_plan_disc_id, academic_year, application_date)
select result_id, target_discipline.plan_disc_id, '2026/27', date '2026-09-20'
from attestation_result
join student using (student_id)
join plan_discipline using (plan_disc_id)
join curriculum on curriculum.curriculum_id = plan_discipline.curriculum_id
join curriculum as next_curriculum
on next_curriculum.program_code = curriculum.program_code
and next_curriculum.enrollment_year = curriculum.enrollment_year + 1
join plan_discipline as target_discipline
on target_discipline.curriculum_id = next_curriculum.curriculum_id
and target_discipline.discipline_id = plan_discipline.discipline_id
where group_code like '%2' and curriculum.enrollment_year = 2025
and final_grade < 4 and retakes = 1 and result_id % 3 <> 0;

-- заявления на повторное изучение в исходном учебном году

insert into retake (result_id, target_plan_disc_id, academic_year, application_date)
select result_id, plan_disc_id, '2025/26', date '2026-06-25'
from attestation_result
join student using (student_id)
join plan_discipline using (plan_disc_id)
join curriculum using (curriculum_id)
where group_code like '%2' and enrollment_year = 2025 and final_grade < 4 and retakes = 1
and not exists (select 1 from retake where retake.result_id = attestation_result.result_id);

-- одобряем часть заявлений и выставляем счета

select finance.approve_retake(retake_id,
case when academic_year = '2025/26' then date '2026-06-27' else date '2026-09-22' end,
'Б-2026-' || (30000 + retake_id), 'Б-2026-' || (40000 + retake_id),
case when academic_year = '2025/26' then date '2026-07-10' else date '2026-10-10' end,
date '2026-10-20')
from retake
join attestation_result using (result_id)
join student using (student_id)
where group_code like '%2' and retake_id % 2 = 0
and (academic_year = '2026/27' or basis = 'договор')
order by retake_id;

-- начисляем оплату за семестры

with terms(academic_year, semester, due_date) as (
values ('2025/26', 1, date '2025-08-25'),
('2025/26', 2, date '2026-02-20'),
('2026/27', 1, date '2026-08-25')
), deadlines as (
select contract_num, academic_year, semester,
case when first_due_date is not null and contract_date > due_date
then first_due_date else due_date end as due_date,
case when contract_date > due_date - 5
then contract_date else due_date - 5 end as issue_date
from contract
join student using (student_id)
cross join terms
where group_code like '%2' and kind = 'основной'
and (contract_date <= due_date or (academic_year = '2026/27' and first_due_date is not null))
)
insert into charge (contract_num, kind, academic_year, semester, amount, issue_date, due_date)
select contract_num, 'оплата семестра', academic_year, semester,
finance.expected_amount(contract_num, 'оплата семестра', academic_year, null, due_date),
issue_date, due_date
from deadlines
order by contract_num, academic_year, semester;

-- добавляем полные и частичные платежи, задержки и переплаты

insert into payment (charge_id, pay_date, amount)
select charge_id,
case when charge_id % 4 = 0 then issue_date else due_date + charge_id % 12 end,
round(amount * case when charge_id % 5 = 0 then 1.05 when charge_id % 3 = 0 then 0.60 else 1 end, 2)
from charge
join contract using (contract_num)
join student using (student_id)
where group_code like '%2' and charge_id % 7 <> 0
order by charge_id;

insert into payment (charge_id, pay_date, amount)
select charge_id, due_date + 20, round(amount * 0.40, 2)
from charge
join contract using (contract_num)
join student using (student_id)
where group_code like '%2' and charge_id % 7 <> 0 and charge_id % 5 <> 0 and charge_id % 6 = 0
order by charge_id;
