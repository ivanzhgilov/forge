# Dictionary

Словарь для Linux x86-64 читает строку из стандартного ввода и выводит значение
ключа из `data/words.inc`. Для сборки нужны Make, NASM и GNU binutils.

Сборка и запуск из каталога словаря:

```sh
make
printf '%s\n' 'alpha entry' | ./build/dictionary
```

Для запуска через профиль выполните из корня Forge:

```sh
profile=$(forge profile dictionary)
printf '%s\n' 'alpha entry' | "$profile/bin/dictionary"
```

Ожидаемый вывод — `description of alpha entry`.
