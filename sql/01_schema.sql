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
