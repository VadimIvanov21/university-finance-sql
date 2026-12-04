-- 1. схемы

create schema study;
create schema finance;

set search_path to study, finance, public;

-- 2. пользовательские типы

create type study.study_basis as enum ('бюджет', 'договор');
create type study.student_status as enum ('обучается', 'академический отпуск', 'отчислен');
create type finance.contract_status as enum ('действует', 'расторгнут');
create type finance.charge_kind as enum ('оплата семестра', 'повторное изучение');
create type finance.contract_kind as enum ('основной', 'на часть программы');

-- 3. таблицы схемы study

create table study.program 
(program_code varchar(3) primary key 
check (program_code in ('БИ', 'ТАД', 'УЦП')),
program_name varchar(100) not null unique,
has_budget bool not null,
check (program_code <> 'УЦП' or not has_budget));

create table study.curriculum 
(curriculum_id serial primary key,
program_code varchar(3) not null 
references study.program on delete restrict on update restrict,
enrollment_year smallint not null check (enrollment_year in (2025, 2026)),
unique (program_code, enrollment_year));

create table study.student_group 
(group_code varchar(10) primary key
check (regexp_like(group_code, '^Б(БИ|ТАД|УЦП)[0-9]{3,4}$')),
curriculum_id int not null 
references study.curriculum on delete restrict on update restrict);

create table study.student 
(student_id varchar(15) primary key
check (regexp_like(student_id, '^М[0-9]{3}[А-ЯЁ]{2,6}[0-9]{3}$')),
group_code varchar(10) not null 
references study.student_group on delete restrict on update cascade,
full_name varchar(100) not null check (regexp_like(full_name, '^[А-ЯЁа-яёA-Za-z]+([ -][А-ЯЁа-яёA-Za-z]+)*$')),
birth_date date not null,
basis study.study_basis not null,
status study.student_status not null default 'обучается');

create table study.teacher 
(tab_num char(6) primary key check (regexp_like(tab_num, '^[0-9]{6}$')),
full_name varchar(100) not null check (regexp_like(full_name, '^[А-ЯЁа-яёA-Za-z]+([ -][А-ЯЁа-яёA-Za-z]+)*$')),
job_position varchar(100) not null);


-- 4. дисциплины, учебный план, семинаристы, элементы контроля

create table study.discipline
(discipline_id serial primary key,
discipline_name varchar(200) not null check (regexp_like(discipline_name, '[^ ]')));

create table study.plan_discipline
(plan_disc_id serial primary key,
curriculum_id int not null
references study.curriculum on delete restrict on update restrict,
discipline_id int not null
references study.discipline on delete restrict on update restrict,
lecturer_tab_num char(6) not null
references study.teacher on delete restrict on update restrict,
course smallint not null check (course between 1 and 4),
module_start smallint not null check (module_start between 1 and 4),
module_end smallint not null check (module_end between 1 and 4),
credits smallint not null check (credits between 1 and 60),
check (module_start <= module_end),
unique (curriculum_id, discipline_id, course));

create table study.seminarist
(assignment_id serial primary key,
plan_disc_id int not null
references study.plan_discipline on delete restrict on update restrict,
group_code varchar(10) not null
references study.student_group on delete restrict on update cascade,
tab_num char(6) not null
references study.teacher on delete restrict on update restrict,
unique (plan_disc_id, group_code));

create table study.control_element
(element_id serial primary key,
plan_disc_id int not null
references study.plan_discipline on delete restrict on update restrict,
element_name varchar(100) not null check (regexp_like(element_name, '[^ ]')),
weight numeric(3,2) not null check (weight > 0 and weight <= 1),
is_exam bool not null,
check (is_exam or weight <= 0.7),
unique (plan_disc_id, element_name));


-- 5. оценки, итоги аттестации, рейтинг

create table study.element_grade
(grade_id serial primary key,
student_id varchar(15) not null
references study.student on delete restrict on update restrict,
element_id int not null
references study.control_element on delete restrict on update restrict,
grade numeric(4,2) not null check (grade between 0 and 10),
grade_date date not null check (grade_date >= date '2025-09-01'),
unique (student_id, element_id));

create table study.attestation_result
(result_id serial primary key,
student_id varchar(15) not null
references study.student on delete restrict on update restrict,
plan_disc_id int not null
references study.plan_discipline on delete restrict on update restrict,
final_grade smallint not null check (final_grade between 0 and 10),
retakes smallint not null default 0 check (retakes between 0 and 2),
result_date date not null check (result_date >= date '2025-09-01'),
unique (student_id, plan_disc_id));

create table study.rating
(rating_id serial primary key,
student_id varchar(15) not null
references study.student on delete restrict on update restrict,
academic_year char(7) not null check (academic_year in ('2025/26', '2026/27', '2027/28', '2028/29')),
kro numeric(5,2) not null check (kro between 0 and 999.99),
place smallint not null check (place >= 1),
publish_date date not null,
curriculum_id int not null
references study.curriculum on delete restrict on update restrict,
cohort_size smallint not null check (cohort_size >= place),
eligible_grades bool not null,
unique (student_id, academic_year));


