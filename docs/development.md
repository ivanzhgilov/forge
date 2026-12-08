# Среда разработки Forge

Выполняйте команды из корня репозитория в Linux. Для работы над модулями
Scheme достаточно запускать Forge из исходников. Установку CLI можно
проверить отдельно во временном каталоге.

## Зависимости

Для запуска Forge нужны GNU Guile 3.0 и GNU Make. Для сборки CLI и запуска
основного набора тестов установите также компилятор C, заголовочные файлы
Guile и libc, статическую libc для примера `hello`, `pkg-config`, `cpio` и `gzip`.

**Arch Linux**

```sh
sudo pacman -S --needed base-devel guile cpio gzip
```

**Ubuntu**

```sh
sudo apt update
sudo apt install guile-3.0-dev pkg-config make gcc libc6-dev cpio gzip
```

Проверьте, что оболочка находит Guile, компилятор модулей и данные для
линковки с библиотекой Guile.

```sh
guile --version
guild --version
pkg-config --modversion guile-3.0
```

Для [сборки словаря](../.github/workflows/dictionary.yml) дополнительно
нужны NASM и GNU Binutils. Для [проверки загрузки в QEMU](../README.md#проверка-загрузки-initramfs-в-qemu)
понадобятся QEMU для x86-64, доступный для чтения образ ядра Linux
и статически скомпонованный BusyBox.

## Запуск из исходников

```sh
make help
make version
profile=$(make -s run ARGS='profile greeting') &&
    "$profile/bin/greeting"
```

Ожидаемый вывод последней команды — `Hello from a runtime dependency!`.
Эта проверка охватывает загрузку рецепта, сборку двух пакетов и чтение
файла данных через профиль.

Цель `run` запускает [точку входа](../src/main.scm) через Guile и передаёт
ей аргументы из `ARGS`. Флаг `-s` отключает печать команд Make, чтобы
в переменную `profile` попал только путь. Сообщения Guile о компиляции
модулей идут в стандартный поток ошибок и не мешают подстановке.

## Сборка и проверка CLI

`make build` собирает сам Forge. Исполняемый файл появится в
`build/bin/forge`, а скомпилированные модули Scheme — в `build/lib/forge/`.
Для сборки пакета из рецепта используйте `make run ARGS='build hello'`.

Чтобы проверить установку без записи в системные каталоги, выполните
следующие команды. Переменная `DESTDIR` задаёт временный корень установки,
а `PREFIX` определяет расположение файлов внутри него.

```sh
stage=$(mktemp -d) &&
    make install DESTDIR="$stage" PREFIX=/usr &&
    "$stage/usr/bin/forge" --version
```

Для проверки из другого каталога передайте Forge путь к проекту.
Выполните этот блок в той же оболочке. Скобки сохраняют текущий каталог
после завершения проверки.

```sh
project=$PWD
(
    cd "$stage" &&
    output=$(./usr/bin/forge build hello --project "$project") &&
    "$output/bin/hello"
)
```

Программа должна вывести `Hello from Forge!`. Временная установка остаётся
в `$stage`. Хранилище и результат сборки пакета находятся в проекте.

Если после изменения исходников установленная команда `forge` по-прежнему
ведёт себя по-старому, проверьте её путь через `command -v forge`.
Для обновления повторите `make install` с тем же `PREFIX`, который использовали
при [первоначальной установке](../README.md#установка-cli).

## Тесты

```sh
make test
```

[Тестовый раннер](../tests/runner.scm) запускает модульные, компонентные
и интеграционные тесты. По умолчанию журнал записывается в `logs/test.log`.
Чтобы сохранить журнал отдельного запуска, задайте путь через `TEST_LOG`.

```sh
make test TEST_LOG=logs/local.log
```

Загрузка образа проверяется отдельно. Цель `test-initramfs-qemu` запускает
автоматическую проверку, а `run-qemu` открывает интерактивную оболочку.

```sh
make test-initramfs-qemu
make test-initramfs-qemu INITRAMFS_PACKAGE=initramfs-demo
make run-qemu
```

## Очистка между запусками

| Цель | Что удаляет |
| --- | --- |
| `make clean` | Каталоги `build/` и `logs/` |
| `make clean-all` | Всё, что удаляет `clean`, а также `profiles/` и `store/` |
| `make clean-guile-cache` | Кеш автокомпиляции Guile для текущего пути к репозиторию |

Для проверки повторного использования объектов достаточно `make clean`.
Чтобы проверить сборку с пустым хранилищем, используйте `make clean-all`.
Обе цели работают с путями из [Makefile](../Makefile). Временная установка
в `$stage` и хранилища за пределами проекта сохраняются.
