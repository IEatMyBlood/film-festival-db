BEGIN;
SET search_path=cinema,public;
CREATE TEMP TABLE results(test text,code text) ON COMMIT DROP;
DO $$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM (VALUES
 ('Двойная продажа','23505','INSERT INTO ticket VALUES(1,1,1,1,2,350)'),
 ('Место другого зала','23503','INSERT INTO ticket VALUES(2,2,3,5,2,350)'),
 ('Пересечение сеансов','23P01','INSERT INTO screening VALUES(1,5,1,3,''2026-09-25 16:15'',''2026-09-25 16:50'')'),
 ('Вне фестиваля','23514','INSERT INTO screening VALUES(1,5,1,3,''2026-09-29 16:15'',''2026-09-29 16:50'')'),
 ('Короткий сеанс','23514','UPDATE screening SET ends=starts+interval ''5 minutes'' WHERE hall_id=1 AND show_no=1'),
 ('Нет полномочий','23503','INSERT INTO vote VALUES(1,2,3,7)'),
 ('Фильм вне номинации','23503','INSERT INTO vote VALUES(1,3,1,7)'),
 ('Повтор голоса','23505','INSERT INTO vote VALUES(1,1,1,9)'),
 ('Оценка выше 10','23514','UPDATE vote SET score=11 WHERE juror_id=1'),
 ('Дубль аккредитации','23505','INSERT INTO accreditation VALUES(1,1,2,''P05'')'),
 ('Фильм без номинации','23514','INSERT INTO film VALUES(5,1,''Тест'',2026,42)'),
 ('Изменение сроков','23514','UPDATE festival SET last_day=''2026-09-26'''),
 ('Цена ниже нуля','23514','UPDATE ticket SET price=-10 WHERE viewer_id=4')
 ) AS t(label,expected,stmt) LOOP
 BEGIN
  EXECUTE r.stmt;
  SET CONSTRAINTS ALL IMMEDIATE;
  RAISE EXCEPTION 'Проверка не сработала %',r.label;
 EXCEPTION WHEN OTHERS THEN
  IF SQLSTATE<>r.expected THEN RAISE; END IF;
  INSERT INTO results VALUES(r.label,SQLSTATE);
 END;
 END LOOP;
 IF (SELECT count(*) FROM ticket)<>39 OR (SELECT sum(revenue) FROM program)<>15750 OR (SELECT count(*) FROM vote)<>14 THEN RAISE EXCEPTION 'Неверные контрольные суммы'; END IF;
END $$;
SELECT * FROM results;
ROLLBACK;
