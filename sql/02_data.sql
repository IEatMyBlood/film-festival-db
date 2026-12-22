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
