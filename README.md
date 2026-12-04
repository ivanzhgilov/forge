# Forge

**Forge** — учебный проект декларативного пакетного менеджера для Linux, разрабатываемого на GNU Guile Scheme.

Проект вдохновлён архитектурными идеями [Nix](https://nixos.org/) и [GNU Guix](https://guix.gnu.org/).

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