-- 6. договоры, повторное изучение, скидки, начисления, платежи

create table finance.contract
(contract_num varchar(12) primary key
check (regexp_like(contract_num, '^Б-[0-9]{4}-[0-9]{5}$')),
student_id varchar(15) not null
references study.student on delete restrict on update restrict,
contract_date date not null check (contract_date <= current_date),
annual_cost numeric(12,2) not null check (annual_cost between 0.01 and 9999999999.99),
status finance.contract_status not null default 'действует',
kind finance.contract_kind not null,
end_date date check (end_date >= contract_date),
first_due_date date check (first_due_date >= contract_date),
check ((status = 'расторгнут') = (end_date is not null)),
check (kind = 'основной' or first_due_date is null));

create table finance.retake
(retake_id serial primary key,
result_id int not null unique
references study.attestation_result on delete restrict on update restrict,
target_plan_disc_id int not null
references study.plan_discipline on delete restrict on update restrict,
academic_year char(7) not null check (academic_year in ('2025/26', '2026/27', '2027/28', '2028/29')),
application_date date not null,
approval_date date check (approval_date >= application_date),
contract_num varchar(12)
references finance.contract on delete restrict on update restrict,
credits smallint check (credits between 1 and 60),
check ((contract_num is null) = (credits is null)),
check (contract_num is null or approval_date is not null),
unique (retake_id, contract_num));

create table finance.discount_order
(order_num varchar(20) primary key check (regexp_like(order_num, '[^ ]')),
order_date date not null);

create table finance.discount
(discount_id serial primary key,
contract_num varchar(12) not null
references finance.contract on delete restrict on update restrict,
rating_id int not null unique
references study.rating on delete restrict on update restrict,
academic_year char(7) not null check (academic_year in ('2025/26', '2026/27', '2027/28', '2028/29')),
discount_pct smallint not null check (discount_pct in (25, 50, 70)),
order_num varchar(20) not null
references finance.discount_order on delete restrict on update restrict,
end_date date,
unique (contract_num, academic_year));

create table finance.charge
(charge_id serial primary key,
contract_num varchar(12) not null
references finance.contract on delete restrict on update restrict,
retake_id int unique,
kind finance.charge_kind not null,
academic_year char(7) not null check (academic_year in ('2025/26', '2026/27', '2027/28', '2028/29')),
semester smallint check (semester in (1, 2)),
amount numeric(12,2) not null check (amount between 0.01 and 9999999999.99),
due_date date not null,
issue_date date not null check (issue_date <= due_date),
foreign key (retake_id, contract_num)
references finance.retake (retake_id, contract_num) on delete restrict on update restrict,
check ((kind = 'повторное изучение') = (retake_id is not null)),
check (kind <> 'оплата семестра' or semester is not null),
check (kind <> 'повторное изучение' or semester is null),
unique (contract_num, academic_year, semester));

create table finance.payment
(payment_id serial primary key,
charge_id int not null
references finance.charge on delete restrict on update restrict,
pay_date date not null,
amount numeric(12,2) not null check (amount between 0.01 and 9999999999.99));


-- 7. функции для проверок между таблицами

create function study.group_plan(p_group varchar) 
returns int 
as $$
select curriculum_id from study.student_group 
where group_code = p_group;
$$ 
language sql;

create function study.student_plan(p_student varchar) 
returns int 
as $$
select study.group_plan(group_code) from study.student 
where student_id = p_student;
$$ 
language sql;

create function study.plan_curriculum(p_plan int) 
returns int 
as $$
select curriculum_id from study.plan_discipline 
where plan_disc_id = p_plan;
$$ 
language sql;



-- 8. функции для расчетов в проверках

create function study.calc_final_grade(p_student varchar, p_plan int)
returns smallint
as $$
select round(sum(e.weight * g.grade))::smallint
from study.control_element as e
left join study.element_grade as g on g.element_id = e.element_id and g.student_id = p_student
where e.plan_disc_id = p_plan
having sum(e.weight) = 1 and count(g.grade) = count(*)
and count(case when e.is_exam then 1 end) = 1;
$$
language sql;

create function finance.discount_of(p_contract varchar, p_year char, p_date date)
returns smallint
as $$
select coalesce((select finance.discount.discount_pct from finance.discount
join finance.discount_order on finance.discount_order.order_num = finance.discount.order_num
where finance.discount.contract_num = p_contract and finance.discount.academic_year = p_year
and finance.discount_order.order_date <= p_date
and (finance.discount.end_date is null or p_date < finance.discount.end_date)), 0)::smallint;
$$
language sql;

create function finance.expected_amount(p_contract varchar, p_kind finance.charge_kind, p_year char, p_retake int, p_due date)
returns numeric
as $$
select case p_kind
when 'оплата семестра' then round(annual_cost / 2 * (100 - finance.discount_of(p_contract, p_year, p_due)) / 100, 2)
when 'повторное изучение' then round(annual_cost / 60 *
(select credits from finance.retake where retake_id = p_retake), 2)
end
from finance.contract
where contract_num = p_contract;
$$
language sql;

