# Forge

**Forge** — учебный проект декларативного пакетного менеджера для Linux, разрабатываемого на GNU Guile Scheme.

Проект вдохновлён архитектурными идеями [Nix](https://nixos.org/) и [GNU Guix](https://guix.gnu.org/).

## Проверка загрузки initramfs в QEMU

Для проверки нужны Guile, GNU Coreutils, GNU cpio, gzip, GNU binutils,
`qemu-system-x86_64`, загрузочный образ ядра Linux x86_64 с поддержкой
gzip initramfs и последовательной консоли, а также статический BusyBox x86_64.

```sh
make test-initramfs-qemu INITRAMFS_KERNEL=/path/to/bzImage INITRAMFS_BUSYBOX=/path/to/busybox
```

Тест собирает архив во временном каталоге и завершает QEMU после сообщения
`Forge initramfs ready`. Если загрузка не дошла до `/init`, тест выводит
лог QEMU и завершается с ошибкой. Лимит загрузки по умолчанию составляет
60 секунд. Его можно изменить через `INITRAMFS_QEMU_TIMEOUT`.
