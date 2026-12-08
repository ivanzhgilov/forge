# Тестирование Forge

Выполняйте команды из корня репозитория в Linux. Установите
[зависимости для разработки](development.md). Для обычного набора тестов
нужны Guile 3.0, Make, компилятор C со статической libc, GNU Coreutils,
Findutils, GNU cpio и gzip. Ядро Linux для гостевой системы и QEMU нужны
только для проверки загрузки.

## Запуск и диагностика

```sh
make test
make test TEST_LOG=logs/local.log
```

[Точка входа](../tests/run.scm) принимает только необязательный путь к журналу.
По умолчанию каждый запуск перезаписывает `logs/test.log`. В терминале
выводится сводка, а в журнале — имя группы и результат каждой проверки.
Чтобы найти ошибки и неожиданные успехи, выполните

```sh
grep -nE '^\[(FAIL|XPASS)\]' logs/test.log
```

`FAIL` означает ошибку проверки, `XPASS` — успех там, где ожидалась ошибка.
Оба результата увеличивают счётчик `Failed` и приводят к ненулевому коду
завершения. Ожидаемые ошибки (`XFAIL`) и пропуски (`SKIP`) учитываются отдельно.

Для отладки одного модуля можно вызвать его процедуру напрямую.

```sh
guile -L src -L . -c '(use-modules (tests unit version)) (run-tests)'
```

При таком запуске используется стандартный отчёт SRFI-64. Для итоговой
проверки с общим журналом и кодом завершения используйте `make test`.

## Организация тестов

[Раннер](../tests/runner.scm) рекурсивно ищет файлы `.scm` в трёх каталогах
в указанном порядке. В каждом каталоге пути сортируются по имени.

| Каталог | Что проверяем |
| --- | --- |
| [unit](../tests/unit/) | Отдельные операции, например сравнение версий |
| [component](../tests/component/) | Поведение компонента, например работу хранилища |
| [integration](../tests/integration/) | Совместную работу рецептов, сборки, профилей и CLI |

Общие функции находятся в [support](../tests/support/), тестовые проекты
и рецепты — в [fixtures](../tests/fixtures/). Для изменяемых данных создавайте
временный каталог через `mkdtemp` и удаляйте его в завершающей процедуре
`dynamic-wind`. Пример есть в [тесте сборки hello](../tests/integration/hello-build.scm).

## Как добавить тест

Имя модуля соответствует пути без расширения. Например, для файла
`tests/unit/version-example.scm` достаточно экспортировать `run-tests`.

```scheme
(define-module (tests unit version-example)
  #:use-module (forge version)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "version example")
  (test-equal "preserve version components"
              "1.2.3" (version->string (string->version "1.2.3")))
  (test-end "version example"))
```

Запустите `make test` и найдите имя проверки в журнале. Регистрировать
модуль вручную не требуется.

## Загрузка в QEMU

[Интеграционный тест архива](../tests/integration/initramfs.scm) проверяет
формат newc, права, ссылки и конфликты путей без загрузки ядра.
[Smoke-тест](../tests/smoke/initramfs-qemu.sh) запускается отдельно.
Сначала настройте [ядро и BusyBox](../README.md#проверка-загрузки-initramfs-в-qemu).

```sh
make test-initramfs-qemu
make test-initramfs-qemu INITRAMFS_PACKAGE=initramfs-demo
```

Для минимального образа тест ждёт `Forge initramfs ready` от `/init`.
Для демонстрационного образа он добавляет [сценарий проверки программ](../tests/smoke/profile-programs.sh)
во временную копию архива и запускает его через `rdinit`. Успешный запуск
завершается сообщением `Forge profile programs passed`. При ошибке смотрите
вывод последовательной консоли. Лимит ожидания по умолчанию — 60 секунд.

```sh
make test-initramfs-qemu INITRAMFS_PACKAGE=initramfs-demo INITRAMFS_QEMU_TIMEOUT=120
make run-qemu INITRAMFS_PACKAGE=initramfs-demo
```

Вторая команда открывает интерактивную оболочку для ручной диагностики.

## GitHub Actions

| Workflow | Проверки |
| --- | --- |
| [CI](../.github/workflows/ci.yml) | Установка CLI вне дерева исходников, сборка и профиль hello, полный набор SRFI-64. Журнал доступен в артефакте `test-log` |
| [Dictionary](../.github/workflows/dictionary.yml) | Раздельные профили dictionary и hello, запуск обеих программ и проверка вывода |
| [Initramfs](../.github/workflows/initramfs.yml) | Проверка BusyBox и его кеширования, распаковка архивов и загрузка обоих образов в QEMU |
