SET search_path=cinema,public;
-- 1. Программа на второй день
SELECT starts,hall,film FROM program WHERE starts::date='2026-09-26' ORDER BY starts;
-- 2. Режиссёры нескольких фильмов
SELECT d.name,string_agg(f.title,', ' ORDER BY f.title) AS films FROM director d JOIN film f ON f.director_id=d.id GROUP BY d.id HAVING count(*)>1;
-- 3. Актёрские составы
SELECT f.title,string_agg(a.name,', ' ORDER BY a.name) AS actors FROM film f JOIN film_actor c ON c.film_id=f.id JOIN actor a ON c.actor_id=a.id GROUP BY f.id ORDER BY f.id;
-- 4. Свободные места первого показа в зале Маяк
SELECT a.row_no,a.seat_no FROM seat a WHERE a.hall_id=1 AND NOT EXISTS
(SELECT FROM ticket t WHERE (t.hall_id,t.row_no,t.seat_no)=(a.hall_id,a.row_no,a.seat_no) AND t.show_no=1) ORDER BY 1,2;
-- 5. Билеты зрителя
SELECT v.name,p.film,p.starts,p.hall,t.row_no,t.seat_no FROM ticket t JOIN viewer v ON v.id=t.viewer_id JOIN program p USING(hall_id,show_no) WHERE v.id=4 ORDER BY p.starts,p.hall;
-- 6. Рейтинг и равные места
WITH scores AS (SELECT nom_id,film_id,avg(score) AS mean_score,count(*) AS votes FROM vote GROUP BY nom_id,film_id)
SELECT n.title AS nomination,f.title AS film,round(mean_score,2) AS score,votes,
 dense_rank() OVER(PARTITION BY nom_id ORDER BY mean_score DESC) AS place
FROM scores JOIN nomination n ON n.id=nom_id JOIN film f ON f.id=film_id ORDER BY nom_id,place,f.title;
-- 7. Назначенные оценки, которых ещё нет. Пустой результат означает полное голосование.
SELECT a.juror_id,e.nom_id,e.film_id FROM assignment a JOIN entry e USING(nom_id) LEFT JOIN vote v USING(juror_id,nom_id,film_id) WHERE v.score IS NULL;
-- 8. Журналисты по изданиям
SELECT p.title,j.name,c.badge FROM accreditation c JOIN publisher p ON p.id=c.publisher_id JOIN journalist j ON j.id=c.journalist_id ORDER BY p.id,c.badge;
-- 9. Показы для журналиста P01. Доступ не означает бронирование.
SELECT a.badge,s.starts,p.hall,p.film,p.capacity-p.sold AS unsold FROM accreditation a JOIN screening s USING(festival_id) JOIN program p USING(hall_id,show_no) WHERE a.badge='P01' ORDER BY s.starts,p.hall;
-- 10. Продажи по залам и итог
SELECT coalesce(hall,'Итого') AS hall,sum(sold) AS tickets,sum(revenue) AS rubles FROM program GROUP BY ROLLUP(hall) ORDER BY grouping(hall),hall;
-- 11. Сводка для демонстрации
SELECT starts AS "Начало",hall AS "Зал",film AS "Фильм",capacity AS "Мест",sold AS "Продано",capacity-sold AS "Свободно",revenue AS "Выручка" FROM program ORDER BY starts,hall;
