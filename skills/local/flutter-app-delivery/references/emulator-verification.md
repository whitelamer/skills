# Эмулятор Android как устройство приёмки

Когда телефон занят или его нет, проверка идёт на emulator. Ниже — что нужно один раз и что
ломается чаще всего.

## Создание и запуск

```bash
# 1. Образ (если sdkmanager рвёт закачку — качать напрямую)
URL=https://dl.google.com/android/repository/sys-img/aosp_atd/x86_64-34_r02.zip
curl -sL -C - --retry 5 --retry-delay 3 -o /tmp/atd.zip "$URL"
unzip -t /tmp/atd.zip && unzip -q /tmp/atd.zip -d /usr/lib/android-sdk/system-images/android-34/aosp_atd/x86_64

# 2. AVD
avdmanager create avd -n <name> -k "system-images;android-34;aosp_atd;x86_64" -d pixel_6 --force

# 3. Запуск headless
emulator -avd <name> -no-window -no-audio -gpu swiftshader_indirect -no-snapshot &
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do sleep 2; done
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
```

`aosp_atd` — тестовый образ: он же включает **layout bounds** (жёлтые рамки, подчёркивания,
выглядят как побитая вёрстка). Первым делом после загрузки:

```bash
adb shell settings put global debug_layout 0
adb shell settings put global show_layout_bounds 0
```

и перезапустить приложение — настройка читается при старте Activity.

## Геометрия экрана и «мёртвая зона»

Нижние ~150 px экрана (в 1080x2400) заняты системной навигацией: `adb shell input tap` по ним
не доходит до Flutter. Признак — тап по кнопке в нижней части шторки/экрана ничего не делает,
при этом тапы по чипсам и полям выше работают.

```bash
adb shell input tap X Y          # координаты в пикселях скриншота, не в dp
adb exec-out screencap -p > s.png
```

Обход: уменьшить логический экран, вёрстка пересчитается и кнопка уедет выше.

```bash
adb shell wm size 1080x2100     # кнопка поднимается на ~300 px
# … проверка …
adb shell wm size reset
```

Альтернатива для форм: жать Enter в последнем поле (`onEditingComplete` вызывает submit).

## Заполнение полей и отправка

- Тап по полю → `adb shell input text "..."` → тап по следующему полю. Не «досылать» Tab-ами:
  `keyevent 61` уводит фокус на соседние вкладки/кнопки, `keyevent 66` их нажимает.
- После ввода каждого поля — скриншот: маска (`0000 0000 00`) показывает, что значение реально
  принято, а промах тапа по полю выглядит как «форма не отправилась».
- `keyevent 4` (back) в ATD-образе сворачивает приложение в фейковый лаунчер: возвращаться
  `am start -n <pkg>/<pkg>.MainActivity`, а не back-ом.
- Отключить клавиатуру после ввода не обязательно — шторка поднимается над ней, если в проекте
  есть `viewInsets`.

## Доказательства

Скриншот показывает намерение, сервер — результат. Для действия с побочным эффектом (команда на
прибор, запись, оплата) смотреть строку в БД или ответ API:

```bash
ssh <win-host> "docker exec -i <db> psql -U <user> -d <db> -tAc \"select * from app.f_command order by 1 desc limit 3\""
```

Тестовые данные для проверки входа по счёту заводить через штатный эндпоинт регистрации и привязку
в БД, а не руками в `INSERT` с хешем пароля:

```bash
curl -s -o /dev/null -w '%{http_code}' -H 'Content-Type: application/json' \
  -d '{"login":"1001001001","password":"Test12345","name":"Тест Счёт"}' $API/v1/auth/register
```

После проверки — убрать за собой: удалить тестовые строки/аккаунт и погасить тестовые команды
(`update … set state='failed'`), иначе следующий прогон читает чужой мусор.
