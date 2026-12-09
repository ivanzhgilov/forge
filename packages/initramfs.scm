(define-module (packages initramfs)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define (initramfs-package name programs)
  (define (profile-input program)
    (make-dependency program (any-version) 'build #:as 'profile))

  (make-package
    name
    (string->version "1.0")
    "./sources/initramfs"
    (cons (make-dependency "busybox" (any-version) 'build)
          (map profile-input programs))
    #:build-commands '(("sh" "build.sh"))
    #:install '((image "initramfs.cpio.gz"))))

(define packages
  (list (initramfs-package "initramfs" '())
        (initramfs-package "initramfs-demo" '("hello" "dictionary" "greeting" "forge" "greeting-project"))))