create function study.check_weights()
returns table (plan_disc_id int, total_weight numeric, exam_count bigint)
as $$
select study.plan_discipline.plan_disc_id, sum(study.control_element.weight),
sum(case when study.control_element.is_exam then 1 else 0 end)
from study.plan_discipline
left join study.control_element on study.control_element.plan_disc_id = study.plan_discipline.plan_disc_id
group by study.plan_discipline.plan_disc_id
having sum(study.control_element.weight) is null
or sum(study.control_element.weight) <> 1
or sum(case when study.control_element.is_exam then 1 else 0 end) <> 1;
$$
language sql;

create function finance.balance_at(p_date date)
returns table (charge_id int, contract_num varchar, student_id varchar, due_date date, debt numeric, overpayment numeric)
as $$
with p as (
select charge_id, sum(amount) as paid from finance.payment
where pay_date <= p_date
group by charge_id
),
b as (
select c.charge_id, c.contract_num, d.student_id, c.due_date, c.amount - coalesce(p.paid, 0) as rest
from finance.charge c
join finance.contract d using (contract_num)
left join p using (charge_id)
where c.issue_date <= p_date
)
select charge_id, contract_num, student_id, due_date,
case when due_date <= p_date and rest > 0 then rest else 0.00 end,
case when rest < 0 then -rest else 0.00 end
from b;
$$
language sql;

create function study.ft11(p_date date)
returns table (program_code varchar, group_code varchar, academic_debt bigint, financial_debt bigint,
both_debts bigint, debt_amount numeric)
as $$
with a as (
select distinct student_id from study.attestation_result
where final_grade < 4
),
f as (
select student_id, sum(debt) as amount from finance.balance_at(p_date)
where debt > 0
group by student_id
)
select p.program_code, g.group_code, count(a.student_id), count(f.student_id),
count(case when a.student_id is not null and f.student_id is not null then 1 end), coalesce(sum(f.amount), 0)
from study.student_group g
join study.curriculum p using (curriculum_id)
left join study.student s using (group_code)
left join a on a.student_id = s.student_id
left join f on f.student_id = s.student_id
group by p.program_code, g.group_code;
$$
language sql;



-- 9.1. группы и студенты

create function study.check_group()
returns trigger
as $$
begin
if not exists (select 1 from study.curriculum
where curriculum_id = new.curriculum_id
and new.group_code like 'Б' || program_code || substring(enrollment_year::text from 3 for 2) || '%') then
raise exception 'Код группы не соответствует плану';
end if;
if tg_op = 'UPDATE' and new.curriculum_id <> old.curriculum_id
and (exists (select 1 from study.student where group_code = old.group_code)
or exists (select 1 from study.seminarist where group_code = old.group_code)) then
raise exception 'План занятой группы менять нельзя';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_group
before insert or update on study.student_group
for each row execute function study.check_group();

create function study.check_student()
returns trigger
as $$
declare
plan int;
year smallint;
program_id varchar(3);
begin
select curriculum.curriculum_id, curriculum.enrollment_year, curriculum.program_code
into plan, year, program_id
from study.curriculum
join study.student_group using (curriculum_id)
where student_group.group_code = new.group_code;
if new.birth_date > ((year - 14)::text || '-09-01')::date then
raise exception 'Студенту меньше 14 лет на дату набора';
end if;
if new.basis = 'бюджет'
and not (select has_budget from study.program where program_code = program_id) then
raise exception 'На программе нет бюджетных мест';
end if;
if tg_op = 'UPDATE' and new.group_code <> old.group_code
and exists (select 1 from study.student_group where group_code = old.group_code)
and exists (select 1
from study.element_grade
join study.control_element using (element_id)
where element_grade.student_id = old.student_id
and (study.plan_curriculum(control_element.plan_disc_id) <> plan
or not exists (select 1 from study.seminarist
where group_code = new.group_code and plan_disc_id = control_element.plan_disc_id))) then
raise exception 'Новый план не подходит к оценкам или нет семинариста';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_student
before insert or update on study.student
for each row execute function study.check_student();

-- 9.2. планы и семинаристы

create function study.protect_budget()
returns trigger
as $$
begin
if not new.has_budget and exists (select 1
from study.curriculum
join study.student_group using (curriculum_id)
join study.student using (group_code)
where curriculum.program_code = old.program_code and student.basis = 'бюджет') then
raise exception 'На программе есть студенты бюджета';
end if;
return new;
end;
$$
language plpgsql;

create trigger protect_budget
before update of has_budget on study.program
for each row execute function study.protect_budget();

create function study.protect_curriculum()
returns trigger
as $$
begin
if (new.program_code <> old.program_code or new.enrollment_year <> old.enrollment_year)
and (exists (select 1 from study.student_group where curriculum_id = old.curriculum_id)
or exists (select 1 from study.plan_discipline where curriculum_id = old.curriculum_id)
or exists (select 1 from study.rating where curriculum_id = old.curriculum_id)) then
raise exception 'Программу и год занятого плана менять нельзя';
end if;
return new;
end;
$$
language plpgsql;

