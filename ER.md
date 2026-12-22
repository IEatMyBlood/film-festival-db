# Связи таблиц кинофестиваля

Слева от каждой связи указан родитель. У каждой дочерней строки один родитель по данной связи. У фильма обязательна хотя бы одна заявка.

```mermaid
erDiagram
    director ||--o{ film : "снимает"
    actor ||--o{ film_actor : "играет"
    film ||--o{ film_actor : "состав"
    film ||--|{ entry : "выдвинут"
    nomination ||--o{ entry : "отбор"
    juror ||--o{ assignment : "назначен"
    nomination ||--o{ assignment : "полномочия"
    assignment ||--o{ vote : "право голоса"
    entry ||--o{ vote : "оценки"
    festival ||--o{ screening : "программа"
    film ||--o{ screening : "показы"
    hall ||--o{ screening : "расписание"
    hall ||--o{ seat : "места"
    seat ||--o{ ticket : "кресло"
    screening ||--o{ ticket : "продажа"
    viewer ||--o{ ticket : "покупает"
    publisher ||--o{ accreditation : "направляет"
    journalist ||--o{ accreditation : "получает"
    festival ||--o{ accreditation : "выдаёт"
```
