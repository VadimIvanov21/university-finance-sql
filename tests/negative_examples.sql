-- 14. тестирование ограничений

set search_path to study, finance, public;

-- позитивные тесты

insert into student values
('М251БТАДБ004', 'БТАД251', 'Петров Олег Ильич', date '2007-05-14', 'бюджет');

delete from student
where student_id = 'М251БТАДБ004';

insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-2026-00004', 'М251БТАДБ003', date '2026-10-01', 850000, 'на часть программы');

delete from contract
where contract_num = 'Б-2026-00004';

insert into payment (payment_id, charge_id, pay_date, amount)
values (1000, 1, date '2025-08-20', 1000);

delete from payment
where payment_id = 1000;

update student set status = 'академический отпуск'
where student_id = 'М251БТАДБ001';

update student set status = 'обучается'
where student_id = 'М251БТАДБ001';


-- негативные тесты: типы и check

update element_grade set grade = 10.5 where grade_id = 1;
update student set full_name = 'Петров2 Олег' where student_id = 'М251БТАДБ001';
update rating set academic_year = '2026/28' where rating_id = 1;
update discount set discount_pct = 30 where discount_id = 1;
update payment set amount = 0 where payment_id = 1;
update student set status = 'выпускник' where student_id = 'М251БТАДБ001';


-- негативные тесты: одна таблица

insert into program values ('ПИ', 'Программная инженерия', true);
update program set has_budget = true where program_code = 'УЦП';
insert into student_group values ('БТАД25А', 1);
insert into student_group values ('ББИ252', 1);
insert into student_group values ('БТАД241', 1);

insert into student values
('251ТАД004', 'БТАД251', 'Петров Олег Ильич', date '2007-05-14', 'бюджет');

insert into student values
('М251БТАДБ001', 'БТАД251', 'Петров Олег Ильич', date '2007-05-14', 'бюджет');

insert into student values
('М251БТАДБ004', 'БТАД259', 'Петров Олег Ильич', date '2007-05-14', 'бюджет');

insert into student values
('М251БТАДБ004', 'БТАД251', null, date '2007-05-14', 'бюджет');

update student set birth_date = date '2012-03-01' where student_id = 'М251БТАДБ001';
insert into teacher (tab_num, full_name, job_position)
values ('12345', 'Иванов Иван Иванович', 'преподаватель');

insert into discipline (discipline_name) values ('  ');
update plan_discipline set module_start = 3, module_end = 2 where plan_disc_id = 1;
update plan_discipline set credits = 0 where plan_disc_id = 1;

insert into plan_discipline
(curriculum_id, discipline_id, lecturer_tab_num, course, module_start, module_end, credits)
values (1, 1, '100001', 5, 1, 2, 6);

insert into plan_discipline
(curriculum_id, discipline_id, lecturer_tab_num, course, module_start, module_end, credits)
values (1, 1, '100001', 1, 1, 2, 6);

insert into seminarist (plan_disc_id, group_code, tab_num)
values (1, 'БТАД251', '100005');

update control_element set weight = 0.8 where element_id = 1;

insert into element_grade (student_id, element_id, grade, grade_date)
values ('М251БТАДБ001', 1, 7, date '2025-10-20');

update element_grade set grade_date = date '2025-08-01' where grade_id = 1;
update attestation_result set retakes = 3 where result_id = 9;
update rating set place = 0 where rating_id = 1;

insert into rating (student_id, academic_year, kro, place, publish_date, curriculum_id, cohort_size)
values ('М251БТАДБ001', '2025/26', 100, 5, date '2026-07-10', 1, 3);

insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-25-1', 'М251БУЦПБ002', date '2026-10-01', 850000, 'основной');

insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-2030-00002', 'М251БУЦПБ002', date '2030-01-01', 850000, 'основной');

insert into retake (result_id, target_plan_disc_id, academic_year, application_date)
values (9, 8, '2026/27', date '2026-09-25');

update discount set end_date = date '2026-01-01' where discount_id = 1;
update charge set due_date = date '2025-09-01' where charge_id = 1;
update charge set semester = null where charge_id = 1;
update charge set retake_id = null where charge_id = 15;


-- негативные тесты: проверки между таблицами

insert into control_element (plan_disc_id, element_name, weight, is_exam)
values (1, 'Экзамен 2', 0.10, true);

insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-2025-00099', 'М251БТАДБ002', date '2025-08-01', 850000, 'основной');

insert into charge (contract_num, kind, academic_year, semester, amount, issue_date, due_date)
values ('Б-2025-00001', 'оплата семестра', '2025/26', 1, 425000, date '2025-08-15', date '2025-08-25');

insert into student values
('М251БУЦПБ003', 'БУЦП251', 'Петров Олег Ильич', date '2007-05-14', 'бюджет');

insert into seminarist (plan_disc_id, group_code, tab_num)
values (1, 'ББИ251', '100005');

insert into element_grade (student_id, element_id, grade, grade_date)
values ('М251ББИБ001', 1, 7, date '2025-10-20');

update attestation_result set final_grade = final_grade + 1 where result_id = 1;

insert into attestation_result (student_id, plan_disc_id, final_grade, retakes, result_date)
values ('М251ББИБ001', 1, 8, 0, date '2025-12-29');

update attestation_result set retakes = 2 where result_id = 9;
update rating set kro = 500 where rating_id = 1;

insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-2025-00099', 'М251БТАДБ001', date '2025-08-01', 850000, 'основной');

insert into retake (result_id, target_plan_disc_id, academic_year, application_date)
values (7, 8, '2026/27', date '2026-09-25');

insert into retake (result_id, target_plan_disc_id, academic_year, application_date)
values (17, 8, '2026/27', date '2026-09-25');

update discount set rating_id = 2 where discount_id = 1;
update discount set academic_year = '2025/26' where discount_id = 1;

insert into discount (contract_num, rating_id, academic_year, discount_pct, order_num)
values ('Б-2025-00002', 3, '2026/27', 25, '6.18.1-05/2008-03');

update charge set amount = 425000 where charge_id = 3;
update charge set amount = 90000 where charge_id = 15;

insert into payment (charge_id, pay_date, amount)
values (1, date '2025-01-10', 1000);

insert into payment (charge_id, pay_date, amount)
values (99999, date '2025-09-01', 1000);

delete from student where student_id = 'М251БТАДБ001';
delete from contract where contract_num = 'Б-2025-00004';
delete from charge where charge_id = 1;

update discount_order set order_date = date '2026-01-01'
where order_num = '6.18.1-05/2008-03';

-- БП15. Поздний перевод требует срока первого счёта.
with new_contract as (
insert into contract (contract_num, student_id, contract_date, annual_cost, kind)
values ('Б-2026-00090', 'М251БТАДБ001', date '2026-11-20', 850000, 'основной')
returning student_id
)
update student set basis = 'договор'
where student_id in (select student_id from new_contract);

update student set group_code = 'БТАД261' where student_id = 'М251БТАДБ001';
delete from seminarist where group_code = 'БТАД251' and plan_disc_id = 1;

-- БП14. Расторгнутый договор и проведённые по нему операции сохраняются.
delete from payment
where charge_id in (select charge_id from charge where contract_num = 'Б-2025-00004');

delete from charge where contract_num = 'Б-2025-00004';
