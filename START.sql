-- Селезнев Александр | РПО 25/2 | Кейс 4
BEGIN;
CREATE SCHEMA cinema;
SET search_path=cinema,public;
-- В этой базе ведётся один выпуск фестиваля.
CREATE TABLE festival (
 id integer PRIMARY KEY CHECK(id=1), title text NOT NULL,
 first_day date NOT NULL, last_day date NOT NULL CHECK(last_day>first_day)
);
CREATE TABLE director(id integer PRIMARY KEY, name text NOT NULL);
CREATE TABLE film(
 id integer PRIMARY KEY, director_id integer NOT NULL REFERENCES director,
 title text NOT NULL, year smallint NOT NULL CHECK(year>=1888),
 minutes smallint NOT NULL CHECK(minutes BETWEEN 1 AND 600)
);
CREATE TABLE actor(id integer PRIMARY KEY, name text NOT NULL);
CREATE TABLE film_actor(
 film_id integer REFERENCES film, actor_id integer REFERENCES actor,
 PRIMARY KEY(film_id,actor_id)
);
CREATE TABLE nomination(id integer PRIMARY KEY, title text UNIQUE NOT NULL);
CREATE TABLE entry(
 film_id integer REFERENCES film, nom_id integer REFERENCES nomination,
 PRIMARY KEY(film_id,nom_id)
);
CREATE TABLE juror(id integer PRIMARY KEY, name text NOT NULL);
CREATE TABLE assignment(
 juror_id integer REFERENCES juror, nom_id integer REFERENCES nomination,
 PRIMARY KEY(juror_id,nom_id)
);
CREATE TABLE vote(
 juror_id integer, film_id integer, nom_id integer,
 score smallint NOT NULL CHECK(score BETWEEN 1 AND 10),
 PRIMARY KEY(juror_id,film_id,nom_id),
 FOREIGN KEY(juror_id,nom_id) REFERENCES assignment,
 FOREIGN KEY(film_id,nom_id) REFERENCES entry
);
CREATE TABLE hall(id integer PRIMARY KEY CHECK(id>0), title text NOT NULL UNIQUE);
CREATE TABLE seat(
 hall_id integer REFERENCES hall, row_no integer CHECK(row_no>0), seat_no integer CHECK(seat_no>0),
 PRIMARY KEY(hall_id,row_no,seat_no)
);
CREATE TABLE screening(
 hall_id integer REFERENCES hall, show_no integer CHECK(show_no>0),
 festival_id integer NOT NULL REFERENCES festival, film_id integer NOT NULL REFERENCES film,
 starts timestamp NOT NULL, ends timestamp NOT NULL CHECK(ends>starts),
 PRIMARY KEY(hall_id,show_no),
 EXCLUDE USING gist (int4range(hall_id,hall_id,'[]') WITH &&,tsrange(starts,ends,'[)') WITH &&)
);
CREATE TABLE viewer(id integer PRIMARY KEY, name text NOT NULL, email text UNIQUE NOT NULL);
CREATE TABLE ticket(
 hall_id integer, show_no integer, row_no integer, seat_no integer,
 viewer_id integer NOT NULL REFERENCES viewer, price numeric(9,2) NOT NULL CHECK(price>=0),
 PRIMARY KEY(hall_id,show_no,row_no,seat_no),
 FOREIGN KEY(hall_id,show_no) REFERENCES screening,
 FOREIGN KEY(hall_id,row_no,seat_no) REFERENCES seat
);
CREATE TABLE publisher(id integer PRIMARY KEY, title text UNIQUE NOT NULL);
CREATE TABLE journalist(id integer PRIMARY KEY, name text NOT NULL);
CREATE TABLE accreditation(
 festival_id integer REFERENCES festival, journalist_id integer REFERENCES journalist,
 publisher_id integer NOT NULL REFERENCES publisher, badge text NOT NULL UNIQUE,
 PRIMARY KEY(festival_id,journalist_id)
);
CREATE INDEX program_time ON screening(starts);
CREATE INDEX by_viewer ON ticket(viewer_id);
CREATE INDEX by_category ON vote(nom_id,film_id);
CREATE INDEX by_actor ON film_actor(actor_id);
CREATE FUNCTION check_show() RETURNS trigger LANGUAGE plpgsql SET search_path=cinema,pg_temp AS $$
BEGIN
 IF NOT EXISTS (SELECT FROM festival WHERE id=NEW.festival_id AND NEW.starts>=first_day AND NEW.ends<=last_day+1 FOR SHARE)
 THEN RAISE EXCEPTION 'Показ вне сроков фестиваля' USING ERRCODE='23514'; END IF;
 IF NEW.ends-NEW.starts < (SELECT minutes FROM film WHERE id=NEW.film_id FOR SHARE)*interval '1 minute'
 THEN RAISE EXCEPTION 'Сеанс короче фильма' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER valid_show BEFORE INSERT OR UPDATE ON screening FOR EACH ROW EXECUTE FUNCTION check_show();
CREATE FUNCTION protect_schedule() RETURNS trigger LANGUAGE plpgsql SET search_path=cinema,pg_temp AS $$
BEGIN
 IF TG_TABLE_NAME='festival' THEN
  IF EXISTS(SELECT FROM screening WHERE starts<NEW.first_day OR ends>NEW.last_day+1) THEN
   RAISE EXCEPTION 'Показ вне новых дат' USING ERRCODE='23514'; END IF;
 ELSIF EXISTS(SELECT FROM screening WHERE film_id=OLD.id AND ends-starts<NEW.minutes*interval '1 minute') THEN
  RAISE EXCEPTION 'Недостаточно времени на показ' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER fixed_dates BEFORE UPDATE OF first_day,last_day ON festival FOR EACH ROW EXECUTE FUNCTION protect_schedule();
