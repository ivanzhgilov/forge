# Forge

**Forge** — учебный проект декларативного пакетного менеджера для Linux, разрабатываемого на GNU Guile Scheme.

Проект вдохновлён архитектурными идеями [Nix](https://nixos.org/) и [GNU Guix](https://guix.gnu.org/).

## Сборка пакетов

Для примера `hello` понадобятся Make, Guile, GNU Coreutils и компилятор C
(`cc`). Из корня проекта соберите пакет и запустите программу.

```sh
mkdir -p build
hello_output=$(make -s run ARGS='build hello --output ./build/hello --store ./store')
"$hello_output/bin/hello"
```

Программа выведет `Hello from Forge!`. Forge загружает рецепты из
`packages/` и по умолчанию выбирает новейшую версию указанного пакета.

- `--version VERSION` выбирает конкретную версию.
- `--output PATH` задаёт новый каталог для результатов сборки и её зависимостей.
  Родительский каталог должен существовать.
- `--store PATH` задаёт хранилище, из которого Forge повторно использует
  проверенные результаты. Команда выводит путь к собранному пакету в хранилище.

Чтобы повторить сборку `hello` версии `1.0`, укажите новый каталог
`--output` и то же хранилище.

```sh
make run ARGS='build hello --version 1.0 --output ./build/hello-repeat --store ./store'
```

Если рецепт, исходники и выходы зависимостей совпадают с первой сборкой,
Forge вернёт путь к уже сохранённому результату.

## Сборка initramfs

Для сборки нужны Make, Guile, GNU Coreutils, GNU cpio, gzip, GNU binutils и
статический BusyBox x86_64. Выполните из корня проекта следующую команду.

```sh
make run ARGS='initramfs --busybox /path/to/busybox --output initramfs.cpio.gz'
```

Укажите путь к своему бинарнику BusyBox. Forge сохраняет архив по пути
`--output` и выводит его абсолютный путь. Для повторной сборки укажите
новый путь или удалите предыдущий архив.

## Проверка загрузки initramfs в QEMU

Для проверки дополнительно нужны `qemu-system-x86_64` и загрузочный образ
ядра Linux x86_64 с поддержкой gzip initramfs и последовательной консоли.

```sh
make test-initramfs-qemu INITRAMFS_KERNEL=/path/to/bzImage INITRAMFS_BUSYBOX=/path/to/busybox
```

Тест собирает архив во временном каталоге и завершает QEMU после сообщения
`Forge initramfs ready`. Если загрузка не дошла до `/init`, тест выводит
лог QEMU и завершается с ошибкой. Лимит загрузки по умолчанию составляет
60 секунд. Его можно изменить через `INITRAMFS_QEMU_TIMEOUT`.
