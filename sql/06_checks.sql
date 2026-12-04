set search_path to study, finance, analytics, public;

-- 20. контроль и демонстрация триггера

-- фт7. академические долги и заявления
select program_code, group_code, student_id, full_name, plan_disc_id, discipline_name,
final_grade, retakes, retake_id, application_date, approval_date, charge_id,
case when retake_id is null then 'заявление не подано'
when approval_date is null then 'ожидает одобрения'
when charge_id is null then 'одобрено, счёт не выставлен'
else 'счёт выставлен' end as application_status
from study.attestation_result join analytics.v_student using (student_id)
join study.plan_discipline using (plan_disc_id) join study.discipline using (discipline_id)
left join finance.retake using (result_id) left join finance.charge using (retake_id)
where final_grade < 4
order by program_code, group_code, student_id, plan_disc_id;

-- фт9. финансовые долги на выбранную дату
select charge_id, contract_num, student_id, due_date, debt, overpayment,
sum(debt) over (partition by contract_num) as contract_debt,
sum(debt) over (partition by student_id) as student_debt
from finance.balance_at(date '2026-10-15')
order by student_id, contract_num, due_date, charge_id;

-- проверка сумм платежей
select charge_id, paid, coalesce(sum(amount), 0) as expected
from analytics.payment_total left join finance.payment using (charge_id)
group by charge_id, paid having paid <> coalesce(sum(amount), 0);

-- демонстрация триггера
select 'исходно' as шаг, paid from analytics.payment_total where charge_id = 1;
insert into finance.payment (payment_id, charge_id, pay_date, amount) values (1000000, 1, current_date, 100);
select 'вставка' as шаг, paid from analytics.payment_total where charge_id = 1;
update finance.payment set amount = 150 where payment_id = 1000000;
select 'обновление' as шаг, paid from analytics.payment_total where charge_id = 1;
delete from finance.payment where payment_id = 1000000;
select 'удаление' as шаг, paid from analytics.payment_total where charge_id = 1;
