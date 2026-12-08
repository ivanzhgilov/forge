(define-module (packages busybox)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define (busybox-path)
  (let* ((override (getenv "INITRAMFS_BUSYBOX"))
         (path (or (and override (not (string=? override "")) override)
                   (search-path (parse-path (or (getenv "PATH") "")) "busybox")
                   "/usr/bin/busybox")))
    (if (absolute-file-name? path)
      path
      (string-append (getcwd) "/" path))))

(define packages
  (list
    (make-package
      "busybox"
      (string->version "1.0")
      (busybox-path)
      '()
      #:source-file-name "busybox"
      #:build-commands
      '(("sh" "-ec"
         "headers=$(LC_ALL=C readelf -W -h -l -d -- busybox)
         if ! echo \"$headers\" | grep -Eq 'Machine: +Advanced Micro Devices X86-64' ||
         ! echo \"$headers\" | grep -Eq '^[[:space:]]+LOAD ' ||
         echo \"$headers\" | grep -Eq '^[[:space:]]+INTERP |[(]NEEDED[)]'; then
         echo 'Expected a static x86_64 BusyBox binary' >&2
         exit 1
         fi
         chmod 755 busybox
         ./busybox --list | grep -qx sh"))
         #:install '((executable "busybox")))))