CREATE TRIGGER fixed_runtime BEFORE UPDATE OF minutes ON film FOR EACH ROW EXECUTE FUNCTION protect_schedule();
-- Номинацию можно внести после фильма в той же транзакции.
CREATE FUNCTION require_entry() RETURNS trigger LANGUAGE plpgsql SET search_path=cinema,pg_temp AS $$
DECLARE f integer;
BEGIN
 IF TG_TABLE_NAME='film' THEN f:=NEW.id; ELSE f:=OLD.film_id; END IF;
 IF EXISTS(SELECT FROM film WHERE id=f) AND NOT EXISTS(SELECT FROM entry WHERE film_id=f)
 THEN RAISE EXCEPTION 'У фильма нет номинаций' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER film_entry AFTER INSERT OR UPDATE ON film DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION require_entry();
CREATE CONSTRAINT TRIGGER keep_entry AFTER DELETE OR UPDATE ON entry DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION require_entry();
CREATE VIEW program AS
 SELECT s.hall_id,s.show_no,s.starts,s.ends,h.title AS hall,f.title AS film,
 (SELECT count(*) FROM seat a WHERE a.hall_id=s.hall_id) AS capacity,
 count(t.viewer_id) AS sold,coalesce(sum(t.price),0) AS revenue
 FROM screening s JOIN hall h ON h.id=s.hall_id JOIN film f ON f.id=s.film_id
 LEFT JOIN ticket t USING(hall_id,show_no)
 GROUP BY s.hall_id,s.show_no,h.title,f.title;
COMMIT;
BEGIN;
SET search_path=cinema,public;
INSERT INTO festival VALUES(1,'Свет в окне','2026-09-25','2026-09-27');
INSERT INTO director VALUES(1,'Анна Рощина'),(2,'Илья Озеров'),(3,'Мария Ланская');
INSERT INTO film VALUES(1,1,'Тихий берег',2026,98),(2,2,'Между станциями',2025,84),(3,1,'Август',2026,24),(4,3,'Письма домой',2026,67);
INSERT INTO actor VALUES(1,'Артур Лисов'),(2,'Нина Долина'),(3,'Алла Речная'),(4,'Марк Белов');
INSERT INTO film_actor VALUES(1,1),(1,2),(2,2),(2,3),(3,4),(4,1),(4,3);
INSERT INTO nomination VALUES(1,'Лучший фильм'),(2,'Режиссура'),(3,'Дебют');
INSERT INTO entry VALUES(1,1),(1,2),(2,1),(2,3),(3,2),(4,1),(4,3);
INSERT INTO juror VALUES(1,'Дарья Волкова'),(2,'Вадим Орлов'),(3,'Лада Снежная');
INSERT INTO assignment VALUES(1,1),(1,2),(2,1),(2,3),(3,2),(3,3);
INSERT INTO vote VALUES(1,1,1,9),(2,1,1,10),(1,2,1,8),(2,2,1,8),(1,4,1,9),(2,4,1,7),
 (1,1,2,8),(3,1,2,9),(1,3,2,9),(3,3,2,10),(2,2,3,9),(3,2,3,8),(2,4,3,10),(3,4,3,9);
INSERT INTO hall VALUES(1,'Маяк'),(2,'Эхо');
INSERT INTO seat SELECT 1,r,n FROM generate_series(1,3) r CROSS JOIN generate_series(1,5) n
 UNION ALL SELECT 2,r,n FROM generate_series(1,2) r CROSS JOIN generate_series(1,4) n;
INSERT INTO screening VALUES
 (1,1,1,1,'2026-09-25 16:00','2026-09-25 17:45'),(2,1,1,2,'2026-09-25 16:00','2026-09-25 17:30'),
 (1,2,1,3,'2026-09-26 13:00','2026-09-26 13:30'),(2,2,1,1,'2026-09-26 14:00','2026-09-26 15:45'),
 (1,3,1,4,'2026-09-27 12:00','2026-09-27 13:15'),(2,3,1,3,'2026-09-27 15:00','2026-09-27 15:30');
INSERT INTO viewer SELECT n,'Зритель '||n,'viewer'||n||'@example.org' FROM generate_series(1,12) n;
INSERT INTO ticket SELECT s.hall_id,s.show_no,a.row_no,a.seat_no,
 1+((a.row_no-1)*5+a.seat_no+s.show_no)%12,CASE WHEN s.hall_id=1 THEN 450 ELSE 300 END
 FROM screening s JOIN seat a USING(hall_id)
 WHERE (a.row_no-1)*CASE WHEN s.hall_id=1 THEN 5 ELSE 4 END+a.seat_no <=
 CASE WHEN s.hall_id=1 THEN (ARRAY[10,5,12])[s.show_no] ELSE (ARRAY[8,4,0])[s.show_no] END;
INSERT INTO publisher VALUES(1,'Кадр'),(2,'Городское радио');
INSERT INTO journalist VALUES(1,'Софья Громова'),(2,'Артём Панов'),(3,'Яна Мирная');
INSERT INTO accreditation VALUES(1,1,1,'P01'),(1,2,1,'P02'),(1,3,2,'P03');
COMMIT;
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