create trigger protect_curriculum
before update on study.curriculum
for each row execute function study.protect_curriculum();

create function study.protect_plan()
returns trigger
as $$
begin
if (new.curriculum_id <> old.curriculum_id or new.discipline_id <> old.discipline_id or new.course <> old.course)
and (exists (select 1 from study.control_element where plan_disc_id = old.plan_disc_id)
or exists (select 1 from study.seminarist where plan_disc_id = old.plan_disc_id)
or exists (select 1 from finance.retake where target_plan_disc_id = old.plan_disc_id)) then
raise exception 'Занятую позицию плана менять нельзя';
end if;
return new;
end;
$$
language plpgsql;

create trigger protect_plan
before update on study.plan_discipline
for each row execute function study.protect_plan();

create function study.check_seminarist()
returns trigger
as $$
begin
if (tg_op = 'DELETE' or (tg_op = 'UPDATE'
and (new.group_code <> old.group_code or new.plan_disc_id <> old.plan_disc_id)))
and exists (select 1 from study.student_group where group_code = old.group_code)
and exists (select 1 from study.student
join study.element_grade using (student_id)
join study.control_element using (element_id)
where student.group_code = old.group_code and control_element.plan_disc_id = old.plan_disc_id) then
raise exception 'По дисциплине у группы уже есть оценки';
end if;
if tg_op = 'DELETE' then
return old;
end if;
if study.group_plan(new.group_code) <> study.plan_curriculum(new.plan_disc_id) then
raise exception 'Группа и дисциплина из разных планов';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_seminarist
before insert or update or delete on study.seminarist
for each row execute function study.check_seminarist();

-- 9.3. элементы контроля и оценки

create function study.protect_elements()
returns trigger
as $$
begin
if (tg_op = 'INSERT' or tg_op = 'DELETE'
or new.plan_disc_id <> old.plan_disc_id
or new.weight <> old.weight or new.is_exam <> old.is_exam)
and exists (select 1 from study.attestation_result
where plan_disc_id in (old.plan_disc_id, new.plan_disc_id)) then
raise exception 'По элементам уже выставлены итоги';
end if;
if tg_op = 'DELETE' then
return old;
end if;
if tg_op = 'UPDATE' and new.plan_disc_id <> old.plan_disc_id
and exists (select 1 from study.element_grade where element_id = old.element_id) then
raise exception 'У элемента уже есть оценки';
end if;
-- Одна позиция плана проверяется последовательно.
update study.plan_discipline
set credits = credits
where plan_disc_id = new.plan_disc_id;
if new.is_exam and exists (select 1 from study.control_element
where plan_disc_id = new.plan_disc_id and is_exam and element_id <> new.element_id) then
raise exception 'Для позиции плана уже есть экзамен';
end if;
if new.weight + coalesce((select sum(weight) from study.control_element
where plan_disc_id = new.plan_disc_id and element_id <> new.element_id), 0) > 1 then
raise exception 'Сумма весов больше 1';
end if;
return new;
end;
$$
language plpgsql;

create trigger protect_elements
before insert or update or delete on study.control_element
for each row execute function study.protect_elements();

create function study.check_grade()
returns trigger
as $$
declare
p int;
begin
if tg_op = 'DELETE' then
if exists (select 1 from study.attestation_result
join study.control_element using (plan_disc_id)
where attestation_result.student_id = old.student_id and control_element.element_id = old.element_id) then
raise exception 'Оценка вошла в итог';
end if;
return old;
end if;
if tg_op = 'UPDATE' and (new.student_id <> old.student_id or new.element_id <> old.element_id) then
raise exception 'Оценку нельзя перенести';
end if;
select plan_disc_id
into p
from study.control_element
where element_id = new.element_id;
if study.plan_curriculum(p) <> study.student_plan(new.student_id) then
raise exception 'Элемент контроля не из плана студента';
end if;
if not exists (select 1 from study.seminarist
join study.student using (group_code)
where seminarist.plan_disc_id = p and student.student_id = new.student_id) then
raise exception 'Для группы не назначен семинарист';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_grade
before insert or update or delete on study.element_grade
for each row execute function study.check_grade();

-- 9.4. итоги и статус студента

create function study.recalc_result()
returns trigger
as $$
begin
update study.attestation_result
set final_grade = study.calc_final_grade(attestation_result.student_id, attestation_result.plan_disc_id),
result_date = case when new.grade_date > attestation_result.result_date then new.grade_date else attestation_result.result_date end
from study.control_element
where control_element.element_id = new.element_id
and attestation_result.plan_disc_id = control_element.plan_disc_id
and attestation_result.student_id = new.student_id;
return new;
end;
$$
language plpgsql;

create trigger recalc_result
after insert or update on study.element_grade
for each row execute function study.recalc_result();

