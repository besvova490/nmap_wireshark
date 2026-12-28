# 🧃 Практична робота: OWASP Juice Shop — стартові челенджі веб-безпеки

Проходження навчального завдання [JuiceShopStart.md](https://github.com/dimdimuzun/CS-practice/blob/main/JuiceShop/JuiceShopStart.md)
на навмисно вразливому застосунку **OWASP Juice Shop**.

## 📝 Короткий огляд

**OWASP Juice Shop** — навмисно вразливий вебзастосунок (Node.js + Express + Angular),
створений для вивчення веб-безпеки. Він містить понад 100 челенджів різних категорій OWASP,
а прогрес відстежується на прихованій сторінці **Score Board**.

У цій роботі пройдено стартові завдання, що охоплюють кілька класів вразливостей:

| Категорія OWASP | Челенджі з роботи |
|-----------------|-------------------|
| **Miscellaneous** | Score Board (пошук прихованої сторінки) |
| **XSS** | DOM XSS, Bonus Payload |
| **Sensitive Data Exposure** | Confidential Document (доступ до файлів через `/ftp`) |
| **Security Misconfiguration** | Error Handling |
| **Injection** | Login Admin (SQLi), SQLi у рядку пошуку, Database Schema (UNION) |
| **Improper Input Validation** | Christmas Special (замовлення видаленого товару через REST API) |

Особливість гри — до багатьох челенджів прив'язані **coding-челенджі** («Find It / Fix It»):
треба не лише експлуатувати ваду, а й знайти вразливий рядок у вихідному коді та обрати
правильне виправлення.

## 🎯 Ціль задачі

**Знайти приховану Score Board і пройти ключові стартові челенджі** різних категорій —
від XSS і витоку файлів до SQL-ін'єкції для входу під адміністратором, — з розбором причини
кожної вразливості та відповідного виправлення в коді.

> ⚠️ **Застереження.** Роботу виконано виключно в навчальних цілях, на локальному
> вразливому застосунку OWASP Juice Shop (`http://localhost:3000`) у власній віртуальній
> машині. Жодних атак на реальні сервіси не проводилося.

---

## ⚙️ Середовище

| Компонент | Значення / примітка |
|-----------|---------------------|
| ОС | Kali Linux (VirtualBox) |
| Контейнер | OWASP Juice Shop у Docker, `bkimminich/juice-shop` |
| Адреса | `http://localhost:3000` |
| Браузер | Firefox (з DevTools) |
| Інструменти | Browser DevTools, Gobuster, Burp Suite, CyberChef |

### Підготовка (Setup)

Найшвидший спосіб запустити застосунок локально — через Docker:

```sh
docker run --rm -p 3000:3000 bkimminich/juice-shop
```

Після старту контейнера застосунок доступний за адресою **http://localhost:3000**.

---

## 🧩 Частина 1. Score Board (Miscellaneous)

### Концепція

Посилання на дошку результатів у Juice Shop **навмисно приховане** в навігації. Перше
завдання — знайти його самостійно. Це приклад **security by obscurity**: сторінка існує,
просто на неї немає видимого посилання.

### 🪜 Кроки

| Крок | Дія |
|------|-----|
| 1 | Відкрити DevTools (**F12**) і переглянути клієнтський код застосунку (`main.js`) |
| 2 | Знайти визначення Angular-маршруту зі словом `score-board` |
| 3 | Перейти за прямим посиланням **http://localhost:3000/#/score-board** |

### 💻 Coding challenge «Find It»

У вихідному коді роутингу вразливий фрагмент — оголошення самого маршруту `score-board`
(рядки 110–111): саме наявність активного маршруту дозволяє відкрити приховану сторінку.

![Find It: маршрут score-board, рядки 110–111](juice-shop/01_scoreboard_findit_route.png)

### 🔧 Coding challenge «Fix It»

Особливість цього челенджу: «правильне» виправлення — **залишити рядок як є**
(`// Must remain as is! Needed for challenge tracking!`). Маршрут потрібен для роботи самої
гри, тож тут немає реальної вади коду — лише ілюстрація, що приховування ≠ захист.

![Fix It Score Board: рядок має лишитися без змін](juice-shop/02_scoreboard_fixit.png)

### ✅ Результат

Челендж **Score Board** розв'язано; стала доступною сітка всіх завдань:

![Score Board: сітка челенджів](juice-shop/08_scoreboard_grid.png)

---

## 🧩 Частина 2. DOM XSS (XSS)

### Концепція

**DOM-based XSS** виникає, коли дані користувача потрапляють у DOM без належного екранування.
У Juice Shop рядок пошуку вставляє введений текст на сторінку, попередньо «довіривши» йому
через Angular-метод `bypassSecurityTrustHtml()` — тобто **свідомо вимкнувши вбудований захист**.

### 💥 Payload

У полі пошуку (вгорі сторінки) вводимо:

```html
<iframe src="javascript:alert(`xss`)">
```

З'являється вікно `alert`, і челендж зараховується.

![DOM XSS та Score Board розв'язано, сторінка coding challenge](juice-shop/03_domxss_solved.png)

### 💻 Coding challenge «Find It»

Вразливий рядок — №6, де введення (`queryParam`) позначається як безпечний HTML:

```ts
this.searchValue = this.sanitizer.bypassSecurityTrustHtml(queryParam)
```

![Find It DOM XSS: рядок 6 bypassSecurityTrustHtml](juice-shop/04_domxss_findit.png)

### 🔧 Coding challenge «Fix It»

Правильне виправлення (**Fix 4**) — не обходити санітизацію, а присвоїти значення напряму,
щоб Angular застосував стандартне екранування:

```ts
this.searchValue = queryParam
```

![Fix It DOM XSS: обрано Fix 4](juice-shop/05_domxss_fixit.png)

### 🎁 Bonus Payload

Додатковий челендж — використати «бонусний» payload зі вбудованим SoundCloud-плеєром
(iframe з `w.soundcloud.com/player/...`) у тому ж полі пошуку. Його теж зараховано.

![Bonus Payload розв'язано](juice-shop/06_bonus_payload.png)

---

## 🧩 Частина 3. Sensitive Data Exposure та Error Handling

### Концепція

Застосунок має публічний каталог **`/ftp`** з файлами (бекапи, `.md`, `.yml`), які не мали б
бути доступними. Пряме завантаження деяких файлів блокує фільтр розширень — його обходять
**null-байтом** (`%2500` → `%00`).

### 🔎 Пошук прихованого вмісту (Gobuster)

Спершу сканування каталогів перебивалося через те, що застосунок на невідомі шляхи віддає
**200** зі сторінкою Angular фіксованого розміру. Рішення — відкинути цю довжину через
`--exclude-length`, зменшити навантаження (`-t 2`, `--delay 100ms`) і збільшити таймаут:

```sh
gobuster dir \
  -u http://127.0.0.1:3000/ \
  -w /usr/share/wordlists/dirbuster/directory-list-2.3-medium.txt \
  --exclude-length 9984 \
  -t 2 --delay 100ms --timeout 5s
```

![Команда gobuster з --exclude-length](juice-shop/10_gobuster_command.png)

У результатах видно відкриту директорію **`/ftp`** (`Status: 200`), а також `/media`, `/assets` тощо:

![Результати gobuster: знайдено /ftp](juice-shop/07_gobuster_results.png)

### 🧨 Error Handling (Security Misconfiguration)

Побіжно пройдено челендж **Error Handling**: застосунок на некоректний запит повертає
необроблену помилку, розкриваючи технічні деталі (приклад поганого опрацювання винятків).

### 🔓 Обхід фільтра розширень null-байтом

Сервер дозволяє завантажувати лише певні типи файлів (напр. `.md`, `.pdf`). Щоб дістати
`.yml`-файл, до його імені додають `%2500.md` — null-байт «обриває» рядок, і перевірка
розширення бачить дозволене `.md`, тоді як система читає справжній `.yml`:

```
http://localhost:3000/FTP/suspicious_errors.yml%2500.md
```

![Завантажений suspicious_errors.yml через null-байт](juice-shop/09_ftp_poison_file.png)

> **Підказка.** За тим самим принципом (`%2500.md`) можна отримати й інші заблоковані файли
> з `/ftp`, зокрема конфіденційні документи.

---

## 🧩 Частина 4. Injection — SQL Injection

### 💉 Login Admin: обхід автентифікації

Класична SQL-ін'єкція, що дозволяє увійти без пароля. На сторінці **Login**:

1. У поле **Email** вводимо: `' or 1=1--`
2. У поле **Password** — будь-що.

**Чому це працює?** Запит до БД будується конкатенацією:

```sql
SELECT * FROM Users WHERE email = '' OR 1=1--' AND password = '...'
```

Умова `1=1` завжди істинна, а `--` коментує решту запиту (перевірку пароля). У результаті
вхід відбувається під **першим користувачем** у таблиці — адміністратором `admin@juice-sh.op`:

![Login Admin розв'язано, вхід як admin@juice-sh.op](juice-shop/11_login_admin_solved.png)

### 🔧 Coding challenge «Fix It»

Правильне виправлення (**Fix 2**) — замінити конкатенацію на **параметризований запит**
(механізм `bind` у Sequelize), що еквівалентно prepared statement: синтаксис запиту
фіксується до підстановки даних, тож ввід уже не може змінити його логіку.

```ts
models.sequelize.query('SELECT * FROM Users WHERE email = $1 AND password = $2 AND deletedAt IS NULL',
  { bind: [ req.body.email, security.hash(req.body.password) ], model: models.User, plain: true })
```

![Fix It Login Admin: Fix 2 з параметризованим bind](juice-shop/12_login_admin_fixit.png)

### 🔎 SQLi у рядку пошуку

Та сама вада проявляється і в пошуку — ін'єкція `' )) OR 1=1--` впливає на SQL-запит
вибірки товарів (основа для складніших челенджів, напр. **Database Schema**):

![SQLi у рядку пошуку: ' )) OR 1=1--](juice-shop/13_search_sqli.png)

Категорія **Injection** на Score Board містить ланцюжок споріднених завдань — Login Admin,
Login Bender, Database Schema (витягування схеми БД) тощо:

![Score Board, фільтр Injection](juice-shop/14_scoreboard_injection.png)

### 🗄️ Database Schema: витягування схеми БД (UNION-based SQLi)

Той самий вразливий REST-ендпоінт пошуку (`/rest/products/search?q=`) дозволяє не лише
обійти фільтр, а й **дописати власний `UNION SELECT`** і витягти довільні дані. Щоб кількість
стовпців збіглася з оригінальним запитом, добираємо їх (тут — `sql` + числа-заглушки), а
джерелом беремо службову таблицю **`sqlite_master`**, де зберігаються всі `CREATE TABLE`:

```
http://localhost:3000/rest/products/search?q=blabla')) UNION SELECT sql,1,2,3,4,5,6,7,8,9 FROM sqlite_master--
```

У відповіді повертається **повна схема бази даних** — означення таблиць (`Wallets`,
`sqlite_sequence` тощо) з усіма полями, ключами й зв'язками:

![Database Schema: UNION SELECT із sqlite_master](juice-shop/15_db_schema_union.png)

---

## 🧩 Частина 5. Christmas Special — замовлення видаленого товару (Improper Input Validation)

### Концепція

Акційний товар **Christmas Super-Surprise-Box (2014 Edition)** більше не продається — його
позначено як видалений (`deletedAt`), тож у каталозі його немає і додати у кошик кнопкою не
можна. Але **бекенд не перевіряє**, чи товар ще доступний: якщо надіслати запит на додавання
напряму, сервер його приймає. Ціль — замовити цей товар попри те, що UI його ховає.

### 🪜 Кроки

| Крок | Дія |
|------|-----|
| 1 | Через SQLi у пошуку знайти видалений товар і дізнатися його `id` (= **10**) |
| 2 | У **DevTools → Network** знайти запит, яким додають товар у кошик: `POST /api/BasketItems/` |
| 3 | Скопіювати запит як `fetch` і повторити його у **Console**, підставивши `ProductId: 10` |
| 4 | Відкрити кошик і оформити замовлення (**Checkout**) |

### 🌐 Знаходження REST-запиту в Network

Додавання товару в кошик виконується запитом `POST /api/BasketItems/` (видно у вкладці
**Network**) з тілом `{ ProductId, BasketId, quantity }` і токеном `Authorization: Bearer ...`:

![Network: POST /api/BasketItems/](juice-shop/16_christmas_network_post.png)

### 🔁 Повтор запиту з видаленим ProductId

Запит скопійовано як `fetch` і повторно виконано в консолі браузера, вже з `ProductId: 10`
(видалений різдвяний набір):

```js
await fetch("http://localhost:3000/api/BasketItems/", {
  "credentials": "include",
  "headers": { "Authorization": "Bearer <token>", "Content-Type": "application/json" },
  "body": "{\"ProductId\":10,\"BasketId\":\"6\",\"quantity\":1}",
  "method": "POST",
  "mode": "cors"
});
```

![Console: повтор fetch із ProductId 10](juice-shop/17_christmas_fetch_rerun.png)

### ✅ Результат

Видалений товар **Christmas Super-Surprise-Box (2014 Edition)** з'явився у кошику; після
оформлення замовлення челендж зараховано:

![Кошик із різдвяним набором 2014](juice-shop/18_christmas_basket.png)

Обидва нові челенджі (**Database Schema** і **Christmas Special**) позначено як розв'язані (5/5):

![Score Board: Database Schema та Christmas Special розв'язано](juice-shop/19_db_christmas_solved.png)

---

## 🧰 Інструментарій

| Інструмент | Для чого використовувати |
|------------|--------------------------|
| **Browser DevTools** | Аналіз JavaScript-коду (`main.js` містить підказки, зокрема приховані маршрути) |
| **Burp Suite** | Перехоплення та модифікація HTTP-запитів |
| **FFUF / Gobuster** | Автоматизований пошук прихованих директорій та файлів |
| **CyberChef** | Декодування Base64, MD5, SHA та інших форматів |

---

## 📌 Висновок

У роботі продемонстровано кілька фундаментальних класів веб-вразливостей на одному застосунку:

- **Приховування ≠ захист.** Score Board знаходиться простим переглядом клієнтського коду —
  відсутність посилання не захищає сторінку.
- **DOM XSS.** Свідомий обхід санітизації (`bypassSecurityTrustHtml`) відкриває пряму
  ін'єкцію HTML/JS через поле пошуку.
- **Sensitive Data Exposure.** Публічний каталог `/ftp` + слабка перевірка розширень
  (обхід null-байтом `%2500`) дають доступ до файлів, які мали б бути закритими.
- **Security Misconfiguration.** Необроблені помилки розкривають технічні деталі застосунку.
- **SQL Injection.** Конкатенація вводу в запит дозволяє обійти автентифікацію (`' or 1=1--`),
  а через **`UNION SELECT ... FROM sqlite_master`** — витягти всю схему БД; правильний захист —
  параметризовані запити.
- **Improper Input Validation (Christmas Special).** Бекенд довіряє клієнту й не перевіряє
  стан товару: прямим `POST /api/BasketItems/` із `ProductId` видаленого товару його все одно
  додано в кошик і замовлено — UI приховує, але API не захищає.

### 🛡️ Рекомендації щодо захисту

| Проблема | Захід |
|----------|-------|
| DOM XSS | Не вимикати санітизацію (`bypassSecurityTrustHtml`); екранувати вивід, контролювати contextual encoding |
| Приховані сторінки | Реальний контроль доступу / авторизація, а не просто відсутність посилання |
| Витік файлів через `/ftp` | Не тримати чутливі файли в публічних каталогах; віддавати лише явно дозволене |
| Обхід фільтра розширень | Валідація імені файлу на канонічному вигляді; відкидати null-байти та керівні символи |
| Розкриття помилок | Логувати деталі на сервері, користувачу — узагальнене повідомлення без стеку |
| SQL Injection (у т.ч. UNION) | **Параметризовані запити / prepared statements** (ORM-binding), валідація вводу; мінімальні права БД-акаунта |
| Замовлення видаленого/недоступного товару | Перевіряти стан та доступність товару **на сервері** при кожному додаванні/замовленні, а не лише ховати в UI |
| Довіра до запитів клієнта | Серверна авторизація й бізнес-валідація кожного API-запиту (не покладатися на фронтенд) |
| Автоматизований перебір (gobuster/Burp) | Rate limiting, WAF, моніторинг та алерти на аномальні запити |