create function study.check_result()
returns trigger
as $$
begin
if tg_op = 'UPDATE' and (new.student_id <> old.student_id or new.plan_disc_id <> old.plan_disc_id) then
raise exception 'Итог нельзя перенести другому студенту или в другую позицию плана';
end if;
if study.student_plan(new.student_id) <> study.plan_curriculum(new.plan_disc_id) then
raise exception 'Дисциплина не из плана студента';
end if;
if new.final_grade <> coalesce(study.calc_final_grade(new.student_id, new.plan_disc_id), -1) then
raise exception 'Итог не совпадает с расчётом по оценкам';
end if;
if exists (select 1 from study.element_grade
join study.control_element using (element_id)
where element_grade.student_id = new.student_id and control_element.plan_disc_id = new.plan_disc_id
and element_grade.grade_date > new.result_date) then
raise exception 'Дата итога раньше даты одной из оценок';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_result
before insert or update on study.attestation_result
for each row execute function study.check_result();

create function study.check_status()
returns trigger
as $$
begin
if exists (select 1
from study.student
join study.attestation_result using (student_id)
where student.student_id = new.student_id
and attestation_result.retakes = 2
and attestation_result.final_grade < 4
and student.status <> 'отчислен') then
raise exception 'После двух неуспешных пересдач требуется отчисление';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_status
after insert or update on study.attestation_result
for each row execute function study.check_status();

create trigger check_status
after update on study.student
for each row execute function study.check_status();

-- 9.5. публикация рейтинга

create function study.publish_rating()
returns trigger
as $$
declare
n int;
begin
if tg_op = 'UPDATE' then
if new is distinct from old then
raise exception 'Рейтинг зафиксирован';
end if;
return new;
end if;
if new.curriculum_id <> study.student_plan(new.student_id) then
raise exception 'Рейтинг опубликован по другому учебному плану';
end if;
select substring(new.academic_year from 1 for 4)::int - enrollment_year + 1
into n
from study.curriculum
where curriculum_id = new.curriculum_id;
if n not between 1 and 4 then
raise exception 'Год рейтинга не соответствует курсу';
end if;
if exists (select 1 from study.rating
where curriculum_id = new.curriculum_id and academic_year = new.academic_year
and cohort_size <> new.cohort_size) then
raise exception 'Размер набора отличается у участников одного рейтинга';
end if;
if exists (select 1 from study.rating
where curriculum_id = new.curriculum_id and academic_year = new.academic_year
and publish_date <> new.publish_date) then
raise exception 'Дата публикации отличается у участников одного рейтинга';
end if;
select coalesce(sum(attestation_result.final_grade * plan_discipline.credits), 0),
count(*) > 0 and count(case when attestation_result.retakes = 0 and attestation_result.final_grade >= 4 then 1 end) = count(*)
and count(case when attestation_result.final_grade in (4, 5) then 1 end) <= 2
into new.kro, new.eligible_grades
from study.plan_discipline
left join study.attestation_result on attestation_result.plan_disc_id = plan_discipline.plan_disc_id
and attestation_result.student_id = new.student_id and attestation_result.result_date <= new.publish_date
and attestation_result.result_date >= (substring(new.academic_year from 1 for 4) || '-09-01')::date
where plan_discipline.curriculum_id = new.curriculum_id and plan_discipline.course = n;
return new;
end;
$$
language plpgsql;

create trigger publish_rating
before insert or update on study.rating
for each row execute function study.publish_rating();

-- 9.6. договоры и заявления

create function finance.check_contract()
returns trigger
as $$
begin
-- Удаление договора.
if tg_op = 'DELETE' then
if old.status = 'расторгнут' then
raise exception 'Расторгнутый договор сохраняется';
end if;
return old;
end if;
-- Изменение основных условий договора.
if tg_op = 'UPDATE' and (new.student_id <> old.student_id
or new.kind <> old.kind or new.contract_date <> old.contract_date
or new.annual_cost <> old.annual_cost
or new.first_due_date is distinct from old.first_due_date) then
raise exception 'Условия договора зафиксированы';
end if;
-- Проверка даты расторжения.
if new.end_date is not null and exists (select 1 from finance.charge
where contract_num = new.contract_num and issue_date >= new.end_date) then
raise exception 'На дату расторжения или позже уже выставлен счёт';
end if;
if new.end_date is not null and exists (select 1 from finance.discount
join finance.discount_order using (order_num)
where discount.contract_num = new.contract_num and discount_order.order_date >= new.end_date) then
raise exception 'На дату расторжения или позже уже назначена скидка';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_contract
before insert or update or delete on finance.contract
for each row execute function finance.check_contract();

create function finance.check_retake()
returns trigger
as $$
declare
r study.attestation_result;
p record;
q record;
c finance.contract;
begin
select *
into r
from study.attestation_result
where result_id = new.result_id;
if not found then
raise exception 'Исходный итог не найден';
end if;
-- Ранее выданное одобрение сохраняется.
if tg_op = 'UPDATE' and old.approval_date is not null then
if new.result_id <> old.result_id
or new.target_plan_disc_id <> old.target_plan_disc_id
or new.academic_year <> old.academic_year
or new.application_date <> old.application_date
or new.approval_date is distinct from old.approval_date then
raise exception 'Одобренное заявление зафиксировано';
end if;
if old.contract_num is not null
and (new.contract_num is distinct from old.contract_num
or new.credits is distinct from old.credits) then
raise exception 'Договор и кредиты одобренного заявления зафиксированы';
end if;
else
-- Проверка права на подачу заявления.
if r.final_grade >= 4 then
raise exception 'По дисциплине нет неудовлетворительного итога';
end if;
if r.retakes <> 1 then
raise exception 'Заявление подаётся после первой пересдачи';
end if;
if r.result_date > new.application_date then
raise exception 'Заявление подано раньше исходного итога';
end if;
if (select count(*) from study.attestation_result
where student_id = r.student_id and final_grade < 4) > 2 then
raise exception 'У студента больше двух академических долгов';
end if;
-- Сведения об исходной и целевой позициях плана.
select plan_discipline.discipline_id, curriculum.program_code
into p
from study.plan_discipline
join study.curriculum using (curriculum_id)
where plan_discipline.plan_disc_id = r.plan_disc_id;
select plan_discipline.discipline_id, curriculum.program_code, curriculum.enrollment_year, plan_discipline.course
into q
from study.plan_discipline
join study.curriculum using (curriculum_id)
where plan_discipline.plan_disc_id = new.target_plan_disc_id;
if not found then
raise exception 'Целевая позиция плана не найдена';
end if;
if p.discipline_id <> q.discipline_id then
raise exception 'В целевом плане выбрана другая дисциплина';
end if;
if p.program_code <> q.program_code then
raise exception 'Целевой план относится к другой программе';
end if;
if q.enrollment_year + q.course - 1 <> substring(new.academic_year from 1 for 4)::int then
raise exception 'Целевая дисциплина проводится в другом учебном году';
end if;
-- Проверки при одобрении заявления.
if new.approval_date is not null then
if (select basis from study.student where student_id = r.student_id) <> 'договор' then
raise exception 'Для одобрения нужна договорная основа обучения';
end if;
if (select status from study.student where student_id = r.student_id) <> 'обучается' then
raise exception 'Для одобрения нужен статус обучается';
end if;
end if;
end if;
-- Проверка указанного договора.
if new.contract_num is not null then
select *
into c
from finance.contract
where contract_num = new.contract_num;
if not found then
raise exception 'Договор не найден';
end if;
if c.student_id <> r.student_id then
raise exception 'Договор относится к другому студенту';
end if;
if c.kind <> 'на часть программы' then
raise exception 'Нужен договор на часть программы';
end if;
end if;
return new;
end;
$$
language plpgsql;

create trigger check_retake
before insert or update on finance.retake
for each row execute function finance.check_retake();

-- 9.7. счета и платежи

create function finance.check_charge()
returns trigger
as $$
declare
c finance.contract;
r finance.retake;
y int;
deadline date;
next_deadline date;
begin
-- Удаление счёта.
if tg_op = 'DELETE' then
if exists (select 1 from finance.contract
where contract_num = old.contract_num and status = 'расторгнут') then
raise exception 'Счёт расторгнутого договора сохраняется';
end if;
return old;
end if;
-- Изменение выставленного счёта.
if tg_op = 'UPDATE' then
if new is distinct from old then
raise exception 'Счёт зафиксирован';
end if;
return new;
end if;
-- Добавление нового счёта.
select *
into c
from finance.contract
where contract_num = new.contract_num;
if not found then
raise exception 'Договор не найден';
end if;
if new.kind = 'оплата семестра' then
if c.kind <> 'основной' then
raise exception 'Для семестра нужен основной договор';
end if;
y := substring(new.academic_year from 1 for 4)::int;
deadline := case new.semester
when 1 then (y::text || '-08-25')::date
else ((y + 1)::text || '-02-20')::date
end;
next_deadline := case new.semester
when 1 then ((y + 1)::text || '-02-20')::date
else ((y + 1)::text || '-08-25')::date
end;
if c.first_due_date is not null
and c.contract_date > deadline and c.contract_date < next_deadline then
deadline := c.first_due_date;
end if;
if new.due_date <> deadline then
raise exception 'Неверный срок семестрового счёта';
end if;
else
if c.kind <> 'на часть программы' then
raise exception 'Для повторного изучения нужен договор на часть программы';
end if;
select *
into r
from finance.retake
where retake_id = new.retake_id;
if not found then
raise exception 'Заявление не найдено';
end if;
if r.approval_date is null then
raise exception 'Заявление ещё не одобрено';
end if;
if r.academic_year <> new.academic_year then
raise exception 'Год счёта не совпадает с годом повторного изучения';
end if;
if r.approval_date > new.issue_date then
raise exception 'Счёт выставлен раньше одобрения заявления';
end if;
end if;
if new.issue_date < c.contract_date then
raise exception 'Счёт выставлен раньше заключения договора';
end if;
if c.end_date is not null and new.issue_date >= c.end_date then
raise exception 'Счёт выставлен после прекращения договора';
end if;
if new.amount <> coalesce(finance.expected_amount(
new.contract_num, new.kind, new.academic_year, new.retake_id, new.due_date), 0) then
raise exception 'Неверная сумма счёта';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_charge
before insert or update or delete on finance.charge
for each row execute function finance.check_charge();

create function finance.check_payment()
returns trigger
as $$
begin
if tg_op = 'DELETE' then
if exists (select 1 from finance.charge
join finance.contract using (contract_num)
where charge.charge_id = old.charge_id and contract.status = 'расторгнут') then
raise exception 'Платёж расторгнутого договора сохраняется';
end if;
return old;
end if;
if new.pay_date < (select issue_date from finance.charge where charge_id = new.charge_id) then
raise exception 'Платёж раньше счёта';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_payment
before insert or update or delete on finance.payment
for each row execute function finance.check_payment();

-- 9.8. приказы и скидки

create function finance.check_order()
returns trigger
as $$
begin
if new.order_date <> old.order_date
and exists (select 1 from finance.discount where order_num = old.order_num) then
raise exception 'Дата приказа уже используется в скидках';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_order
before update on finance.discount_order
for each row execute function finance.check_order();

create function finance.check_discount()
returns trigger
as $$
declare
d date;
pct int;
retake_end date;
r study.rating;
p study.curriculum;
c finance.contract;
st study.student;
begin
-- Удаление скидки.
if tg_op = 'DELETE' then
raise exception 'История скидок сохраняется';
end if;
select order_date
into d
from finance.discount_order
where order_num = new.order_num;
if new.end_date < d then
raise exception 'Конец скидки раньше приказа';
end if;
-- Изменение назначенной скидки.
if tg_op = 'UPDATE' then
if new.discount_id <> old.discount_id
or new.contract_num <> old.contract_num
or new.rating_id <> old.rating_id
or new.academic_year <> old.academic_year
or new.discount_pct <> old.discount_pct
or new.order_num <> old.order_num then
raise exception 'Основание и процент скидки зафиксированы';
end if;
if old.end_date is not null and (new.end_date is null or new.end_date > old.end_date) then
raise exception 'Дату прекращения скидки нельзя отодвинуть';
end if;
return new;
end if;
-- Сведения для назначения новой скидки.
select *
into r
from study.rating
where rating_id = new.rating_id;
if not found then
raise exception 'Рейтинг не найден';
end if;
select *
into p
from study.curriculum
where curriculum_id = r.curriculum_id;
select *
into c
from finance.contract
where contract_num = new.contract_num;
if not found then
raise exception 'Договор не найден';
end if;
select *
into st
from study.student
where student_id = r.student_id;
-- Проверки студента и договора.
if c.student_id <> r.student_id then
raise exception 'Договор и рейтинг относятся к разным студентам';
end if;
if st.status <> 'обучается' then
raise exception 'Скидка назначается студенту со статусом обучается';
end if;
if st.basis <> 'договор' then
raise exception 'Скидка назначается при договорной основе обучения';
end if;
if c.kind <> 'основной' then
raise exception 'Скидка назначается по основному договору';
end if;
if d < c.contract_date then
raise exception 'Приказ о скидке издан раньше договора';
end if;
if c.end_date is not null and d >= c.end_date then
raise exception 'Приказ о скидке издан после прекращения договора';
end if;
-- Проверки рейтинга.
if p.enrollment_year <> 2025 then
raise exception 'Скидка предусмотрена для набора 2025 года';
end if;
if p.program_code not in ('БИ', 'ТАД') then
raise exception 'На программе нет рейтинговой скидки';
end if;
if not r.eligible_grades then
raise exception 'Не выполнены условия успеваемости для скидки';
end if;
if d < r.publish_date then
raise exception 'Приказ издан раньше публикации рейтинга';
end if;
if substring(new.academic_year from 1 for 4)::int <> substring(r.academic_year from 1 for 4)::int + 1 then
raise exception 'Скидка назначается на следующий после рейтинга учебный год';
end if;
pct := case when r.place * 100 <= 15 * r.cohort_size then 70
when r.place * 100 <= 25 * r.cohort_size then 50
when r.place * 100 <= 50 * r.cohort_size then 25
end;
if new.discount_pct <> coalesce(pct, 0) then
raise exception 'Процент скидки не соответствует месту в рейтинге';
end if;
-- Учёт ранее одобренного повторного изучения.
select min(case when retake.application_date < d then d else retake.application_date end)
into retake_end
from finance.retake
join study.attestation_result using (result_id)
join finance.contract on contract.student_id = attestation_result.student_id
where contract.contract_num = new.contract_num
and retake.approval_date is not null and retake.academic_year = new.academic_year
and contract.contract_date <= retake.application_date
and (contract.end_date is null or retake.application_date < contract.end_date);
if retake_end is not null and (new.end_date is null or retake_end < new.end_date) then
new.end_date := retake_end;
end if;
return new;
end;
$$
language plpgsql;

create trigger check_discount
before insert or update or delete on finance.discount
for each row execute function finance.check_discount();

create function finance.stop_discount(p_student varchar, p_date date, p_year char default null)
returns void
as $$
update finance.discount
set end_date = case when p_date < discount_order.order_date then discount_order.order_date else p_date end
from finance.discount_order, finance.contract
where discount.order_num = discount_order.order_num and discount.contract_num = contract.contract_num and contract.student_id = p_student
and (p_year is null or (discount.academic_year = p_year and contract.contract_date <= p_date
and (contract.end_date is null or p_date < contract.end_date)))
and (discount.end_date is null or (discount.end_date > p_date and discount.end_date > discount_order.order_date));
$$
language sql;

create function finance.end_discount()
returns trigger
as $$
begin
perform finance.stop_discount(new.student_id, current_date);
return new;
end;
$$
language plpgsql;

create trigger end_student_discount
after update of status, basis on study.student
for each row
when ((old.status = 'обучается' and new.status <> old.status)
or (old.basis = 'договор' and new.basis = 'бюджет')
or (old.status <> 'отчислен' and new.status = 'отчислен'))
execute function finance.end_discount();

create function finance.end_retake_discount()
returns trigger
as $$
begin
if tg_op = 'UPDATE' and old.approval_date is not null then
return new;
end if;
perform finance.stop_discount((select student_id from study.attestation_result
where result_id = new.result_id), new.application_date, new.academic_year);
return new;
end;
$$
language plpgsql;

create trigger end_retake_discount
after insert or update on finance.retake
for each row
when (new.approval_date is not null)
execute function finance.end_retake_discount();

-- 9.9. одобрение повторного изучения

create function finance.approve_retake(p_retake int, p_date date, p_main varchar,
p_contract varchar, p_due date, p_first_due date default null)
returns int
as $$
declare
r record;
cost numeric;
bill int;
begin
select retake.*, student.student_id, student.basis
into r
from finance.retake
join study.attestation_result using (result_id)
join study.student using (student_id)
where retake.retake_id = p_retake;
if not found then
raise exception 'Заявление не найдено';
end if;
select charge_id
into bill
from finance.charge
where retake_id = p_retake;
if found then
return bill;
end if;
if r.basis = 'бюджет' then
cost := 850000;
with new_contract as (
insert into finance.contract (contract_num, student_id, contract_date, annual_cost, kind, first_due_date)
values (p_main, r.student_id, p_date, cost, 'основной', p_first_due)
returning student_id
)
update study.student
set basis = 'договор'
where student_id in (select student_id from new_contract);
else
select annual_cost
into cost
from finance.contract
where student_id = r.student_id and kind = 'основной' and status = 'действует';
end if;
if cost is null then
raise exception 'Нет основного договора';
end if;
insert into finance.contract (contract_num, student_id, contract_date, annual_cost, kind)
select p_contract, r.student_id, p_date, cost, 'на часть программы'::finance.contract_kind
where not exists (select 1 from finance.contract where contract_num = p_contract);
update finance.retake
set approval_date = coalesce(r.approval_date, p_date),
contract_num = p_contract,
credits = (select credits from study.plan_discipline where plan_disc_id = r.target_plan_disc_id)
where retake_id = p_retake and contract_num is null;
insert into finance.charge (contract_num, retake_id, kind, academic_year, amount, issue_date, due_date)
values (p_contract, p_retake, 'повторное изучение', r.academic_year,
finance.expected_amount(p_contract, 'повторное изучение', r.academic_year, p_retake, p_due), p_date, p_due)
returning charge_id into bill;
return bill;
end;
$$
language plpgsql;

-- 9.10. основной договор и перевод

create function finance.check_main_contract()
returns trigger
as $$
declare
sid varchar(15);
n bigint;
begin
if tg_op = 'DELETE' then
sid := old.student_id;
else
sid := new.student_id;
end if;
-- Договоры одного студента проверяются последовательно.
update study.student
set birth_date = birth_date
where student_id = sid;
select count(*)
into n
from finance.contract
where student_id = sid and kind = 'основной' and status = 'действует';
if n > 1 then
raise exception 'У студента уже есть действующий основной договор';
end if;
if exists (select 1 from study.student
where student_id = sid
and (basis = 'договор' and status <> 'отчислен') <> (n = 1)) then
raise exception 'Основа и статус не соответствуют договору';
end if;
return null;
end;
$$
language plpgsql;

create function finance.check_transfer()
returns trigger
as $$
begin
if exists (select 1 from finance.contract
where student_id = new.student_id and kind = 'основной' and status = 'действует'
and first_due_date is null
and not (extract(month from contract_date) = 8 and extract(day from contract_date) = 25)
and not (extract(month from contract_date) = 2 and extract(day from contract_date) = 20)) then
raise exception 'При переводе укажите срок первого семестрового счёта';
end if;
return new;
end;
$$
language plpgsql;

create trigger check_transfer
after update of basis on study.student
for each row
when (old.basis = 'бюджет' and new.basis = 'договор')
execute function finance.check_transfer();
